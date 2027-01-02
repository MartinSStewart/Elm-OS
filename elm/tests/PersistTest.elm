module PersistTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code
import Code.Module
import Coord
import Dict exposing (Dict)
import Effect exposing (Effect)
import ElmOs
import Expect
import HostMessage
import ImageCache
import Main
import MsgHistory
import Network
import Network.Types
import Persist
import Pieces
import SeqDict exposing (SeqDict)
import Snapshot
import Test exposing (Test)
import Time
import Unsafe
import Wire


{-| Host messages, as the host sends them: the screen, some frames, a click on the
toolbar's text editor button, typing, and the clock ticking.
-}
session : List HostIn
session =
    [ Ok
        (HostMessage.Displays
            [ { id = 33
              , name = "eDP-1"
              , position = Coord.xy 0 0
              , size = Coord.xy 1920 1080
              , sizeMm = ( 0, 0 )
              , refreshHz = 60
              , chosenScale = Nothing
              }
            ]
        )
    , Ok (HostMessage.Renderer { gpu = False, name = "rasteriser in /init", hardwareCursor = False })
    , Ok (HostMessage.Frame 1000.5 (Time.millisToPosix 0))
    , Ok (HostMessage.Frame 1017.25 (Time.millisToPosix 0))
    , Ok (HostMessage.Mouse 300 20)
    , Ok
        (HostMessage.WifiStatus
            { state = Network.Connected
            , ssid = Network.Types.stringToSsid "Home"
            , ip = Just (Unsafe.ipv4 "10.0.0.2")
            , error = ""
            }
        )
    , Ok (HostMessage.Key 30 True False)
    , Ok (HostMessage.Key 30 False False)
    , Ok (HostMessage.Frame 1034 (Time.millisToPosix 0))
    , Ok (HostMessage.Wheel -1)
    , Err "a message that couldn't be read"
    ]
        ++ List.concatMap
            (\n ->
                [ Ok (HostMessage.Key n True False)
                , Ok (HostMessage.Frame (toFloat (2000 + n)) (Time.millisToPosix 0))
                ]
            )
            (List.range 16 25)


{-| A message from the host as the program gets it, or why it couldn't be read.
-}
type alias HostIn =
    Result String HostMessage.ToElm


hostMsg : HostIn -> Main.Msg
hostMsg =
    Main.persistConfig.fromHost


{-| The host's side of the data disk: the snapshot file, the message log (each message
with its number), the number of the last message logged, and other files by path.
-}
type alias Host =
    { snapshot : Maybe Bytes

    -- The pieces of the last snapshot written, by their numbers.
    , pieces : Dict Int Bytes

    -- The snapshot file is cut short or isn't its CRC-32 (the host checks them).
    , damaged : Bool
    , log : List ( Int, HostIn )
    , last : Int
    , files : Dict String Bytes
    }


emptyHost : Host
emptyHost =
    { snapshot = Nothing, pieces = Dict.empty, damaged = False, log = [], last = 0, files = Dict.empty }


type alias State =
    Persist.Model Main.Model Main.Msg


{-| Logs a message, as the host does before sending it.
-}
logMessage : HostIn -> Host -> ( Persist.Msg Main.Msg, Host )
logMessage message host =
    let
        seq =
            host.last + 1
    in
    ( Persist.AppMsg (Just seq) 10 (hostMsg message), { host | log = host.log ++ [ ( seq, message ) ], last = seq } )


{-| Applies one message, then what the host does for its effects: answers come after
everything already waiting.
-}
run : Int -> List (Persist.Msg Main.Msg) -> ( State, Host ) -> ( State, Host )
run =
    runWith Main.persistConfig


runWith : Persist.Config Main.Model Main.Msg -> Int -> List (Persist.Msg Main.Msg) -> ( State, Host ) -> ( State, Host )
runWith config upto queue ( state, host ) =
    case queue of
        [] ->
            ( state, host )

        msg :: rest ->
            let
                ( next, effects ) =
                    Persist.update config ElmOs.codecs msg state

                ( answers, nextHost ) =
                    List.foldl (hostEffect upto) ( [], host ) effects
            in
            runWith config upto (rest ++ answers) ( next, nextHost )


hostEffect : Int -> Effect -> ( List (Persist.Msg Main.Msg), Host ) -> ( List (Persist.Msg Main.Msg), Host )
hostEffect upto effect ( answers, host ) =
    case effect of
        Effect.ReadSnapshot ->
            ( answers
                ++ [ Persist.GotSnapshot
                        (if host.damaged then
                            { data = Nothing, damaged = True }

                         else
                            { data = host.snapshot, damaged = False }
                        )
                   ]
            , host
            )

        Effect.ReplayLog { after } ->
            ( answers
                ++ List.filterMap
                    (\( seq, message ) ->
                        if seq > after && seq <= upto then
                            Just (Persist.AppMsg (Just seq) 10 (hostMsg message))

                        else
                            Nothing
                    )
                    host.log
                ++ [ Persist.ReplayDone upto ]
            , host
            )

        Effect.WriteSnapshot { pieces, seq } ->
            let
                stored : List ( Int, Maybe Bytes )
                stored =
                    List.map
                        (\piece ->
                            case piece of
                                Pieces.New id data ->
                                    ( id, Just data )

                                Pieces.Again id ->
                                    ( id, Dict.get id host.pieces )
                        )
                        pieces
            in
            ( answers
            , { host
                | snapshot =
                    -- Nothing if a piece isn't one the host has.
                    List.foldr (\( _, data ) rest -> Maybe.map2 (::) data rest) (Just []) stored
                        |> Maybe.map
                            (\all -> Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.bytes all)))
                , pieces = List.filterMap (\( id, data ) -> Maybe.map (Tuple.pair id) data) stored |> Dict.fromList
                , log = List.filter (\( n, _ ) -> n > seq) host.log
              }
            )

        Effect.WriteFile { path, data } ->
            ( answers, { host | files = Dict.insert path data host.files } )

        _ ->
            ( answers, host )


{-| Starts the program on this disk. `early` messages come while it is restoring the
Model (logged as they go out, so the logged messages it asks for come after them),
and `later` ones once it's running. The Model and the disk after.
-}
bootWith : List String -> List HostIn -> List HostIn -> Host -> ( Maybe Main.Model, Host )
bootWith httpInFlight early later host =
    let
        -- The last message an earlier program got.
        upto =
            host.last

        ( earlyMsgs, logged ) =
            List.foldl
                (\message ( msgs, h ) -> logMessage message h |> Tuple.mapFirst (\m -> msgs ++ [ m ]))
                ( [], host )
                early

        started =
            run upto (Persist.DataDisk (Just "/data") httpInFlight [] :: earlyMsgs) ( Tuple.first Persist.init, logged )
    in
    List.foldl
        (\message ( state, h ) -> logMessage message h |> (\( m, h2 ) -> run upto [ m ] ( state, h2 )))
        started
        later
        |> Tuple.mapFirst appModel


{-| The Model, without what it noted about the snapshots written (Main.lastSnapshot) and the msgs
kept for the Code app's Msgs tab, which differ between a run with restarts and one without, and where
pictures and letters are in the textures, which the frames drawn note (Main.draw).
-}
appModel : Persist.Model Main.Model Main.Msg -> Maybe Main.Model
appModel state =
    Persist.appModel state
        |> Maybe.map
            (\model -> { model | lastSnapshot = Nothing, msgHistory = MsgHistory.empty, imageCache = ImageCache.empty })


boot : Host -> List HostIn -> ( Maybe Main.Model, Host )
boot host later =
    bootWith [] [] later host


{-| The Model the program comes back with, and the disk after.
-}
restart : Host -> ( Maybe Main.Model, Host )
restart host =
    boot host []


{-| The Model replaying the messages gives, without any disk.
-}
direct : List HostIn -> Main.Model
direct messages =
    directMsgs (List.map hostMsg messages)


directMsgs : List Main.Msg -> Main.Model
directMsgs msgs =
    let
        model : Main.Model
        model =
            List.foldl (\msg before -> Tuple.first (Main.persistConfig.update msg before)) Main.persistConfig.init msgs
    in
    { model | msgHistory = MsgHistory.empty }


{-| The Model after these messages and a restart: the session asks for "geo", which a
restart cuts off.
-}
afterRestart : List HostIn -> Main.Model
afterRestart messages =
    directMsgs (List.map hostMsg messages ++ [ Main.persistConfig.httpInterrupted "geo" ])


{-| A restart after the first 15 messages of the session, then the rest.
-}
restartedAt15 : Main.Model
restartedAt15 =
    directMsgs
        (List.map hostMsg (List.take 15 session)
            ++ [ Main.persistConfig.httpInterrupted "geo" ]
            ++ List.map hostMsg (List.drop 15 session)
        )


text : String -> Bytes
text string =
    Bytes.Encode.encode (Bytes.Encode.string string)


pending : Host -> List String
pending host =
    (Persist.restore Main.persistConfig ElmOs.codecs host.snapshot).pending


suite : Test
suite =
    Test.describe "Persist"
        [ Test.test "CRC-32 is zlib's"
            (\_ -> Snapshot.crc32 (text "123456789") |> Expect.equal 0xCBF43926)
        , Test.test "CRC-32 of non-ASCII text is of its UTF-8 bytes"
            (\_ -> Snapshot.crc32 (text "é€😀") |> Expect.equal 0x84D8CDA6)
        , Test.test "the generated codec reads back the Model it wrote"
            (\_ ->
                let
                    model =
                        direct session
                in
                Wire.toBytes (ElmOs.codecs.encodeModel model)
                    |> Bytes.Decode.decode ElmOs.codecs.modelDecoder
                    |> Expect.equal (Just model)
            )
        , Test.test "restoring gives the Model as it was"
            (\_ ->
                let
                    ( live, host ) =
                        boot emptyHost session
                in
                Expect.all
                    [ \_ -> live |> Expect.equal (Just (direct session))
                    , \_ -> List.length host.log |> Expect.equal (List.length session)
                    , \_ -> Tuple.first (restart host) |> Expect.equal (Just (afterRestart session))

                    -- The snapshot written at the restart has them all.
                    , \_ -> (Tuple.second (restart host)).log |> Expect.equal []
                    ]
                    ()
            )
        , Test.test "a power cut in the middle of the log keeps the messages before it"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost session

                    cut =
                        { host | log = List.take 9 host.log, last = 9 }
                in
                Tuple.first (restart cut) |> Expect.equal (Just (afterRestart (List.take 9 session)))
            )
        , Test.test "after a restart, new messages follow the restored Model"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost (List.take 15 session)

                    ( second, host2 ) =
                        boot host (List.drop 15 session)
                in
                Expect.all
                    [ \_ -> second |> Expect.equal (Just restartedAt15)
                    , \_ -> Tuple.first (restart host2) |> Expect.equal second

                    -- Nothing is reset on a restart: the last boot's wifi is there until
                    -- the host says otherwise.
                    , \_ ->
                        Maybe.map (\m -> m.network.wifiStatus.ssid) second
                            |> Expect.equal (Just (Network.Types.stringToSsid "Home"))
                    ]
                    ()
            )
        , Test.test "messages that come while the Model is restored are applied after the logged ones"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost (List.take 15 session)
                in
                bootWith [] (List.drop 15 session) [] host
                    |> Tuple.first
                    |> Expect.equal (Just restartedAt15)
            )
        , Test.test "a message the host sends again is applied once"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost (List.take 15 session)

                    again =
                        List.filterMap
                            (\( seq, message ) ->
                                if seq > 10 then
                                    Just (Persist.AppMsg (Just seq) 10 (hostMsg message))

                                else
                                    Nothing
                            )
                            host.log
                in
                -- The log replayed, then its last five messages again.
                run
                    host.last
                    (Persist.DataDisk (Just "/data") [] [] :: again)
                    ( Tuple.first Persist.init, { host | snapshot = Nothing } )
                    |> Tuple.first
                    |> appModel
                    |> Expect.equal (Just (afterRestart (List.take 15 session)))
            )
        , Test.test
            "the Code app's modules have their texts again before the log is replayed, which would print them for each message"
            (\_ ->
                let
                    modules : SeqDict String Code.Module.Module
                    modules =
                        SeqDict.fromList
                            [ ( "A"
                              , Code.Module.read
                                    (Code.Module.fromText "module A exposing (x)\n\nimport B\n\n\nx =\n    1\n")
                              )
                            ]

                    init : Main.Model
                    init =
                        Main.persistConfig.init

                    code : Code.Model
                    code =
                        init.code

                    config : Persist.Config Main.Model Main.Msg
                    config =
                        Main.persistConfig

                    start : List (Persist.Msg Main.Msg)
                    start =
                        [ Persist.DataDisk (Just "/data") [] [] ]

                    ( _, host ) =
                        runWith
                            { config | init = { init | code = { code | saved = modules } } }
                            0
                            start
                            ( Tuple.first Persist.init, emptyHost )
                in
                run 0 start ( Tuple.first Persist.init, host )
                    |> Tuple.first
                    |> Persist.appModel
                    |> Maybe.map (\model -> model.code.saved)
                    |> Expect.equal (Just modules)
            )
        , Test.test "the Model notes how big the snapshot it just wrote was"
            (\_ ->
                run 0 [ Persist.DataDisk (Just "/data") [] [] ] ( Tuple.first Persist.init, emptyHost )
                    |> (\( state, host ) ->
                            ( Persist.appModel state
                                |> Maybe.andThen .lastSnapshot
                                |> Maybe.map (\snapshot -> snapshot.bytes > 0)
                            , host.snapshot /= Nothing
                            )
                       )
                    |> Expect.equal ( Just True, True )
            )
        , Test.test "a snapshot whose log wasn't trimmed skips the messages it has"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost session

                    ( _, rebooted ) =
                        restart host
                in
                -- The second boot's snapshot has the whole session; put the old log back.
                Tuple.first (restart { rebooted | log = host.log })
                    |> Expect.equal (Just (afterRestart session))
            )
        , Test.test "a log started again from 1 after the snapshot (it was lost) doesn't lose new messages"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost (List.take 15 session)

                    -- The snapshot says 15; the log starts again from 1.
                    ( _, rebooted ) =
                        restart host
                in
                boot { rebooted | log = [], last = 0 } (List.drop 15 session)
                    |> Tuple.first
                    |> Expect.equal (Just restartedAt15)
            )
        , Test.test "a snapshot from other types is ignored, kept, and its log isn't replayed"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost session

                    other =
                        text "[\"00000000\",0,[]]"

                    ( model, after ) =
                        restart { host | snapshot = Just other }
                in
                ( model, Dict.get "/data/snapshot-unreadable" after.files )
                    |> Expect.equal ( Just Main.persistConfig.init, Just other )
            )
        , Test.test "a snapshot the host found damaged starts afresh, and its log isn't replayed"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost session
                in
                restart { host | damaged = True }
                    |> Tuple.first
                    |> Expect.equal (Just Main.persistConfig.init)
            )
        , Test.test "a snapshot in the JSON format before Wire3 starts afresh, and is kept"
            (\_ ->
                let
                    ( _, host ) =
                        restart (Tuple.second (boot emptyHost session))

                    old =
                        text "[\"elmos-persist-5\",11,\"00000000\",7,[],[]]"

                    ( model, after ) =
                        restart { host | snapshot = Just old }
                in
                ( model, Dict.get "/data/snapshot-unreadable" after.files )
                    |> Expect.equal ( Just Main.persistConfig.init, Just old )
            )
        , Test.test "a request still waiting at a power cut is answered as interrupted at the next boot"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost session
                in
                -- "geo" was waiting (see the next test).
                pending (Tuple.second (restart host)) |> Expect.equal []
            )
        , Test.test "a request the host is still answering when it starts the program again is left waiting"
            (\_ ->
                let
                    ( _, host ) =
                        boot emptyHost session

                    ( _, restarted ) =
                        bootWith [ "geo" ] [] [] host

                    ( _, answered ) =
                        bootWith [ "geo" ] [ Ok (HostMessage.HttpError "geo" HostMessage.Network "no route") ] [] host
                in
                ( pending restarted, pending answered ) |> Expect.equal ( [ "geo" ], [] )
            )
        ]
