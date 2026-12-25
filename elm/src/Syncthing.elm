module Syncthing exposing
    ( Action(..)
    , Address
    , Connection
    , Device
    , Download
    , Entry
    , File
    , FileState(..)
    , Folder
    , Identity
    , Kind(..)
    , Link(..)
    , Model
    , Nearby
    , Opening
    , OutMsg(..)
    , audio
    , certificateMade
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , pictureRejected
    , rejected
    , textFiles
    , textInputStyle
    , tick
    , tlsClosed
    , tlsData
    , tlsPeerOpened
    , udpPacket
    , view
    , windowSizes
    )

{-| The Syncthing app: gets files from the folders that your other devices share with Syncthing
(<https://syncthing.net>), and gives them to the apps that can use them, as Elm OS has no files of
its own: songs to Music, videos and pictures to the Media viewer, games to the Game Boy, and text to the
Text editor when you ask. Main does the giving (`Action`).

It is a Syncthing device like the others, with its own id, that only receives: the messages in
Syncthing/Protocol.elm can't say that a file changed or was deleted here, and the other devices
are told that it has no files. So whatever goes wrong here, nothing happens to theirs.

It connects to the others and not the other way round, to the address that a device announces on
the local network or to one typed in. A device has to be told to share a folder with this one, in
Syncthing there, as with any new device.

What it fetches is only what some app can use, so a folder can hold anything. A block's hash is
sent along with the request for it, and the other device checks that before it answers, so it
isn't worked out again here.

-}

import App
import AudioFile
import Bytes exposing (Bytes)
import Bytes.Encode
import Color
import Coord exposing (Coord)
import Effect exposing (Effect)
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import SeqDict exposing (SeqDict)
import Syncthing.DeviceId
import Syncthing.FolderId
import Syncthing.Protobuf
import Syncthing.Protocol
import Syncthing.Types
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units


{-| What the app remembers, also after a restart. Devices are by their id, and folders by theirs.
-}
type alias Model =
    { -- What makes this computer the device it is. Made when the app is first opened, and
      -- nothing happens before it is there.
      identity : Maybe Identity
    , devices : SeqDict Syncthing.DeviceId.DeviceId Device
    , folders : SeqDict Syncthing.FolderId.FolderId Folder
    , -- Devices heard on the local network.
      nearby : SeqDict Syncthing.DeviceId.DeviceId Nearby
    , address : String
    , -- A connection to the address typed: which device is there isn't known yet.
      trying : Maybe Opening
    , download : Maybe Download
    , -- How many connections and requests have been made, for their ids.
      count : Int
    , -- When the last tick was (ms).
      tickedAt : Int
    , -- The disk is nearly full: nothing is fetched.
      diskLow : Bool
    , -- The folder whose files are listed.
      listed : Maybe Syncthing.FolderId.FolderId
    , error : String
    }


type alias Identity =
    { certificate : Bytes, key : Bytes, id : Syncthing.DeviceId.DeviceId }


type alias Address =
    { host : String, portNumber : Int }


type alias Nearby =
    { address : Address, heardAt : Int }


type alias Opening =
    { connection : Effect.TlsId, address : Address, since : Int }


type alias Device =
    { -- What it calls itself, or "" before it said.
      name : String
    , address : Address
    , link : Link
    , -- Not connected to before this (ms).
      retryAt : Int
    , -- Why it isn't connected.
      problem : String
    , -- It has said yes to this device before.
      known : Bool
    , -- The folders it shares with this device, with what it calls them.
      offers : SeqDict Syncthing.FolderId.FolderId String
    }


type Link
    = NotConnected
    | Connecting Opening
    | Connected Connection


type alias Connection =
    { id : Effect.TlsId
    , incoming : Syncthing.Protocol.Incoming
    , -- It has said which folders it shares, so it knows this device.
      accepted : Bool
    , heardAt : Int
    , sentAt : Int
    }


type alias Folder =
    { label : String
    , -- By their paths. Deleted ones too, so that a device that hasn't heard of that yet
      -- doesn't bring them back.
      files : SeqDict String Entry
    , -- How far in a device's list of files this is, and the list's id.
      progress : SeqDict Syncthing.DeviceId.DeviceId { indexId : Syncthing.Protobuf.Long, sequence : Int }
    }


type alias Entry =
    { version : Syncthing.Protocol.Version
    , modified : Int
    , size : Int
    , blocks : List Syncthing.Protocol.Block
    , -- The devices that have this version.
      sources : List Syncthing.DeviceId.DeviceId
    , state : FileState
    }


type FileState
    = Deleted
    | -- Not fetched, and why.
      Skipped String
    | Waiting
    | Failed String
    | -- With the file, if it stays here until it is opened.
      Synced (Maybe (LargeData Bytes))


{-| What a file is, from its name: which app gets it.
-}
type Kind
    = Song
    | Video
    | Picture
    | Game
    | Text


{-| The file being fetched: one at a time, a few blocks of it at once. `pending` is where the
blocks asked for start, by the request's id.
-}
type alias Download =
    { folder : Syncthing.FolderId.FolderId
    , path : String
    , device : Syncthing.DeviceId.DeviceId
    , version : Syncthing.Protocol.Version
    , left : List Syncthing.Protocol.Block
    , pending : SeqDict Syncthing.Protocol.RequestId Syncthing.Protocol.Block
    , got : SeqDict Int (LargeData Bytes)
    }


{-| `address` tells it apart from every other file.
-}
type alias File =
    { folder : Syncthing.FolderId.FolderId, path : String, address : String, name : String }


{-| What Main does for the app.
-}
type Action
    = Do Effect
    | -- A file came, or a newer version of one that came before.
      Arrived Kind File (LargeData Bytes)
    | -- A file that came was deleted on the other devices.
      Gone Kind File
    | -- Show this text in the Text editor.
      OpenText File (LargeData Bytes)


type OutMsg
    = NoOutMsg
    | Actions (List Action)


init : Model
init =
    { identity = Nothing
    , devices = SeqDict.empty
    , folders = SeqDict.empty
    , nearby = SeqDict.empty
    , address = ""
    , trying = Nothing
    , download = Nothing
    , count = 0
    , tickedAt = 0
    , diskLow = False
    , listed = Nothing
    , error = ""
    }



-- FILES


kindOf : String -> Maybe Kind
kindOf path =
    let
        lower : String
        lower =
            String.toLower path

        is : List String -> Bool
        is endings =
            List.any (\ending -> String.endsWith ending lower) endings
    in
    if String.startsWith "." (fileName path) then
        Nothing

    else if is AudioFile.fileEndings then
        Just Song

    else if is [ ".mp4", ".m4v", ".mov" ] then
        Just Video

    else if is [ ".jpg", ".jpeg", ".png" ] then
        Just Picture

    else if is [ ".gb" ] then
        Just Game

    else if is [ ".txt", ".md", ".csv", ".json", ".log", ".elm" ] then
        Just Text

    else
        Nothing


{-| Bigger files aren't fetched: a file is put together in memory.
-}
maxSize : Kind -> Int
maxSize kind =
    case kind of
        Song ->
            64 * mebibyte

        Video ->
            256 * mebibyte

        Picture ->
            64 * mebibyte

        Game ->
            8 * mebibyte

        Text ->
            mebibyte


mebibyte : Int
mebibyte =
    1024 * 1024


fileName : String -> String
fileName path =
    String.split "/" path |> List.reverse |> List.head |> Maybe.withDefault path


{-| The text files that have come and wait here to be opened, with their contents, newest first.
-}
textFiles : Model -> List { file : File, size : Int, bytes : LargeData Bytes }
textFiles model =
    SeqDict.toList model.folders
        |> List.concatMap
            (\( folderId, folder ) ->
                SeqDict.toList folder.files
                    |> List.filterMap
                        (\( path, entry ) ->
                            case entry.state of
                                Synced (Just bytes) ->
                                    Just ( entry.modified, { file = fileOf folderId path, size = entry.size, bytes = bytes } )

                                Synced Nothing ->
                                    Nothing

                                Deleted ->
                                    Nothing

                                Skipped _ ->
                                    Nothing

                                Waiting ->
                                    Nothing

                                Failed _ ->
                                    Nothing
                        )
            )
        |> List.sortBy (\( modified, _ ) -> -modified)
        |> List.map Tuple.second


fileOf : Syncthing.FolderId.FolderId -> String -> File
fileOf folder path =
    { folder = folder, path = path, address = "syncthing/" ++ Syncthing.FolderId.toString folder ++ "/" ++ path, name = fileName path }


type Order
    = Same
    | Newer
    | Older
    | -- Changed on two devices that didn't know of each other's change.
      Conflicting


compareVersions : Syncthing.Protocol.Version -> Syncthing.Protocol.Version -> Order
compareVersions a b =
    let
        -- Whether x has counted as far as y for every device in y.
        covers : Syncthing.Protocol.Version -> Syncthing.Protocol.Version -> Bool
        covers x y =
            List.all (\( device, value ) -> value == 0 || List.any (\( other, reached ) -> other == device && reached >= value) x) y
    in
    if covers a b then
        if covers b a then
            Same

        else
            Newer

    else if covers b a then
        Older

    else
        Conflicting


{-| What a device says about one file.
-}
gotFile : Syncthing.FolderId.FolderId -> Syncthing.DeviceId.DeviceId -> Syncthing.Protocol.FileInfo -> SeqDict String Entry -> ( SeqDict String Entry, List Action )
gotFile folderId device info files =
    let
        known : Maybe Entry
        known =
            SeqDict.get info.path files

        replace : ( SeqDict String Entry, List Action )
        replace =
            replaceEntry folderId device info known files
    in
    if info.invalid then
        ( SeqDict.updateIfExists info.path (withoutSource device) files, [] )

    else
        case known of
            Just entry ->
                case compareVersions info.version entry.version of
                    Same ->
                        ( SeqDict.insert info.path { entry | sources = device :: List.filter ((/=) device) entry.sources } files, [] )

                    Newer ->
                        replace

                    Older ->
                        ( SeqDict.insert info.path (withoutSource device entry) files, [] )

                    Conflicting ->
                        -- The devices settle on one of them themselves. Until then, the last changed.
                        if info.modified > entry.modified then
                            replace

                        else
                            ( SeqDict.insert info.path (withoutSource device entry) files, [] )

            Nothing ->
                if info.isFile then
                    replace

                else
                    ( files, [] )


withoutSource : Syncthing.DeviceId.DeviceId -> Entry -> Entry
withoutSource device entry =
    { entry | sources = List.filter ((/=) device) entry.sources }


replaceEntry : Syncthing.FolderId.FolderId -> Syncthing.DeviceId.DeviceId -> Syncthing.Protocol.FileInfo -> Maybe Entry -> SeqDict String Entry -> ( SeqDict String Entry, List Action )
replaceEntry folderId device info known files =
    let
        insert : FileState -> SeqDict String Entry
        insert state =
            SeqDict.insert info.path
                { version = info.version
                , modified = info.modified
                , size = info.size
                , blocks =
                    if fetchable state then
                        info.blocks

                    else
                        []
                , sources = [ device ]
                , state = state
                }
                files

        synced : Maybe FileState
        synced =
            Maybe.map .state known |> Maybe.andThen onlySynced

        -- What the file's app has isn't what the other devices have any more.
        gone : List Action
        gone =
            case ( synced, kindOf info.path ) of
                ( Just _, Just kind ) ->
                    [ Gone kind (fileOf folderId info.path) ]

                _ ->
                    []
    in
    if info.deleted || not info.isFile then
        ( insert Deleted, gone )

    else
        case kindOf info.path of
            Just kind ->
                if info.size > maxSize kind then
                    ( insert (Skipped "Too big"), gone )

                else if info.size == 0 then
                    ( insert (Skipped "Empty"), gone )

                else
                    case synced of
                        Just state ->
                            if Maybe.map (\file -> List.map .hash file.blocks) known == Just (List.map .hash info.blocks) then
                                -- Only something like its time changed.
                                ( insert state, [] )

                            else
                                ( insert Waiting, gone )

                        Nothing ->
                            ( insert Waiting, [] )

            Nothing ->
                ( insert (Skipped "No app opens it"), [] )


onlySynced : FileState -> Maybe FileState
onlySynced state =
    case state of
        Synced _ ->
            Just state

        Deleted ->
            Nothing

        Skipped _ ->
            Nothing

        Waiting ->
            Nothing

        Failed _ ->
            Nothing


{-| Whether a file in this state has been fetched, or may still be.
-}
fetchable : FileState -> Bool
fetchable state =
    case state of
        Deleted ->
            False

        Skipped _ ->
            False

        Waiting ->
            True

        Failed _ ->
            True

        Synced _ ->
            True


setState : Syncthing.FolderId.FolderId -> String -> FileState -> Model -> Model
setState folderId path state model =
    updateFolder folderId
        (\folder -> { folder | files = SeqDict.updateIfExists path (\entry -> { entry | state = state }) folder.files })
        model


updateFolder : Syncthing.FolderId.FolderId -> (Folder -> Folder) -> Model -> Model
updateFolder folderId change model =
    { model | folders = SeqDict.updateIfExists folderId change model.folders }


updateDevice : Syncthing.DeviceId.DeviceId -> (Device -> Device) -> Model -> Model
updateDevice deviceId change model =
    { model | devices = SeqDict.updateIfExists deviceId change model.devices }


{-| Like `rejected`, for a picture, which took a while to find out: by its file's `address`.
-}
pictureRejected : String -> String -> Model -> Model
pictureRejected address reason model =
    if String.startsWith "syncthing/" address then
        { model
            | folders =
                SeqDict.map
                    (\folderId folder ->
                        { folder
                            | files =
                                SeqDict.map
                                    (\path entry ->
                                        if (fileOf folderId path).address == address then
                                            { entry | state = Skipped reason }

                                        else
                                            entry
                                    )
                                    folder.files
                        }
                    )
                    model.folders
        }

    else
        model


{-| Main couldn't use a file that `Arrived`, and why.
-}
rejected : File -> String -> Model -> Model
rejected file reason model =
    setState file.folder file.path (Skipped reason) model



-- FETCHING


{-| How many blocks are asked for at once, and how many bytes: at least one block, however big.
-}
maxPending : { blocks : Int, bytes : Int }
maxPending =
    { blocks = 8, bytes = 2 * mebibyte }


accepts : Syncthing.DeviceId.DeviceId -> Model -> Maybe Connection
accepts deviceId model =
    case SeqDict.get deviceId model.devices |> Maybe.map .link of
        Just (Connected connection) ->
            if connection.accepted then
                Just connection

            else
                Nothing

        Just (Connecting _) ->
            Nothing

        Just NotConnected ->
            Nothing

        Nothing ->
            Nothing


{-| Asks for more of the file being fetched, or starts on the next one.
-}
fetch : Int -> Model -> ( Model, List Action )
fetch now model =
    case model.download of
        Just download ->
            case accepts download.device model of
                Just connection ->
                    ask now connection download model

                Nothing ->
                    startNext now { model | download = Nothing }

        Nothing ->
            startNext now model


startNext : Int -> Model -> ( Model, List Action )
startNext now model =
    if model.diskLow then
        ( model, [] )

    else
        case firstJust (nextInFolder model) (SeqDict.toList model.folders) of
            Just ( connection, download ) ->
                ask now connection download { model | download = Just download }

            Nothing ->
                ( model, [] )


nextInFolder : Model -> ( Syncthing.FolderId.FolderId, Folder ) -> Maybe ( Connection, Download )
nextInFolder model ( folderId, folder ) =
    firstJust
        (\( path, entry ) ->
            if entry.state == Waiting then
                firstJust
                    (\device ->
                        accepts device model
                            |> Maybe.map
                                (\connection ->
                                    ( connection
                                    , { folder = folderId
                                      , path = path
                                      , device = device
                                      , version = entry.version
                                      , left = entry.blocks
                                      , pending = SeqDict.empty
                                      , got = SeqDict.empty
                                      }
                                    )
                                )
                    )
                    entry.sources

            else
                Nothing
        )
        (SeqDict.toList folder.files)


firstJust : (a -> Maybe b) -> List a -> Maybe b
firstJust convert list =
    case list of
        first :: rest ->
            case convert first of
                Just found ->
                    Just found

                Nothing ->
                    firstJust convert rest

        [] ->
            Nothing


ask : Int -> Connection -> Download -> Model -> ( Model, List Action )
ask now connection download model =
    case download.left of
        block :: rest ->
            let
                pendingBytes : Int
                pendingBytes =
                    SeqDict.values download.pending |> List.map .size |> List.sum

                requestId : Syncthing.Protocol.RequestId
                requestId =
                    Syncthing.Protocol.RequestId model.count
            in
            if
                SeqDict.isEmpty download.pending
                    || (SeqDict.size download.pending < maxPending.blocks && pendingBytes + block.size <= maxPending.bytes)
            then
                let
                    ( model2, sent ) =
                        send now
                            download.device
                            connection
                            (Syncthing.Protocol.request { id = requestId, folder = download.folder, path = download.path, block = block })
                            { model | count = model.count + 1 }

                    ( model3, more ) =
                        ask now connection { download | left = rest, pending = SeqDict.insert requestId block download.pending } model2
                in
                ( model3, sent ++ more )

            else
                ( { model | download = Just download }, [] )

        [] ->
            ( { model | download = Just download }, [] )


gotBlock : Int -> Syncthing.Protocol.RequestId -> Result String Bytes -> Model -> ( Model, List Action )
gotBlock now requestId result model =
    case model.download of
        Just download ->
            case ( SeqDict.get requestId download.pending, result ) of
                ( Just block, Ok bytes ) ->
                    if Bytes.width bytes == block.size then
                        let
                            download2 : Download
                            download2 =
                                { download
                                    | pending = SeqDict.remove requestId download.pending
                                    , got = SeqDict.insert block.offset (LargeData.set bytes) download.got
                                }
                        in
                        if List.isEmpty download2.left && SeqDict.isEmpty download2.pending then
                            finish now download2 model

                        else
                            fetch now { model | download = Just download2 }

                    else
                        giveUp now "The other device sent the wrong part" download model

                ( Just _, Err reason ) ->
                    giveUp now reason download model

                ( Nothing, _ ) ->
                    -- From a file given up on.
                    ( model, [] )

        Nothing ->
            ( model, [] )


giveUp : Int -> String -> Download -> Model -> ( Model, List Action )
giveUp now reason download model =
    startNext now (setState download.folder download.path (Failed reason) { model | download = Nothing })


finish : Int -> Download -> Model -> ( Model, List Action )
finish now download model =
    let
        file : LargeData Bytes
        file =
            SeqDict.toList download.got
                |> List.sortBy Tuple.first
                |> List.map (\( _, part ) -> Bytes.Encode.bytes (LargeData.get part))
                |> Bytes.Encode.sequence
                |> Bytes.Encode.encode
                |> LargeData.set

        idle : Model
        idle =
            { model | download = Nothing }

        ( model2, actions ) =
            case kindOf download.path of
                Just kind ->
                    ( setState download.folder
                        download.path
                        (Synced
                            (if kind == Text then
                                Just file

                             else
                                Nothing
                            )
                        )
                        idle
                    , [ Arrived kind (fileOf download.folder download.path) file ]
                    )

                Nothing ->
                    ( idle, [] )

        ( model3, more ) =
            startNext now model2
    in
    ( model3, actions ++ more )


{-| Drops the file being fetched if it changed, was deleted, or its folder isn't synced any more.
-}
dropStale : Model -> Model
dropStale model =
    case model.download of
        Just download ->
            case SeqDict.get download.folder model.folders |> Maybe.andThen (\folder -> SeqDict.get download.path folder.files) of
                Just entry ->
                    if entry.version == download.version && entry.state == Waiting then
                        model

                    else
                        { model | download = Nothing }

                Nothing ->
                    { model | download = Nothing }

        Nothing ->
            model



-- CONNECTIONS


{-| How long until a device that couldn't be connected to is tried again. A device that doesn't
know this one yet hangs up too, until its user says yes there.
-}
retryMs : Int
retryMs =
    15000


{-| How long until a connection closed on purpose is opened again: the other device refuses it
while it still has the old one.
-}
reconnectMs : Int
reconnectMs =
    3000


{-| A device sends something at least every 90 seconds. One that hasn't for this long is gone.
-}
silenceMs : Int
silenceMs =
    200000


{-| Pinged when nothing was sent for this long. If the computer restarted since, the host says
that the connection isn't open.
-}
pingMs : Int
pingMs =
    45000


{-| Ticks come every second. After a gap this long the computer slept or was off, and so the
connections are gone.
-}
gapMs : Int
gapMs =
    10000


{-| Devices nearby are listed this long after they were last heard.
-}
nearbyMs : Int
nearbyMs =
    100000


send : Int -> Syncthing.DeviceId.DeviceId -> Connection -> Bytes -> Model -> ( Model, List Action )
send now deviceId connection data model =
    ( updateDevice deviceId
        (\device ->
            case device.link of
                Connected current ->
                    { device | link = Connected { current | sentAt = now } }

                Connecting _ ->
                    device

                NotConnected ->
                    device
        )
        model
    , [ Do (Effect.TlsSend { id = connection.id, data = data }) ]
    )


open : Int -> Identity -> Address -> Model -> ( Opening, Model, Action )
open now identity address model =
    let
        connection : Effect.TlsId
        connection =
            Effect.TlsId ("syncthing-" ++ String.fromInt model.count)
    in
    ( { connection = connection, address = address, since = now }
    , { model | count = model.count + 1 }
    , Do
        (Effect.TlsOpenPeer
            { id = connection
            , host = address.host
            , portNumber = address.portNumber
            , certificate = identity.certificate
            , key = identity.key
            , protocol = "bep/1.0"
            }
        )
    )


connectionId : Device -> Maybe Effect.TlsId
connectionId device =
    case device.link of
        NotConnected ->
            Nothing

        Connecting opening ->
            Just opening.connection

        Connected connection ->
            Just connection.id


{-| Closes the connection to a device, to be opened again at `retryAt`.
-}
disconnect : { retryAt : Int, problem : String } -> Syncthing.DeviceId.DeviceId -> Model -> ( Model, List Action )
disconnect { retryAt, problem } deviceId model =
    ( updateDevice deviceId (\device -> { device | link = NotConnected, retryAt = retryAt, problem = problem }) (dropDownload deviceId model)
    , case SeqDict.get deviceId model.devices |> Maybe.map .link of
        Just (Connected connection) ->
            [ Do (Effect.TlsSend { id = connection.id, data = Syncthing.Protocol.close "Reconnecting" })
            , Do (Effect.TlsClose connection.id)
            ]

        Just (Connecting opening) ->
            [ Do (Effect.TlsClose opening.connection) ]

        Just NotConnected ->
            []

        Nothing ->
            []
    )


{-| The file being fetched from this device has to start again.
-}
dropDownload : Syncthing.DeviceId.DeviceId -> Model -> Model
dropDownload deviceId model =
    if Maybe.map .device model.download == Just deviceId then
        { model | download = Nothing }

    else
        model


{-| Does this for every device.
-}
forDevices : (Syncthing.DeviceId.DeviceId -> Model -> ( Model, List Action )) -> Model -> ( Model, List Action )
forDevices change model =
    List.foldl
        (\deviceId ( sofar, actions ) ->
            let
                ( next, more ) =
                    change deviceId sofar
            in
            ( next, actions ++ more )
        )
        ( model, [] )
        (SeqDict.keys model.devices)


{-| The other devices only hear which folders this one syncs when a connection opens.
-}
reconnect : Model -> ( Model, List Action )
reconnect model =
    forDevices (disconnect { retryAt = model.tickedAt + reconnectMs, problem = "" }) model


{-| Once a second.
-}
tick : { diskLow : Bool } -> Int -> Model -> ( Model, List Action )
tick { diskLow } now model =
    case model.identity of
        Just identity ->
            let
                afterGap : Bool
                afterGap =
                    abs (now - model.tickedAt) > gapMs

                ticked : Model
                ticked =
                    { model
                        | tickedAt = now
                        , diskLow = diskLow
                        , nearby = SeqDict.filter (\_ nearby -> now - nearby.heardAt < nearbyMs) model.nearby
                        , trying =
                            case model.trying of
                                Just opening ->
                                    if afterGap || now - opening.since > 40000 then
                                        Nothing

                                    else
                                        model.trying

                                Nothing ->
                                    Nothing
                    }

                ( reset, closes ) =
                    if afterGap then
                        reconnect ticked

                    else
                        ( ticked, [] )

                ( model2, actions ) =
                    forDevices (tickDevice now identity) reset

                ( model3, requests ) =
                    fetch now model2
            in
            ( model3
            , closes
                ++ (if afterGap then
                        [ Do (Effect.UdpListen Syncthing.Protocol.discoveryPort) ]

                    else
                        []
                   )
                ++ actions
                ++ requests
            )

        Nothing ->
            ( model, [] )


tickDevice : Int -> Identity -> Syncthing.DeviceId.DeviceId -> Model -> ( Model, List Action )
tickDevice now identity deviceId model =
    case SeqDict.get deviceId model.devices of
        Just device ->
            case device.link of
                NotConnected ->
                    if now >= device.retryAt then
                        let
                            address : Address
                            address =
                                SeqDict.get deviceId model.nearby |> Maybe.map .address |> Maybe.withDefault device.address

                            ( opening, model2, action ) =
                                open now identity address model
                        in
                        ( updateDevice deviceId (\_ -> { device | link = Connecting opening, address = address }) model2, [ action ] )

                    else
                        ( model, [] )

                Connecting opening ->
                    if now - opening.since > 40000 then
                        disconnect { retryAt = now + retryMs, problem = "It doesn't answer" } deviceId model

                    else
                        ( model, [] )

                Connected connection ->
                    if now - connection.heardAt > silenceMs then
                        disconnect { retryAt = now, problem = "It went silent" } deviceId model

                    else if connection.accepted && now - connection.sentAt > pingMs then
                        send now deviceId connection Syncthing.Protocol.ping model

                    else
                        ( model, [] )

        Nothing ->
            ( model, [] )


certificateMade : { certificate : Bytes, key : Bytes } -> Model -> Model
certificateMade { certificate, key } model =
    case model.identity of
        Just _ ->
            model

        Nothing ->
            { model | identity = Just { certificate = certificate, key = key, id = Syncthing.DeviceId.fromCertificate certificate } }


{-| A packet from the local network, which could be from anyone: it only says where a device may
be, and `tlsPeerOpened` checks who is there.
-}
udpPacket : Int -> { portNumber : Int, from : String, data : Bytes } -> Model -> Model
udpPacket now { portNumber, from, data } model =
    if portNumber == Syncthing.Protocol.discoveryPort then
        case Syncthing.Protocol.announcement data of
            Just announced ->
                if
                    (Maybe.map .id model.identity /= Just announced.id)
                        && (SeqDict.member announced.id model.nearby || SeqDict.size model.nearby < 50)
                then
                    { model
                        | nearby =
                            SeqDict.insert announced.id
                                { address = { host = from, portNumber = announced.portNumber }, heardAt = now }
                                model.nearby
                    }

                else
                    model

            Nothing ->
                model

    else
        model


{-| Which device a connection is to.
-}
deviceOf : Effect.TlsId -> Model -> Maybe ( Syncthing.DeviceId.DeviceId, Device )
deviceOf connection model =
    SeqDict.toList model.devices |> List.filter (\( _, device ) -> connectionId device == Just connection) |> List.head


deviceName : String
deviceName =
    "Elm OS"


{-| A connection is open, to the device with this certificate.
-}
tlsPeerOpened : Int -> Effect.TlsId -> Bytes -> Model -> ( Model, List Action )
tlsPeerOpened now connection certificate model =
    let
        found : Syncthing.DeviceId.DeviceId
        found =
            Syncthing.DeviceId.fromCertificate certificate

        connected : Device -> Model -> ( Model, List Action )
        connected device model2 =
            ( { model2
                | devices =
                    SeqDict.insert found
                        { device
                            | link =
                                Connected
                                    { id = connection
                                    , incoming = Syncthing.Protocol.incoming
                                    , accepted = False
                                    , heardAt = now
                                    , sentAt = now
                                    }
                        }
                        model2.devices
              }
            , [ Do (Effect.TlsSend { id = connection, data = Syncthing.Protocol.hello deviceName }) ]
            )
    in
    case deviceOf connection model of
        Just ( expected, device ) ->
            if expected == found then
                connected device model

            else
                disconnect { retryAt = now + retryMs, problem = "Another device is at its address" } expected model

        Nothing ->
            case model.trying of
                Just opening ->
                    if opening.connection == connection then
                        if SeqDict.member found model.devices || Maybe.map .id model.identity == Just found then
                            ( { model | trying = Nothing, error = "That device is in the list already." }, [ Do (Effect.TlsClose connection) ] )

                        else
                            connected (newDevice opening.address) { model | trying = Nothing, address = "" }

                    else
                        ( model, [ Do (Effect.TlsClose connection) ] )

                Nothing ->
                    ( model, [ Do (Effect.TlsClose connection) ] )


newDevice : Address -> Device
newDevice address =
    { name = "", address = address, link = NotConnected, retryAt = 0, problem = "", known = False, offers = SeqDict.empty }


tlsClosed : Int -> Effect.TlsId -> String -> Model -> Model
tlsClosed now connection reason model =
    case deviceOf connection model of
        Just ( deviceId, device ) ->
            updateDevice deviceId
                (\_ ->
                    { device
                        | link = NotConnected
                        , retryAt =
                            now
                                + (if device.known then
                                    reconnectMs

                                   else
                                    retryMs
                                  )
                        , problem =
                            case device.link of
                                Connected _ ->
                                    if device.known then
                                        "It hung up, trying again"

                                    else
                                        notAccepted

                                Connecting _ ->
                                    "Couldn't connect: " ++ reason

                                NotConnected ->
                                    device.problem
                    }
                )
                (dropDownload deviceId model)

        Nothing ->
            case model.trying of
                Just opening ->
                    if opening.connection == connection then
                        { model | trying = Nothing, error = "Couldn't connect: " ++ reason }

                    else
                        model

                Nothing ->
                    model


notAccepted : String
notAccepted =
    "Waiting: open Syncthing on it, and add the new device " ++ deviceName


tlsData : Int -> Effect.TlsId -> Bytes -> Model -> ( Model, List Action )
tlsData now connectionName bytes model =
    case deviceOf connectionName model of
        Just ( deviceId, device ) ->
            case device.link of
                Connected connection ->
                    case Syncthing.Protocol.fed bytes connection.incoming of
                        Ok { left, hello, messages } ->
                            let
                                heard : Connection
                                heard =
                                    { connection | incoming = left, heardAt = now }

                                model2 : Model
                                model2 =
                                    updateDevice deviceId (\_ -> { device | link = Connected heard }) model

                                ( model3, greeting ) =
                                    case hello of
                                        Just theirs ->
                                            greeted now deviceId heard theirs model2

                                        Nothing ->
                                            ( model2, [] )
                            in
                            List.foldl
                                (\message ( sofar, actions ) ->
                                    let
                                        ( next, more ) =
                                            gotMessage now deviceId heard message sofar
                                    in
                                    ( next, actions ++ more )
                                )
                                ( model3, greeting )
                                messages

                        Err problem ->
                            disconnect { retryAt = now + 4 * retryMs, problem = "Hung up: " ++ problem } deviceId model

                Connecting _ ->
                    ( model, [] )

                NotConnected ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


{-| Folders this device syncs, that the other one shares with it.
-}
sharedFolders : Syncthing.DeviceId.DeviceId -> Model -> List Syncthing.Protocol.SharedFolder
sharedFolders deviceId model =
    let
        offers : SeqDict Syncthing.FolderId.FolderId String
        offers =
            SeqDict.get deviceId model.devices |> Maybe.map .offers |> Maybe.withDefault SeqDict.empty
    in
    SeqDict.toList model.folders
        |> List.filter (\( folderId, _ ) -> SeqDict.member folderId offers)
        |> List.map
            (\( folderId, folder ) ->
                let
                    progress : { indexId : Syncthing.Protobuf.Long, sequence : Int }
                    progress =
                        SeqDict.get deviceId folder.progress |> Maybe.withDefault { indexId = ( 0, 0 ), sequence = 0 }
                in
                { id = folderId, label = folder.label, indexId = progress.indexId, sequence = progress.sequence }
            )


greeted : Int -> Syncthing.DeviceId.DeviceId -> Connection -> Syncthing.Protocol.Hello -> Model -> ( Model, List Action )
greeted now deviceId connection hello model =
    case model.identity of
        Just identity ->
            let
                folders : List Syncthing.Protocol.SharedFolder
                folders =
                    sharedFolders deviceId model
            in
            Bytes.Encode.encode
                (Bytes.Encode.sequence
                    (Bytes.Encode.bytes (Syncthing.Protocol.clusterConfig { us = identity.id, them = deviceId } folders)
                        :: List.map (\folder -> Bytes.Encode.bytes (Syncthing.Protocol.emptyIndex folder.id)) folders
                    )
                )
                |> (\data -> send now deviceId connection data (updateDevice deviceId (\device -> { device | name = hello.deviceName }) model))

        Nothing ->
            ( model, [] )


gotMessage : Int -> Syncthing.DeviceId.DeviceId -> Connection -> Syncthing.Protocol.Message -> Model -> ( Model, List Action )
gotMessage now deviceId connection message model =
    case message of
        Syncthing.Protocol.ClusterConfig offered ->
            gotOffers now deviceId offered model

        Syncthing.Protocol.Index folderId files ->
            -- All of them: what it had before doesn't count.
            updateFolder folderId
                (\folder ->
                    { folder
                        | files = SeqDict.map (\_ entry -> withoutSource deviceId entry) folder.files
                        , progress = SeqDict.updateIfExists deviceId (\progress -> { progress | sequence = 0 }) folder.progress
                    }
                )
                model
                |> gotFiles now deviceId folderId files

        Syncthing.Protocol.IndexUpdate folderId files ->
            gotFiles now deviceId folderId files model

        Syncthing.Protocol.Response requestId result ->
            gotBlock now requestId result model

        Syncthing.Protocol.Close reason ->
            disconnect { retryAt = now + retryMs, problem = "It hung up: " ++ reason } deviceId model

        Syncthing.Protocol.Asked requestId ->
            send now deviceId connection (Syncthing.Protocol.refuse requestId) model

        Syncthing.Protocol.Other ->
            ( model, [] )


{-| The device knows this one, and says which folders it shares with it.
-}
gotOffers : Int -> Syncthing.DeviceId.DeviceId -> List Syncthing.Protocol.OfferedFolder -> Model -> ( Model, List Action )
gotOffers now deviceId offered model =
    let
        before : List Syncthing.Protocol.SharedFolder
        before =
            sharedFolders deviceId model

        offers : SeqDict Syncthing.FolderId.FolderId String
        offers =
            List.map
                (\folder ->
                    ( folder.id
                    , if folder.label == "" then
                        Syncthing.FolderId.toString folder.id

                      else
                        folder.label
                    )
                )
                offered
                |> SeqDict.fromList

        withOffers : Model
        withOffers =
            updateDevice deviceId
                (\device ->
                    { device
                        | offers = offers
                        , known = True
                        , problem = ""
                        , link =
                            case device.link of
                                Connected connection ->
                                    Connected { connection | accepted = True }

                                Connecting _ ->
                                    device.link

                                NotConnected ->
                                    device.link
                    }
                )
                model

        model2 : Model
        model2 =
            List.foldl
                (\folder sofar ->
                    let
                        indexId : Syncthing.Protobuf.Long
                        indexId =
                            List.filter (\( device, _ ) -> device == deviceId) folder.devices
                                |> List.head
                                |> Maybe.map Tuple.second
                                |> Maybe.withDefault ( 0, 0 )
                    in
                    updateFolder folder.id
                        (\synced ->
                            { synced
                                | progress =
                                    case SeqDict.get deviceId synced.progress of
                                        Just progress ->
                                            if progress.indexId == indexId then
                                                synced.progress

                                            else
                                                SeqDict.insert deviceId { indexId = indexId, sequence = 0 } synced.progress

                                        Nothing ->
                                            SeqDict.insert deviceId { indexId = indexId, sequence = 0 } synced.progress
                                , -- A new connection: what didn't work may now.
                                  files =
                                    SeqDict.map
                                        (\_ entry ->
                                            { entry | state = retried entry.state }
                                        )
                                        synced.files
                            }
                        )
                        sofar
                )
                withOffers
                offered
    in
    if List.map .id (sharedFolders deviceId model2) == List.map .id before then
        fetch now model2

    else
        -- This connection's ClusterConfig, sent before this one came, has the wrong folders.
        disconnect { retryAt = now + reconnectMs, problem = "" } deviceId model2


retried : FileState -> FileState
retried state =
    case state of
        Failed _ ->
            Waiting

        Deleted ->
            state

        Skipped _ ->
            state

        Waiting ->
            state

        Synced _ ->
            state


gotFiles : Int -> Syncthing.DeviceId.DeviceId -> Syncthing.FolderId.FolderId -> List Syncthing.Protocol.FileInfo -> Model -> ( Model, List Action )
gotFiles now deviceId folderId infos model =
    case SeqDict.get folderId model.folders of
        Just folder ->
            let
                ( files, actions ) =
                    List.foldl
                        (\info ( sofar, soon ) ->
                            let
                                ( next, more ) =
                                    gotFile folderId deviceId info sofar
                            in
                            ( next, List.reverse more ++ soon )
                        )
                        ( folder.files, [] )
                        infos

                reached : Int
                reached =
                    List.map .sequence infos |> List.maximum |> Maybe.withDefault 0

                ( model2, requests ) =
                    { model
                        | folders =
                            SeqDict.insert folderId
                                { folder
                                    | files = files
                                    , progress =
                                        SeqDict.updateIfExists deviceId
                                            (\progress -> { progress | sequence = max progress.sequence reached })
                                            folder.progress
                                }
                                model.folders
                    }
                        |> dropStale
                        |> fetch now
            in
            ( model2, List.reverse actions ++ requests )

        Nothing ->
            ( model, [] )



-- EVENTS (see App.Handlers)


{-| The window opened: the first time, this computer gets its id.
-}
onAppOpen : App.Event Syncthing.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model
    , Actions
        (Do (Effect.UdpListen Syncthing.Protocol.discoveryPort)
            :: (case model.identity of
                    Just _ ->
                        []

                    Nothing ->
                        [ Do (Effect.MakeCertificate "syncthing") ]
               )
        )
    )


{-| The window closed: files still come.
-}
onAppClose : App.Event Syncthing.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | error = "" }, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| One of the app's elements was clicked.
-}
onClick : App.Event Syncthing.Types.UiId -> Syncthing.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id model =
    let
        now : Int
        now =
            Maybe.map Time.posixToMillis event.time |> Maybe.withDefault 0
    in
    case id of
        Syncthing.Types.AddressInput ->
            ( model, NoOutMsg )

        Syncthing.Types.Viewport ->
            ( model, NoOutMsg )

        Syncthing.Types.ConnectButton ->
            connectToTyped now model

        Syncthing.Types.NearbyButton deviceId ->
            case SeqDict.get deviceId model.nearby of
                Just nearby ->
                    -- The next tick connects.
                    ( { model | devices = SeqDict.insert deviceId (newDevice nearby.address) model.devices, error = "" }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Syncthing.Types.RemoveDeviceButton deviceId ->
            let
                ( closed, actions ) =
                    disconnect { retryAt = 0, problem = "" } deviceId model
            in
            ( { closed
                | devices = SeqDict.remove deviceId closed.devices
                , folders =
                    SeqDict.map
                        (\_ folder ->
                            { folder
                                | files = SeqDict.map (\_ entry -> withoutSource deviceId entry) folder.files
                                , progress = SeqDict.remove deviceId folder.progress
                            }
                        )
                        closed.folders
              }
            , Actions actions
            )

        Syncthing.Types.SyncButton folderId ->
            { model
                | folders =
                    SeqDict.insert folderId
                        { label = SeqDict.get folderId (offeredFolders model) |> Maybe.withDefault (Syncthing.FolderId.toString folderId)
                        , files = SeqDict.empty
                        , progress = SeqDict.empty
                        }
                        model.folders
                , listed = Just folderId
            }
                |> reconnect
                |> Tuple.mapSecond Actions

        Syncthing.Types.StopButton folderId ->
            { model | folders = SeqDict.remove folderId model.folders }
                |> dropStale
                |> reconnect
                |> Tuple.mapSecond Actions

        Syncthing.Types.FilesButton folderId ->
            ( { model
                | listed =
                    if model.listed == Just folderId then
                        Nothing

                    else
                        Just folderId
              }
            , NoOutMsg
            )

        Syncthing.Types.OpenButton folderId path ->
            case SeqDict.get folderId model.folders |> Maybe.andThen (\folder -> SeqDict.get path folder.files) |> Maybe.map .state of
                Just (Synced (Just text)) ->
                    ( model, Actions [ OpenText (fileOf folderId path) text ] )

                Just (Synced Nothing) ->
                    setState folderId path Waiting model |> fetch now |> Tuple.mapSecond Actions

                Just (Failed _) ->
                    setState folderId path Waiting model |> fetch now |> Tuple.mapSecond Actions

                Just (Skipped _) ->
                    ( model, NoOutMsg )

                Just Waiting ->
                    ( model, NoOutMsg )

                Just Deleted ->
                    ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Syncthing.Types.AppFrame ->
            ( model, NoOutMsg )


connectToTyped : Int -> Model -> ( Model, OutMsg )
connectToTyped now model =
    case ( model.identity, parseAddress model.address, model.trying ) of
        ( Just identity, Just address, Nothing ) ->
            let
                ( opening, model2, action ) =
                    open now identity address model
            in
            ( { model2 | trying = Just opening, error = "" }, Actions [ action ] )

        _ ->
            ( model, NoOutMsg )


{-| An address as typed: a name or IP address, with the port after a colon if it isn't
Syncthing's usual one.
-}
parseAddress : String -> Maybe Address
parseAddress typed =
    case String.trim typed |> String.replace "tcp://" "" |> String.split ":" of
        [ host ] ->
            if host == "" then
                Nothing

            else
                Just { host = host, portNumber = 22000 }

        [ host, portText ] ->
            case String.toInt portText of
                Just portNumber ->
                    if host /= "" && portNumber > 0 && portNumber < 65536 then
                        Just { host = host, portNumber = portNumber }

                    else
                        Nothing

                Nothing ->
                    Nothing

        _ ->
            Nothing


{-| A key was pressed. With `NoOutMsg` it then goes to the text box, if that has the focus.
-}
onKey : App.Event Syncthing.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if press.key == Keyboard.Enter && event.focus == Just Syncthing.Types.AddressInput then
        onClick event Syncthing.Types.ConnectButton model

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Syncthing.Types.UiId -> Syncthing.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The text in the text box changed.
-}
onTextInput : App.Event Syncthing.Types.UiId -> Syncthing.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    if id == Syncthing.Types.AddressInput then
        ( { model | address = text }, NoOutMsg )

    else
        ( model, NoOutMsg )



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.QuarterScreen [ Layout.EighthScreen ]


{-| How the text box looks (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 200, masked = False }


gap : Int
gap =
    6


button : Syncthing.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
button id label =
    Ui.fixed2 (Ui.button { id = UiId.Syncthing id, pad = Ui.padXY 8 2 } (Ui.text label))


dimText : String -> Ui.TargetSize -> Ui.Element id
dimText =
    Ui.colorText2 Color.dimTextColor


view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    App.smallWindow2
        { id = UiId.Syncthing Syncthing.Types.AppFrame, title = "Syncthing" }
        (Ui.columnFromTop
            gap
            [ Ui.viewport2
                (UiId.Syncthing Syncthing.Types.Viewport)
                (Ui.column2 gap (devicesView model ++ foldersView model))
            ]
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


devicesView : Model -> List (Ui.TargetSize -> Ui.Element UiId)
devicesView model =
    let
        unknown : List ( Syncthing.DeviceId.DeviceId, Nearby )
        unknown =
            SeqDict.toList model.nearby |> List.filter (\( deviceId, _ ) -> not (SeqDict.member deviceId model.devices))
    in
    (if model.error == "" then
        []

     else
        [ Ui.colorText2 Color.errorColor model.error ]
    )
        ++ [ \_ -> App.heading "Devices" ]
        ++ List.map deviceRow (SeqDict.toList model.devices)
        ++ List.map nearbyRow unknown
        ++ (if SeqDict.isEmpty model.devices && List.isEmpty unknown then
                [ dimText "Looking for devices with Syncthing on this network. This takes up to a minute." ]

            else
                []
           )
        ++ [ \_ ->
                Ui.row gap
                    [ Ui.textInput
                        { id = UiId.Syncthing Syncthing.Types.AddressInput
                        , style = textInputStyle
                        , isValid = model.address == "" || parseAddress model.address /= Nothing
                        }
                    , Ui.button { id = UiId.Syncthing Syncthing.Types.ConnectButton, pad = Ui.padXY 8 2 }
                        (Ui.text
                            (if model.trying == Nothing then
                                "Connect"

                             else
                                "Connecting..."
                            )
                        )
                    ]
           ]
        ++ (case model.identity of
                Just identity ->
                    [ dimText ("This device's id is " ++ Syncthing.DeviceId.toText identity.id) ]

                Nothing ->
                    []
           )


deviceRow : ( Syncthing.DeviceId.DeviceId, Device ) -> Ui.TargetSize -> Ui.Element UiId
deviceRow ( deviceId, device ) =
    Ui.rowFromRight
        gap
        [ Ui.column2 0
            [ Ui.text2
                (if device.name == "" then
                    Syncthing.DeviceId.short deviceId

                 else
                    device.name ++ " (" ++ Syncthing.DeviceId.short deviceId ++ ")"
                )
            , dimText (deviceStatus device)
            ]
        , button (Syncthing.Types.RemoveDeviceButton deviceId) "Remove"
        ]


deviceStatus : Device -> String
deviceStatus device =
    case device.link of
        Connected { accepted } ->
            if not accepted then
                "Connecting..."

            else if SeqDict.isEmpty device.offers then
                "Connected. It shares no folder with " ++ deviceName ++ " yet: share one in Syncthing on it"

            else
                "Connected"

        Connecting _ ->
            if device.problem == "" then
                "Connecting..."

            else
                device.problem

        NotConnected ->
            if device.problem == "" then
                "Connecting..."

            else
                device.problem


nearbyRow : ( Syncthing.DeviceId.DeviceId, Nearby ) -> Ui.TargetSize -> Ui.Element UiId
nearbyRow ( deviceId, nearby ) =
    Ui.rowFromRight
        gap
        [ Ui.column2 0
            [ Ui.text2 (Syncthing.DeviceId.short deviceId)
            , dimText ("Nearby, at " ++ nearby.address.host)
            ]
        , button (Syncthing.Types.NearbyButton deviceId) "Connect"
        ]


{-| Every folder that some device shares with this one, and what it is called.
-}
offeredFolders : Model -> SeqDict Syncthing.FolderId.FolderId String
offeredFolders model =
    SeqDict.values model.devices |> List.foldl (\device sofar -> SeqDict.union sofar device.offers) SeqDict.empty


foldersView : Model -> List (Ui.TargetSize -> Ui.Element UiId)
foldersView model =
    let
        offered : List ( Syncthing.FolderId.FolderId, String )
        offered =
            SeqDict.toList (offeredFolders model) |> List.filter (\( folderId, _ ) -> not (SeqDict.member folderId model.folders))
    in
    if SeqDict.isEmpty model.folders && List.isEmpty offered then
        []

    else
        (\_ -> App.heading "Folders")
            :: (if model.diskLow then
                    [ Ui.colorText2 Color.errorColor "The disk is nearly full, so no files are fetched." ]

                else
                    []
               )
            ++ List.concatMap (folderRows model) (SeqDict.toList model.folders)
            ++ List.map
                (\( folderId, label ) ->
                    Ui.rowFromRight gap [ Ui.text2 label, button (Syncthing.Types.SyncButton folderId) "Sync" ]
                )
                offered


folderRows : Model -> ( Syncthing.FolderId.FolderId, Folder ) -> List (Ui.TargetSize -> Ui.Element UiId)
folderRows model ( folderId, folder ) =
    let
        files : List ( String, Entry )
        files =
            SeqDict.toList folder.files |> List.filter (\( _, entry ) -> entry.state /= Deleted) |> List.sortBy Tuple.first

        count : (FileState -> Bool) -> Int
        count matches =
            List.length (List.filter (\( _, entry ) -> matches entry.state) files)

        parts : List String
        parts =
            [ ( count (\state -> onlySynced state /= Nothing), " synced" )
            , ( count ((==) Waiting), " to come" )
            , ( count isFailed, " failed" )
            , ( count isSkipped, " skipped" )
            ]
                |> List.filter (\( number, _ ) -> number > 0)
                |> List.map (\( number, text ) -> String.fromInt number ++ text)
    in
    Ui.rowFromRight
        gap
        [ Ui.column2 0
            [ Ui.text2 folder.label
            , dimText
                (if List.isEmpty parts then
                    "No files yet"

                 else
                    String.join ", " parts
                )
            ]
        , Ui.checkbox { id = UiId.Syncthing (Syncthing.Types.FilesButton folderId), pad = Ui.padXY 8 2, isChecked = model.listed == Just folderId } (Ui.text "Show files") |> Ui.fixed2
        , button (Syncthing.Types.StopButton folderId) "Stop syncing"
        ]
        :: (if model.listed == Just folderId then
                List.map (fileRow model folderId) files

            else
                []
           )


isFailed : FileState -> Bool
isFailed state =
    case state of
        Failed _ ->
            True

        Deleted ->
            False

        Skipped _ ->
            False

        Waiting ->
            False

        Synced _ ->
            False


isSkipped : FileState -> Bool
isSkipped state =
    case state of
        Skipped _ ->
            True

        Deleted ->
            False

        Failed _ ->
            False

        Waiting ->
            False

        Synced _ ->
            False


fileRow : Model -> Syncthing.FolderId.FolderId -> ( String, Entry ) -> Ui.TargetSize -> Ui.Element UiId
fileRow model folderId ( path, entry ) =
    let
        named : String -> Ui.TargetSize -> Ui.Element UiId
        named status =
            Ui.column2 0 [ Ui.text2 path, dimText status ]

        withButton : String -> String -> Ui.TargetSize -> Ui.Element UiId
        withButton status label =
            Ui.rowFromRight gap [ named status, button (Syncthing.Types.OpenButton folderId path) label ]
    in
    case entry.state of
        Synced (Just _) ->
            withButton (size entry.size) "Open"

        Synced Nothing ->
            withButton ("In " ++ (kindOf path |> Maybe.map appOf |> Maybe.withDefault "no app")) "Get again"

        Failed reason ->
            withButton ("Not synced: " ++ reason) "Try again"

        Skipped reason ->
            named ("Skipped: " ++ reason)

        Waiting ->
            named (waitingText model folderId path entry)

        Deleted ->
            named "Deleted"


waitingText : Model -> Syncthing.FolderId.FolderId -> String -> Entry -> String
waitingText model folderId path entry =
    case model.download of
        Just download ->
            if download.folder == folderId && download.path == path then
                let
                    left : Int
                    left =
                        List.map .size (download.left ++ SeqDict.values download.pending) |> List.sum
                in
                size (entry.size - left) ++ " of " ++ size entry.size

            else
                "Waiting, " ++ size entry.size

        Nothing ->
            if List.isEmpty entry.sources then
                "Waiting for a device that has it"

            else
                "Waiting, " ++ size entry.size


{-| The app that gets files of this kind, by its name.
-}
appOf : Kind -> String
appOf kind =
    case kind of
        Song ->
            "Music"

        Video ->
            "Media viewer"

        Picture ->
            "Media viewer"

        Game ->
            "Game Boy"

        Text ->
            "Text editor"


size : Int -> String
size bytes =
    if bytes < 1024 then
        String.fromInt bytes ++ " B"

    else if bytes < mebibyte then
        String.fromInt (bytes // 1024) ++ " KB"

    else
        String.fromFloat (toFloat (round (toFloat bytes / toFloat mebibyte * 10)) / 10) ++ " MB"
