module Syncthing exposing
    ( Action(..)
    , Address
    , Connection
    , Device
    , Download
    , Entry
    , File
    , FileNumber(..)
    , FileState(..)
    , Files
    , Folder
    , Identity
    , JoinId
    , Joining
    , Link(..)
    , ListNumber(..)
    , Listed
    , Model
    , Nearby
    , Opening
    , OutMsg(..)
    , audio
    , certificateMade
    , fileRead
    , fileRemoved
    , init
    , listRead
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , partsJoined
    , peerMessage
    , pictureStudied
    , rejected
    , textFiles
    , textInputStyle
    , tick
    , tlsClosed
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
sent along with the request for it, and the host checks it as it puts the file together from what
came (host/init/src/parts.rs).

A folder can have hundreds of thousands of files, so nothing here may go through all of them often, and
the other device's lists of them are read in a worker (`ReadList`), as are the files (`ReadFile`). Neither the lists nor the files
come faster than they are dealt with: the other device waits (`PeerMessagesDone`), and few files
are fetched while the ones before aren't with their apps yet (`maxUnfinished`).

-}

import App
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
import SeqSet exposing (SeqSet)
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
    , -- Fetched, and being put together by the host.
      joining : SeqDict JoinId Joining
    , -- Put together, and being read by a worker.
      reading : SeqDict FileNumber Joining
    , -- Pictures that the Media viewer is looking at still, by their addresses.
      studying : SeqDict String File
    , -- Files to fetch next.
      next : List ( Syncthing.FolderId.FolderId, String )
    , -- How many connections and requests have been made, for their ids.
      count : Int
    , -- When the last tick was (ms).
      tickedAt : Int
    , -- The disk is nearly full: nothing is fetched.
      diskLow : Bool
    , -- The folder whose files are listed.
      listed : Maybe Listed
    , -- The folder that is to be removed, if the person says yes.
      removing : Maybe Syncthing.FolderId.FolderId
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
    , -- How many of its messages have been dealt with.
      done : Int
    , -- Its lists of files that aren't yet, the first of them being read by a worker.
      lists : List { number : ListNumber, isWhole : Bool, body : LargeData Bytes }
    , -- It has said which folders it shares, so it knows this device.
      accepted : Bool
    , heardAt : Int
    , sentAt : Int
    }


{-| A list of files that a worker is reading.
-}
type ListNumber
    = ListNumber Int


{-| A song, a video or a game that a worker is reading.
-}
type FileNumber
    = FileNumber Int


type alias Folder =
    { label : String
    , -- The other devices are told that this one doesn't sync it, so nothing in it changes here.
      isPaused : Bool
    , files : Files
    , -- How far in a device's list of files this is, and the list's id.
      progress : SeqDict Syncthing.DeviceId.DeviceId { indexId : Syncthing.Protobuf.Long, sequence : Int }
    }


{-| A folder's files that some app opens, by their paths, and apart by their states: how many of each
there are and which come next is asked all the time. Each is in one of these only (`putFile`).
-}
type alias Files =
    { waiting : SeqDict String Entry
    , failed : SeqDict String Entry
    , skipped : SeqDict String Entry
    , -- Synced, and here until they are opened.
      texts : SeqDict String Entry
    , -- Synced, and with their apps.
      given : SeqDict String Entry
    , -- Synced, and then deleted in their apps.
      removed : SeqDict String Entry
    , -- So that a device that hasn't heard of that yet doesn't bring them back.
      deleted : SeqDict String Entry
    }


type alias Entry =
    { version : Syncthing.Protocol.Version
    , modified : Int
    , size : Int
    , -- Nothing if it won't be fetched.
      blocks : Maybe Syncthing.Protocol.Blocks
    , -- The devices that have this version.
      sources : List Syncthing.DeviceId.DeviceId
    , state : FileState
    }


{-| The files of a folder that are listed: the first few whose paths have the text searched for in them.
-}
type alias Listed =
    { folder : Syncthing.FolderId.FolderId, search : String, paths : List String }


type FileState
    = Deleted
    | -- Not fetched, and why.
      Skipped String
    | Waiting
    | Failed String
    | -- With the file, if it stays here until it is opened.
      Synced (Maybe (LargeData Bytes))
    | -- It was synced, and its app doesn't have it any more.
      Removed


{-| The file being fetched: one at a time, a few blocks of it at once. `pending` are the blocks
asked for, by their places in the file (from 0), and `parts` what the host calls those that came.
-}
type alias Download =
    { folder : Syncthing.FolderId.FolderId
    , path : String
    , device : Syncthing.DeviceId.DeviceId
    , version : Syncthing.Protocol.Version
    , size : Int
    , blocks : Syncthing.Protocol.Blocks
    , -- How many blocks were asked for.
      asked : Int
    , pending : SeqDict Syncthing.Protocol.RequestId { index : Int, size : Int }
    , parts : SeqDict Int String
    }


type JoinId
    = JoinId Int


type alias Joining =
    { folder : Syncthing.FolderId.FolderId
    , path : String
    , device : Syncthing.DeviceId.DeviceId
    , version : Syncthing.Protocol.Version
    }


{-| `address` tells it apart from every other file.
-}
type alias File =
    { folder : Syncthing.FolderId.FolderId, path : String, address : String, name : String }


{-| What Main does for the app.
-}
type Action
    = Do Effect
    | -- Have a worker read this list of files, for `listRead`.
      ReadList ListNumber (LargeData Bytes)
    | -- Have a worker read this file, for `fileRead`.
      ReadFile FileNumber Syncthing.Types.Kind (LargeData Bytes)
    | -- A picture came, or a newer version of one that came before.
      PictureArrived File (LargeData Bytes)
    | -- A file that came was deleted on the other devices.
      Gone Syncthing.Types.Kind File
    | -- The files with these addresses were in a folder that was removed.
      FolderGone (SeqSet String)
    | -- Show this file in its app.
      OpenFile Syncthing.Types.Kind File
    | -- Show this text in the Text editor.
      OpenText File (LargeData Bytes)
    | OpenMidi File (LargeData Bytes)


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
    , joining = SeqDict.empty
    , reading = SeqDict.empty
    , studying = SeqDict.empty
    , next = []
    , count = 0
    , tickedAt = 0
    , diskLow = False
    , listed = Nothing
    , removing = Nothing
    , error = ""
    }



-- FILES


{-| Bigger files aren't fetched.
-}
maxSize : Syncthing.Types.Kind -> Int
maxSize kind =
    case kind of
        Syncthing.Types.Song ->
            64 * mebibyte

        Syncthing.Types.Video ->
            256 * mebibyte

        Syncthing.Types.Picture ->
            64 * mebibyte

        Syncthing.Types.Game ->
            8 * mebibyte

        Syncthing.Types.Midi ->
            mebibyte

        Syncthing.Types.Text ->
            mebibyte


mebibyte : Int
mebibyte =
    1024 * 1024


{-| The text files that have come and wait here to be opened, with their contents, newest first.
-}
textFiles : Model -> List { file : File, size : Int, bytes : LargeData Bytes }
textFiles model =
    SeqDict.toList model.folders
        |> List.concatMap
            (\( folderId, folder ) ->
                SeqDict.toList folder.files.texts
                    |> List.filter (\( path, _ ) -> Syncthing.Types.kindOf path == Just Syncthing.Types.Text)
                    |> List.filterMap
                        (\( path, entry ) ->
                            textOf entry.state
                                |> Maybe.map
                                    (\bytes ->
                                        ( entry.modified
                                        , { file = fileOf folderId path, size = entry.size, bytes = bytes }
                                        )
                                    )
                        )
            )
        |> List.sortBy (\( modified, _ ) -> -modified)
        |> List.map Tuple.second


textOf : FileState -> Maybe (LargeData Bytes)
textOf state =
    case state of
        Synced text ->
            text

        Deleted ->
            Nothing

        Skipped _ ->
            Nothing

        Waiting ->
            Nothing

        Failed _ ->
            Nothing

        Removed ->
            Nothing


noFiles : Files
noFiles =
    { waiting = SeqDict.empty
    , failed = SeqDict.empty
    , skipped = SeqDict.empty
    , texts = SeqDict.empty
    , given = SeqDict.empty
    , removed = SeqDict.empty
    , deleted = SeqDict.empty
    }


{-| All but the deleted ones, those first that are most worth seeing.
-}
fileGroups : Files -> List (SeqDict String Entry)
fileGroups files =
    [ files.failed, files.removed, files.texts, files.skipped, files.waiting, files.given ]


getFile : String -> Files -> Maybe Entry
getFile path files =
    firstJust (SeqDict.get path) (files.deleted :: fileGroups files)


{-| Changes every group of files.
-}
changeFiles : (SeqDict String Entry -> SeqDict String Entry) -> Files -> Files
changeFiles change files =
    { waiting = change files.waiting
    , failed = change files.failed
    , skipped = change files.skipped
    , texts = change files.texts
    , given = change files.given
    , removed = change files.removed
    , deleted = change files.deleted
    }


{-| Adds a file, or changes it.
-}
putFile : String -> Entry -> Files -> Files
putFile path entry files =
    let
        without : Files
        without =
            changeFiles
                (\group ->
                    if SeqDict.member path group then
                        SeqDict.remove path group

                    else
                        group
                )
                files
    in
    case entry.state of
        Waiting ->
            { without | waiting = SeqDict.insert path entry without.waiting }

        Failed _ ->
            { without | failed = SeqDict.insert path entry without.failed }

        Skipped _ ->
            { without | skipped = SeqDict.insert path entry without.skipped }

        Synced (Just _) ->
            { without | texts = SeqDict.insert path entry without.texts }

        Synced Nothing ->
            { without | given = SeqDict.insert path entry without.given }

        Removed ->
            { without | removed = SeqDict.insert path entry without.removed }

        Deleted ->
            { without | deleted = SeqDict.insert path entry without.deleted }


fileOf : Syncthing.FolderId.FolderId -> String -> File
fileOf folder path =
    { folder = folder
    , path = path
    , address = "syncthing/" ++ Syncthing.FolderId.toString folder ++ "/" ++ path
    , name = Syncthing.Types.fileName path
    }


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
            List.all
                (\( device, value ) ->
                    value == 0 || List.any (\( other, reached ) -> other == device && reached >= value) x
                )
                y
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
gotFile :
    Syncthing.FolderId.FolderId
    -> Syncthing.DeviceId.DeviceId
    -> Syncthing.Protocol.FileInfo
    -> Files
    -> ( Files, List Action )
gotFile folderId device info files =
    let
        known : Maybe Entry
        known =
            getFile info.path files

        replace : ( Files, List Action )
        replace =
            replaceEntry folderId device info known files
    in
    case known of
        Just entry ->
            if info.invalid then
                ( putFile info.path (withoutSource device entry) files, [] )

            else
                case compareVersions info.version entry.version of
                    Same ->
                        ( putFile
                            info.path
                            { entry | sources = device :: List.filter ((/=) device) entry.sources }
                            files
                        , []
                        )

                    Newer ->
                        replace

                    Older ->
                        ( putFile info.path (withoutSource device entry) files, [] )

                    Conflicting ->
                        -- The devices settle on one of them themselves. Until then, the last changed.
                        if info.modified > entry.modified then
                            replace

                        else
                            ( putFile info.path (withoutSource device entry) files, [] )

        Nothing ->
            if info.isFile && not info.invalid then
                replace

            else
                ( files, [] )


withoutSource : Syncthing.DeviceId.DeviceId -> Entry -> Entry
withoutSource device entry =
    { entry | sources = List.filter ((/=) device) entry.sources }


replaceEntry :
    Syncthing.FolderId.FolderId
    -> Syncthing.DeviceId.DeviceId
    -> Syncthing.Protocol.FileInfo
    -> Maybe Entry
    -> Files
    -> ( Files, List Action )
replaceEntry folderId device info known files =
    let
        insert : FileState -> Files
        insert state =
            putFile info.path
                { version = info.version
                , modified = info.modified
                , size = info.size
                , blocks =
                    if fetchable state then
                        Just info.blocks

                    else
                        Nothing
                , sources = [ device ]
                , state = state
                }
                files

        synced : Maybe FileState
        synced =
            Maybe.map .state known |> Maybe.andThen onlySynced

        -- As the other devices had it when it came here, also if it was deleted here since.
        came : Maybe FileState
        came =
            if Maybe.map .state known == Just Removed then
                Just Removed

            else
                synced

        -- What the file's app has isn't what the other devices have any more.
        gone : List Action
        gone =
            case ( synced, Syncthing.Types.kindOf info.path ) of
                ( Just _, Just kind ) ->
                    [ Gone kind (fileOf folderId info.path) ]

                _ ->
                    []
    in
    if info.deleted || not info.isFile then
        ( insert Deleted, gone )

    else
        case Syncthing.Types.kindOf info.path of
            Just kind ->
                if info.size > maxSize kind then
                    ( insert (Skipped "Too big"), gone )

                else if info.size == 0 then
                    ( insert (Skipped "Empty"), gone )

                else
                    case came of
                        Just state ->
                            if
                                Maybe.andThen (\file -> Maybe.map (hashesOf file.size) file.blocks) known
                                    == Just (hashesOf info.size info.blocks)
                            then
                                -- Only something like its time changed.
                                ( insert state, [] )

                            else
                                ( insert Waiting, gone )

                        Nothing ->
                            ( insert Waiting, [] )

            Nothing ->
                ( insert (Skipped "No app opens it"), [] )


{-| The SHA-256s of all of a file's blocks.
-}
hashesOf : Int -> Syncthing.Protocol.Blocks -> List Bytes
hashesOf fileSize blocks =
    List.range 0 (Syncthing.Protocol.blockCount fileSize blocks - 1)
        |> List.map (\index -> (Syncthing.Protocol.blockAt fileSize blocks index).sha256)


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

        Removed ->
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

        Removed ->
            True


setState : Syncthing.FolderId.FolderId -> String -> FileState -> Model -> Model
setState folderId path state model =
    updateFolder folderId
        (\folder ->
            case getFile path folder.files of
                Just entry ->
                    { folder | files = putFile path { entry | state = state } folder.files }

                Nothing ->
                    folder
        )
        model


updateFolder : Syncthing.FolderId.FolderId -> (Folder -> Folder) -> Model -> Model
updateFolder folderId change model =
    { model | folders = SeqDict.updateIfExists folderId change model.folders }


updateDevice : Syncthing.DeviceId.DeviceId -> (Device -> Device) -> Model -> Model
updateDevice deviceId change model =
    { model | devices = SeqDict.updateIfExists deviceId change model.devices }


{-| The Media viewer has a picture that came (`PictureArrived`), by its file's address, or can't use it, and why.
-}
pictureStudied : Int -> String -> Result String () -> Model -> ( Model, List Action )
pictureStudied now address result model =
    case SeqDict.get address model.studying of
        Just file ->
            { model | studying = SeqDict.remove address model.studying }
                |> (case result of
                        Ok () ->
                            identity

                        Err reason ->
                            rejected file reason
                   )
                |> fetch now

        Nothing ->
            ( model, [] )


{-| Main couldn't use a file that came, and why.
-}
rejected : File -> String -> Model -> Model
rejected file reason model =
    setState file.folder file.path (Skipped reason) model


{-| The file with this address, if it is one of these, was deleted in its app.
-}
fileRemoved : String -> Model -> Model
fileRemoved address model =
    List.foldl
        (\( folderId, folder ) sofar ->
            let
                prefix : String
                prefix =
                    (fileOf folderId "").address

                path : String
                path =
                    String.dropLeft (String.length prefix) address
            in
            if String.startsWith prefix address && SeqDict.member path folder.files.given then
                setState folderId path Removed sofar |> listAgain

            else
                sofar
        )
        model
        (SeqDict.toList model.folders)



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
    let
        inWorkers : Int
        inWorkers =
            SeqDict.size model.reading + SeqDict.size model.studying
    in
    if model.diskLow || inWorkers >= maxInWorkers || inWorkers + SeqDict.size model.joining >= maxUnfinished then
        ( model, [] )

    else
        case nextDownload model model.next of
            Just ( connection, download, rest ) ->
                ask now connection download { model | next = rest }

            Nothing ->
                if List.any (\deviceId -> accepts deviceId model /= Nothing) (SeqDict.keys model.devices) then
                    let
                        next : List ( Syncthing.FolderId.FolderId, String )
                        next =
                            SeqDict.toList model.folders
                                |> List.filter (\( _, folder ) -> not folder.isPaused)
                                |> List.concatMap
                                    (\( folderId, folder ) ->
                                        SeqDict.toList folder.files.waiting
                                            |> firstMatches
                                                maxNext
                                                (\( _, entry ) ->
                                                    List.any (\device -> accepts device model /= Nothing) entry.sources
                                                )
                                            |> List.map (\( path, _ ) -> ( folderId, path ))
                                    )
                    in
                    case nextDownload model next of
                        Just ( connection, download, rest ) ->
                            ask now connection download { model | next = rest }

                        Nothing ->
                            ( { model | next = [] }, [] )

                else
                    ( { model | next = [] }, [] )


{-| No more files are fetched while this many are fetched and not with their apps yet.
-}
maxUnfinished : Int
maxUnfinished =
    8


{-| And while this many are read by workers. Decoding a photo takes one a gigabyte of memory, and there
are other uses for the processor.
-}
maxInWorkers : Int
maxInWorkers =
    2


{-| How many files of a folder are picked at once to be fetched next, as that goes through all
that are waiting.
-}
maxNext : Int
maxNext =
    500


{-| The first of these files that can be fetched, and the ones after it.
-}
nextDownload :
    Model
    -> List ( Syncthing.FolderId.FolderId, String )
    -> Maybe ( Connection, Download, List ( Syncthing.FolderId.FolderId, String ) )
nextDownload model files =
    case files of
        ( folderId, path ) :: rest ->
            let
                entry : Maybe Entry
                entry =
                    if
                        List.any
                            (\joining -> joining.folder == folderId && joining.path == path)
                            (SeqDict.values model.joining ++ SeqDict.values model.reading)
                    then
                        Nothing

                    else
                        SeqDict.get folderId model.folders
                            |> Maybe.andThen
                                (\folder ->
                                    if folder.isPaused then
                                        Nothing

                                    else
                                        SeqDict.get path folder.files.waiting
                                )

                source : Maybe ( Syncthing.DeviceId.DeviceId, Connection )
                source =
                    Maybe.map .sources entry
                        |> Maybe.withDefault []
                        |> firstJust (\device -> accepts device model |> Maybe.map (Tuple.pair device))
            in
            case
                Maybe.map3
                    (\found from blocks -> ( found, from, blocks ))
                    entry
                    source
                    (Maybe.andThen .blocks entry)
            of
                Just ( found, ( device, connection ), blocks ) ->
                    Just
                        ( connection
                        , { folder = folderId
                          , path = path
                          , device = device
                          , version = found.version
                          , size = found.size
                          , blocks = blocks
                          , asked = 0
                          , pending = SeqDict.empty
                          , parts = SeqDict.empty
                          }
                        , rest
                        )

                Nothing ->
                    nextDownload model rest

        [] ->
            Nothing


{-| The first `most` items that match.
-}
firstMatches : Int -> (a -> Bool) -> List a -> List a
firstMatches most matches list =
    case list of
        first :: rest ->
            if most <= 0 then
                []

            else if matches first then
                first :: firstMatches (most - 1) matches rest

            else
                firstMatches most matches rest

        [] ->
            []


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
    let
        blocksLeft : Int
        blocksLeft =
            Syncthing.Protocol.blockCount download.size download.blocks - download.asked

        room : { blocks : Int, bytes : Int }
        room =
            { blocks = maxPending.blocks - SeqDict.size download.pending
            , bytes = maxPending.bytes - List.sum (List.map .size (SeqDict.values download.pending))
            }

        more : Int
        more =
            min blocksLeft (min room.blocks (room.bytes // max 1 download.blocks.blockSize))
                |> max
                    (if SeqDict.isEmpty download.pending then
                        min 1 blocksLeft

                     else
                        0
                    )
    in
    List.range download.asked (download.asked + more - 1)
        |> List.foldl
            (\index ( sofar, asking, actions ) ->
                let
                    requestId : Syncthing.Protocol.RequestId
                    requestId =
                        Syncthing.Protocol.RequestId sofar.count

                    block : Syncthing.Protocol.Block
                    block =
                        Syncthing.Protocol.blockAt download.size download.blocks index

                    ( sent, sending ) =
                        send now
                            download.device
                            connection
                            (Syncthing.Protocol.request
                                { id = requestId, folder = download.folder, path = download.path, block = block }
                            )
                            { sofar | count = sofar.count + 1 }
                in
                ( sent
                , { asking
                    | asked = index + 1
                    , pending = SeqDict.insert requestId { index = index, size = block.size } asking.pending
                  }
                , actions ++ sending
                )
            )
            ( model, download, [] )
        |> (\( asked, asking, actions ) -> ( { asked | download = Just asking }, actions ))


gotBlock :
    Int
    -> Syncthing.Protocol.RequestId
    -> Result String { part : String, size : Int }
    -> Model
    -> ( Model, List Action )
gotBlock now requestId result model =
    case model.download of
        Just download ->
            case SeqDict.get requestId download.pending of
                Just asked ->
                    case result of
                        Ok came ->
                            if came.size == asked.size then
                                let
                                    download2 : Download
                                    download2 =
                                        { download
                                            | pending = SeqDict.remove requestId download.pending
                                            , parts = SeqDict.insert asked.index came.part download.parts
                                        }
                                in
                                if
                                    SeqDict.isEmpty download2.pending
                                        && download2.asked
                                        == Syncthing.Protocol.blockCount download2.size download2.blocks
                                then
                                    join now download2 model

                                else
                                    fetch now { model | download = Just download2 }

                            else
                                giveUp now "The other device sent the wrong part" download model

                        Err reason ->
                            giveUp now reason download model

                Nothing ->
                    -- From a file given up on.
                    ( model, [] )

        Nothing ->
            ( model, [] )


giveUp : Int -> String -> Download -> Model -> ( Model, List Action )
giveUp now reason download model =
    startNext now (setState download.folder download.path (Failed reason) { model | download = Nothing })


{-| All of a file came: the host puts it together.
-}
join : Int -> Download -> Model -> ( Model, List Action )
join now download model =
    let
        parts : List { name : String, sha256 : Bytes }
        parts =
            SeqDict.toList download.parts
                |> List.sortBy Tuple.first
                |> List.map
                    (\( index, part ) ->
                        { name = part
                        , sha256 = (Syncthing.Protocol.blockAt download.size download.blocks index).sha256
                        }
                    )

        joinId : JoinId
        joinId =
            JoinId model.count

        ( model2, actions ) =
            startNext now
                { model
                    | download = Nothing
                    , joining =
                        SeqDict.insert
                            joinId
                            { folder = download.folder
                            , path = download.path
                            , device = download.device
                            , version = download.version
                            }
                            model.joining
                    , count = model.count + 1
                }
    in
    ( model2, Do (Effect.JoinParts { id = joinIdText joinId, parts = parts }) :: actions )


joinIdText : JoinId -> String
joinIdText (JoinId number) =
    "syncthing-" ++ String.fromInt number


{-| The host put a file together (`Effect.JoinParts`), or couldn't.
-}
partsJoined : Int -> String -> Result String (LargeData Bytes) -> Model -> ( Model, List Action )
partsJoined now id result model =
    case SeqDict.toList model.joining |> List.filter (\( joinId, _ ) -> joinIdText joinId == id) of
        ( joinId, joined ) :: _ ->
            let
                without : Model
                without =
                    { model | joining = SeqDict.remove joinId model.joining }

                ( model2, actions ) =
                    case waitingEntry joined.folder joined.path model of
                        Just entry ->
                            if entry.version == joined.version then
                                case result of
                                    Ok file ->
                                        arrived joined file without

                                    Err reason ->
                                        ( setState
                                            joined.folder
                                            joined.path
                                            (Failed ("Couldn't put it together: " ++ reason))
                                            without
                                        , []
                                        )

                            else
                                -- It changed since, and is fetched again.
                                ( without, [] )

                        Nothing ->
                            ( without, [] )

                ( model3, more ) =
                    fetch now model2
            in
            ( model3, actions ++ more )

        [] ->
            ( model, [] )


arrived : Joining -> LargeData Bytes -> Model -> ( Model, List Action )
arrived joined bytes model =
    case Syncthing.Types.kindOf joined.path of
        Just kind ->
            let
                read : ( Model, List Action )
                read =
                    let
                        number : FileNumber
                        number =
                            FileNumber model.count
                    in
                    ( { model | reading = SeqDict.insert number joined model.reading, count = model.count + 1 }
                    , [ ReadFile number kind bytes ]
                    )
            in
            case kind of
                Syncthing.Types.Midi ->
                    ( setState joined.folder joined.path (Synced (Just bytes)) model, [] )

                Syncthing.Types.Text ->
                    ( setState joined.folder joined.path (Synced (Just bytes)) model, [] )

                Syncthing.Types.Picture ->
                    let
                        file : File
                        file =
                            fileOf joined.folder joined.path

                        synced : Model
                        synced =
                            setState joined.folder joined.path (Synced Nothing) model
                    in
                    ( { synced | studying = SeqDict.insert file.address file synced.studying }
                    , [ PictureArrived file bytes ]
                    )

                Syncthing.Types.Song ->
                    read

                Syncthing.Types.Video ->
                    read

                Syncthing.Types.Game ->
                    read

        Nothing ->
            ( model, [] )


{-| A worker read a file (`ReadFile`), or couldn't, and why. Gives the file if it's to go to its app:
not if it changed or was deleted since.
-}
fileRead : Int -> FileNumber -> Result String () -> Model -> { model : Model, file : Maybe File, actions : List Action }
fileRead now number result model =
    let
        without : Model
        without =
            { model | reading = SeqDict.remove number model.reading }

        ( model2, maybeFile ) =
            case SeqDict.get number model.reading of
                Just joined ->
                    if Maybe.map .version (waitingEntry joined.folder joined.path model) == Just joined.version then
                        case result of
                            Ok () ->
                                ( setState joined.folder joined.path (Synced Nothing) without
                                , Just (fileOf joined.folder joined.path)
                                )

                            Err reason ->
                                ( setState joined.folder joined.path (Skipped reason) without, Nothing )

                    else
                        ( without, Nothing )

                Nothing ->
                    ( model, Nothing )

        ( model3, actions ) =
            fetch now model2
    in
    { model = model3, file = maybeFile, actions = actions }


{-| A file that isn't synced yet.
-}
waitingEntry : Syncthing.FolderId.FolderId -> String -> Model -> Maybe Entry
waitingEntry folder path model =
    SeqDict.get folder model.folders |> Maybe.andThen (\{ files } -> SeqDict.get path files.waiting)


{-| Drops the file being fetched if it changed, was deleted, or its folder isn't synced any more.
-}
dropStale : Model -> Model
dropStale model =
    case model.download of
        Just download ->
            case waitingEntry download.folder download.path model of
                Just entry ->
                    if entry.version == download.version then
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
    ( updateDevice
        deviceId
        (\device -> { device | link = NotConnected, retryAt = retryAt, problem = problem })
        (dropDownload deviceId model)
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


{-| The files being fetched from this device have to start again: the host drops the parts that came
when their connection closes.
-}
dropDownload : Syncthing.DeviceId.DeviceId -> Model -> Model
dropDownload deviceId model =
    { model
        | download =
            if Maybe.map .device model.download == Just deviceId then
                Nothing

            else
                model.download
        , joining = SeqDict.filter (\_ joining -> joining.device /= deviceId) model.joining
    }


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
                                SeqDict.get deviceId model.nearby
                                    |> Maybe.map .address
                                    |> Maybe.withDefault device.address

                            ( opening, model2, action ) =
                                open now identity address model
                        in
                        ( updateDevice deviceId (\_ -> { device | link = Connecting opening, address = address }) model2
                        , [ action ]
                        )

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

                    else
                        (if connection.accepted && now - connection.sentAt > pingMs then
                            send now deviceId connection Syncthing.Protocol.ping model

                         else
                            ( model, [] )
                        )
                            -- Again, as a program that stopped may not have got to say it.
                            |> Tuple.mapSecond (\actions -> messagesDone connection :: actions)

        Nothing ->
            ( model, [] )


certificateMade : { certificate : Bytes, key : Bytes } -> Model -> Model
certificateMade { certificate, key } model =
    case model.identity of
        Just _ ->
            model

        Nothing ->
            { model
                | identity =
                    Just
                        { certificate = certificate, key = key, id = Syncthing.DeviceId.fromCertificate certificate }
            }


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
                                    , done = 0
                                    , lists = []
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
                            ( { model | trying = Nothing, error = "That device is in the list already." }
                            , [ Do (Effect.TlsClose connection) ]
                            )

                        else
                            connected (newDevice opening.address) { model | trying = Nothing, address = "" }

                    else
                        ( model, [ Do (Effect.TlsClose connection) ] )

                Nothing ->
                    ( model, [ Do (Effect.TlsClose connection) ] )


newDevice : Address -> Device
newDevice address =
    { name = ""
    , address = address
    , link = NotConnected
    , retryAt = 0
    , problem = ""
    , known = False
    , offers = SeqDict.empty
    }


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


{-| A device sent something.
-}
peerMessage : Int -> Effect.TlsId -> Syncthing.Protocol.Received -> Model -> ( Model, List Action )
peerMessage now connectionName received model =
    case deviceOf connectionName model of
        Just ( deviceId, device ) ->
            case device.link of
                Connected connection ->
                    let
                        heard : Connection
                        heard =
                            { connection | heardAt = now }

                        withLink : Connection -> Model
                        withLink link =
                            updateDevice deviceId (\_ -> { device | link = Connected link }) model
                    in
                    case Syncthing.Protocol.message received of
                        Ok (Syncthing.Protocol.Files { isWhole, body }) ->
                            let
                                number : ListNumber
                                number =
                                    ListNumber model.count
                            in
                            ( withLink
                                { heard
                                    | lists =
                                        connection.lists
                                            ++ [ { number = number, isWhole = isWhole, body = body } ]
                                }
                                |> (\waiting -> { waiting | count = model.count + 1 })
                            , if List.isEmpty connection.lists then
                                [ ReadList number body ]

                              else
                                []
                            )

                        Ok message ->
                            let
                                dealtWith : Connection
                                dealtWith =
                                    { heard | done = connection.done + 1 }
                            in
                            gotMessage now deviceId dealtWith message (withLink dealtWith)
                                |> Tuple.mapSecond (\actions -> actions ++ [ messagesDone dealtWith ])

                        Err problem ->
                            disconnect { retryAt = now + 4 * retryMs, problem = "Hung up: " ++ problem } deviceId model

                Connecting _ ->
                    ( model, [] )

                NotConnected ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


messagesDone : Connection -> Action
messagesDone connection =
    Do (Effect.PeerMessagesDone { id = connection.id, count = connection.done })


{-| A worker read a list of files (`ReadList`), or couldn't.
-}
listRead : Int -> ListNumber -> Result String Syncthing.Protocol.FileList -> Model -> ( Model, List Action )
listRead now number result model =
    let
        reading : ( Syncthing.DeviceId.DeviceId, Device ) -> Maybe ( Syncthing.DeviceId.DeviceId, Connection, Bool )
        reading ( deviceId, device ) =
            case device.link of
                Connected connection ->
                    List.head connection.lists
                        |> Maybe.andThen
                            (\first ->
                                if first.number == number then
                                    Just ( deviceId, connection, first.isWhole )

                                else
                                    Nothing
                            )

                Connecting _ ->
                    Nothing

                NotConnected ->
                    Nothing
    in
    case firstJust reading (SeqDict.toList model.devices) of
        Just ( deviceId, connection, isWhole ) ->
            case result of
                Ok list ->
                    let
                        dealtWith : Connection
                        dealtWith =
                            { connection | done = connection.done + 1, lists = List.drop 1 connection.lists }

                        ( model2, actions ) =
                            updateDevice deviceId (\device -> { device | link = Connected dealtWith }) model
                                |> gotList now deviceId isWhole list
                    in
                    ( model2
                    , actions
                        ++ messagesDone dealtWith
                        :: (case dealtWith.lists of
                                next :: _ ->
                                    [ ReadList next.number next.body ]

                                [] ->
                                    []
                           )
                    )

                Err problem ->
                    disconnect
                        { retryAt = now + 4 * retryMs
                        , problem = "Hung up: its list of files can't be read (" ++ problem ++ ")"
                        }
                        deviceId
                        model

        Nothing ->
            -- The connection closed meanwhile.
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
        |> List.filter (\( folderId, folder ) -> SeqDict.member folderId offers && not folder.isPaused)
        |> List.map
            (\( folderId, folder ) ->
                let
                    progress : { indexId : Syncthing.Protobuf.Long, sequence : Int }
                    progress =
                        SeqDict.get deviceId folder.progress |> Maybe.withDefault { indexId = ( 0, 0 ), sequence = 0 }
                in
                { id = folderId, label = folder.label, indexId = progress.indexId, sequence = progress.sequence }
            )


greeted :
    Int
    -> Syncthing.DeviceId.DeviceId
    -> Connection
    -> Syncthing.Protocol.Hello
    -> Model
    -> ( Model, List Action )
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
                |> (\data ->
                        send
                            now
                            deviceId
                            connection
                            data
                            (updateDevice deviceId (\device -> { device | name = hello.deviceName }) model)
                   )

        Nothing ->
            ( model, [] )


gotMessage :
    Int
    -> Syncthing.DeviceId.DeviceId
    -> Connection
    -> Syncthing.Protocol.Message
    -> Model
    -> ( Model, List Action )
gotMessage now deviceId connection message model =
    case message of
        Syncthing.Protocol.Greeted hello ->
            greeted now deviceId connection hello model

        Syncthing.Protocol.ClusterConfig offered ->
            gotOffers now deviceId offered model

        Syncthing.Protocol.Files _ ->
            -- `peerMessage` has those read.
            ( model, [] )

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
gotOffers :
    Int
    -> Syncthing.DeviceId.DeviceId
    -> List Syncthing.Protocol.OfferedFolder
    -> Model
    -> ( Model, List Action )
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
                -- Those whose worker was stopped are never answered.
                { model | reading = SeqDict.empty, studying = SeqDict.empty }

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
                                                SeqDict.insert
                                                    deviceId
                                                    { indexId = indexId, sequence = 0 }
                                                    synced.progress

                                        Nothing ->
                                            SeqDict.insert deviceId { indexId = indexId, sequence = 0 } synced.progress
                                , -- A new connection: what didn't work may now.
                                  files =
                                    SeqDict.foldl
                                        (\path entry files -> putFile path { entry | state = Waiting } files)
                                        synced.files
                                        synced.files.failed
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


gotList : Int -> Syncthing.DeviceId.DeviceId -> Bool -> Syncthing.Protocol.FileList -> Model -> ( Model, List Action )
gotList now deviceId isWhole list model =
    case SeqDict.get list.folder model.folders of
        Just folder ->
            let
                before : Folder
                before =
                    if isWhole then
                        -- What the device had before doesn't count.
                        { folder
                            | files = changeFiles (SeqDict.map (\_ entry -> withoutSource deviceId entry)) folder.files
                            , progress =
                                SeqDict.updateIfExists
                                    deviceId
                                    (\progress -> { progress | sequence = 0 })
                                    folder.progress
                        }

                    else
                        folder

                ( files, actions ) =
                    List.foldl
                        (\info ( sofar, soon ) ->
                            let
                                ( next, more ) =
                                    gotFile list.folder deviceId info sofar
                            in
                            ( next, List.reverse more ++ soon )
                        )
                        ( before.files, [] )
                        list.files

                ( model2, requests ) =
                    { model
                        | folders =
                            SeqDict.insert list.folder
                                { before
                                    | files = files
                                    , progress =
                                        SeqDict.updateIfExists deviceId
                                            (\progress -> { progress | sequence = max progress.sequence list.reached })
                                            before.progress
                                }
                                model.folders
                        , studying = List.foldl notStudying model.studying actions
                    }
                        |> listAgain
                        |> dropStale
                        |> fetch now
            in
            ( model2, List.reverse actions ++ requests )

        Nothing ->
            ( model, [] )


{-| A picture that is `Gone` isn't looked at any more.
-}
notStudying : Action -> SeqDict String File -> SeqDict String File
notStudying action studying =
    case action of
        Gone _ file ->
            SeqDict.remove file.address studying

        Do _ ->
            studying

        ReadList _ _ ->
            studying

        ReadFile _ _ _ ->
            studying

        PictureArrived _ _ ->
            studying

        OpenMidi _ _ ->
            studying

        OpenText _ _ ->
            studying

        FolderGone _ ->
            studying

        OpenFile _ _ ->
            studying


{-| Works out which files are listed. Not at every change, as it can go through all of a folder's.
-}
listAgain : Model -> Model
listAgain model =
    case model.listed of
        Just listed ->
            { model | listed = Just (listFiles listed.folder listed.search model) }

        Nothing ->
            model


listFiles : Syncthing.FolderId.FolderId -> String -> Model -> Listed
listFiles folderId search model =
    let
        wanted : String
        wanted =
            String.toLower search

        groups : List (SeqDict String Entry)
        groups =
            SeqDict.get folderId model.folders |> Maybe.map (\folder -> fileGroups folder.files) |> Maybe.withDefault []
    in
    { folder = folderId
    , search = search
    , paths =
        List.foldl
            (\group found ->
                if List.length found < maxListed then
                    found
                        ++ firstMatches (maxListed - List.length found)
                            (\path -> wanted == "" || String.contains wanted (String.toLower path))
                            (SeqDict.keys group)

                else
                    found
            )
            []
            groups
            |> List.sort
    }


{-| How many files are listed at most, as each is drawn, also those scrolled out of view.
-}
maxListed : Int
maxListed =
    1000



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

        Syncthing.Types.SearchInput ->
            ( model, NoOutMsg )

        Syncthing.Types.Viewport ->
            ( model, NoOutMsg )

        Syncthing.Types.ConnectButton ->
            connectToTyped now model

        Syncthing.Types.NearbyButton deviceId ->
            case SeqDict.get deviceId model.nearby of
                Just nearby ->
                    -- The next tick connects.
                    ( { model | devices = SeqDict.insert deviceId (newDevice nearby.address) model.devices, error = "" }
                    , NoOutMsg
                    )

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
                                | files =
                                    changeFiles
                                        (SeqDict.map (\_ entry -> withoutSource deviceId entry))
                                        folder.files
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
                        { label =
                            SeqDict.get folderId (offeredFolders model)
                                |> Maybe.withDefault (Syncthing.FolderId.toString folderId)
                        , isPaused = False
                        , files = noFiles
                        , progress = SeqDict.empty
                        }
                        model.folders
            }
                |> reconnect
                |> Tuple.mapSecond Actions

        Syncthing.Types.PauseButton folderId ->
            updateFolder folderId (\folder -> { folder | isPaused = not folder.isPaused }) model
                |> reconnect
                |> Tuple.mapSecond Actions

        Syncthing.Types.RemoveFolderButton folderId ->
            ( { model | removing = Just folderId }, NoOutMsg )

        Syncthing.Types.CancelRemoveButton ->
            ( { model | removing = Nothing }, NoOutMsg )

        Syncthing.Types.ConfirmRemoveButton folderId ->
            let
                addresses : SeqSet String
                addresses =
                    SeqDict.get folderId model.folders
                        |> Maybe.map (\folder -> SeqDict.keys folder.files.given)
                        |> Maybe.withDefault []
                        |> List.map (\path -> (fileOf folderId path).address)
                        |> SeqSet.fromList

                ( closed, actions ) =
                    { model
                        | folders = SeqDict.remove folderId model.folders
                        , studying = SeqDict.filter (\_ file -> file.folder /= folderId) model.studying
                        , removing = Nothing
                    }
                        |> dropStale
                        |> reconnect
            in
            ( closed, Actions (FolderGone addresses :: actions) )

        Syncthing.Types.FilesButton folderId ->
            ( { model
                | listed =
                    if Maybe.map .folder model.listed == Just folderId then
                        Nothing

                    else
                        -- What was typed under another folder is still in the text box.
                        Just
                            (listFiles
                                folderId
                                (Ui.getTextInput (UiId.Syncthing Syncthing.Types.SearchInput) event).current.text
                                model
                            )
              }
            , NoOutMsg
            )

        Syncthing.Types.OpenButton folderId path ->
            case
                SeqDict.get folderId model.folders
                    |> Maybe.andThen (\folder -> getFile path folder.files)
                    |> Maybe.map .state
            of
                Just (Synced (Just text)) ->
                    if Syncthing.Types.kindOf path == Just Syncthing.Types.Midi then
                        ( model, Actions [ OpenMidi (fileOf folderId path) text ] )

                    else
                        ( model, Actions [ OpenText (fileOf folderId path) text ] )

                Just (Synced Nothing) ->
                    let
                        file : File
                        file =
                            fileOf folderId path
                    in
                    if SeqDict.member file.address model.studying then
                        -- It isn't in the Media viewer yet, see `shows`.
                        ( model, NoOutMsg )

                    else
                        case Syncthing.Types.kindOf path of
                            Just kind ->
                                ( model, Actions [ OpenFile kind file ] )

                            Nothing ->
                                ( model, NoOutMsg )

                Just (Failed _) ->
                    ( model, NoOutMsg )

                Just (Skipped _) ->
                    ( model, NoOutMsg )

                Just Waiting ->
                    ( model, NoOutMsg )

                Just Deleted ->
                    ( model, NoOutMsg )

                Just Removed ->
                    ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Syncthing.Types.FetchButton folderId path ->
            setState folderId path Waiting { model | next = ( folderId, path ) :: model.next }
                |> fetch now
                |> Tuple.mapSecond Actions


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

    else if id == Syncthing.Types.SearchInput then
        ( { model | listed = Maybe.map (\listed -> listFiles listed.folder text model) model.listed }, NoOutMsg )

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


view : Ui.LazyCache UiId -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view lazyCache windowSize model =
    App.smallWindow2
        "Syncthing"
        (Ui.columnFromTop
            gap
            [ Ui.viewport2
                (UiId.Syncthing Syncthing.Types.Viewport)
                (Ui.column2 gap (devicesView model ++ foldersView lazyCache model))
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


foldersView : Ui.LazyCache UiId -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
foldersView lazyCache model =
    let
        offered : List ( Syncthing.FolderId.FolderId, String )
        offered =
            SeqDict.toList (offeredFolders model)
                |> List.filter (\( folderId, _ ) -> not (SeqDict.member folderId model.folders))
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
            ++ List.concatMap (folderRows lazyCache model) (SeqDict.toList model.folders)
            ++ List.map
                (\( folderId, label ) ->
                    Ui.rowFromRight gap [ Ui.text2 label, button (Syncthing.Types.SyncButton folderId) "Sync" ]
                )
                offered


folderRows :
    Ui.LazyCache UiId
    -> Model
    -> ( Syncthing.FolderId.FolderId, Folder )
    -> List (Ui.TargetSize -> Ui.Element UiId)
folderRows lazyCache model ( folderId, folder ) =
    let
        parts : List String
        parts =
            [ ( SeqDict.size folder.files.texts + SeqDict.size folder.files.given, " synced" )
            , ( SeqDict.size folder.files.waiting, " to come" )
            , ( SeqDict.size folder.files.failed, " failed" )
            , ( SeqDict.size folder.files.skipped, " skipped" )
            , ( SeqDict.size folder.files.removed, " deleted here" )
            ]
                |> List.filter (\( number, _ ) -> number > 0)
                |> List.map (\( number, text ) -> String.fromInt number ++ text)

        listed : Maybe Listed
        listed =
            Maybe.andThen
                (\shown ->
                    if shown.folder == folderId then
                        Just shown

                    else
                        Nothing
                )
                model.listed
    in
    Ui.rowFromRight
        gap
        [ Ui.column2 0
            [ Ui.text2 folder.label
            , dimText
                ((if folder.isPaused then
                    "Paused. "

                  else
                    ""
                 )
                    ++ (if List.isEmpty parts then
                            "No files yet that an app here opens"

                        else
                            String.join ", " parts
                       )
                )
            ]
        , Ui.checkbox
            { id = UiId.Syncthing (Syncthing.Types.FilesButton folderId)
            , pad = Ui.padXY 8 2
            , isChecked = listed /= Nothing
            }
            (Ui.text "Show files")
            |> Ui.fixed2
        , button
            (Syncthing.Types.PauseButton folderId)
            (if folder.isPaused then
                "Resume"

             else
                "Pause"
            )
        , button (Syncthing.Types.RemoveFolderButton folderId) "Remove folder"
        ]
        :: (if model.removing == Just folderId then
                [ Ui.text2
                    "Remove this folder and its files from this device? They stay on your other devices. Games you've played are kept."
                , Ui.rowFromLeft
                    gap
                    [ button (Syncthing.Types.ConfirmRemoveButton folderId) "Remove"
                    , button Syncthing.Types.CancelRemoveButton "Cancel"
                    , Ui.fixed2 Ui.empty
                    ]
                ]

            else
                []
           )
        ++ (case listed of
                Just { search, paths } ->
                    fileRows lazyCache model folderId folder search paths

                Nothing ->
                    []
           )


fileRows :
    Ui.LazyCache UiId
    -> Model
    -> Syncthing.FolderId.FolderId
    -> Folder
    -> String
    -> List String
    -> List (Ui.TargetSize -> Ui.Element UiId)
fileRows lazyCache model folderId folder search paths =
    let
        rows : List Syncthing.Types.Row
        rows =
            List.filterMap
                (\path ->
                    getFile path folder.files
                        |> Maybe.map (\entry -> { path = path, shows = shows model folderId path entry })
                )
                paths

        -- As many as are listed at most: there are more, or may be.
        isFull : Bool
        isFull =
            List.length paths >= maxListed
    in
    (\_ ->
        Ui.row gap
            (List.concat
                [ [ Ui.text "Find"
                  , Ui.textInput
                        { id = UiId.Syncthing Syncthing.Types.SearchInput, style = textInputStyle, isValid = True }
                  ]
                , if isFull then
                    [ Ui.colorText Color.dimTextColor ("Lists " ++ String.fromInt maxListed ++ " of the files.") ]

                  else
                    []
                ]
            )
    )
        :: (if not (List.isEmpty rows) then
                [ \target -> Ui.lazy3 lazyCache fileList folderId target rows ]

            else if search /= "" then
                [ dimText "No file has that in its name." ]

            else
                []
           )


shows : Model -> Syncthing.FolderId.FolderId -> String -> Entry -> Syncthing.Types.Shows
shows model folderId path entry =
    case entry.state of
        Synced _ ->
            if SeqDict.member (fileOf folderId path).address model.studying then
                -- The Media viewer doesn't have it quite yet.
                Syncthing.Types.Says "Being read"

            else
                Syncthing.Types.Opens

        Removed ->
            Syncthing.Types.Restores

        Failed reason ->
            Syncthing.Types.TriesAgain reason

        Skipped reason ->
            Syncthing.Types.Says ("Skipped: " ++ reason)

        Waiting ->
            Syncthing.Types.Says (waitingText model folderId path entry)

        Deleted ->
            Syncthing.Types.Says "Deleted"


fileList : Syncthing.FolderId.FolderId -> Ui.TargetSize -> List Syncthing.Types.Row -> Ui.Element UiId
fileList folderId target rows =
    Ui.column2 2 (List.map (fileRow folderId) rows) target


{-| One line, so that many fit.
-}
fileRow : Syncthing.FolderId.FolderId -> Syncthing.Types.Row -> Ui.TargetSize -> Ui.Element UiId
fileRow folderId row =
    let
        name : Ui.TargetSize -> Ui.Element UiId
        name =
            Ui.ellipsisText2 { color = Color.textColor, font = App.sans } row.path

        fetchButton : String -> Ui.TargetSize -> Ui.Element UiId
        fetchButton label =
            Ui.fixed2
                (Ui.button
                    { id = UiId.Syncthing (Syncthing.Types.FetchButton folderId row.path), pad = Ui.padXY 8 0 }
                    (Ui.text label)
                )
    in
    case row.shows of
        Syncthing.Types.Opens ->
            Ui.button2 { id = UiId.Syncthing (Syncthing.Types.OpenButton folderId row.path), pad = Ui.padXY 8 0 } name

        Syncthing.Types.Restores ->
            Ui.rowFromRight gap [ name, fetchButton "Restore" ]

        Syncthing.Types.TriesAgain reason ->
            Ui.rowFromRight gap [ name, dimText ("Not synced: " ++ reason), fetchButton "Try again" ]

        Syncthing.Types.Says status ->
            Ui.rowFromRight gap [ name, dimText status ]


waitingText : Model -> Syncthing.FolderId.FolderId -> String -> Entry -> String
waitingText model folderId path entry =
    case model.download of
        Just download ->
            if download.folder == folderId && download.path == path then
                size (min entry.size (SeqDict.size download.parts * download.blocks.blockSize))
                    ++ " of "
                    ++ size entry.size

            else
                "Waiting, " ++ size entry.size

        Nothing ->
            if List.isEmpty entry.sources then
                "Waiting for a device that has it"

            else
                "Waiting, " ++ size entry.size


size : Int -> String
size bytes =
    if bytes < 1024 then
        String.fromInt bytes ++ " B"

    else if bytes < mebibyte then
        String.fromInt (bytes // 1024) ++ " KB"

    else
        String.fromFloat (toFloat (round (toFloat bytes / toFloat mebibyte * 10)) / 10) ++ " MB"
