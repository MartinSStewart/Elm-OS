module Replay.Stepper exposing (Level, Stepper, current, displays, empty, foundCalls, functionName, levels, lines, opened, skippedRows, startOver, step)

{-| Steps into the msg the Replay app shows: the interpreter's runs of `update` for it, and of the
calls opened inside that, one in the other.

It is part of the app's Model but never saved (tools/wire saves it as `empty`): `step` makes it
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
      shown : Maybe ( Int, Replay.Types.Root )
    , program : Interpreter.Program.Program

    -- The innermost call first.
    , levels : List Level
    , search : Maybe Search
    }


{-| Finds the calls of the function called `wanted`.
-}
type alias Search =
    { wanted : String, machine : Interpreter.Machine.Machine }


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


{-| A frame's worth of work on what is to be shown: this msg, the calls of the function `wanted` if
it isn't "", and the call at the last of `places`, each of which is in the call of the one before.
-}
step : { entry : MsgHistory.Entry, root : Replay.Types.Root, wanted : String, places : List Replay.Types.Place } -> Stepper -> Stepper
step shown (Stepper before) =
    let
        stepper : Stepping
        stepper =
            if before.shown == Just ( shown.entry.number, shown.root ) then
                { before
                    | levels = keepOpen shown.places (List.reverse before.levels)
                    , search =
                        case before.search of
                            Just search ->
                                if search.wanted == shown.wanted then
                                    before.search

                                else
                                    Nothing

                            Nothing ->
                                Nothing
                }

            else
                { program = before.program, shown = Just ( shown.entry.number, shown.root ), levels = [], search = Nothing }
    in
    Stepper
        (case stepper.levels of
            [] ->
                case rootCall shown.entry shown.root stepper.program of
                    Just ( program, call ) ->
                        { stepper | program = program, levels = [ open program Nothing call ] }

                    Nothing ->
                        stepper

            level :: around ->
                case ( shown.wanted, stepper.search ) of
                    ( "", _ ) ->
                        stepLevel shown level around stepper

                    ( _, Nothing ) ->
                        case rootCall shown.entry shown.root stepper.program of
                            Just ( program, call ) ->
                                { stepper | search = Just { wanted = shown.wanted, machine = Interpreter.Machine.find shown.wanted program call } }

                            Nothing ->
                                stepper

                    ( _, Just search ) ->
                        case search.machine.status of
                            Interpreter.Machine.Running _ ->
                                let
                                    machine : Interpreter.Machine.Machine
                                    machine =
                                        Interpreter.Machine.advance budget search.machine
                                in
                                { stepper | program = machine.program, search = Just { search | machine = machine } }

                            _ ->
                                stepLevel shown level around stepper
        )


stepLevel : { a | entry : MsgHistory.Entry, root : Replay.Types.Root, places : List Replay.Types.Place } -> Level -> List Level -> Stepping -> Stepping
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
                , levels = { level | machine = machine, differences = compareWith shown.entry shown.root level machine } :: around
            }

        _ ->
            case List.drop (List.length around) shown.places of
                place :: _ ->
                    case callAt place stepper.search level.machine.opened of
                        Just call ->
                            { stepper | levels = open stepper.program (Just place) call :: level :: around }

                        Nothing ->
                            stepper

                [] ->
                    stepper


{-| The call it all starts from.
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
open program place call =
    { place = place, call = call, machine = Interpreter.Machine.open program call, differences = Nothing }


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
        place :: morePlaces ->
            case rest of
                level :: moreLevels ->
                    if level.place == Just place then
                        keepOpenHelp morePlaces moreLevels (level :: kept)

                    else
                        kept

                [] ->
                    kept

        [] ->
            kept


callAt : Replay.Types.Place -> Maybe Search -> Interpreter.Machine.Opened -> Maybe Interpreter.Machine.Call
callAt place search seen =
    case place of
        Replay.Types.CallAt key ->
            Dict.get key seen.calls

        Replay.Types.InnerCall key index ->
            Dict.get key seen.inner |> Maybe.withDefault [] |> List.drop index |> List.head

        Replay.Types.FoundCall number ->
            search |> Maybe.andThen (\{ machine } -> Dict.get number machine.found) |> Maybe.map .call


{-| Whether the interpreter got the Model the program got: only the parts that either of the two changed.
-}
compareWith : MsgHistory.Entry -> Replay.Types.Root -> Level -> Interpreter.Machine.Machine -> Maybe (List Inspect.Change)
compareWith entry root level machine =
    case ( root == Replay.Types.UpdateRoot && level.place == Nothing, machine.status ) of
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


{-| The calls found of the function looked for, and whether there are no more to come.
-}
foundCalls : Stepper -> Maybe { calls : List Interpreter.Machine.Found, status : Interpreter.Machine.Status }
foundCalls (Stepper stepper) =
    Maybe.map (\{ machine } -> { calls = Dict.values machine.found, status = machine.status }) stepper.search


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
