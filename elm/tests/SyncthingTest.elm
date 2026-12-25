module SyncthingTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Effect
import Expect
import SeqDict
import Syncthing
import Syncthing.DeviceId
import Syncthing.FolderId
import Syncthing.Lz4
import Syncthing.Protobuf
import Syncthing.Protocol
import Syncthing.Types
import Test exposing (Test)
import TestEvent


suite : Test
suite =
    Test.describe "Syncthing"
        [ Test.test "shows a device's id as Syncthing does"
            (\_ ->
                -- A certificate of Syncthing's own making, and what it says its id is.
                Syncthing.DeviceId.toText
                    (Syncthing.DeviceId.fromBytes
                        (Bytes.Encode.encode
                            (Bytes.Encode.sequence
                                (List.map Bytes.Encode.unsignedInt8
                                    (pairs (String.toList "60fda8cebf8ad86fc38266340abde908d349799a4a7e90e4cb5b16c0fea56765"))
                                )
                            )
                        )
                    )
                    |> Expect.equal "MD62RTV-7RLMG7R-Q4CMY2A-VPPJBDK-JUS6M2J-J7JBZGY-LLMLMB7-VFM5SQW"
            )
        , Test.test "a device's id as bytes and back"
            (\_ ->
                Syncthing.DeviceId.fromBytes (Syncthing.DeviceId.toBytes deviceA) |> Expect.equal deviceA
            )
        , Test.test "LZ4: a copy that runs into itself, then bytes as they are"
            (\_ ->
                Syncthing.Lz4.decompress 23 (byteList [ 0x3B, 97, 98, 99, 3, 0, 0x50, 88, 89, 90, 49, 50 ])
                    |> Expect.equal (Just (text "abcabcabcabcabcabcXYZ12"))
            )
        , Test.test "LZ4: a length too long for 4 bits"
            (\_ ->
                Syncthing.Lz4.decompress 300 (byteList ([ 0xF0, 255, 30 ] ++ List.repeat 300 7))
                    |> Expect.equal (Just (byteList (List.repeat 300 7)))
            )
        , Test.test "LZ4: a copy from before the start is broken"
            (\_ ->
                Syncthing.Lz4.decompress 23 (byteList [ 0x3B, 97, 98, 99, 4, 0, 0x50, 88, 89, 90, 49, 50 ])
                    |> Expect.equal Nothing
            )
        , Test.test "64-bit numbers keep all their bits"
            (\_ ->
                Bytes.Encode.encode (Syncthing.Protobuf.long 8 ( 68719476735, 268435455 ))
                    |> Syncthing.Protobuf.decode
                    |> Maybe.map (Syncthing.Protobuf.getLong 8)
                    |> Expect.equal (Just ( 68719476735, 268435455 ))
            )
        , Test.test "reads messages however the bytes are cut"
            (\_ ->
                let
                    stream : List Bytes
                    stream =
                        List.map (\byte -> byteList [ byte ])
                            (toList
                                (concat
                                    [ Syncthing.Protocol.hello "me"
                                    , Syncthing.Protocol.ping
                                    , index 1 [ songInfo 1 ]
                                    , Syncthing.Protocol.close "bye"
                                    ]
                                )
                            )

                    feed : Bytes -> ( Syncthing.Protocol.Incoming, List String ) -> ( Syncthing.Protocol.Incoming, List String )
                    feed bytes ( incoming, log ) =
                        case Syncthing.Protocol.fed bytes incoming of
                            Ok { left, hello, messages } ->
                                ( left
                                , log
                                    ++ (Maybe.map (\{ deviceName } -> [ "hello " ++ deviceName ]) hello |> Maybe.withDefault [])
                                    ++ List.map describe messages
                                )

                            Err error ->
                                ( incoming, log ++ [ error ] )
                in
                List.foldl feed ( Syncthing.Protocol.incoming, [] ) stream
                    |> Tuple.second
                    |> Expect.equal [ "hello me", "other", "index Songs/a.mp3", "close bye" ]
            )
        , Test.test "an announcement gives the device and its port"
            (\_ ->
                Syncthing.Protocol.announcement (announcement deviceA)
                    |> Expect.equal (Just { id = deviceA, portNumber = 22000 })
            )
        , Test.test "another device at the address isn't talked to"
            (\_ ->
                let
                    ( model, actions ) =
                        Syncthing.tlsPeerOpened 2000 (Effect.TlsId "syncthing-0") (text "someone else") connecting
                in
                Expect.equal ( [ "close" ], True )
                    ( List.map describeAction actions
                    , SeqDict.keys model.devices == [ deviceA ]
                    )
            )
        , Test.test "fetches a song and gives it to its app"
            (\_ ->
                Tuple.second gotSong |> Expect.equal [ "arrived Songs/a.mp3 abcdef" ]
            )
        , Test.test "a song deleted on the other device is gone here, and stays gone"
            (\_ ->
                let
                    deleted : Syncthing.Protocol.Version -> List Bytes.Encode.Encoder
                    deleted version =
                        info { path = "Songs/a.mp3", version = version, deleted = True, blocks = [] }

                    ( model, actions ) =
                        receive (index 2 [ deleted [ ( ( 0, 1 ), 2 ) ] ]) (Tuple.first gotSong)
                in
                Expect.equal ( [ "gone Songs/a.mp3" ], [] )
                    ( List.map describeAction actions
                    , -- What a device that hasn't heard of it says.
                      receive (index 2 [ songInfo 1 ]) model |> Tuple.second |> List.map describeAction
                    )
            )
        , Test.test "files no app opens aren't fetched"
            (\_ ->
                receive (index 1 [ info { path = "a.zip", version = [ ( ( 0, 1 ), 1 ) ], deleted = False, blocks = [ "abc" ] } ]) syncing
                    |> Tuple.second
                    |> Expect.equal []
            )
        , Test.test "the other device never hears of any file here"
            (\_ ->
                -- All it is sent: which folders are synced, an empty list of files for each,
                -- and requests.
                (Tuple.second (receive (concat [ clusterConfig ]) syncedAndReconnected)
                    ++ Tuple.second gotSongActions
                    ++ Tuple.second greetedAgain
                )
                    |> List.concatMap sentMessages
                    |> Expect.equal [ "asked", "asked", "config", "index" ]
            )
        ]


deviceA : Syncthing.DeviceId.DeviceId
deviceA =
    Syncthing.DeviceId.fromCertificate certificateA


certificateA : Bytes
certificateA =
    text "the desktop's certificate"


text : String -> Bytes
text string =
    Bytes.Encode.encode (Bytes.Encode.string string)


byteList : List Int -> Bytes
byteList list =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 list))


concat : List Bytes -> Bytes
concat parts =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.bytes parts))


toList : Bytes -> List Int
toList bytes =
    List.range 0 (Bytes.width bytes - 1)
        |> List.filterMap
            (\offset ->
                Bytes.Decode.decode
                    (Bytes.Decode.bytes offset |> Bytes.Decode.andThen (\_ -> Bytes.Decode.unsignedInt8))
                    bytes
            )


pairs : List Char -> List Int
pairs digits =
    case digits of
        high :: low :: rest ->
            (hexDigit high * 16 + hexDigit low) :: pairs rest

        _ ->
            []


hexDigit : Char -> Int
hexDigit digit =
    String.indexes (String.fromChar digit) "0123456789abcdef" |> List.head |> Maybe.withDefault 0


{-| What the other device sends, which the app has no functions for.
-}
framed : Int -> List Bytes.Encode.Encoder -> Bytes
framed kind fields =
    let
        header : Bytes
        header =
            Bytes.Encode.encode (Syncthing.Protobuf.int 1 kind)

        body : Bytes
        body =
            Bytes.Encode.encode (Bytes.Encode.sequence fields)
    in
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            [ Bytes.Encode.unsignedInt16 Bytes.BE (Bytes.width header)
            , Bytes.Encode.bytes header
            , Bytes.Encode.unsignedInt32 Bytes.BE (Bytes.width body)
            , Bytes.Encode.bytes body
            ]
        )


clusterConfig : Bytes
clusterConfig =
    framed 0
        [ Syncthing.Protobuf.message 1
            [ Syncthing.Protobuf.string 1 "music-1"
            , Syncthing.Protobuf.string 2 "My music"
            , Syncthing.Protobuf.message 16
                [ Syncthing.Protobuf.bytesField 1 (Syncthing.DeviceId.toBytes deviceA)
                , Syncthing.Protobuf.long 8 ( 5, 6 )
                ]
            ]
        ]


{-| An Index (1) or an IndexUpdate (2).
-}
index : Int -> List (List Bytes.Encode.Encoder) -> Bytes
index kind files =
    framed kind (Syncthing.Protobuf.string 1 "music-1" :: List.map (Syncthing.Protobuf.message 2) files)


info : { path : String, version : Syncthing.Protocol.Version, deleted : Bool, blocks : List String } -> List Bytes.Encode.Encoder
info { path, version, deleted, blocks } =
    [ Syncthing.Protobuf.string 1 path
    , Syncthing.Protobuf.int 3 (List.map String.length blocks |> List.sum)
    , Syncthing.Protobuf.int 6
        (if deleted then
            1

         else
            0
        )
    , Syncthing.Protobuf.message 9
        (List.map
            (\( device, value ) -> Syncthing.Protobuf.message 1 [ Syncthing.Protobuf.long 1 device, Syncthing.Protobuf.int 2 value ])
            version
        )
    , Syncthing.Protobuf.int 10 7
    ]
        ++ List.indexedMap
            (\i block ->
                Syncthing.Protobuf.message 16
                    [ Syncthing.Protobuf.int 1 (i * 3)
                    , Syncthing.Protobuf.int 2 (String.length block)
                    , Syncthing.Protobuf.bytesField 3 (text ("hash of " ++ block))
                    ]
            )
            blocks


{-| A song of two blocks, which the device with the short id 1 changed this many times.
-}
songInfo : Int -> List Bytes.Encode.Encoder
songInfo changes =
    info { path = "Songs/a.mp3", version = [ ( ( 0, 1 ), changes ) ], deleted = False, blocks = [ "abc", "def" ] }


response : Int -> String -> Bytes
response id data =
    framed 4 [ Syncthing.Protobuf.int 1 id, Syncthing.Protobuf.bytesField 2 (text data) ]


announcement : Syncthing.DeviceId.DeviceId -> Bytes
announcement id =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            [ Bytes.Encode.unsignedInt32 Bytes.BE 0x2EA7D90B
            , Syncthing.Protobuf.bytesField 1 (Syncthing.DeviceId.toBytes id)
            , Syncthing.Protobuf.string 2 "quic://0.0.0.0:22001"
            , Syncthing.Protobuf.string 2 "tcp://0.0.0.0:22000"
            ]
        )


{-| The device was found and picked, and the connection syncthing-0 to it is opening.
-}
connecting : Syncthing.Model
connecting =
    Syncthing.init
        |> Syncthing.certificateMade { certificate = text "mine", key = text "key" }
        |> Syncthing.udpPacket 1000 { portNumber = 21027, from = "192.168.1.5", data = announcement deviceA }
        |> Syncthing.onClick TestEvent.event (Syncthing.Types.NearbyButton deviceA)
        |> Tuple.first
        |> tick 1000


tick : Int -> Syncthing.Model -> Syncthing.Model
tick now model =
    Syncthing.tick { diskLow = False } now model |> Tuple.first


receive : Bytes -> Syncthing.Model -> ( Syncthing.Model, List Syncthing.Action )
receive bytes model =
    -- Whichever connection there is.
    List.foldl
        (\n ( sofar, actions ) ->
            Syncthing.tlsData 3000 (Effect.TlsId ("syncthing-" ++ String.fromInt n)) bytes sofar |> Tuple.mapSecond (\more -> actions ++ more)
        )
        ( model, [] )
        [ 0, 1 ]


{-| Connected, "Sync" pressed, and connected again.
-}
syncedAndReconnected : Syncthing.Model
syncedAndReconnected =
    Tuple.first greetedAgain


greetedAgain : ( Syncthing.Model, List Syncthing.Action )
greetedAgain =
    Syncthing.tlsPeerOpened 2000 (Effect.TlsId "syncthing-0") certificateA connecting
        |> Tuple.first
        |> receive (concat [ Syncthing.Protocol.hello "desktop", clusterConfig ])
        |> Tuple.first
        |> Syncthing.onClick TestEvent.event (Syncthing.Types.SyncButton (Syncthing.FolderId.fromString "music-1"))
        |> Tuple.first
        |> tick 2500
        |> tick 8000
        |> Syncthing.tlsPeerOpened 8000 (Effect.TlsId "syncthing-1") certificateA
        |> Tuple.first
        |> receive (Syncthing.Protocol.hello "desktop")


syncing : Syncthing.Model
syncing =
    receive clusterConfig syncedAndReconnected |> Tuple.first


gotSongActions : ( Syncthing.Model, List Syncthing.Action )
gotSongActions =
    receive (index 1 [ songInfo 1 ]) syncing


{-| The song's blocks come, the second one first.
-}
gotSong : ( Syncthing.Model, List String )
gotSong =
    Tuple.first gotSongActions
        |> receive (concat [ response 3 "def", response 2 "abc" ])
        |> Tuple.mapSecond (List.map describeAction)


describeAction : Syncthing.Action -> String
describeAction action =
    case action of
        Syncthing.Do (Effect.TlsClose _) ->
            "close"

        Syncthing.Do (Effect.TlsSend _) ->
            "send"

        Syncthing.Do _ ->
            "effect"

        Syncthing.Arrived _ file bytes ->
            "arrived " ++ file.path ++ " " ++ (Effect.bodyToString bytes |> Maybe.withDefault "?")

        Syncthing.Gone _ file ->
            "gone " ++ file.path

        Syncthing.OpenText file _ ->
            "open " ++ file.path


{-| The messages an action sends, as the other device reads them.
-}
sentMessages : Syncthing.Action -> List String
sentMessages action =
    case action of
        Syncthing.Do (Effect.TlsSend { data }) ->
            case Syncthing.Protocol.fed (concat [ Syncthing.Protocol.hello "", data ]) Syncthing.Protocol.incoming of
                Ok { messages } ->
                    List.map describe messages

                Err error ->
                    [ error ]

        _ ->
            []


describe : Syncthing.Protocol.Message -> String
describe message =
    case message of
        Syncthing.Protocol.ClusterConfig _ ->
            "config"

        Syncthing.Protocol.Index _ files ->
            String.join " " ("index" :: List.map .path files)

        Syncthing.Protocol.IndexUpdate _ files ->
            String.join " " ("update" :: List.map .path files)

        Syncthing.Protocol.Response _ _ ->
            "response"

        Syncthing.Protocol.Close reason ->
            "close " ++ reason

        Syncthing.Protocol.Asked _ ->
            "asked"

        Syncthing.Protocol.Other ->
            "other"
