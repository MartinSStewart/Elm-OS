module TypeCheck exposing
    ( Problem
    , Progress(..)
    , Shown
    , TypeCheckCache
    , emptyCache
    , forgetResults
    , frame
    , latest
    , progress
    , step
    )

{-| The Code app's type check of the module it shows, with Elm OS's copy of eco's
checker (Compiler.Checker, see tools/typecheck/README.md).

A module is checked against the interfaces of the modules it imports, so those are
checked first, one module a `step`, and kept in a `TypeCheckCache`: the packages' from
Generated/PackageInterfaces.elm, Elm OS's own from their text (as saved in the Code app,
or as built). A module is checked again only when its text changed or a module it
imports was checked again.

The cache is never saved with the Model (tools/wire saves it as empty): it is worked out
again from the text after a restart. So it is worked on in Main's `draw` (`frame`), which
isn't run again when the Model is restored from the log, and not in `update`.

A check waits for the text to stay the same for `pause`, and does one step a frame: a
module, however long it is, so a long one holds up its frame.

-}

import Bytes.Decode
import Code.Index
import Compiler.Checker as Checker
import Compiler.Core.Annotation as A
import Compiler.IR.Canonical.Interface as I
import Compiler.Parse.Module as Parse
import Dict exposing (Dict)
import Extra.Base64 as Base64
import Formatter
import Generated.PackageInterfaces
import Set exposing (Set)


{-| The interfaces worked out so far: the packages' (once they are read), and those of
Elm OS's modules, each with the text it was checked from, its imports, and when it was
checked (`stamp`, counting up), to tell whether a module it imports was checked again
since.
-}
type TypeCheckCache
    = TypeCheckCache Data


type alias Data =
    { packages : Maybe (Dict String I.Interface)
    , modules : Dict String Entry
    , stamps : Int

    -- The version of the shown module's text being waited on, and for how long (in
    -- milliseconds) it has stayed that way.
    , waiting : Maybe { module_ : String, revision : Int, quiet : Float }

    -- The last check of each module shown, and how far the check under way is.
    , results : Dict String { revision : Int, problems : List Problem }
    , working : Maybe { done : Int, total : Int }
    }


{-| The module the Code app shows: its name, its text's version (CodeEditor's
`revision`) and the text (only worked out when it is checked).
-}
type alias Shown =
    { module_ : String, revision : Int, text : () -> String }


type alias Entry =
    { text : String
    , imports : List String
    , interface : Maybe I.Interface
    , stamp : Int
    }


emptyCache : TypeCheckCache
emptyCache =
    TypeCheckCache { packages = Nothing, modules = Dict.empty, stamps = 0, waiting = Nothing, results = Dict.empty, working = Nothing }


{-| One of eco's error reports: its title, where it is (lines and columns from 1, the end
column just past the last character) and its message, as eco words it.
-}
type alias Problem =
    { title : String
    , startLine : Int
    , startColumn : Int
    , endLine : Int
    , endColumn : Int
    , message : String
    }


{-| What a `step` did: checked one of the modules the shown module imports (and how many
of those are checked, of how many), or checked the shown module itself.
-}
type Progress
    = Working { done : Int, total : Int }
    | Checked (List Problem)


{-| How long the text must stay the same before it is checked, in milliseconds.
-}
pause : Float
pause =
    400


{-| A frame, `elapsed` milliseconds after the last: once the shown module's text has
stayed the same for `pause` (and it hasn't been checked yet), a `step` towards checking it.
-}
frame : Float -> (String -> Maybe String) -> Maybe Shown -> TypeCheckCache -> TypeCheckCache
frame elapsed moduleText maybeShown ((TypeCheckCache data) as cache) =
    case maybeShown of
        Nothing ->
            cache

        Just shown ->
            if Maybe.map .revision (Dict.get shown.module_ data.results) == Just shown.revision then
                cache

            else
                let
                    quiet : Float
                    quiet =
                        case data.waiting of
                            Just waiting ->
                                if waiting.module_ == shown.module_ && waiting.revision == shown.revision then
                                    waiting.quiet + elapsed

                                else
                                    0

                            Nothing ->
                                0

                    waited : Data
                    waited =
                        { data | waiting = Just { module_ = shown.module_, revision = shown.revision, quiet = quiet } }
                in
                if quiet < pause then
                    TypeCheckCache waited

                else
                    -- Flat: the text box's text is built from its lines, and eco's
                    -- parser takes minutes over a String built from thousands of pieces
                    -- (see Formatter.format), so the hang watchdog stopped Elm OS.
                    case step moduleText shown.module_ (Formatter.flat (shown.text ())) (TypeCheckCache waited) of
                        ( TypeCheckCache stepped, Working sofar ) ->
                            TypeCheckCache { stepped | working = Just sofar }

                        ( TypeCheckCache stepped, Checked problems ) ->
                            TypeCheckCache
                                { stepped
                                    | working = Nothing
                                    , results = Dict.insert shown.module_ { revision = shown.revision, problems = problems } stepped.results
                                }


{-| Forgets what the checks of the modules shown found, so the one shown is checked again
(against the modules it imports, which are checked again when their text changed).
-}
forgetResults : TypeCheckCache -> TypeCheckCache
forgetResults (TypeCheckCache data) =
    TypeCheckCache { data | results = Dict.empty }


{-| The last check of `module_`: the version of its text it checked, and what it found.
-}
latest : String -> TypeCheckCache -> Maybe { revision : Int, problems : List Problem }
latest module_ (TypeCheckCache data) =
    Dict.get module_ data.results


{-| How far the check under way is: how many of the modules it needs are checked, of how
many.
-}
progress : TypeCheckCache -> Maybe { done : Int, total : Int }
progress (TypeCheckCache data) =
    data.working


{-| Does the next piece of work towards checking module `name`, whose text is `text`:
reads the packages' interfaces, or checks one module it imports (directly or not) whose
interface is out of date, or, when they are all up to date, checks it. `moduleText`
gives the text of each of Elm OS's modules (`Nothing` for one that isn't, so it comes
from a package).
-}
step : (String -> Maybe String) -> String -> String -> TypeCheckCache -> ( TypeCheckCache, Progress )
step sourceText name text (TypeCheckCache cache) =
    let
        moduleText : String -> Maybe String
        moduleText module_ =
            case sourceText module_ of
                Just found ->
                    Just found

                Nothing ->
                    generated module_
    in
    case cache.packages of
        Nothing ->
            ( TypeCheckCache { cache | packages = Just packageInterfaces }, Working { done = 0, total = 0 } )

        Just packages ->
            let
                order : List String
                order =
                    dependencies moduleText name text

                upToDate : Dict String Entry
                upToDate =
                    List.foldl
                        (\dependency acc ->
                            case ( Dict.get dependency cache.modules, moduleText dependency ) of
                                ( Just entry, Just current ) ->
                                    if
                                        entry.text
                                            == current
                                            && List.all
                                                (\imported ->
                                                    case Dict.get imported acc of
                                                        Just importedEntry ->
                                                            importedEntry.stamp < entry.stamp

                                                        Nothing ->
                                                            -- A package's, or one out of date.
                                                            moduleText imported == Nothing
                                                )
                                                entry.imports
                                    then
                                        Dict.insert dependency entry acc

                                    else
                                        acc

                                _ ->
                                    acc
                        )
                        Dict.empty
                        order
            in
            case List.filter (\dependency -> not (Dict.member dependency upToDate)) order of
                next :: _ ->
                    let
                        nextText : String
                        nextText =
                            Maybe.withDefault "" (moduleText next)

                        result : Checker.Result
                        result =
                            Checker.check Parse.Application applicationPackage (interfaces packages upToDate) (Formatter.flat nextText)
                    in
                    ( TypeCheckCache
                        { cache
                            | modules =
                                Dict.insert next
                                    { text = nextText
                                    , imports = importNames nextText
                                    , interface = result.interface
                                    , stamp = cache.stamps + 1
                                    }
                                    cache.modules
                            , stamps = cache.stamps + 1
                        }
                    , Working { done = Dict.size upToDate + 1, total = List.length order }
                    )

                [] ->
                    ( TypeCheckCache cache
                    , Checked
                        (case List.filter (\imported -> moduleText imported /= Nothing && Maybe.andThen .interface (Dict.get imported upToDate) == Nothing) (importNames text) of
                            [] ->
                                Checker.check Parse.Application applicationPackage (interfaces packages upToDate) text
                                    |> .problems
                                    |> List.map toProblem

                            broken ->
                                List.map (brokenImport text) broken
                        )
                    )


{-| A stand-in for each module made while building (by tools/wire), which has no text of
its own to check: one with the same interface.
-}
generated : String -> Maybe String
generated module_ =
    if module_ == "SourceCode" then
        Just "module SourceCode exposing (sourceCode)\n\nimport SeqDict exposing (SeqDict)\n\n\nsourceCode : SeqDict String String\nsourceCode =\n    SeqDict.empty\n"

    else
        Nothing


{-| The modules the shown module's check needs, each after the modules it imports:
those of Elm OS's own modules that it imports, directly or not.
-}
dependencies : (String -> Maybe String) -> String -> String -> List String
dependencies moduleText name text =
    let
        visit : String -> ( Set String, List String ) -> ( Set String, List String )
        visit module_ ( seen, order ) =
            if Set.member module_ seen then
                ( seen, order )

            else
                case moduleText module_ of
                    Just moduleSource ->
                        List.foldl visit ( Set.insert module_ seen, order ) (importNames moduleSource)
                            |> Tuple.mapSecond ((::) module_)

                    Nothing ->
                        ( Set.insert module_ seen, order )
    in
    List.foldl visit ( Set.singleton name, [] ) (importNames text)
        |> Tuple.second
        |> List.reverse


importNames : String -> List String
importNames text =
    List.map .module_ (Code.Index.imports text)


{-| Every interface a check can use: the packages', and the Elm OS modules' that are up
to date.
-}
interfaces : Dict String I.Interface -> Dict String Entry -> Dict String I.Interface
interfaces packages upToDate =
    Dict.foldl
        (\module_ entry acc ->
            case entry.interface of
                Just interface ->
                    Dict.insert module_ interface acc

                Nothing ->
                    acc
        )
        packages
        upToDate


{-| The package an application's modules are in, as eco names it.
-}
applicationPackage : ( String, String )
applicationPackage =
    Checker.packageName "author" "project"


packageInterfaces : Dict String I.Interface
packageInterfaces =
    List.foldl
        (\( module_, encoded ) acc ->
            case Bytes.Decode.decode Checker.decodeInterface (Base64.toBytes encoded) of
                Just interface ->
                    Dict.insert module_ interface acc

                Nothing ->
                    acc
        )
        Dict.empty
        Generated.PackageInterfaces.interfaces


toProblem : Checker.Problem -> Problem
toProblem problem =
    let
        (A.Region (A.Position startLine startColumn) (A.Position endLine endColumn)) =
            problem.region
    in
    { title = problem.title
    , startLine = startLine
    , startColumn = startColumn
    , endLine = endLine
    , endColumn = endColumn
    , message = problem.message
    }


{-| An import of a module with problems of its own, which leaves it with no interface
to check this one against.
-}
brokenImport : String -> String -> Problem
brokenImport text imported =
    let
        line : Int
        line =
            String.lines text
                |> List.indexedMap Tuple.pair
                |> List.filter (\( _, lineText ) -> String.startsWith ("import " ++ imported ++ " ") (lineText ++ " "))
                |> List.head
                |> Maybe.map (\( index, _ ) -> index + 1)
                |> Maybe.withDefault 1
    in
    { title = "IMPORT WITH PROBLEMS"
    , startLine = line
    , startColumn = 8
    , endLine = line
    , endColumn = 8 + String.length imported
    , message = "The " ++ imported ++ " module has problems of its own, so this one can't be checked until they are fixed. Open " ++ imported ++ " to see them."
    }
