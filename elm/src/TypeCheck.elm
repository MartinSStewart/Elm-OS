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
    , isChecked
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
module is checked again only when its text changed or what a module it imports gives it
(its interface) did.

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
`TypeCheck.Saved.version`), or unreadable, it is ignored, and the checks start from what
the build came with (CheckedCode.elm): every module, checked when it was built.

A check waits for the text to stay the same for `pause`. When the module shown had no type errors
before the changes, the top level values that changed are checked first, which takes a
tenth of the time for a big module (Compiler.Type.Declarations). The whole module follows once
the text stays the same for `wholePause`.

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
import Compiler.Parse.Module
import Dict exposing (Dict)
import Formatter
import LargeData exposing (LargeData)
import Set exposing (Set)
import TypeCheck.Changes
import TypeCheck.Run
import TypeCheck.Saved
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
    , waiting : Maybe Quiet

    -- The last text of the module shown that had no type errors.
    , sound : Maybe { module_ : String, text : String }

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


type alias Quiet =
    { module_ : String, revision : Int, quiet : Float, changes : Changes }


{-| Whether only the changes to the module shown can be checked first.
-}
type Changes
    = ChangesUnknown
    | ChangesSent
    | OnlyWhole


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
      -- The top level values that changed in the module shown.
    | ShownChanges Int (List String)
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
    { -- "" when it was checked from another text than it has now (`restoredEntry`).
      text : String
    , imports : List String
    , stamp : Int

    -- Encoded (Checker.encodeInterface); empty when it has problems.
    , interface : Bytes

    -- The type aliases of records it has.
    , aliases : List Code.Fields.KnownAlias

    -- The text's `textHash`, for `toSave`.
    , hash : Int

    -- What the code rules need to know about it (empty when it has problems), and its
    -- problems.
    , collected : Bytes
    , problems : List Problem
    }


hasInterface : Entry -> Bool
hasInterface entry =
    Bytes.width entry.interface > 0


emptyCache : TypeCheckCache
emptyCache =
    TypeCheckCache
        { modules = Dict.empty
        , stamps = 0
        , waiting = Nothing
        , sound = Nothing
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
      -- Only the declarations that changed are checked, not yet the module.
    | OnlyChanges


{-| How long the text must stay the same before it is checked, in milliseconds.
-}
pause : Float
pause =
    400


{-| The same for the whole module, once its changes are checked.
-}
wholePause : Float
wholePause =
    1500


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

                            OnlyChanges ->
                                typesFrame elapsed moduleText shown data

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
        , shown = Just { module_ = shown.module_, text = text, imports = List.map (\( name, entry ) -> ( name, entry.interface )) (importedEntries text data) }
        }
        data
        |> Tuple.mapFirst TypeCheckCache


typesFrame : Float -> (String -> Maybe String) -> Shown -> Data -> ( TypeCheckCache, List ( String, Workers.Job ) )
typesFrame elapsed moduleText shown data =
    let
        waiting : Quiet
        waiting =
            case data.waiting of
                Just before ->
                    if before.module_ == shown.module_ && before.revision == shown.revision then
                        { before | quiet = before.quiet + elapsed }

                    else
                        fresh

                Nothing ->
                    fresh

        fresh : Quiet
        fresh =
            { module_ = shown.module_, revision = shown.revision, quiet = 0, changes = ChangesUnknown }

        waited : Data
        waited =
            { data | waiting = Just waiting }

        -- Flat: the text box's text is built from its lines, and eco's
        -- parser takes minutes over a String built from thousands of pieces
        -- (see Formatter.format), so the hang watchdog stopped Elm OS.
        text : () -> String
        text () =
            Formatter.flat (shown.text ())
    in
    if waiting.quiet < pause then
        ( TypeCheckCache waited, [] )

    else
        case waiting.changes of
            ChangesUnknown ->
                changesFrame moduleText shown (text ()) waiting waited

            ChangesSent ->
                if waiting.quiet < wholePause then
                    ( TypeCheckCache waited, [] )

                else
                    wholeFrame moduleText shown text waited

            OnlyWhole ->
                wholeFrame moduleText shown text waited


{-| Sends the check of what changed in the module shown, or that of the module when it needs that.
-}
changesFrame : (String -> Maybe String) -> Shown -> String -> Quiet -> Data -> ( TypeCheckCache, List ( String, Workers.Job ) )
changesFrame moduleText shown text waiting data =
    let
        whole : () -> ( TypeCheckCache, List ( String, Workers.Job ) )
        whole () =
            wholeFrame moduleText shown (\() -> text) { data | waiting = Just { waiting | changes = OnlyWhole } }
    in
    case Maybe.andThen (\sound -> soundChanges shown.module_ sound text) data.sound of
        Just names ->
            case prepare moduleText shown.module_ text ( data, [] ) of
                ( prepared, jobs, Ready ) ->
                    send (ShownChanges shown.revision names)
                        shown.module_
                        text
                        ( { prepared | working = Nothing, waiting = Just { waiting | changes = ChangesSent } }, jobs )
                        |> Tuple.mapFirst TypeCheckCache

                ( _, _, Waiting _ ) ->
                    whole ()

                ( _, _, Broken _ ) ->
                    whole ()

        Nothing ->
            whole ()


{-| The top level values that changed since the module's last text without type errors, when only
those need checking.
-}
soundChanges : String -> { module_ : String, text : String } -> String -> Maybe (List String)
soundChanges module_ sound text =
    if sound.module_ == module_ then
        case TypeCheck.Changes.values sound.text text of
            Just [] ->
                Nothing

            Just names ->
                Just names

            Nothing ->
                Nothing

    else
        Nothing


wholeFrame : (String -> Maybe String) -> Shown -> (() -> String) -> Data -> ( TypeCheckCache, List ( String, Workers.Job ) )
wholeFrame moduleText shown toText data =
    if List.any (\pending -> pending.module_ == shown.module_ && pending.purpose == ShownModule shown.revision) (Dict.values data.inFlight) then
        ( TypeCheckCache data, [] )

    else
        let
            text : String
            text =
                toText ()
        in
        case prepare moduleText shown.module_ text ( data, [] ) of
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
            , case List.filter (\imported -> moduleText imported /= Nothing && Maybe.map hasInterface (Dict.get imported upToDate) /= Just True) (importNames text) of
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

            imports : List ( String, Bytes )
            imports =
                List.map (\( name, entry ) -> ( name, entry.interface )) imported

            job : Workers.Job
            job =
                case purpose of
                    Dependency ->
                        Workers.TypeCheck { text = text, imports = imports, fields = False }

                    ShownModule _ ->
                        Workers.TypeCheck { text = text, imports = imports, fields = True }

                    ShownChanges _ names ->
                        Workers.TypeCheckDeclarations { text = text, imports = imports, names = names }

                    Searching _ ->
                        Workers.TypeCheck { text = text, imports = imports, fields = True }

                    ShownRules _ ->
                        Workers.TypeCheck { text = text, imports = imports, fields = False }

                    BuildRules _ _ ->
                        Workers.TypeCheck { text = text, imports = imports, fields = False }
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
        , jobs ++ [ ( id, job ) ]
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
                                if (isCurrent pending.module_ pending.text || TypeCheck.Saved.generated pending.module_ == Just pending.text) && unchangedImports then
                                    let
                                        -- The modules that import it stay checked when what
                                        -- it gives them is the same as before.
                                        unchanged : Maybe Int
                                        unchanged =
                                            case Dict.get pending.module_ data.modules of
                                                Just before ->
                                                    if
                                                        hasInterface before
                                                            && (before.interface == checked.interface)
                                                            && List.all (\( _, stamp ) -> stamp < before.stamp) pending.importStamps
                                                    then
                                                        Just before.stamp

                                                    else
                                                        Nothing

                                                Nothing ->
                                                    Nothing
                                    in
                                    TypeCheckCache
                                        { answered
                                            | modules =
                                                Dict.insert pending.module_
                                                    { text = pending.text
                                                    , imports = importNames pending.text
                                                    , stamp = Maybe.withDefault (data.stamps + 1) unchanged
                                                    , hash = checked.hash
                                                    , interface = checked.interface
                                                    , aliases = checked.aliases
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
                                            , sound =
                                                if List.isEmpty checked.problems then
                                                    Just { module_ = pending.module_, text = pending.text }

                                                else
                                                    data.sound
                                            , unsaved = True
                                        }

                                else
                                    TypeCheckCache answered

                            ShownChanges revision _ ->
                                if unchangedImports && not (isChecked pending.module_ revision cache) then
                                    TypeCheckCache
                                        { answered
                                            | results =
                                                Dict.insert pending.module_
                                                    { revision = revision, problems = checked.problems, inferred = checked.inferred, fields = Nothing, rules = OnlyChanges }
                                                    data.results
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
                                            , stamp = data.stamps + 1
                                            , hash = TypeCheck.Run.textHash pending.text
                                            , interface = TypeCheck.Run.empty
                                            , aliases = []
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

                        ShownChanges _ _ ->
                            -- The whole module is checked next.
                            TypeCheckCache answered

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

                                ( True, OnlyChanges ) ->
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

                ShownChanges _ _ ->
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
                    { data | modules = Dict.filter (\_ entry -> hasInterface entry) data.modules }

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
                                                        not (hasInterface entry)
                                                            && List.all (\( _, imported ) -> hasInterface imported) (importedEntries entry.text prepared)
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


{-| Whether all of `module_` is checked, with its text at this `revision`.
-}
isChecked : String -> Int -> TypeCheckCache -> Bool
isChecked module_ revision cache =
    case latest module_ cache of
        Just found ->
            case found.rules of
                OnlyChanges ->
                    False

                RulesDone _ ->
                    found.revision == revision

                RulesWaiting _ ->
                    found.revision == revision

        Nothing ->
            False


{-| How far the check under way is: how many of the modules it needs are checked, of how
many.
-}
progress : TypeCheckCache -> Maybe { done : Int, total : Int }
progress (TypeCheckCache data) =
    data.working


textOrGenerated : (String -> Maybe String) -> String -> Maybe String
textOrGenerated moduleText module_ =
    case moduleText module_ of
        Just found ->
            Just found

        Nothing ->
            TypeCheck.Saved.generated module_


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
                    [ TypeCheck.Saved.encodeString BuildInfo.commit
                    , TypeCheck.Saved.encodeModules
                        { stamps = data.stamps
                        , modules = Dict.toList data.modules |> List.map (Tuple.mapSecond savedModule)
                        }
                    , TypeCheck.Saved.encodeList encodeResult (Dict.toList data.results)
                    ]
                )
            , TypeCheckCache { data | unsaved = False }
            )

    else
        Nothing


savedModule : Entry -> TypeCheck.Saved.Module
savedModule entry =
    { hash = entry.hash
    , length = String.length entry.text
    , imports = entry.imports
    , stamp = entry.stamp
    , interface = entry.interface
    , aliases = entry.aliases
    , collected = entry.collected
    , problems = entry.problems
    }


encodeResult : ( String, Check ) -> Bytes.Encode.Encoder
encodeResult ( name, checked ) =
    Bytes.Encode.sequence
        [ TypeCheck.Saved.encodeString name
        , TypeCheck.Saved.encodeInt checked.revision
        , TypeCheck.Saved.encodeList TypeCheck.Saved.encodeProblem checked.problems
        , TypeCheck.Saved.encodeList encodeInferred (Dict.toList checked.inferred)
        , case checked.rules of
            RulesDone Nothing ->
                TypeCheck.Saved.encodeInt 0

            RulesDone (Just fixed) ->
                Bytes.Encode.sequence [ TypeCheck.Saved.encodeInt 1, TypeCheck.Saved.encodeString fixed ]

            RulesWaiting collected ->
                Bytes.Encode.sequence [ TypeCheck.Saved.encodeInt 2, TypeCheck.Saved.encodeBytes collected ]

            OnlyChanges ->
                TypeCheck.Saved.encodeInt 3
        ]


encodeInferred : ( String, Code.Annotate.Inferred ) -> Bytes.Encode.Encoder
encodeInferred ( name, found ) =
    Bytes.Encode.sequence
        [ TypeCheck.Saved.encodeString name
        , TypeCheck.Saved.encodeInt found.line
        , TypeCheck.Saved.encodeString found.annotation
        , TypeCheck.Saved.encodeList TypeCheck.Saved.encodeString found.imports
        , TypeCheck.Saved.encodeInt found.importLine
        ]


{-| Starts from what `toSave` saved (once, on a cache no check has used yet), or without that
from what the build came with (`shipped`): each module whose text (`moduleText`) is still the one
it was checked from needs no check.
-}
restore : { moduleText : String -> Maybe String, saved : Bytes, shipped : Maybe (LargeData Bytes) } -> TypeCheckCache -> TypeCheckCache
restore { moduleText, saved, shipped } ((TypeCheckCache data) as cache) =
    if data.restored then
        cache

    else
        let
            found : TypeCheck.Saved.Modules
            found =
                case fromSaved of
                    Just { modules } ->
                        modules

                    Nothing ->
                        shipped
                            |> Maybe.andThen (\checked -> Bytes.Decode.decode TypeCheck.Saved.decodeModules (LargeData.get checked))
                            |> Maybe.withDefault { stamps = 0, modules = [] }

            fromSaved : Maybe { modules : TypeCheck.Saved.Modules, results : List ( String, Check ) }
            fromSaved =
                Bytes.Decode.decode decodeSaved saved
        in
        TypeCheckCache
            { data
                | restored = True
                , stamps = found.stamps
                , results = Maybe.map .results fromSaved |> Maybe.withDefault [] |> Dict.fromList
                , modules =
                    List.filterMap
                        (\( name, entry ) -> textOrGenerated moduleText name |> Maybe.map (\text -> ( name, restoredEntry text entry )))
                        found.modules
                        |> Dict.fromList
            }


{-| A module checked before, now that its text is `text`. With another text it needs checking
again, but keeps its interface: if that turns out the same, those that import it don't.
-}
restoredEntry : String -> TypeCheck.Saved.Module -> Entry
restoredEntry text entry =
    { text =
        if String.length text == entry.length && TypeCheck.Run.textHash text == entry.hash then
            text

        else
            ""
    , imports = entry.imports
    , stamp = entry.stamp
    , interface = entry.interface
    , aliases = entry.aliases
    , hash = entry.hash
    , collected = entry.collected
    , problems = entry.problems
    }


decodeSaved : Bytes.Decode.Decoder { modules : TypeCheck.Saved.Modules, results : List ( String, Check ) }
decodeSaved =
    TypeCheck.Saved.decodeString
        |> Bytes.Decode.andThen
            (\commit ->
                if commit == BuildInfo.commit then
                    Bytes.Decode.map2 (\modules results -> { modules = modules, results = results })
                        TypeCheck.Saved.decodeModules
                        (TypeCheck.Saved.decodeList decodeResult)

                else
                    Bytes.Decode.fail
            )


decodeResult : Bytes.Decode.Decoder ( String, Check )
decodeResult =
    Bytes.Decode.map5 (\name revision problems inferred rules -> ( name, { revision = revision, problems = problems, inferred = Dict.fromList inferred, fields = Nothing, rules = rules } ))
        TypeCheck.Saved.decodeString
        TypeCheck.Saved.decodeInt
        (TypeCheck.Saved.decodeList TypeCheck.Saved.decodeProblem)
        (TypeCheck.Saved.decodeList decodeInferred)
        decodeRulesCheck


decodeInferred : Bytes.Decode.Decoder ( String, Code.Annotate.Inferred )
decodeInferred =
    Bytes.Decode.map5 (\name line annotation imports importLine -> ( name, { line = line, annotation = annotation, imports = imports, importLine = importLine } ))
        TypeCheck.Saved.decodeString
        TypeCheck.Saved.decodeInt
        TypeCheck.Saved.decodeString
        (TypeCheck.Saved.decodeList TypeCheck.Saved.decodeString)
        TypeCheck.Saved.decodeInt


decodeRulesCheck : Bytes.Decode.Decoder RulesCheck
decodeRulesCheck =
    TypeCheck.Saved.decodeInt
        |> Bytes.Decode.andThen
            (\kind ->
                case kind of
                    0 ->
                        Bytes.Decode.succeed (RulesDone Nothing)

                    1 ->
                        Bytes.Decode.map (\fixed -> RulesDone (Just fixed)) TypeCheck.Saved.decodeString

                    2 ->
                        Bytes.Decode.map RulesWaiting TypeCheck.Saved.decodeBytes

                    3 ->
                        Bytes.Decode.succeed OnlyChanges

                    _ ->
                        Bytes.Decode.fail
            )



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
        (TypeCheck.Run.interfaces (List.map (Tuple.mapSecond .interface) (importedEntries text data)))
        (Formatter.flat text)


{-| The type aliases of records Elm OS's modules define, as far as the type check worked
them out (the interfaces of the modules checked so far).
-}
knownAliases : TypeCheckCache -> List Code.Fields.KnownAlias
knownAliases (TypeCheckCache data) =
    List.concatMap .aliases (Dict.values data.modules)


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
            case Dict.get target.module_ data.modules |> Maybe.andThen (\entry -> List.filter (\known -> known.alias == target.alias) entry.aliases |> List.head) of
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
