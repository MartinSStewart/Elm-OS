module Evergreen.V68.Syncthing exposing (..)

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

import Bytes exposing (Bytes)
import Bytes.Encode
import Evergreen.V54.Units
import Evergreen.V56.Syncthing.Protobuf
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Effect
import Evergreen.V63.Syncthing.DeviceId
import Evergreen.V63.Syncthing.FolderId
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.TextInput
import Evergreen.V67.Syncthing.Protocol
import Evergreen.V67.Ui
import Evergreen.V68.Syncthing.Types
import Evergreen.V68.UiId exposing (UiId)
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time


{-| What the app remembers, also after a restart. Devices are by their id, and folders by theirs.
-}
type alias Model =
    { -- What makes this computer the device it is. Made when the app is first opened, and
      -- nothing happens before it is there.
      identity : Maybe Identity
    , devices : SeqDict Evergreen.V63.Syncthing.DeviceId.DeviceId Device
    , folders : SeqDict Evergreen.V63.Syncthing.FolderId.FolderId Folder
    , -- Devices heard on the local network.
      nearby : SeqDict Evergreen.V63.Syncthing.DeviceId.DeviceId Nearby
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
      next : List ( Evergreen.V63.Syncthing.FolderId.FolderId, String )
    , -- How many connections and requests have been made, for their ids.
      count : Int
    , -- When the last tick was (ms).
      tickedAt : Int
    , -- The disk is nearly full: nothing is fetched.
      diskLow : Bool
    , -- The folder whose files are listed.
      listed : Maybe Listed
    , -- The folder that is to be removed, if the person says yes.
      removing : Maybe Evergreen.V63.Syncthing.FolderId.FolderId
    , error : String
    }


type alias Identity =
    { certificate : Bytes, key : Bytes, id : Evergreen.V63.Syncthing.DeviceId.DeviceId }


type alias Address =
    { host : String, portNumber : Int }


type alias Nearby =
    { address : Address, heardAt : Int }


type alias Opening =
    { connection : Evergreen.V63.Effect.TlsId, address : Address, since : Int }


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
      offers : SeqDict Evergreen.V63.Syncthing.FolderId.FolderId String
    }


type Link
    = NotConnected
    | Connecting Opening
    | Connected Connection


type alias Connection =
    { id : Evergreen.V63.Effect.TlsId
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
      progress :
        SeqDict
            Evergreen.V63.Syncthing.DeviceId.DeviceId
            { indexId : Evergreen.V56.Syncthing.Protobuf.Long
            , sequence : Int
            }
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
    { version : Evergreen.V67.Syncthing.Protocol.Version
    , modified : Int
    , size : Int
    , -- Nothing if it won't be fetched.
      blocks : Maybe Evergreen.V67.Syncthing.Protocol.Blocks
    , -- The devices that have this version.
      sources : List Evergreen.V63.Syncthing.DeviceId.DeviceId
    , state : FileState
    }


{-| The files of a folder that are listed: the first few whose paths have the text searched for in them.
-}
type alias Listed =
    { folder : Evergreen.V63.Syncthing.FolderId.FolderId, search : String, paths : List String }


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
    { folder : Evergreen.V63.Syncthing.FolderId.FolderId
    , path : String
    , device : Evergreen.V63.Syncthing.DeviceId.DeviceId
    , version : Evergreen.V67.Syncthing.Protocol.Version
    , size : Int
    , blocks : Evergreen.V67.Syncthing.Protocol.Blocks
    , -- How many blocks were asked for.
      asked : Int
    , pending : SeqDict Evergreen.V67.Syncthing.Protocol.RequestId { index : Int, size : Int }
    , parts : SeqDict Int String
    }


type JoinId
    = JoinId Int


type alias Joining =
    { folder : Evergreen.V63.Syncthing.FolderId.FolderId
    , path : String
    , device : Evergreen.V63.Syncthing.DeviceId.DeviceId
    , version : Evergreen.V67.Syncthing.Protocol.Version
    }


{-| `address` tells it apart from every other file.
-}
type alias File =
    { folder : Evergreen.V63.Syncthing.FolderId.FolderId, path : String, address : String, name : String }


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



-- FETCHING
-- CONNECTIONS
-- EVENTS (see App.Handlers)
-- VIEW
