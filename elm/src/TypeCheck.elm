module TypeCheck exposing
    ( Check
    , Problem
    , Progress(..)
    , Search
    , Shown
    , TypeCheckCache
    , emptyCache
    , fieldSitesNow
    , forgetResults
    , frame
    , knownAliases
    , latest
    , progress
    , restore
    , search
    , searchFrame
    , step
    , toSave
    )

{-| The Code app's type check of the module it shows, with Elm OS's copy of eco's
checker (Compiler.Checker, see tools/typecheck/README.md).

A module is checked against the interfaces of the modules it imports, so those are
checked first, one module a `step`, and kept in a `TypeCheckCache`: the packages' from
Generated/PackageInterfaces.elm, Elm OS's own from their text (as saved in the Code app,
or as built). A module is checked again only when its text changed or a module it
imports was checked again.

The cache itself isn't saved with the Model (tools/wire saves it as empty), so it is
worked on in Main's `draw` (`frame`), which isn't run again when the Model is restored
from the log, and not in `update`. What it found is saved instead, as Bytes in the Model
(`toSave`, `restore`): each module's interface in the checker's own encoding (as in
Generated/PackageInterfaces.elm) with a hash of the text it was checked from, so a
restart or a switch to another build doesn't check everything again, and a change to
the checker doesn't change the Model's types. Saved by another Elm OS commit (or another
`savedVersion`), or unreadable, it is ignored.

A check waits for the text to stay the same for `pause`, and does one step a frame: a
module, however long it is, so a long one holds up its frame.

-}

import Array exposing (Array)
import Bitwise
import BuildInfo
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Annotate
import Code.Fields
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
    , results : Dict String Check
    , working : Maybe { done : Int, total : Int }

    -- Whether there is more to save than was (`toSave`), and whether the saved Bytes
    -- were read (`restore`).
    , unsaved : Bool
    , restored : Bool

    -- The uses of a type alias's field being looked for (`searchFrame`).
    , search : Maybe Search
    }


{-| A look for the uses of a type alias's field in every module: the modules left to look
in, how many were looked in (and couldn't be, because they or a module they import doesn't
check) of how many, and the uses found so far, those in extensible records marked "maybe".
-}
type alias Search =
    { target : Code.Fields.Target
    , fields : List String
    , pending : List String
    , done : Int
    , skipped : Int
    , total : Int
    , found : List Code.Index.Usage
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

    -- The interface encoded (Checker.encodeInterface; empty without one) and the text's
    -- `textHash`, for `toSave`.
    , encoded : Bytes
    , hash : Int
    }


emptyCache : TypeCheckCache
emptyCache =
    TypeCheckCache
        { packages = Nothing
        , modules = Dict.empty
        , stamps = 0
        , waiting = Nothing
        , results = Dict.empty
        , working = Nothing
        , unsaved = False
        , restored = False
        , search = Nothing
        }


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


{-| A check of a module shown: the version of its text it checked (CodeEditor's
`revision`), what it found wrong, the annotations its top level values without one
would get (Code.Annotate; none while it has type errors) and the record fields it names,
with their records' types (Checker.fieldSites; `Nothing` when restored, as they aren't
saved).
-}
type alias Check =
    { revision : Int
    , problems : List Problem
    , inferred : Dict String Code.Annotate.Inferred
    , fields : Maybe (List Checker.FieldSite)
    }


{-| What a `step` did: checked one of the modules the shown module imports (and how many
of those are checked, of how many), or checked the shown module itself.
-}
type Progress
    = Working { done : Int, total : Int }
    | Checked (List Problem) (Dict String Code.Annotate.Inferred) (List Checker.FieldSite)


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

                        ( TypeCheckCache stepped, Checked problems inferred fields ) ->
                            TypeCheckCache
                                { stepped
                                    | working = Nothing
                                    , results = Dict.insert shown.module_ { revision = shown.revision, problems = problems, inferred = inferred, fields = Just fields } stepped.results
                                    , unsaved = True
                                }


{-| Forgets what the checks of the modules shown found, so the one shown is checked again
(against the modules it imports, which are checked again when their text changed).
-}
forgetResults : TypeCheckCache -> TypeCheckCache
forgetResults (TypeCheckCache data) =
    TypeCheckCache { data | results = Dict.empty }


{-| The last check of `module_`: the version of its text it checked, and what it found.
-}
latest : String -> TypeCheckCache -> Maybe Check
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
                                    , hash = textHash nextText
                                    , encoded =
                                        case result.interface of
                                            Just interface ->
                                                Bytes.Encode.encode (Checker.encodeInterface interface)

                                            Nothing ->
                                                Bytes.Encode.encode (Bytes.Encode.sequence [])
                                    }
                                    cache.modules
                            , stamps = cache.stamps + 1
                        }
                    , Working { done = Dict.size upToDate + 1, total = List.length order }
                    )

                [] ->
                    ( TypeCheckCache cache
                    , case List.filter (\imported -> moduleText imported /= Nothing && Maybe.andThen .interface (Dict.get imported upToDate) == Nothing) (importNames text) of
                        [] ->
                            let
                                ( result, fields ) =
                                    Checker.checkWithFields Parse.Application applicationPackage (interfaces packages upToDate) text
                            in
                            Checked (List.map toProblem result.problems)
                                (case result.source of
                                    Just source ->
                                        Code.Annotate.inferred source result.annotations

                                    Nothing ->
                                        Dict.empty
                                )
                                fields

                        broken ->
                            Checked (List.map (brokenImport text) broken) Dict.empty []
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



-- SAVING


{-| Bumped when the checker changes what an interface holds or how it is encoded, for
builds of uncommitted code (BuildInfo.commit is "" then).
-}
savedVersion : Int
savedVersion =
    2


{-| What the checks found, to keep in the Model, when there is more than last time: the
modules' interfaces and the last check of each module shown. Cheap: each interface was
encoded, and its text hashed, when it was checked.
-}
toSave : TypeCheckCache -> Maybe ( Bytes, TypeCheckCache )
toSave (TypeCheckCache data) =
    if data.unsaved then
        Just
            ( Bytes.Encode.encode
                (Bytes.Encode.sequence
                    [ encodeInt savedVersion
                    , encodeString BuildInfo.commit
                    , encodeInt data.stamps
                    , encodeInt (Dict.size data.modules)
                    , Bytes.Encode.sequence (List.map encodeEntry (Dict.toList data.modules))
                    , encodeInt (Dict.size data.results)
                    , Bytes.Encode.sequence (List.map encodeResult (Dict.toList data.results))
                    ]
                )
            , TypeCheckCache { data | unsaved = False }
            )

    else
        Nothing


encodeInt : Int -> Bytes.Encode.Encoder
encodeInt n =
    Bytes.Encode.unsignedInt32 Bytes.BE n


encodeString : String -> Bytes.Encode.Encoder
encodeString text =
    Bytes.Encode.sequence [ encodeInt (Bytes.Encode.getStringWidth text), Bytes.Encode.string text ]


encodeEntry : ( String, Entry ) -> Bytes.Encode.Encoder
encodeEntry ( name, entry ) =
    Bytes.Encode.sequence
        [ encodeString name
        , encodeInt entry.hash
        , encodeInt (String.length entry.text)
        , encodeInt (List.length entry.imports)
        , Bytes.Encode.sequence (List.map encodeString entry.imports)
        , encodeInt entry.stamp
        , encodeInt (Bytes.width entry.encoded)
        , Bytes.Encode.bytes entry.encoded
        ]


encodeResult : ( String, Check ) -> Bytes.Encode.Encoder
encodeResult ( name, checked ) =
    Bytes.Encode.sequence
        [ encodeString name
        , encodeInt checked.revision
        , encodeInt (List.length checked.problems)
        , Bytes.Encode.sequence (List.map encodeProblem checked.problems)
        , encodeInt (Dict.size checked.inferred)
        , Bytes.Encode.sequence (List.map encodeInferred (Dict.toList checked.inferred))
        ]


encodeInferred : ( String, Code.Annotate.Inferred ) -> Bytes.Encode.Encoder
encodeInferred ( name, found ) =
    Bytes.Encode.sequence
        [ encodeString name
        , encodeInt found.line
        , encodeString found.annotation
        , encodeInt (List.length found.imports)
        , Bytes.Encode.sequence (List.map encodeString found.imports)
        , encodeInt found.importLine
        ]


encodeProblem : Problem -> Bytes.Encode.Encoder
encodeProblem p =
    Bytes.Encode.sequence [ encodeString p.title, encodeInt p.startLine, encodeInt p.startColumn, encodeInt p.endLine, encodeInt p.endColumn, encodeString p.message ]


{-| Starts from what `toSave` saved (once, on a cache no check has used yet): each module
whose text (`moduleText`) is still the one it was checked from keeps its interface.
-}
restore : (String -> Maybe String) -> Bytes -> TypeCheckCache -> TypeCheckCache
restore moduleText saved ((TypeCheckCache data) as cache) =
    if data.restored || data.packages /= Nothing then
        cache

    else
        let
            int : Bytes.Decode.Decoder Int
            int =
                Bytes.Decode.unsignedInt32 Bytes.BE

            string : Bytes.Decode.Decoder String
            string =
                int |> Bytes.Decode.andThen Bytes.Decode.string

            list : Bytes.Decode.Decoder a -> Bytes.Decode.Decoder (List a)
            list item =
                int
                    |> Bytes.Decode.andThen
                        (\count ->
                            Bytes.Decode.loop ( count, [] )
                                (\( left, acc ) ->
                                    if left <= 0 then
                                        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

                                    else
                                        Bytes.Decode.map (\x -> Bytes.Decode.Loop ( left - 1, x :: acc )) item
                                )
                        )

            module_ : Bytes.Decode.Decoder ( String, { hash : Int, length : Int, imports : List String, stamp : Int, encoded : Bytes } )
            module_ =
                Bytes.Decode.map5 (\name hash length imports ( stamp, encoded ) -> ( name, { hash = hash, length = length, imports = imports, stamp = stamp, encoded = encoded } ))
                    string
                    int
                    int
                    (list string)
                    (Bytes.Decode.map2 Tuple.pair int (int |> Bytes.Decode.andThen Bytes.Decode.bytes))

            problem : Bytes.Decode.Decoder Problem
            problem =
                Bytes.Decode.map5 (\title startLine startColumn endLine ( endColumn, message ) -> { title = title, startLine = startLine, startColumn = startColumn, endLine = endLine, endColumn = endColumn, message = message })
                    string
                    int
                    int
                    int
                    (Bytes.Decode.map2 Tuple.pair int string)

            inferred : Bytes.Decode.Decoder ( String, Code.Annotate.Inferred )
            inferred =
                Bytes.Decode.map5 (\name line annotation imports importLine -> ( name, { line = line, annotation = annotation, imports = imports, importLine = importLine } ))
                    string
                    int
                    string
                    (list string)
                    int

            result : Bytes.Decode.Decoder ( String, Check )
            result =
                Bytes.Decode.map4 (\name revision problems inferredList -> ( name, { revision = revision, problems = problems, inferred = Dict.fromList inferredList, fields = Nothing } ))
                    string
                    int
                    (list problem)
                    (list inferred)

            decoder =
                Bytes.Decode.map2 Tuple.pair int string
                    |> Bytes.Decode.andThen
                        (\( version, commit ) ->
                            if version == savedVersion && commit == BuildInfo.commit then
                                Bytes.Decode.map3 (\stamps modules results -> { stamps = stamps, modules = modules, results = results }) int (list module_) (list result)

                            else
                                Bytes.Decode.fail
                        )

            fresh : Data
            fresh =
                { data | restored = True }
        in
        case Bytes.Decode.decode decoder saved of
            Just found ->
                let
                    modules : Dict String Entry
                    modules =
                        List.foldl
                            (\( name, entry ) acc ->
                                case moduleText name of
                                    Just text ->
                                        if String.length text == entry.length && textHash text == entry.hash then
                                            Dict.insert name
                                                { text = text
                                                , imports = entry.imports
                                                , interface =
                                                    if Bytes.width entry.encoded == 0 then
                                                        Nothing

                                                    else
                                                        Bytes.Decode.decode Checker.decodeInterface entry.encoded
                                                , stamp = entry.stamp
                                                , encoded = entry.encoded
                                                , hash = entry.hash
                                                }
                                                acc

                                        else
                                            acc

                                    Nothing ->
                                        acc
                            )
                            Dict.empty
                            found.modules
                in
                TypeCheckCache { fresh | modules = modules, stamps = found.stamps, results = Dict.fromList found.results }

            Nothing ->
                TypeCheckCache fresh


{-| A text's FNV-1a hash over its characters, the same on both of eco's backends (the
JavaScript one's Bitwise works on signed 32-bit numbers, the native one's on 64-bit).
-}
textHash : String -> Int
textHash text =
    String.foldl
        (\char h ->
            unsigned32 (Bitwise.xor (unsigned32 (Bitwise.shiftLeftBy 24 h + h * 403)) (Char.toCode char))
        )
        2166136261
        text


unsigned32 : Int -> Int
unsigned32 n =
    let
        low : Int
        low =
            Bitwise.and n 0xFFFFFFFF
    in
    if low < 0 then
        low + 4294967296

    else
        low



-- RECORD FIELDS


{-| The record fields a module (the one shown, with its text as it is in the text box)
names, with their records' types, checked now against the interfaces worked out so far,
for a Ctrl+click on a field when the last check isn't of this text. Takes as long as a
check of the module.
-}
fieldSitesNow : String -> TypeCheckCache -> List Checker.FieldSite
fieldSitesNow text (TypeCheckCache data) =
    Checker.fieldSites Parse.Application
        applicationPackage
        (interfaces (Maybe.withDefault packageInterfaces data.packages) data.modules)
        (Formatter.flat text)


{-| The type aliases of records Elm OS's modules define, as far as the type check worked
them out (the interfaces of the modules checked so far).
-}
knownAliases : TypeCheckCache -> List Code.Fields.KnownAlias
knownAliases (TypeCheckCache data) =
    Dict.toList data.modules
        |> List.concatMap
            (\( name, entry ) ->
                case entry.interface of
                    Just (I.Interface interface) ->
                        Dict.toList interface.aliases
                            |> List.filterMap (\( alias, aliasType ) -> Code.Fields.aliasOfInterface name alias aliasType)

                    Nothing ->
                        []
            )


{-| The look for a field's uses, as far as it has got.
-}
search : TypeCheckCache -> Maybe Search
search (TypeCheckCache data) =
    data.search


{-| A frame's step in looking for the uses of a type alias's `target` field in `modules`
(their text from `moduleText`): one module is checked (Checker.fieldSites), or one module
it imports, when that has no interface yet. Starts a new look when the target isn't the
one being looked for; `Nothing` stops it.
-}
searchFrame : (String -> Maybe String) -> List String -> Maybe Code.Fields.Target -> TypeCheckCache -> TypeCheckCache
searchFrame moduleText modules maybeTarget ((TypeCheckCache data) as cache) =
    case maybeTarget of
        Nothing ->
            if data.search == Nothing then
                cache

            else
                TypeCheckCache { data | search = Nothing }

        Just target ->
            case data.search of
                Just searching ->
                    if searching.target == target then
                        searchStep moduleText searching cache

                    else
                        startSearch moduleText modules target cache

                Nothing ->
                    startSearch moduleText modules target cache


startSearch : (String -> Maybe String) -> List String -> Code.Fields.Target -> TypeCheckCache -> TypeCheckCache
startSearch moduleText modules target (TypeCheckCache data) =
    let
        fields : List String
        fields =
            case Dict.get target.module_ data.modules |> Maybe.andThen .interface |> Maybe.andThen (aliasIn target.module_ target.alias) of
                Just known ->
                    known.fields

                Nothing ->
                    -- Not checked yet (the module shown, say): from its text.
                    case moduleText target.module_ |> Maybe.map Formatter.flat |> Maybe.andThen (\text -> Parse.fromByteString Parse.Application text |> Result.toMaybe) of
                        Just parsed ->
                            Code.Fields.aliasesOf target.module_ parsed
                                |> List.filter (\known -> known.alias == target.alias)
                                |> List.head
                                |> Maybe.map .fields
                                |> Maybe.withDefault []

                        Nothing ->
                            []

        pending : List String
        pending =
            List.filter (\name -> Maybe.map (String.contains target.field) (moduleText name) == Just True) modules
    in
    TypeCheckCache
        { data
            | search =
                Just
                    { target = target
                    , fields = fields
                    , pending = pending
                    , done = 0
                    , skipped = 0
                    , total = List.length pending
                    , found = []
                    }
        }


aliasIn : String -> String -> I.Interface -> Maybe Code.Fields.KnownAlias
aliasIn moduleName aliasName (I.Interface interface) =
    Dict.get aliasName interface.aliases |> Maybe.andThen (Code.Fields.aliasOfInterface moduleName aliasName)


searchStep : (String -> Maybe String) -> Search -> TypeCheckCache -> TypeCheckCache
searchStep moduleText searching ((TypeCheckCache data) as cache) =
    case searching.pending of
        [] ->
            cache

        next :: rest ->
            let
                text : String
                text =
                    Maybe.withDefault "" (moduleText next)

                withoutInterface : List String
                withoutInterface =
                    List.filter
                        (\imported -> moduleText imported /= Nothing && Maybe.andThen .interface (Dict.get imported data.modules) == Nothing)
                        (importNames text)

                -- What it imports is checked first (`step`), unless that can't be.
                importsFirst : () -> TypeCheckCache
                importsFirst () =
                    case step moduleText next text cache of
                        ( TypeCheckCache stepped, Working _ ) ->
                            TypeCheckCache stepped

                        ( TypeCheckCache stepped, Checked _ _ _ ) ->
                            TypeCheckCache
                                { stepped
                                    | search =
                                        Just
                                            { searching
                                                | pending = rest
                                                , done = searching.done + 1
                                                , skipped = searching.skipped + 1
                                            }
                                }
            in
            case data.packages of
                Just packages ->
                    if List.isEmpty withoutInterface then
                        let
                            flat : String
                            flat =
                                Formatter.flat text

                            sites : List Checker.FieldSite
                            sites =
                                Checker.fieldSites Parse.Application applicationPackage (interfaces packages data.modules) flat

                            lines : Array String
                            lines =
                                Array.fromList (String.lines flat)

                            starts : Array Int
                            starts =
                                Array.fromList (0 :: List.map ((+) 1) (String.indexes "\n" flat))

                            uses : List Code.Index.Usage
                            uses =
                                List.filterMap
                                    (\site ->
                                        Code.Fields.matches searching.target searching.fields site
                                            |> Maybe.map
                                                (\sure ->
                                                    let
                                                        (A.Region (A.Position row column) _) =
                                                            site.region

                                                        lineText : String
                                                        lineText =
                                                            Array.get (row - 1) lines |> Maybe.withDefault "" |> String.trim |> String.left 200
                                                    in
                                                    { module_ = next
                                                    , position = (Array.get (row - 1) starts |> Maybe.withDefault 0) + column - 1
                                                    , line = row - 1
                                                    , text =
                                                        if sure then
                                                            lineText

                                                        else
                                                            "(maybe) " ++ lineText
                                                    }
                                                )
                                    )
                                    sites
                                    |> List.sortBy .position
                        in
                        TypeCheckCache
                            { data
                                | search =
                                    Just
                                        { searching
                                            | pending = rest
                                            , done = searching.done + 1
                                            , found = searching.found ++ uses
                                        }
                            }

                    else
                        importsFirst ()

                Nothing ->
                    importsFirst ()
