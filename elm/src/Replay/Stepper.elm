module Replay.Stepper exposing (Level, Stepper, current, empty, functionName, levels, lines, opened, skippedRows, step)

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
    = Stepper
        { -- The msg it is about, by its number (MsgHistory.Entry)
          msg : Maybe Int
        , program : Interpreter.Program.Program

        -- The innermost call first.
        , levels : List Level
        }


{-| A call that is looked at.
-}
type alias Level =
    { -- How it was opened from the one around it; Nothing for `update`.
      place : Maybe Replay.Types.Place
    , call : Interpreter.Machine.Call
    , machine : Interpreter.Machine.Machine

    -- For `update`, once it is done: how its Model differs from the real one.
    , differences : Maybe (List Inspect.Change)
    }


empty : Stepper
empty =
    Stepper { msg = Nothing, program = Interpreter.Program.program source, levels = [] }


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


{-| A frame's worth of work on what is to be shown: this msg, and the call at the last of `places`,
each of which is in the call of the one before.
-}
step : MsgHistory.Entry -> List Replay.Types.Place -> Stepper -> Stepper
step entry places (Stepper stepper) =
    let
        started : List Level
        started =
            if stepper.msg == Just entry.number then
                keepOpen places (List.reverse stepper.levels)

            else
                []
    in
    case started of
        [] ->
            case Interpreter.Program.global "Main" "updateModel" stepper.program of
                Interpreter.Program.Known program function ->
                    let
                        call : Interpreter.Machine.Call
                        call =
                            { function = function, arguments = [ Interpreter.Types.Shared entry.updateMsg, Interpreter.Types.Shared entry.before ] }
                    in
                    Stepper { msg = Just entry.number, program = program, levels = [ open program Nothing call ] }

                _ ->
                    Stepper stepper

        level :: around ->
            case level.machine.status of
                Interpreter.Machine.Running _ ->
                    let
                        machine : Interpreter.Machine.Machine
                        machine =
                            Interpreter.Machine.advance budget level.machine
                    in
                    Stepper
                        { stepper
                            | program = machine.program
                            , levels = { level | machine = machine, differences = compareWith entry level machine } :: around
                        }

                _ ->
                    case List.drop (List.length around) places of
                        place :: _ ->
                            case callAt place level.machine.opened of
                                Just call ->
                                    Stepper { stepper | levels = open stepper.program (Just place) call :: started }

                                Nothing ->
                                    Stepper { stepper | levels = started }

                        [] ->
                            Stepper { stepper | levels = started }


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


callAt : Replay.Types.Place -> Interpreter.Machine.Opened -> Maybe Interpreter.Machine.Call
callAt place seen =
    case place of
        Replay.Types.CallAt key ->
            Dict.get key seen.calls

        Replay.Types.InnerCall key index ->
            Dict.get key seen.inner |> Maybe.withDefault [] |> List.drop index |> List.head


{-| Whether the interpreter got the Model the program got: only the parts that either of the two changed.
-}
compareWith : MsgHistory.Entry -> Level -> Interpreter.Machine.Machine -> Maybe (List Inspect.Change)
compareWith entry level machine =
    case ( level.place, machine.status ) of
        ( Nothing, Interpreter.Machine.Finished result ) ->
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
                        |> List.map (\name -> Inspect.changed name (field name (Interpreter.Types.Shared entry.after)) (field name after))
                        |> Inspect.refine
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
