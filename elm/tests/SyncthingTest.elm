module SyncthingTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Effect
import Expect
import LargeData
import SeqDict
import SeqSet
import Syncthing
import Syncthing.DeviceId
import Syncthing.FolderId
import Syncthing.Protobuf
import Syncthing.Protocol
import Syncthing.Types
import Test exposing (Test)
import TestEvent


{-| What holds a LargeData is made by each test (`() ->`): one that is saved nowhere is gone once another
test takes a snapshot.
-}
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
                                    (pairs
                                        (String.toList
                                            "60fda8cebf8ad86fc38266340abde908d349799a4a7e90e4cb5b16c0fea56765"
                                        )
                                    )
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
        , Test.test "64-bit numbers keep all their bits"
            (\_ ->
                Bytes.Encode.encode (Syncthing.Protobuf.long 8 ( 68719476735, 268435455 ))
                    |> Syncthing.Protobuf.decode
                    |> Maybe.map (Syncthing.Protobuf.getLong 8)
                    |> Expect.equal (Just ( 68719476735, 268435455 ))
            )
        , Test.test "reads the files that are wanted from a list, with their blocks"
            (\_ ->
                Syncthing.Protocol.readList (String.endsWith ".mp3")
                    (listBody
                        [ info { path = "a.zip", version = [ ( ( 0, 1 ), 1 ) ], deleted = False, blocks = [ "zip" ] }
                        , info
                            { path = "b.mp3", version = [ ( ( 0, 1 ), 1 ) ], deleted = False, blocks = [ "abc", "de" ] }
                        , info { path = "c.mp3", version = [ ( ( 0, 1 ), 1 ) ], deleted = False, blocks = [ "fgh" ] }
                        ]
                    )
                    |> Maybe.map
                        (\list ->
                            ( list.reached
                            , List.map
                                (\file ->
                                    ( file.path
                                    , file.invalid
                                    , List.range 0 (Syncthing.Protocol.blockCount file.size file.blocks - 1)
                                        |> List.map (Syncthing.Protocol.blockAt file.size file.blocks)
                                    )
                                )
                                list.files
                            )
                        )
                    |> Expect.equal
                        (Just
                            ( 7
                            , [ ( "b.mp3"
                                , False
                                , [ { offset = 0, size = 3, sha256 = sha256 "abc" }
                                  , { offset = 3, size = 2, sha256 = sha256 "de" }
                                  ]
                                )
                              , ( "c.mp3", False, [ { offset = 0, size = 3, sha256 = sha256 "fgh" } ] )
                              ]
                            )
                        )
            )
        , Test.test "files in hidden folders aren't for any app"
            (\_ ->
                List.filter
                    (\path -> Syncthing.Types.kindOf path /= Nothing)
                    [ "a.txt", ".a.txt", "b/a.txt", ".git/a.txt", "b/.git/a.txt", "a.b/a.txt" ]
                    |> Expect.equal [ "a.txt", "b/a.txt", "a.b/a.txt" ]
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
                Tuple.second (gotSong ()) |> Expect.equal [ "joined part-1 part-0", "read file abcdef" ]
            )
        , Test.test "a song that changed while it was read is fetched again, and not given to its app"
            (\_ ->
                let
                    song : Syncthing.Model
                    song =
                        Tuple.first (gotSong ())

                    changed : Syncthing.Model
                    changed =
                        receive [ index 2 [ songInfo 2 ] ] song |> Tuple.first
                in
                List.map
                    (\number ->
                        let
                            read :
                                { model : Syncthing.Model
                                , file : Maybe Syncthing.File
                                , actions : List Syncthing.Action
                                }
                            read =
                                Syncthing.fileRead 4000 number (Ok ()) changed
                        in
                        ( read.file, read.model.download /= Nothing )
                    )
                    (SeqDict.keys song.reading)
                    |> Expect.equal [ ( Nothing, True ) ]
            )
        , Test.test "a song deleted on the other device is gone here, and stays gone"
            (\_ ->
                let
                    deleted : Syncthing.Protocol.Version -> List Bytes.Encode.Encoder
                    deleted version =
                        info { path = "Songs/a.mp3", version = version, deleted = True, blocks = [] }

                    ( model, actions ) =
                        receive [ index 2 [ deleted [ ( ( 0, 1 ), 2 ) ] ] ] (songGiven ())
                in
                Expect.equal ( [ "gone Songs/a.mp3" ], [] )
                    ( List.map describeAction actions
                    , -- What a device that hasn't heard of it says.
                      receive [ index 2 [ songInfo 1 ] ] model |> Tuple.second |> List.map describeAction
                    )
            )
        , Test.test "a song's name opens it in its app"
            (\_ ->
                press (Syncthing.Types.OpenButton folderId "Songs/a.mp3") (songGiven ())
                    |> Tuple.second
                    |> Expect.equal [ "show Songs/a.mp3" ]
            )
        , Test.test
            "a song deleted in its app is fetched again only when it is restored, or changed on the other device"
            (\_ ->
                let
                    removed : Syncthing.Model
                    removed =
                        Syncthing.fileRemoved "syncthing/music-1/Songs/a.mp3" (songGiven ())
                in
                ( receive [ index 2 [ songInfo 2 ] ] removed |> Tuple.second |> Syncthing.Actions |> asked
                , Syncthing.onClick TestEvent.event (Syncthing.Types.FetchButton folderId "Songs/a.mp3") removed
                    |> Tuple.second
                    |> asked
                , receive
                    [ index
                        2
                        [ info
                            { path = "Songs/a.mp3"
                            , version = [ ( ( 0, 1 ), 2 ) ]
                            , deleted = False
                            , blocks = [ "abc", "xyz" ]
                            }
                        ]
                    ]
                    removed
                    |> Tuple.second
                    |> Syncthing.Actions
                    |> asked
                )
                    |> Expect.equal ( 0, 2, 2 )
            )
        , Test.test "a paused folder isn't synced until it is resumed, and keeps its files"
            (\_ ->
                let
                    ( paused, actions ) =
                        press (Syncthing.Types.PauseButton folderId) (songGiven ())

                    ( resumed, _ ) =
                        press (Syncthing.Types.PauseButton folderId) paused
                in
                ( List.member "close" actions
                , [ configs paused, configs resumed ]
                , List.map
                    (\model -> SeqDict.values model.folders |> List.map (\folder -> SeqDict.keys folder.files.given))
                    [ paused, resumed ]
                )
                    |> Expect.equal ( True, [ 0, 1 ], [ [ [ "Songs/a.mp3" ] ], [ [ "Songs/a.mp3" ] ] ] )
            )
        , Test.test "a folder is removed with its files, once that is confirmed"
            (\_ ->
                let
                    ( asking, nothing ) =
                        press (Syncthing.Types.RemoveFolderButton folderId) (songGiven ())

                    ( cancelled, _ ) =
                        press Syncthing.Types.CancelRemoveButton asking

                    ( removed, actions ) =
                        press (Syncthing.Types.ConfirmRemoveButton folderId) asking
                in
                ( nothing
                , List.map (\model -> ( model.removing, SeqDict.size model.folders )) [ asking, cancelled, removed ]
                , List.filter (String.startsWith "folder gone") actions
                )
                    |> Expect.equal
                        ( []
                        , [ ( Just folderId, 1 ), ( Nothing, 1 ), ( Nothing, 0 ) ]
                        , [ "folder gone syncthing/music-1/Songs/a.mp3" ]
                        )
            )
        , Test.test "files no app opens aren't fetched"
            (\_ ->
                receive
                    [ index
                        1
                        [ info { path = "a.zip", version = [ ( ( 0, 1 ), 1 ) ], deleted = False, blocks = [ "abc" ] } ]
                    ]
                    (syncing ())
                    |> Tuple.second
                    |> Expect.equal []
            )
        , Test.test "the other device never hears of any file here"
            (\_ ->
                -- All it is sent: which folders are synced, an empty list of files for each,
                -- and requests.
                (Tuple.second (receive [ clusterConfig () ] (syncedAndReconnected ()))
                    ++ Tuple.second (gotSongActions ())
                    ++ Tuple.second (greetedAgain ())
                )
                    |> List.concatMap sentMessages
                    |> Expect.equal [ "asked", "asked", "config", "index" ]
            )
        , Test.test "says when each message is dealt with, a list of files only once a worker has read it"
            (\_ ->
                let
                    done : List Syncthing.Action -> List Int
                    done sofar =
                        List.filterMap
                            (\action ->
                                case action of
                                    Syncthing.Do (Effect.PeerMessagesDone { count }) ->
                                        Just count

                                    _ ->
                                        Nothing
                            )
                            sofar

                    -- Two lists come before the worker has read the first.
                    ( model, actions ) =
                        send [ index 1 [ songInfo 1 ], index 2 [], ping () ] (syncing ())

                    lists : List Syncthing.ListNumber
                    lists =
                        readLists actions
                in
                -- The greeting and the ClusterConfig were the first two, and the ping is the third.
                ( done actions
                , List.length lists
                , List.concatMap
                    (\number ->
                        Syncthing.listRead 3000 number (readList (listBody [ songInfo 1 ])) model
                            |> Tuple.second
                            |> done
                    )
                    lists
                )
                    |> Expect.equal ( [ 3 ], 1, [ 4 ] )
            )
        , Test.test "a file that couldn't be put together failed"
            (\_ ->
                let
                    ( model, actions ) =
                        Tuple.first (gotSongActions ()) |> receive songParts
                in
                List.foldl
                    (\{ id } sofar -> Syncthing.partsJoined 3000 id (Err "a part is gone") sofar |> Tuple.first)
                    model
                    (joins actions)
                    |> Syncthing.onClick TestEvent.event (Syncthing.Types.FetchButton folderId "Songs/a.mp3")
                    |> Tuple.second
                    |> asked
                    |> Expect.equal 2
            )
        , Test.test "only so many files are fetched while the ones before aren't put together"
            (\_ ->
                let
                    names : List String
                    names =
                        List.range 100 140 |> List.map (\n -> "Songs/" ++ String.fromInt n ++ ".mp3")

                    songs : List (List Bytes.Encode.Encoder)
                    songs =
                        List.map
                            (\path ->
                                info { path = path, version = [ ( ( 0, 1 ), 1 ) ], deleted = False, blocks = [ "abc" ] }
                            )
                            names

                    -- Answers each request, for as long as there are any.
                    go :
                        Int
                        -> ( Syncthing.Model, List Syncthing.Action )
                        -> List Syncthing.Action
                        -> List Syncthing.Action
                    go steps ( model, actions ) sofar =
                        case ( steps > 0, asked (Syncthing.Actions actions) ) of
                            ( True, 1 ) ->
                                go
                                    (steps - 1)
                                    (receive [ cameBlock (model.count - 1) "part" 3 ] model)
                                    (sofar ++ actions)

                            _ ->
                                sofar ++ actions
                in
                go 100 (receive [ index 1 songs ] (syncing ())) []
                    |> joins
                    |> List.length
                    |> Expect.equal 8
            )
        ]


deviceA : Syncthing.DeviceId.DeviceId
deviceA =
    Syncthing.DeviceId.fromCertificate certificateA


certificateA : Bytes
certificateA =
    text "the desktop's certificate"


{-| A device's id is the SHA-256 of its certificate.
-}
sha256 : String -> Bytes
sha256 string =
    Syncthing.DeviceId.toBytes (Syncthing.DeviceId.fromCertificate (text string))


text : String -> Bytes
text string =
    Bytes.Encode.encode (Bytes.Encode.string string)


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
framed : Int -> List Bytes.Encode.Encoder -> Syncthing.Protocol.Received
framed kind fields =
    Syncthing.Protocol.Body kind (LargeData.set (Bytes.Encode.encode (Bytes.Encode.sequence fields)))


hello : Syncthing.Protocol.Received
hello =
    Syncthing.Protocol.Greeting (Bytes.Encode.encode (Syncthing.Protobuf.string 1 "desktop"))


ping : () -> Syncthing.Protocol.Received
ping () =
    framed 6 []


folderId : Syncthing.FolderId.FolderId
folderId =
    Syncthing.FolderId.fromString "music-1"


clusterConfig : () -> Syncthing.Protocol.Received
clusterConfig () =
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
index : Int -> List (List Bytes.Encode.Encoder) -> Syncthing.Protocol.Received
index kind files =
    Syncthing.Protocol.Body kind (LargeData.set (listBody files))


listBody : List (List Bytes.Encode.Encoder) -> Bytes
listBody files =
    Bytes.Encode.encode
        (Bytes.Encode.sequence (Syncthing.Protobuf.string 1 "music-1" :: List.map (Syncthing.Protobuf.message 2) files))


{-| What a worker makes of an Index or an IndexUpdate.
-}
readList : Bytes -> Result String Syncthing.Protocol.FileList
readList body =
    Syncthing.Protocol.readList (\path -> Syncthing.Types.kindOf path /= Nothing) body |> Result.fromMaybe "broken"


info :
    { path : String, version : Syncthing.Protocol.Version, deleted : Bool, blocks : List String }
    -> List Bytes.Encode.Encoder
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
            (\( device, value ) ->
                Syncthing.Protobuf.message 1 [ Syncthing.Protobuf.long 1 device, Syncthing.Protobuf.int 2 value ]
            )
            version
        )
    , Syncthing.Protobuf.int 10 7
    ]
        ++ List.indexedMap
            (\i block ->
                Syncthing.Protobuf.message 16
                    [ Syncthing.Protobuf.int 1 (i * 3)
                    , Syncthing.Protobuf.int 2 (String.length block)
                    , Syncthing.Protobuf.bytesField 3 (sha256 block)
                    ]
            )
            blocks


{-| A song of two blocks, which the device with the short id 1 changed this many times.
-}
songInfo : Int -> List Bytes.Encode.Encoder
songInfo changes =
    info { path = "Songs/a.mp3", version = [ ( ( 0, 1 ), changes ) ], deleted = False, blocks = [ "abc", "def" ] }


{-| A block that came, for this request.
-}
cameBlock : Int -> String -> Int -> Syncthing.Protocol.Received
cameBlock request part size =
    Syncthing.Protocol.Part { request = Syncthing.Protocol.RequestId request, error = 0, part = part, size = size }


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


{-| These messages come.
-}
send : List Syncthing.Protocol.Received -> Syncthing.Model -> ( Syncthing.Model, List Syncthing.Action )
send messages model =
    List.foldl
        (\message before ->
            -- Whichever connection there is.
            List.foldl
                (\n ( sofar, actions ) ->
                    Syncthing.peerMessage 3000 (Effect.TlsId ("syncthing-" ++ String.fromInt n)) message sofar
                        |> Tuple.mapSecond (\more -> actions ++ more)
                )
                before
                [ 0, 1 ]
        )
        ( model, [] )
        messages


{-| These messages come, and a worker reads the lists of files among them. The host is still
putting files together.
-}
receive : List Syncthing.Protocol.Received -> Syncthing.Model -> ( Syncthing.Model, List Syncthing.Action )
receive messages model =
    let
        sent : ( Syncthing.Model, List Syncthing.Action )
        sent =
            send messages model
    in
    List.foldl
        (\action ( sofar, actions ) ->
            case action of
                Syncthing.ReadList number body ->
                    Syncthing.listRead 3000 number (readList (LargeData.get body)) sofar
                        |> Tuple.mapSecond (\more -> actions ++ more)

                _ ->
                    ( sofar, actions ++ [ action ] )
        )
        ( Tuple.first sent, [] )
        (Tuple.second sent)
        |> Tuple.mapSecond
            (List.filter
                (\action ->
                    case action of
                        Syncthing.Do (Effect.PeerMessagesDone _) ->
                            False

                        _ ->
                            True
                )
            )


readLists : List Syncthing.Action -> List Syncthing.ListNumber
readLists actions =
    List.filterMap
        (\action ->
            case action of
                Syncthing.ReadList number _ ->
                    Just number

                _ ->
                    Nothing
        )
        actions


{-| The files the host is to put together.
-}
joins : List Syncthing.Action -> List { id : String, parts : List { name : String, sha256 : Bytes } }
joins actions =
    List.filterMap
        (\action ->
            case action of
                Syncthing.Do (Effect.JoinParts parts) ->
                    Just parts

                _ ->
                    Nothing
        )
        actions


{-| How many blocks are asked for.
-}
press : Syncthing.Types.UiId -> Syncthing.Model -> ( Syncthing.Model, List String )
press button model =
    let
        ( pressed, outMsg ) =
            Syncthing.onClick TestEvent.event button model
    in
    case outMsg of
        Syncthing.NoOutMsg ->
            ( pressed, [] )

        Syncthing.Actions actions ->
            ( pressed, List.map describeAction actions )


{-| How many folders the other devices are told of, when they connect again.
-}
configs : Syncthing.Model -> Int
configs model =
    let
        ticked : Syncthing.Model
        ticked =
            tick 12000 model

        connection : Effect.TlsId
        connection =
            Effect.TlsId ("syncthing-" ++ String.fromInt (ticked.count - 1))
    in
    Syncthing.tlsPeerOpened 12000 connection certificateA ticked
        |> Tuple.first
        |> Syncthing.peerMessage 12000 connection hello
        |> Tuple.second
        |> List.concatMap sentMessages
        |> List.filter ((==) "index")
        |> List.length


asked : Syncthing.OutMsg -> Int
asked outMsg =
    case outMsg of
        Syncthing.NoOutMsg ->
            0

        Syncthing.Actions actions ->
            List.concatMap sentMessages actions |> List.filter ((==) "asked") |> List.length


{-| Connected, "Sync" pressed, and connected again.
-}
syncedAndReconnected : () -> Syncthing.Model
syncedAndReconnected () =
    Tuple.first (greetedAgain ())


greetedAgain : () -> ( Syncthing.Model, List Syncthing.Action )
greetedAgain () =
    Syncthing.tlsPeerOpened 2000 (Effect.TlsId "syncthing-0") certificateA connecting
        |> Tuple.first
        |> receive [ hello, clusterConfig () ]
        |> Tuple.first
        |> Syncthing.onClick TestEvent.event (Syncthing.Types.SyncButton folderId)
        |> Tuple.first
        |> tick 2500
        |> tick 8000
        |> Syncthing.tlsPeerOpened 8000 (Effect.TlsId "syncthing-1") certificateA
        |> Tuple.first
        |> receive [ hello ]


syncing : () -> Syncthing.Model
syncing () =
    receive [ clusterConfig () ] (syncedAndReconnected ()) |> Tuple.first


gotSongActions : () -> ( Syncthing.Model, List Syncthing.Action )
gotSongActions () =
    receive [ index 1 [ songInfo 1 ] ] (syncing ())


{-| The song's blocks come, the second one first.
-}
gotSong : () -> ( Syncthing.Model, List String )
gotSong () =
    let
        ( model, actions ) =
            Tuple.first (gotSongActions ()) |> receive songParts
    in
    List.foldl
        (\{ id, parts } ( sofar, log ) ->
            Syncthing.partsJoined 3000 id (Ok (LargeData.set (text "abcdef"))) sofar
                |> Tuple.mapSecond
                    (\more ->
                        log
                            ++ (if List.map .sha256 parts == [ sha256 "abc", sha256 "def" ] then
                                    [ "joined " ++ String.join " " (List.map .name parts) ]

                                else
                                    [ "joined the wrong parts" ]
                               )
                            ++ List.map describeAction more
                    )
        )
        ( model, [] )
        (joins actions)


{-| A worker has read the song, and Music has it.
-}
songGiven : () -> Syncthing.Model
songGiven () =
    let
        song : Syncthing.Model
        song =
            Tuple.first (gotSong ())
    in
    List.foldl (\number sofar -> (Syncthing.fileRead 4000 number (Ok ()) sofar).model) song (SeqDict.keys song.reading)


songParts : List Syncthing.Protocol.Received
songParts =
    [ cameBlock 4 "part-0" 3, cameBlock 3 "part-1" 3 ]


describeAction : Syncthing.Action -> String
describeAction action =
    case action of
        Syncthing.Do (Effect.TlsClose _) ->
            "close"

        Syncthing.Do (Effect.TlsSend _) ->
            "send"

        Syncthing.Do _ ->
            "effect"

        Syncthing.ReadFile _ _ bytes ->
            "read file " ++ (Effect.bodyToString bytes |> Maybe.withDefault "?")

        Syncthing.PictureArrived file _ ->
            "picture " ++ file.path

        Syncthing.Gone _ file ->
            "gone " ++ file.path

        Syncthing.ReadList _ _ ->
            "read"

        Syncthing.OpenText file _ ->
            "open " ++ file.path

        Syncthing.FolderGone addresses ->
            "folder gone " ++ String.join " " (SeqSet.toList addresses)

        Syncthing.OpenFile _ file ->
            "show " ++ file.path

        Syncthing.OpenMidi file _ ->
            "midi " ++ file.path


{-| The messages an action sends, as the other device reads them.
-}
sentMessages : Syncthing.Action -> List String
sentMessages action =
    case action of
        Syncthing.Do (Effect.TlsSend { data }) ->
            sentIn 10 data

        _ ->
            []


{-| Each is its header's length and header, which is only its type, and its body's length and body.
-}
sentIn : Int -> Bytes -> List String
sentIn most bytes =
    let
        one : Bytes.Decode.Decoder ( List String, Bytes )
        one =
            Bytes.Decode.unsignedInt16 Bytes.BE
                |> Bytes.Decode.andThen
                    (\headerWidth ->
                        Bytes.Decode.bytes headerWidth
                            |> Bytes.Decode.andThen
                                (\header ->
                                    Bytes.Decode.unsignedInt32 Bytes.BE
                                        |> Bytes.Decode.andThen
                                            (\width ->
                                                Bytes.Decode.map2 (\_ rest -> ( describe header, rest ))
                                                    (Bytes.Decode.bytes width)
                                                    (Bytes.Decode.bytes (Bytes.width bytes - 6 - headerWidth - width))
                                            )
                                )
                    )
    in
    if most <= 0 || Bytes.width bytes == 0 then
        []

    else
        case Bytes.Decode.decode one bytes of
            Just ( found, rest ) ->
                found ++ sentIn (most - 1) rest

            Nothing ->
                [ "broken" ]


describe : Bytes -> List String
describe header =
    case Syncthing.Protobuf.decode header |> Maybe.map (Syncthing.Protobuf.getInt 1) of
        Just 0 ->
            [ "config" ]

        Just 1 ->
            [ "index" ]

        Just 2 ->
            [ "update" ]

        Just 3 ->
            [ "asked" ]

        Just _ ->
            [ "other" ]

        Nothing ->
            [ "broken" ]
