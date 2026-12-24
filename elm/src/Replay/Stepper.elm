module Replay.Stepper exposing (FoundCall, Job, Level, SearchFor, Stepper, current, displays, empty, foundCalls, functionName, levels, lines, opened, place, shownMsg, skippedRows, startOver, step)

{-| Steps into the msg the Code app shows (Replay.elm): the interpreter's runs of `update` for it, and
of the calls opened inside that, one in the other. And finds the calls of a function in all the msgs.

It is part of the Model but never saved (tools/wire saves it as `empty`): `step` makes it
again from the msg and the places opened.

-}

import Dict exposing (Dict)
import Generated.PackageSources
import Inspect
import Interpreter.Machine
import Interpreter.Native
import Interpreter.Program
import Interpreter.Shims
import Interpreter.Types
import MsgHistory
import Replay.Types
import SeqDict
import SourceCode


type Stepper
    = Stepper Stepping


type alias Stepping =
    { -- The msg it is about, by its number (MsgHistory.Entry), and what of it.
      shown : Maybe ( Int, Replay.Types.Start )
    , program : Interpreter.Program.Program

    -- The innermost call first.
    , levels : List Level
    , search : Maybe Search
    }


{-| What to look for: the calls of the function with this name, such as "Paint.onClick", in all that
the msgs up to `newest` ran, or only in those that aren't routine.
-}
type alias SearchFor =
    { function : String, withRoutine : Bool, newest : Int }


{-| Something the program ran, to look for calls in.
-}
type alias Job =
    { entry : MsgHistory.Entry, root : Replay.Types.Root }


type alias Search =
    { for : SearchFor
    , jobCount : Int
    , jobsLeft : List Job

    -- The job that is run now.
    , running : Maybe { job : Job, machine : Interpreter.Machine.Machine }

    -- From the jobs that are done, in the order they were found.
    , found : List FoundCall

    -- Why some jobs couldn't be run to the end, or none at all.
    , problem : Maybe String
    }


type alias FoundCall =
    { job : Job, call : Interpreter.Machine.Call, result : Maybe Interpreter.Types.Value }


{-| A call that is looked at.
-}
type alias Level =
    { -- How it was opened from the one around it; Nothing for the first.
      place : Maybe Replay.Types.Place
    , call : Interpreter.Machine.Call
    , machine : Interpreter.Machine.Machine

    -- For `update`, once it is done: how its Model differs from the real one.
    , differences : Maybe (List Inspect.Change)
    }


empty : Stepper
empty =
    Stepper { shown = Nothing, program = Interpreter.Program.program source, levels = [], search = Nothing }


{-| Forgets the msg, but not the modules it has read.
-}
startOver : Stepper -> Stepper
startOver (Stepper stepper) =
    Stepper { stepper | shown = Nothing, levels = [], search = Nothing }


{-| A module's text: this program's own as it is, packages' from elm/src/Generated/PackageSources.elm.
-}
source : String -> Maybe String
source name =
    case Interpreter.Shims.source name of
        Just text ->
            Just text

        Nothing ->
            case SeqDict.get name SourceCode.sourceCode of
                Just text ->
                    Just text

                Nothing ->
                    Generated.PackageSources.source name


{-| How many steps to do in a frame: some milliseconds of work.
-}
budget : Int
budget =
    100000


{-| A frame's worth of work: on the call at the last of `places`, each of which is in the call of the one
before, or else on the search. `jobs` gives those to do for it, the one to start with first.
-}
step :
    { search : Maybe { for : SearchFor, jobs : () -> List Job }
    , call : Maybe { entry : MsgHistory.Entry, start : Replay.Types.Start, places : List Replay.Types.Place }
    }
    -> Stepper
    -> Stepper
step wanted (Stepper before) =
    let
        searching : Stepping
        searching =
            { before | search = Maybe.map (keepSearch before.search) wanted.search }
    in
    Stepper
        (case wanted.call of
            Just shown ->
                let
                    stepper : Stepping
                    stepper =
                        if searching.shown == Just ( shown.entry.number, shown.start ) then
                            { searching | levels = keepOpen shown.places (List.reverse searching.levels) }

                        else
                            { searching | shown = Just ( shown.entry.number, shown.start ), levels = [] }
                in
                case stepper.levels of
                    [] ->
                        case startCall shown.entry shown.start stepper of
                            Just ( program, call ) ->
                                { stepper | program = program, levels = [ open program Nothing call ] }

                            Nothing ->
                                -- The search started over, and hasn't found it again yet.
                                stepSearch stepper

                    level :: around ->
                        stepLevel shown level around stepper

            Nothing ->
                stepSearch searching
        )


keepSearch : Maybe Search -> { for : SearchFor, jobs : () -> List Job } -> Search
keepSearch before wanted =
    let
        new : () -> Search
        new () =
            let
                jobs : List Job
                jobs =
                    wanted.jobs ()
            in
            { for = wanted.for, jobCount = List.length jobs, jobsLeft = jobs, running = Nothing, found = [], problem = Nothing }
    in
    case before of
        Just search ->
            if search.for == wanted.for then
                search

            else
                new ()

        Nothing ->
            new ()


{-| How many calls are looked for: the job that finds the last of these is the last one.
-}
enoughFound : Int
enoughFound =
    100


stepSearch : Stepping -> Stepping
stepSearch stepper =
    case stepper.search of
        Just search ->
            case search.running of
                Just { job, machine } ->
                    let
                        after : Interpreter.Machine.Machine
                        after =
                            Interpreter.Machine.advance budget machine

                        ended : Maybe String -> Stepping
                        ended problem =
                            let
                                found : List FoundCall
                                found =
                                    search.found ++ foundIn job after
                            in
                            { stepper
                                | program = after.program
                                , search =
                                    Just
                                        { search
                                            | running = Nothing
                                            , found = found
                                            , jobsLeft =
                                                if List.length found >= enoughFound then
                                                    []

                                                else
                                                    search.jobsLeft
                                            , problem =
                                                if problem == Nothing then
                                                    search.problem

                                                else
                                                    problem
                                        }
                            }
                    in
                    case after.status of
                        Interpreter.Machine.Running _ ->
                            { stepper | program = after.program, search = Just { search | running = Just { job = job, machine = after } } }

                        Interpreter.Machine.Finished _ ->
                            ended Nothing

                        Interpreter.Machine.Stuck problem ->
                            ended (Just problem)

                Nothing ->
                    case search.jobsLeft of
                        job :: rest ->
                            case ( whyNotCalled search.for.function stepper.program, rootCall job.entry job.root stepper.program ) of
                                ( Nothing, Just ( program, call ) ) ->
                                    { stepper
                                        | program = program
                                        , search = Just { search | jobsLeft = rest, running = Just { job = job, machine = Interpreter.Machine.find search.for.function program call } }
                                    }

                                ( Nothing, Nothing ) ->
                                    { stepper | search = Just { search | jobsLeft = rest } }

                                ( Just problem, _ ) ->
                                    { stepper | search = Just { search | jobsLeft = [], problem = Just problem } }

                        [] ->
                            stepper

        Nothing ->
            stepper


{-| Why no calls of the function with this name can be found, if so.
-}
whyNotCalled : String -> Interpreter.Program.Program -> Maybe String
whyNotCalled name program =
    case List.reverse (String.split "." name) of
        function :: module_ ->
            case Interpreter.Program.global (String.join "." (List.reverse module_)) function program of
                Interpreter.Program.Known _ _ ->
                    Nothing

                Interpreter.Program.ToEvaluate _ _ ->
                    Just (name ++ " takes no arguments, so it isn't called: it is worked out once.")

                Interpreter.Program.Missing _ ->
                    Just ("The running program has no " ++ name ++ ".")

        [] ->
            Nothing


foundIn : Job -> Interpreter.Machine.Machine -> List FoundCall
foundIn job machine =
    Dict.values machine.found |> List.map (\{ call, result } -> { job = job, call = call, result = result })


allFound : Search -> List FoundCall
allFound search =
    case search.running of
        Just { job, machine } ->
            search.found ++ foundIn job machine

        Nothing ->
            search.found


stepLevel : { a | entry : MsgHistory.Entry, start : Replay.Types.Start, places : List Replay.Types.Place } -> Level -> List Level -> Stepping -> Stepping
stepLevel shown level around stepper =
    case level.machine.status of
        Interpreter.Machine.Running _ ->
            let
                machine : Interpreter.Machine.Machine
                machine =
                    Interpreter.Machine.advance budget level.machine
            in
            { stepper
                | program = machine.program
                , levels = { level | machine = machine, differences = compareWith shown.entry shown.start level machine } :: around
            }

        _ ->
            case List.drop (List.length around) shown.places of
                next :: _ ->
                    case callAt next level.machine.opened of
                        Just call ->
                            { stepper | levels = open stepper.program (Just next) call :: level :: around }

                        Nothing ->
                            stepper

                [] ->
                    stepper


startCall : MsgHistory.Entry -> Replay.Types.Start -> Stepping -> Maybe ( Interpreter.Program.Program, Interpreter.Machine.Call )
startCall entry start stepper =
    case start of
        Replay.Types.AtRoot root ->
            rootCall entry root stepper.program

        Replay.Types.AtFoundCall index ->
            stepper.search
                |> Maybe.andThen (\search -> allFound search |> List.drop index |> List.head)
                |> Maybe.map (\{ call } -> ( stepper.program, call ))


{-| The call that runs all of it.
-}
rootCall : MsgHistory.Entry -> Replay.Types.Root -> Interpreter.Program.Program -> Maybe ( Interpreter.Program.Program, Interpreter.Machine.Call )
rootCall entry root start =
    let
        ( before, model ) =
            withStartingValues
                (case root of
                    Replay.Types.UpdateRoot ->
                        entry.before

                    Replay.Types.DrawRoot _ ->
                        entry.after
                )
                start

        call : String -> List Interpreter.Types.Value -> Maybe ( Interpreter.Program.Program, Interpreter.Machine.Call )
        call name arguments =
            case Interpreter.Program.global "Main" name before of
                Interpreter.Program.Known program function ->
                    Just ( program, { function = function, arguments = arguments } )

                Interpreter.Program.ToEvaluate _ _ ->
                    Nothing

                Interpreter.Program.Missing _ ->
                    Nothing
    in
    case root of
        Replay.Types.UpdateRoot ->
            call "updateModel" [ Interpreter.Types.Shared entry.updateMsg, model ]

        Replay.Types.DrawRoot index ->
            displays entry
                |> List.drop index
                |> List.head
                |> Maybe.andThen (\display -> call "displayUi" [ model, Interpreter.Types.Shared display ])


{-| The fields of the Model that a msg isn't kept with (Main.remember), or that can't be looked into as
they are never saved, and the name of what they start as. The interpreter gets that instead.
-}
startingValues : List { field : String, module_ : String, name : String }
startingValues =
    [ { field = "msgHistory", module_ = "MsgHistory", name = "empty" }
    , { field = "replay", module_ = "Replay", name = "init" }
    , { field = "typeCheck", module_ = "TypeCheck", name = "emptyCache" }
    , { field = "lazyCache", module_ = "Ui", name = "noLazyCache" }
    ]


withStartingValues : Inspect.Value -> Interpreter.Program.Program -> ( Interpreter.Program.Program, Interpreter.Types.Value )
withStartingValues model start =
    case Interpreter.Native.look (Interpreter.Types.Shared model) of
        Interpreter.Types.Record fields ->
            List.foldl
                (\{ field, module_, name } ( program, found ) ->
                    case Interpreter.Machine.valueOf module_ name program of
                        Just ( after, value ) ->
                            ( after, Dict.insert field value found )

                        Nothing ->
                            ( program, found )
                )
                ( start, fields )
                startingValues
                |> Tuple.mapSecond Interpreter.Types.Record

        _ ->
            ( start, Interpreter.Types.Shared model )


{-| The displays there are after the msg.
-}
displays : MsgHistory.Entry -> List Inspect.Value
displays entry =
    Inspect.children entry.after
        |> List.filter (\( name, _ ) -> name == "displays")
        |> List.concatMap (\( _, value ) -> Inspect.children value)
        |> List.map Tuple.second


open : Interpreter.Program.Program -> Maybe Replay.Types.Place -> Interpreter.Machine.Call -> Level
open program openedFrom call =
    { place = openedFrom, call = call, machine = Interpreter.Machine.open program call, differences = Nothing }


{-| The levels that are still to be shown, the innermost first. Takes them outermost first.
-}
keepOpen : List Replay.Types.Place -> List Level -> List Level
keepOpen places outermostFirst =
    case outermostFirst of
        [] ->
            []

        first :: rest ->
            keepOpenHelp places rest [ first ]


keepOpenHelp : List Replay.Types.Place -> List Level -> List Level -> List Level
keepOpenHelp places rest kept =
    case places of
        next :: morePlaces ->
            case rest of
                level :: moreLevels ->
                    if level.place == Just next then
                        keepOpenHelp morePlaces moreLevels (level :: kept)

                    else
                        kept

                [] ->
                    kept

        [] ->
            kept


callAt : Replay.Types.Place -> Interpreter.Machine.Opened -> Maybe Interpreter.Machine.Call
callAt wanted seen =
    case wanted of
        Replay.Types.CallAt key ->
            Dict.get key seen.calls

        Replay.Types.InnerCall key index ->
            Dict.get key seen.inner |> Maybe.withDefault [] |> List.drop index |> List.head


{-| Whether the interpreter got the Model the program got: only the parts that either of the two changed.
-}
compareWith : MsgHistory.Entry -> Replay.Types.Start -> Level -> Interpreter.Machine.Machine -> Maybe (List Inspect.Change)
compareWith entry start level machine =
    case ( start == Replay.Types.AtRoot Replay.Types.UpdateRoot && level.place == Nothing, machine.status ) of
        ( True, Interpreter.Machine.Finished result ) ->
            case Interpreter.Native.look result of
                Interpreter.Types.Tuple [ after, _ ] ->
                    let
                        real : Dict String ()
                        real =
                            List.concatMap (\change -> List.take 1 change.path) (entry.changes ())
                                |> List.map (\name -> ( name, () ))
                                |> Dict.fromList

                        interpreted : Dict String ()
                        interpreted =
                            case after of
                                Interpreter.Types.Record fields ->
                                    Dict.filter (\_ value -> not (isShared value)) fields |> Dict.map (\_ _ -> ())

                                _ ->
                                    Dict.empty

                        field : String -> Interpreter.Types.Value -> Inspect.Value
                        field name model =
                            Interpreter.Native.access name model
                                |> Maybe.map Interpreter.Native.toInspect
                                |> Maybe.withDefault (Inspect.OpaqueValue "not there")
                    in
                    Dict.keys (Dict.union real interpreted)
                        |> List.filter (\name -> not (List.any (\starting -> starting.field == name) startingValues))
                        |> List.map (\name -> Inspect.changed name (field name (Interpreter.Types.Shared entry.after)) (field name after))
                        |> Inspect.refineAll
                        |> Just

                _ ->
                    Nothing

        _ ->
            level.differences


{-| Whether it is a value of the running program, unchanged.
-}
isShared : Interpreter.Types.Value -> Bool
isShared value =
    case value of
        Interpreter.Types.Shared _ ->
            True

        _ ->
            False



-- LOOKING AT IT


{-| From `update` to the innermost.
-}
levels : Stepper -> List Level
levels (Stepper stepper) =
    List.reverse stepper.levels


{-| The calls found of the function looked for, and how far the search is, in the order they were found.
-}
foundCalls : Stepper -> Maybe { calls : List FoundCall, done : Int, total : Int, isDone : Bool, problem : Maybe String }
foundCalls (Stepper stepper) =
    Maybe.map
        (\search ->
            let
                left : Int
                left =
                    List.length search.jobsLeft
                        + (case search.running of
                            Just _ ->
                                1

                            Nothing ->
                                0
                          )
            in
            { calls = allFound search, done = search.jobCount - left, total = search.jobCount, isDone = left == 0, problem = search.problem }
        )
        stepper.search


{-| The number of the msg that was stepped into last. Nothing after a restart.
-}
shownMsg : Stepper -> Maybe Int
shownMsg (Stepper stepper) =
    Maybe.map Tuple.first stepper.shown


current : Stepper -> Maybe Level
current (Stepper stepper) =
    List.head stepper.levels


opened : Level -> Interpreter.Machine.Opened
opened level =
    level.machine.opened


functionName : Interpreter.Machine.Call -> String
functionName call =
    case call.function of
        Interpreter.Types.Function called _ ->
            Interpreter.Native.describe called

        _ ->
            "?"


{-| The module the function is in, and the line it starts on. Nothing for one that isn't Elm code.
-}
place : Interpreter.Machine.Call -> Maybe { module_ : String, line : Int }
place call =
    case call.function of
        Interpreter.Types.Function (Interpreter.Types.Closure { code }) _ ->
            Just { module_ = code.module_, line = code.row }

        _ ->
            Nothing


{-| The function's lines, with their numbers.
-}
lines : Interpreter.Machine.Call -> List ( Int, String )
lines call =
    case call.function of
        Interpreter.Types.Function (Interpreter.Types.Closure { code }) _ ->
            source code.module_
                |> Maybe.withDefault ""
                |> String.lines
                |> List.drop (code.row - 1)
                |> List.take (code.body.region.endRow - code.row + 1)
                |> List.indexedMap (\i line -> ( code.row + i, line ))

        _ ->
            []


{-| The rows of what didn't run: the branches of `case` and `if` that weren't taken.
-}
skippedRows : Level -> List { from : Int, to : Int }
skippedRows level =
    case level.call.function of
        Interpreter.Types.Function (Interpreter.Types.Closure { code }) _ ->
            skipped (\expression -> Dict.member (Interpreter.Machine.keyOf expression.region) level.machine.opened.values) code.body []

        _ ->
            []


skipped : (Interpreter.Types.Expression -> Bool) -> Interpreter.Types.Expression -> List { from : Int, to : Int } -> List { from : Int, to : Int }
skipped hasRun expression found =
    let
        all : List Interpreter.Types.Expression -> List { from : Int, to : Int }
        all expressions =
            List.foldl (skipped hasRun) found expressions
    in
    case expression.node of
        Interpreter.Types.If condition then_ else_ ->
            List.foldl
                (\branch soFar ->
                    if hasRun branch then
                        skipped hasRun branch soFar

                    else
                        { from = branch.region.row, to = branch.region.endRow } :: soFar
                )
                (skipped hasRun condition found)
                [ then_, else_ ]

        Interpreter.Types.Case value branches ->
            List.foldl
                (\( _, body ) ( previousEnd, soFar ) ->
                    ( body.region.endRow
                    , if hasRun body then
                        skipped hasRun body soFar

                      else
                        -- With the blank line and the pattern before it.
                        { from = previousEnd + 1, to = body.region.endRow } :: soFar
                    )
                )
                ( value.region.endRow, skipped hasRun value found )
                branches
                |> Tuple.second

        Interpreter.Types.Let parts body ->
            all
                (List.filterMap
                    (\part ->
                        case part of
                            Interpreter.Types.LetValue _ value ->
                                Just value

                            Interpreter.Types.LetFunctions _ ->
                                Nothing
                    )
                    parts
                    ++ List.concatMap
                        (\part ->
                            case part of
                                Interpreter.Types.LetValue _ _ ->
                                    []

                                Interpreter.Types.LetFunctions functions ->
                                    List.map (\( _, code ) -> code.body) functions |> List.filter hasRun
                        )
                        parts
                    ++ [ body ]
                )

        Interpreter.Types.Call called arguments ->
            all (called :: arguments)

        Interpreter.Types.Operator _ left right ->
            all [ left, right ]

        Interpreter.Types.And left right ->
            all [ left, right ]

        Interpreter.Types.Or left right ->
            all [ left, right ]

        Interpreter.Types.Access record _ ->
            all [ record ]

        Interpreter.Types.Update record fields ->
            all (record :: List.map Tuple.second fields)

        Interpreter.Types.RecordOf fields ->
            all (List.map Tuple.second fields)

        Interpreter.Types.TupleOf items ->
            all items

        Interpreter.Types.ListOf items ->
            all items

        Interpreter.Types.Lambda code ->
            if hasRun code.body then
                skipped hasRun code.body found

            else
                found

        Interpreter.Types.Literal _ ->
            found

        Interpreter.Types.Local _ ->
            found

        Interpreter.Types.Global _ _ ->
            found

        Interpreter.Types.Broken _ ->
            found
