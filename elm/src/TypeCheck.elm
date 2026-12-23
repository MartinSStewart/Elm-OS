module TypeCheck exposing
    ( Check
    , Problem
    , RulesCheck(..)
    , Search
    , Shown
    , TypeCheckCache
    , answer
    , buildFrame
    , buildProgress
    , buildVerdict
    , emptyCache
    , fieldSitesNow
    , forgetResults
    , frame
    , knownAliases
    , latest
    , progress
    , restore
    , rulesAnswer
    , search
    , searchFrame
    , toSave
    )

{-| The Code app's type check of the module it shows, with Elm OS's copy of eco's
checker (Compiler.Checker, see tools/typecheck/README.md).

A module is checked against the interfaces of the modules it imports, so those are
checked first, and kept in a `TypeCheckCache`: Elm OS's own from their text (as saved in
the Code app, or as built); the packages' come from Generated/PackageInterfaces.elm. A
module is checked again only when its text changed or a module it imports was checked
again.

The checks themselves run in worker processes (TypeCheck.Run, Workers.elm), several at
once, so they don't hold up frames: `frame` and `searchFrame` give the jobs to start
(Async.run), and `answer` takes in what each one found. A module is sent once every module
it imports has its interface; a check whose imports were checked again meanwhile is
thrown away, and sent again.

The cache itself isn't saved with the Model (tools/wire saves it as empty), so the jobs
are started from Main's `draw` (`frame`), which isn't run again when the Model is restored
from the log, and not in `update`: a restart starts them again by itself. The answers come
in `update`, and are taken only for jobs this cache is waiting for. What it found is saved instead, as Bytes in the Model
(`toSave`, `restore`): each module's interface in the checker's own encoding (as in
Generated/PackageInterfaces.elm) with a hash of the text it was checked from, so a
restart or a switch to another build doesn't check everything again, and a change to
the checker doesn't change the Model's types. Saved by another Elm OS commit (or another
`savedVersion`), or unreadable, it is ignored.

A check waits for the text to stay the same for `pause`.

The code rules (Rules.Config) run here too. Each module's check also gives what they need to
know about it (`collected`), kept beside its interface. Once the module shown has no problems,
a job finds its rule errors from what was collected from it and the modules it imports. Before
a build, `buildFrame` checks every module the same way, and `buildVerdict` says how that went.

-}

import Array exposing (Array)
import BuildInfo
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Annotate
import Code.Fields
import Code.Index
import Compiler.Checker
import Compiler.Core.Annotation
import Compiler.IR.Canonical.Interface
import Compiler.Parse.Module
import Dict exposing (Dict)
import Formatter
import Set exposing (Set)
import TypeCheck.Packages
import TypeCheck.Run
import Workers


{-| The interfaces worked out so far: the packages' (once they are read), and those of
Elm OS's modules, each with the text it was checked from, its imports, and when it was
checked (`stamp`, counting up), to tell whether a module it imports was checked again
since.
-}
type TypeCheckCache
    = TypeCheckCache Data


type alias Data =
    { modules : Dict String Entry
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

    -- The jobs sent to workers whose answer hasn't come, by id, and the number for the
    -- next one's id.
    , inFlight : Dict String Pending
    , nextJob : Int

    -- The check of every module before a build (`buildFrame`).
    , build : Maybe Build
    }


{-| The check of every module before the build `tree` (Code.treeId): how many are checked, and
the problems found, once they all are, by module, with the modules they were found in.
-}
type alias Build =
    { tree : String
    , progress : { done : Int, total : Int }
    , found : Maybe { modules : Dict String Int, problems : List ( String, Problem ) }
    }


{-| A job sent to a worker: the module it checks, the text it was sent (as `moduleText`
gave it, or the text box's), the `stamp` of each Elm OS module it imports whose interface
it was sent, and what it is for.
-}
type alias Pending =
    { module_ : String
    , text : String
    , importStamps : List ( String, Int )
    , purpose : Purpose
    }


type Purpose
    = -- A module the one shown imports, for its interface.
      Dependency
      -- The module shown, its text at this `revision`.
    | ShownModule Int
      -- A module looked in for a field's uses.
    | Searching Code.Fields.Target
      -- The code rules' errors in the module shown, its text at this `revision`.
    | ShownRules Int
      -- The code rules' errors in every module, before the build with this id: the modules'
      -- `stamp`s.
    | BuildRules String (Dict String Int)


{-| The most jobs sent at once. The host runs a few at a time and queues the rest; more
than this would only queue checks that may be out of date by the time they run.
-}
maxInFlight : Int
maxInFlight =
    6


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
    , interface : Maybe Compiler.IR.Canonical.Interface.Interface
    , stamp : Int

    -- The interface encoded (Checker.encodeInterface; empty without one) and the text's
    -- `textHash`, for `toSave`.
    , encoded : Bytes
    , hash : Int

    -- What the code rules need to know about it (empty when it has problems), and its
    -- problems.
    , collected : Bytes
    , problems : List Problem
    }


emptyCache : TypeCheckCache
emptyCache =
    TypeCheckCache
        { modules = Dict.empty
        , stamps = 0
        , waiting = Nothing
        , results = Dict.empty
        , working = Nothing
        , unsaved = False
        , restored = False
        , search = Nothing
        , inFlight = Dict.empty
        , nextJob = 0
        , build = Nothing
        }


{-| One of eco's error reports: its title, where it is (lines and columns from 1, the end
column just past the last character) and its message, as eco words it.
-}
type alias Problem =
    TypeCheck.Run.Problem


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
    , fields : Maybe (List Compiler.Checker.FieldSite)
    , rules : RulesCheck
    }


{-| How far the code rules are with a module that has no other problems: what they collected
from it, to find its errors with, or done, with its text with those fixed that can be. The
errors are then among its problems.
-}
type RulesCheck
    = RulesWaiting Bytes
    | RulesDone (Maybe String)


{-| How long the text must stay the same before it is checked, in milliseconds.
-}
pause : Float
pause =
    400


{-| A frame, `elapsed` milliseconds after the last: once the shown module's text has
stayed the same for `pause` (and it hasn't been checked yet), the jobs that take its check
further, each with its id: checks of the modules it imports whose interfaces are out of
date, as far as what they import is up to date, then the check of the module itself.
-}
frame : Float -> (String -> Maybe String) -> Maybe Shown -> TypeCheckCache -> ( TypeCheckCache, List ( String, Workers.Job ) )
frame elapsed moduleText maybeShown ((TypeCheckCache data) as cache) =
    case maybeShown of
        Nothing ->
            ( cache, [] )

        Just shown ->
            case Dict.get shown.module_ data.results of
                Just result ->
                    if result.revision == shown.revision then
                        case result.rules of
                            RulesDone _ ->
                                ( cache, [] )

                            RulesWaiting collected ->
                                if List.any (\pending -> pending.purpose == ShownRules shown.revision && pending.module_ == shown.module_) (Dict.values data.inFlight) then
                                    ( cache, [] )

                                else
                                    sendShownRules moduleText shown collected data

                    else
                        typesFrame elapsed moduleText shown data

                Nothing ->
                    typesFrame elapsed moduleText shown data


{-| The job that finds the code rules' errors in the module shown, whose types are checked.
-}
sendShownRules : (String -> Maybe String) -> Shown -> Bytes -> Data -> ( TypeCheckCache, List ( String, Workers.Job ) )
sendShownRules sourceText shown collected data =
    let
        text : String
        text =
            Formatter.flat (shown.text ())

        collectedFrom : List ( String, Bytes )
        collectedFrom =
            dependencies (textOrGenerated sourceText) shown.module_ text
                |> List.filterMap (\name -> Dict.get name data.modules |> Maybe.map (\entry -> ( name, entry.collected )))
    in
    sendRules { module_ = shown.module_, text = text, purpose = ShownRules shown.revision }
        { collected = ( shown.module_, collected ) :: collectedFrom
        , shown = Just { module_ = shown.module_, text = text, imports = List.map (\( name, entry ) -> ( name, entry.encoded )) (importedEntries text data) }
        }
        data
        |> Tuple.mapFirst TypeCheckCache


typesFrame : Float -> (String -> Maybe String) -> Shown -> Data -> ( TypeCheckCache, List ( String, Workers.Job ) )
typesFrame elapsed moduleText shown data =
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
        ( TypeCheckCache waited, [] )

    else
        let
            sent : Bool
            sent =
                List.any (\pending -> pending.module_ == shown.module_ && pending.purpose == ShownModule shown.revision) (Dict.values waited.inFlight)
        in
        if sent then
            ( TypeCheckCache waited, [] )

        else
            let
                -- Flat: the text box's text is built from its lines, and eco's
                -- parser takes minutes over a String built from thousands of pieces
                -- (see Formatter.format), so the hang watchdog stopped Elm OS.
                text : String
                text =
                    Formatter.flat (shown.text ())
            in
            case prepare moduleText shown.module_ text ( waited, [] ) of
                ( prepared, jobs, Ready ) ->
                    send (ShownModule shown.revision) shown.module_ text ( { prepared | working = Nothing }, jobs )
                        |> Tuple.mapFirst TypeCheckCache

                ( prepared, jobs, Waiting sofar ) ->
                    ( TypeCheckCache { prepared | working = Just sofar }, jobs )

                ( prepared, jobs, Broken broken ) ->
                    ( TypeCheckCache
                        { prepared
                            | working = Nothing
                            , results = Dict.insert shown.module_ { revision = shown.revision, problems = List.map (brokenImport text) broken, inferred = Dict.empty, fields = Just [], rules = RulesDone Nothing } prepared.results
                            , unsaved = True
                        }
                    , jobs
                    )


{-| Whether a module can be checked now: once every Elm OS module it imports, directly or
not, has been checked (`Ready`, or `Broken` with the imports that have problems of their
own); otherwise how many of those are, and the jobs to check more of them.
-}
type Readiness
    = Ready
    | Waiting { done : Int, total : Int }
    | Broken (List String)


prepare : (String -> Maybe String) -> String -> String -> ( Data, List ( String, Workers.Job ) ) -> ( Data, List ( String, Workers.Job ), Readiness )
prepare sourceText name text ( data, jobs ) =
    let
        moduleText : String -> Maybe String
        moduleText =
            textOrGenerated sourceText

        order : List String
        order =
            dependencies moduleText name text

        upToDate : Dict String Entry
        upToDate =
            List.foldl
                (\dependency acc ->
                    case ( Dict.get dependency data.modules, moduleText dependency ) of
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
        [] ->
            ( data
            , jobs
            , case List.filter (\imported -> moduleText imported /= Nothing && Maybe.andThen .interface (Dict.get imported upToDate) == Nothing) (importNames text) of
                [] ->
                    Ready

                broken ->
                    Broken broken
            )

        outOfDate ->
            let
                -- Those whose own imports are all up to date, and that aren't on their way.
                sendable : List ( String, String )
                sendable =
                    List.filterMap
                        (\module_ ->
                            moduleText module_
                                |> Maybe.andThen
                                    (\moduleSource ->
                                        if
                                            List.all (\imported -> moduleText imported == Nothing || Dict.member imported upToDate) (importNames moduleSource)
                                                && not (List.any (\pending -> pending.module_ == module_ && pending.purpose == Dependency && pending.text == moduleSource) (Dict.values data.inFlight))
                                        then
                                            Just ( module_, moduleSource )

                                        else
                                            Nothing
                                    )
                        )
                        outOfDate

                ( sentData, sentJobs ) =
                    List.foldl (\( module_, moduleSource ) acc -> send Dependency module_ moduleSource acc) ( data, jobs ) sendable
            in
            ( sentData, sentJobs, Waiting { done = Dict.size upToDate, total = List.length order } )


{-| Adds the job that checks `module_` (its text `text`), with the interfaces of the Elm
OS modules it imports, unless `maxInFlight` jobs are on their way already.
-}
send : Purpose -> String -> String -> ( Data, List ( String, Workers.Job ) ) -> ( Data, List ( String, Workers.Job ) )
send purpose module_ text ( data, jobs ) =
    if Dict.size data.inFlight >= maxInFlight then
        ( data, jobs )

    else
        let
            imported : List ( String, Entry )
            imported =
                importedEntries text data

            id : String
            id =
                "typecheck_" ++ String.fromInt data.nextJob

            fields : Bool
            fields =
                case purpose of
                    Dependency ->
                        False

                    ShownModule _ ->
                        True

                    Searching _ ->
                        True

                    ShownRules _ ->
                        False

                    BuildRules _ _ ->
                        False
        in
        ( { data
            | inFlight =
                Dict.insert id
                    { module_ = module_
                    , text = text
                    , importStamps = List.map (\( name, entry ) -> ( name, entry.stamp )) imported
                    , purpose = purpose
                    }
                    data.inFlight
            , nextJob = data.nextJob + 1
          }
        , jobs ++ [ ( id, Workers.TypeCheck { text = text, imports = List.map (\( name, entry ) -> ( name, entry.encoded )) imported, fields = fields } ) ]
        )


{-| The Elm OS modules `text` imports that were checked.
-}
importedEntries : String -> Data -> List ( String, Entry )
importedEntries text data =
    List.filterMap (\name -> Dict.get name data.modules |> Maybe.map (Tuple.pair name)) (importNames text)


{-| Adds a job for the code rules. There is only ever one for the module shown and one for a
build, so they don't wait for the checks on their way.
-}
sendRules : { module_ : String, text : String, purpose : Purpose } -> TypeCheck.Run.RulesJob -> Data -> ( Data, List ( String, Workers.Job ) )
sendRules { module_, text, purpose } job data =
    let
        id : String
        id =
            "typecheck_" ++ String.fromInt data.nextJob
    in
    ( { data
        | inFlight = Dict.insert id { module_ = module_, text = text, importStamps = [], purpose = purpose } data.inFlight
        , nextJob = data.nextJob + 1
      }
    , [ ( id, Workers.TypeCheckRules job ) ]
    )


{-| What a worker found for job `id` (one `frame` or `searchFrame` gave), or why it
didn't answer. Taken only if this cache is waiting for it and it is of the text sent;
a module's interface only if what it imports hasn't been checked again since. `isCurrent`:
whether a module's text is still this.
-}
answer : (String -> String -> Bool) -> String -> Result String TypeCheck.Run.Checked -> TypeCheckCache -> TypeCheckCache
answer isCurrent id result ((TypeCheckCache data) as cache) =
    case Dict.get id data.inFlight of
        Nothing ->
            cache

        Just pending ->
            let
                answered : Data
                answered =
                    { data | inFlight = Dict.remove id data.inFlight }

                unchangedImports : Bool
                unchangedImports =
                    List.all (\( name, stamp ) -> Maybe.map .stamp (Dict.get name data.modules) == Just stamp) pending.importStamps
            in
            case result of
                Ok checked ->
                    if checked.hash /= TypeCheck.Run.textHash pending.text then
                        TypeCheckCache answered

                    else
                        case pending.purpose of
                            Dependency ->
                                if (isCurrent pending.module_ pending.text || generated pending.module_ == Just pending.text) && unchangedImports then
                                    TypeCheckCache
                                        { answered
                                            | modules =
                                                Dict.insert pending.module_
                                                    { text = pending.text
                                                    , imports = importNames pending.text
                                                    , interface = TypeCheck.Run.decodeInterface checked.interface
                                                    , stamp = data.stamps + 1
                                                    , hash = checked.hash
                                                    , encoded = checked.interface
                                                    , collected = checked.collected
                                                    , problems = checked.problems
                                                    }
                                                    data.modules
                                            , stamps = data.stamps + 1
                                        }

                                else
                                    TypeCheckCache answered

                            ShownModule revision ->
                                if unchangedImports then
                                    TypeCheckCache
                                        { answered
                                            | results =
                                                Dict.insert pending.module_
                                                    { revision = revision
                                                    , problems = checked.problems
                                                    , inferred = checked.inferred
                                                    , fields = Just checked.fields
                                                    , rules =
                                                        if List.isEmpty checked.problems && Bytes.width checked.collected > 0 then
                                                            RulesWaiting checked.collected

                                                        else
                                                            RulesDone Nothing
                                                    }
                                                    data.results
                                            , unsaved = True
                                        }

                                else
                                    TypeCheckCache answered

                            Searching target ->
                                TypeCheckCache (searched target pending (Just checked.fields) answered)

                            ShownRules _ ->
                                TypeCheckCache answered

                            BuildRules _ _ ->
                                TypeCheckCache answered

                Err why ->
                    case pending.purpose of
                        Dependency ->
                            -- Kept without an interface, so it isn't sent again and again:
                            -- the modules that import it say it has problems.
                            TypeCheckCache
                                { answered
                                    | modules =
                                        Dict.insert pending.module_
                                            { text = pending.text
                                            , imports = importNames pending.text
                                            , interface = Nothing
                                            , stamp = data.stamps + 1
                                            , hash = TypeCheck.Run.textHash pending.text
                                            , encoded = TypeCheck.Run.empty
                                            , collected = TypeCheck.Run.empty
                                            , problems = [ failed why ]
                                            }
                                            data.modules
                                    , stamps = data.stamps + 1
                                }

                        ShownModule revision ->
                            TypeCheckCache
                                { answered
                                    | results = Dict.insert pending.module_ { revision = revision, problems = [ failed why ], inferred = Dict.empty, fields = Just [], rules = RulesDone Nothing } data.results
                                }

                        Searching target ->
                            TypeCheckCache (searched target pending Nothing answered)

                        ShownRules _ ->
                            rulesAnswer id (Err why) cache

                        BuildRules _ _ ->
                            rulesAnswer id (Err why) cache


failed : String -> Problem
failed why =
    { title = "TYPE CHECK FAILED"
    , startLine = 1
    , startColumn = 1
    , endLine = 1
    , endColumn = 1
    , message = "The worker process checking this module stopped: " ++ why
    }


{-| What a worker found for a job with the code rules, as `answer`.
-}
rulesAnswer : String -> Result String TypeCheck.Run.RulesChecked -> TypeCheckCache -> TypeCheckCache
rulesAnswer id result ((TypeCheckCache data) as cache) =
    case Dict.get id data.inFlight of
        Nothing ->
            cache

        Just pending ->
            let
                answered : Data
                answered =
                    { data | inFlight = Dict.remove id data.inFlight }

                found : TypeCheck.Run.RulesChecked
                found =
                    case result of
                        Ok checked ->
                            checked

                        Err why ->
                            { problems = [ ( pending.module_, failed why ) ], fixed = Nothing }
            in
            case pending.purpose of
                ShownRules revision ->
                    case Dict.get pending.module_ data.results of
                        Just shown ->
                            case ( shown.revision == revision, shown.rules ) of
                                ( True, RulesWaiting _ ) ->
                                    TypeCheckCache
                                        { answered
                                            | results =
                                                Dict.insert pending.module_
                                                    { shown | problems = List.map Tuple.second found.problems, rules = RulesDone found.fixed }
                                                    data.results
                                            , unsaved = True
                                        }

                                ( True, RulesDone _ ) ->
                                    TypeCheckCache answered

                                ( False, _ ) ->
                                    TypeCheckCache answered

                        Nothing ->
                            TypeCheckCache answered

                BuildRules tree stamps ->
                    case data.build of
                        Just build ->
                            if build.tree == tree then
                                TypeCheckCache { answered | build = Just { build | found = Just { modules = stamps, problems = found.problems } }, unsaved = True }

                            else
                                TypeCheckCache answered

                        Nothing ->
                            TypeCheckCache answered

                Dependency ->
                    TypeCheckCache answered

                ShownModule _ ->
                    TypeCheckCache answered

                Searching _ ->
                    TypeCheckCache answered



-- BEFORE A BUILD


{-| A frame's step in checking every module before a build (`Nothing`: none is waiting), as
`frame`: the jobs that check those that are new or out of date, then the one that finds the code
rules' errors in all of them.
-}
buildFrame : (String -> Maybe String) -> Maybe { tree : String, modules : List String } -> TypeCheckCache -> ( TypeCheckCache, List ( String, Workers.Job ) )
buildFrame moduleText maybeBuild ((TypeCheckCache data) as cache) =
    case maybeBuild of
        Nothing ->
            if data.build == Nothing then
                ( cache, [] )

            else
                ( TypeCheckCache { data | build = Nothing }, [] )

        Just { tree, modules } ->
            if Maybe.map .tree data.build /= Just tree then
                -- Modules with problems are checked again: a worker may have stopped for
                -- another reason than the module.
                buildStep moduleText
                    modules
                    { tree = tree, progress = { done = 0, total = List.length modules }, found = Nothing }
                    { data | modules = Dict.filter (\_ entry -> entry.interface /= Nothing) data.modules }

            else if buildVerdict moduleText tree modules cache /= Nothing then
                ( cache, [] )

            else
                case data.build of
                    Just build ->
                        buildStep moduleText modules build data

                    Nothing ->
                        ( cache, [] )


buildStep : (String -> Maybe String) -> List String -> Build -> Data -> ( TypeCheckCache, List ( String, Workers.Job ) )
buildStep moduleText modules build data =
    let
        -- A module that imports them all.
        everything : String
        everything =
            "module Everything exposing (..)\n\n" ++ String.concat (List.map (\name -> "import " ++ name ++ "\n") modules)

        checkedModules : Data -> List ( String, Entry )
        checkedModules prepared =
            List.filterMap (\name -> Dict.get name prepared.modules |> Maybe.map (Tuple.pair name)) modules

        stampsOf : Data -> Dict String Int
        stampsOf prepared =
            checkedModules prepared |> List.map (Tuple.mapSecond .stamp) |> Dict.fromList
    in
    case prepare moduleText "Everything" everything ( data, [] ) of
        ( prepared, jobs, Waiting progressSoFar ) ->
            ( TypeCheckCache { prepared | build = Just { build | progress = progressSoFar, found = Nothing } }, jobs )

        ( prepared, jobs, Broken _ ) ->
            ( TypeCheckCache
                { prepared
                    | build =
                        Just
                            { build
                                | found =
                                    Just
                                        { modules = stampsOf prepared
                                        , problems =
                                            -- Not those whose only problem is a module they import.
                                            checkedModules prepared
                                                |> List.filter
                                                    (\( _, entry ) ->
                                                        (entry.interface == Nothing)
                                                            && List.all (\( _, imported ) -> imported.interface /= Nothing) (importedEntries entry.text prepared)
                                                    )
                                                |> List.concatMap (\( name, entry ) -> List.map (Tuple.pair name) entry.problems)
                                        }
                            }
                    , unsaved = True
                }
            , jobs
            )

        ( prepared, jobs, Ready ) ->
            case List.filter (\( _, entry ) -> Bytes.width entry.collected == 0) (checkedModules prepared) of
                [] ->
                    if List.any (\pending -> pending.purpose == BuildRules build.tree (stampsOf prepared)) (Dict.values prepared.inFlight) then
                        ( TypeCheckCache prepared, jobs )

                    else
                        sendRules { module_ = "", text = "", purpose = BuildRules build.tree (stampsOf prepared) }
                            { collected = checkedModules prepared |> List.map (Tuple.mapSecond .collected), shown = Nothing }
                            { prepared | build = Just { build | progress = { done = List.length modules, total = List.length modules }, found = Nothing } }
                            |> Tuple.mapBoth TypeCheckCache (\rulesJobs -> jobs ++ rulesJobs)

                untyped ->
                    -- The rules can't look at these, so they can't pass.
                    ( TypeCheckCache
                        { prepared
                            | build =
                                Just
                                    { build
                                        | found =
                                            Just
                                                { modules = stampsOf prepared
                                                , problems = List.map (\( name, _ ) -> ( name, failed "the code rules couldn't get its types." )) untyped
                                                }
                                    }
                        }
                    , jobs
                    )


{-| The problems found in all the `modules` of the build `tree`, once they are checked as
they are now.
-}
buildVerdict : (String -> Maybe String) -> String -> List String -> TypeCheckCache -> Maybe (List ( String, Problem ))
buildVerdict moduleText tree modules (TypeCheckCache data) =
    case data.build of
        Just build ->
            case build.found of
                Just found ->
                    if
                        (build.tree == tree)
                            && (Dict.size found.modules == List.length modules)
                            && List.all
                                (\name ->
                                    case Dict.get name data.modules of
                                        Just entry ->
                                            (Dict.get name found.modules == Just entry.stamp) && (Just entry.text == moduleText name)

                                        Nothing ->
                                            False
                                )
                                modules
                    then
                        Just found.problems

                    else
                        Nothing

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


{-| How many modules are checked before the build asked for, of how many.
-}
buildProgress : TypeCheckCache -> Maybe { done : Int, total : Int }
buildProgress (TypeCheckCache data) =
    Maybe.map .progress data.build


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


{-| A stand-in for each module made while building (by tools/wire), which has no text of
its own to check: one with the same interface.
-}
generated : String -> Maybe String
generated module_ =
    if module_ == "BuildInfo" then
        Just "module BuildInfo exposing (base, branch, commit, tree)\n\n\ncommit : String\ncommit =\n    \"\"\n\n\nbranch : String\nbranch =\n    \"\"\n\n\ntree : String\ntree =\n    \"\"\n\n\nbase : List ( String, Maybe String )\nbase =\n    []\n"

    else if module_ == "SourceCode" then
        Just "module SourceCode exposing (sourceCode)\n\nimport SeqDict exposing (SeqDict)\n\n\nsourceCode : SeqDict String String\nsourceCode =\n    SeqDict.empty\n"

    else
        Nothing


textOrGenerated : (String -> Maybe String) -> String -> Maybe String
textOrGenerated moduleText module_ =
    case moduleText module_ of
        Just found ->
            Just found

        Nothing ->
            generated module_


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
interfaces : Dict String Compiler.IR.Canonical.Interface.Interface -> Dict String Entry -> Dict String Compiler.IR.Canonical.Interface.Interface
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
    3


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
        , encodeInt (Bytes.width entry.collected)
        , Bytes.Encode.bytes entry.collected
        , encodeInt (List.length entry.problems)
        , Bytes.Encode.sequence (List.map encodeProblem entry.problems)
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
        , case checked.rules of
            RulesDone Nothing ->
                encodeInt 0

            RulesDone (Just fixed) ->
                Bytes.Encode.sequence [ encodeInt 1, encodeString fixed ]

            RulesWaiting collected ->
                Bytes.Encode.sequence [ encodeInt 2, encodeInt (Bytes.width collected), Bytes.Encode.bytes collected ]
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
    if data.restored then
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

            module_ : Bytes.Decode.Decoder ( String, { hash : Int, length : Int, imports : List String, stamp : Int, encoded : Bytes, collected : Bytes, problems : List Problem } )
            module_ =
                Bytes.Decode.map5 (\name hash length imports rest -> ( name, { hash = hash, length = length, imports = imports, stamp = rest.stamp, encoded = rest.encoded, collected = rest.collected, problems = rest.problems } ))
                    string
                    int
                    int
                    (list string)
                    (Bytes.Decode.map4 (\stamp encoded collected problems -> { stamp = stamp, encoded = encoded, collected = collected, problems = problems })
                        int
                        (int |> Bytes.Decode.andThen Bytes.Decode.bytes)
                        (int |> Bytes.Decode.andThen Bytes.Decode.bytes)
                        (list problem)
                    )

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
                Bytes.Decode.map5 (\name revision problems inferredList rules -> ( name, { revision = revision, problems = problems, inferred = Dict.fromList inferredList, fields = Nothing, rules = rules } ))
                    string
                    int
                    (list problem)
                    (list inferred)
                    rulesCheck

            rulesCheck : Bytes.Decode.Decoder RulesCheck
            rulesCheck =
                int
                    |> Bytes.Decode.andThen
                        (\kind ->
                            case kind of
                                0 ->
                                    Bytes.Decode.succeed (RulesDone Nothing)

                                1 ->
                                    Bytes.Decode.map (\fixed -> RulesDone (Just fixed)) string

                                _ ->
                                    int |> Bytes.Decode.andThen Bytes.Decode.bytes |> Bytes.Decode.map RulesWaiting
                        )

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
                                        if String.length text == entry.length && TypeCheck.Run.textHash text == entry.hash then
                                            Dict.insert name
                                                { text = text
                                                , imports = entry.imports
                                                , interface =
                                                    if Bytes.width entry.encoded == 0 then
                                                        Nothing

                                                    else
                                                        TypeCheck.Run.decodeInterface entry.encoded
                                                , stamp = entry.stamp
                                                , encoded = entry.encoded
                                                , hash = entry.hash
                                                , collected = entry.collected
                                                , problems = entry.problems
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



-- RECORD FIELDS


{-| The record fields a module (the one shown, with its text as it is in the text box)
names, with their records' types, checked now against the interfaces worked out so far,
for a Ctrl+click on a field when the last check isn't of this text. Takes as long as a
check of the module.
-}
fieldSitesNow : String -> TypeCheckCache -> List Compiler.Checker.FieldSite
fieldSitesNow text (TypeCheckCache data) =
    Compiler.Checker.fieldSites Compiler.Parse.Module.Application
        TypeCheck.Run.applicationPackage
        (interfaces TypeCheck.Packages.interfaces data.modules)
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
                    Just (Compiler.IR.Canonical.Interface.Interface interface) ->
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
(their text from `moduleText`): the jobs that check the modules left to look in
(Checker.fieldSites), or the modules they import, when those have no interface yet.
Starts a new look when the target isn't the one being looked for; `Nothing` stops it.
-}
searchFrame : (String -> Maybe String) -> List String -> Maybe Code.Fields.Target -> TypeCheckCache -> ( TypeCheckCache, List ( String, Workers.Job ) )
searchFrame moduleText modules maybeTarget ((TypeCheckCache data) as cache) =
    case maybeTarget of
        Nothing ->
            if data.search == Nothing then
                ( cache, [] )

            else
                ( TypeCheckCache { data | search = Nothing }, [] )

        Just target ->
            case data.search of
                Just searching ->
                    if searching.target == target then
                        searchStep moduleText searching data

                    else
                        searchStep moduleText (startSearch moduleText modules target data) data

                Nothing ->
                    searchStep moduleText (startSearch moduleText modules target data) data


startSearch : (String -> Maybe String) -> List String -> Code.Fields.Target -> Data -> Search
startSearch moduleText modules target data =
    let
        fields : List String
        fields =
            case Dict.get target.module_ data.modules |> Maybe.andThen .interface |> Maybe.andThen (aliasIn target.module_ target.alias) of
                Just known ->
                    known.fields

                Nothing ->
                    -- Not checked yet (the module shown, say): from its text.
                    case moduleText target.module_ |> Maybe.map Formatter.flat |> Maybe.andThen (\text -> Compiler.Parse.Module.fromByteString Compiler.Parse.Module.Application text |> Result.toMaybe) of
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
    { target = target
    , fields = fields
    , pending = pending
    , done = 0
    , skipped = 0
    , total = List.length pending
    , found = []
    }


aliasIn : String -> String -> Compiler.IR.Canonical.Interface.Interface -> Maybe Code.Fields.KnownAlias
aliasIn moduleName aliasName (Compiler.IR.Canonical.Interface.Interface interface) =
    Dict.get aliasName interface.aliases |> Maybe.andThen (Code.Fields.aliasOfInterface moduleName aliasName)


searchStep : (String -> Maybe String) -> Search -> Data -> ( TypeCheckCache, List ( String, Workers.Job ) )
searchStep moduleText searching data =
    let
        -- Each module left: sent once what it imports is checked; skipped when that has
        -- problems; kept for later when that is still being checked.
        step : String -> ( ( Data, List ( String, Workers.Job ) ), Search ) -> ( ( Data, List ( String, Workers.Job ) ), Search )
        step next ( ( acc, jobs ), sofar ) =
            if Dict.size acc.inFlight >= maxInFlight then
                ( ( acc, jobs ), sofar )

            else
                let
                    text : String
                    text =
                        Maybe.withDefault "" (moduleText next)

                    left : List String
                    left =
                        List.filter (\name -> name /= next) sofar.pending
                in
                case prepare moduleText next text ( acc, jobs ) of
                    ( prepared, preparedJobs, Ready ) ->
                        ( send (Searching searching.target) next text ( prepared, preparedJobs ), { sofar | pending = left } )

                    ( prepared, preparedJobs, Waiting _ ) ->
                        ( ( prepared, preparedJobs ), sofar )

                    ( prepared, preparedJobs, Broken _ ) ->
                        ( ( prepared, preparedJobs ), { sofar | pending = left, done = sofar.done + 1, skipped = sofar.skipped + 1 } )

        ( ( stepped, newJobs ), after ) =
            -- A few a frame: each takes working out what it imports.
            List.foldl step ( ( data, [] ), searching ) (List.take 4 searching.pending)
    in
    ( TypeCheckCache { stepped | search = Just after }, newJobs )


{-| The look for `target`'s uses, after a worker checked module `pending.module_` for it
(`Nothing`: it couldn't).
-}
searched : Code.Fields.Target -> Pending -> Maybe (List Compiler.Checker.FieldSite) -> Data -> Data
searched target pending maybeSites data =
    case data.search of
        Just searching ->
            if searching.target /= target then
                data

            else
                case maybeSites of
                    Nothing ->
                        { data | search = Just { searching | done = searching.done + 1, skipped = searching.skipped + 1 } }

                    Just sites ->
                        let
                            flat : String
                            flat =
                                Formatter.flat pending.text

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
                                                        (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) =
                                                            site.region

                                                        lineText : String
                                                        lineText =
                                                            Array.get (row - 1) lines |> Maybe.withDefault "" |> String.trim |> String.left 200
                                                    in
                                                    { module_ = pending.module_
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
                        { data | search = Just { searching | done = searching.done + 1, found = searching.found ++ uses } }

        Nothing ->
            data
