module MsgHistoryTest exposing (suite)

{-| The msgs kept for the Code app's Msgs tab (MsgHistory.elm), and what each changed (Inspect.elm).
-}

import Expect
import HostMessage
import Inspect
import Main
import MsgHistory exposing (MsgHistory)
import Test exposing (Test)
import Time


run : List HostMessage.ToElm -> List MsgHistory.Entry
run messages =
    List.foldl
        (\message model ->
            let
                msg : Main.Msg
                msg =
                    Main.persistConfig.fromHost (Ok message)
            in
            Main.persistConfig.update msg model |> Tuple.first
        )
        Main.persistConfig.init
        messages
        |> .msgHistory
        |> MsgHistory.entries


paths : MsgHistory.Entry -> List ( String, String, String )
paths entry =
    Inspect.refine (entry.changes ())
        |> List.map
            (\change -> ( String.join "." change.path, Inspect.preview change.before, Inspect.preview change.after ))


suite : Test
suite =
    Test.describe "MsgHistory"
        [ Test.test "each msg is kept, newest first, with a key's name"
            (\_ ->
                run [ HostMessage.Mouse 12 34, HostMessage.Key 30 True False ]
                    |> List.map (\entry -> ( Inspect.preview entry.msg, entry.note, entry.isRoutine ))
                    |> Expect.equal [ ( "Key 30 True False", "a", False ), ( "Mouse 12 34", "", True ) ]
            )
        , Test.test "what a msg changed is followed down to the smallest part"
            (\_ ->
                run [ HostMessage.Key 42 True False ]
                    |> List.concatMap paths
                    |> List.filter (\( path, _, _ ) -> path == "shift")
                    |> Expect.equal [ ( "shift", "False", "True" ) ]
            )
        , Test.test "a part that is the same isn't a change, however deep"
            (\_ ->
                let
                    value : Int -> Inspect.Value
                    value number =
                        Inspect.RecordValue
                            [ ( "same", Inspect.IntValue 1 )
                            , ( "list", Inspect.ListValue [ Inspect.VariantValue "Just" [ Inspect.IntValue number ] ] )
                            ]
                in
                Inspect.refine [ Inspect.changed "a" (value 1) (value 2), Inspect.changed "b" (value 3) (value 3) ]
                    |> List.map (\change -> ( change.path, Inspect.preview change.after ))
                    |> Expect.equal [ ( [ "a", "list", "0", "1" ], "2" ) ]
            )
        , Test.test "a key that was added is the only change to a dictionary"
            (\_ ->
                let
                    entries : List ( Int, Int ) -> Inspect.Value
                    entries pairs =
                        Inspect.EntriesValue
                            Inspect.DictEntries
                            (List.map (Tuple.mapBoth Inspect.IntValue Inspect.IntValue) pairs)
                in
                Inspect.refine
                    [ Inspect.changed
                        "a"
                        (entries [ ( 1, 10 ), ( 3, 30 ) ])
                        (entries [ ( 1, 10 ), ( 2, 20 ), ( 3, 30 ) ])
                    ]
                    |> List.map
                        (\change -> ( change.path, Inspect.preview change.before, Inspect.preview change.after ))
                    |> Expect.equal [ ( [ "a", "2" ], "<not there>", "20" ) ]
            )
        , Test.test "old msgs are forgotten"
            (\_ ->
                let
                    kept : List MsgHistory.Entry
                    kept =
                        List.foldl
                            (\number ->
                                MsgHistory.record
                                    { time = Nothing
                                    , isRoutine = False
                                    , msg = Inspect.IntValue number
                                    , note = ""
                                    , changes = \_ -> []
                                    , updateMsg = Inspect.UnitValue
                                    , before = Inspect.UnitValue
                                    , after = Inspect.UnitValue
                                    , callsBefore = Inspect.noCalls
                                    , callsAfter = Inspect.noCalls
                                    }
                            )
                            MsgHistory.empty
                            (List.range 1 20000)
                            |> MsgHistory.entries
                in
                ( List.length kept >= 5000, List.length kept <= 10000, List.head kept |> Maybe.map .number )
                    |> Expect.equal ( True, True, Just 20000 )
            )
        , Test.test "msgs are forgotten after two minutes, however few came since"
            (\_ ->
                List.foldl
                    (\second ->
                        MsgHistory.record
                            { time = Just (Time.millisToPosix (second * 1000))
                            , isRoutine = False
                            , msg = Inspect.IntValue second
                            , note = ""
                            , changes = \_ -> []
                            , updateMsg = Inspect.UnitValue
                            , before = Inspect.UnitValue
                            , after = Inspect.UnitValue
                            , callsBefore = Inspect.noCalls
                            , callsAfter = Inspect.noCalls
                            }
                    )
                    MsgHistory.empty
                    (List.range 1 200)
                    |> MsgHistory.entries
                    |> List.map .number
                    |> (\numbers ->
                            ( List.minimum numbers |> Maybe.map (\oldest -> oldest >= 80 && oldest <= 140)
                            , List.maximum numbers
                            )
                       )
                    |> Expect.equal ( Just True, Just 200 )
            )
        , Test.test "each time memory runs low there is room for a tenth, down to 100"
            (\_ ->
                let
                    recordMany : MsgHistory -> MsgHistory
                    recordMany history =
                        List.foldl
                            (\number ->
                                MsgHistory.record
                                    { time = Nothing
                                    , isRoutine = False
                                    , msg = Inspect.IntValue number
                                    , note = ""
                                    , changes = \_ -> []
                                    , updateMsg = Inspect.UnitValue
                                    , before = Inspect.UnitValue
                                    , after = Inspect.UnitValue
                                    , callsBefore = Inspect.noCalls
                                    , callsAfter = Inspect.noCalls
                                    }
                            )
                            history
                            (List.range 1 5010)

                    numbers : MsgHistory -> List Int
                    numbers history =
                        MsgHistory.entries history |> List.map .number

                    once : MsgHistory
                    once =
                        recordMany MsgHistory.empty |> MsgHistory.shorten

                    often : MsgHistory
                    often =
                        List.foldl (\_ -> MsgHistory.shorten) once (List.range 1 5)
                in
                ( numbers once
                , [ List.length (numbers (recordMany once)) <= 1000
                  , List.length (numbers (recordMany often)) <= 100
                  , List.length (numbers often) == 50
                  ]
                )
                    |> Expect.equal ( List.reverse (List.range 4511 5010), [ True, True, True ] )
            )
        , Test.test "LargeData isn't read once two snapshots were saved after the msg"
            (\_ ->
                let
                    recordMany : MsgHistory -> MsgHistory
                    recordMany history =
                        List.foldl
                            (\_ ->
                                MsgHistory.record
                                    { time = Nothing
                                    , isRoutine = False
                                    , msg = Inspect.LargeDataValue (\() -> Inspect.IntValue 1)
                                    , note = ""
                                    , changes = \_ -> []
                                    , updateMsg = Inspect.UnitValue
                                    , before = Inspect.UnitValue
                                    , after = Inspect.UnitValue
                                    , callsBefore = Inspect.noCalls
                                    , callsAfter = Inspect.noCalls
                                    }
                            )
                            history
                            (List.range 1 100)

                    once : MsgHistory
                    once =
                        recordMany MsgHistory.empty |> MsgHistory.snapshotSaved |> recordMany

                    firstIsKept : MsgHistory -> Bool
                    firstIsKept history =
                        MsgHistory.find 1 history
                            |> Maybe.map (\entry -> not (Inspect.isUnavailable entry.msg))
                            |> Maybe.withDefault False
                in
                [ firstIsKept once
                , MsgHistory.keepsLargeData 1 once
                , firstIsKept (MsgHistory.snapshotSaved once)
                , MsgHistory.keepsLargeData 1 (MsgHistory.snapshotSaved once)
                , MsgHistory.keepsLargeData 200 (MsgHistory.snapshotSaved once)
                ]
                    |> Expect.equal [ True, True, False, False, True ]
            )
        , Test.test "nothing is kept while it doesn't record"
            (\_ ->
                MsgHistory.empty
                    |> MsgHistory.setRecording False
                    |> MsgHistory.record
                        { time = Nothing
                        , isRoutine = False
                        , msg = Inspect.UnitValue
                        , note = ""
                        , changes = \_ -> []
                        , updateMsg = Inspect.UnitValue
                        , before = Inspect.UnitValue
                        , after = Inspect.UnitValue
                        , callsBefore = Inspect.noCalls
                        , callsAfter = Inspect.noCalls
                        }
                    |> MsgHistory.entries
                    |> List.length
                    |> Expect.equal 0
            )
        ]
