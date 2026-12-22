module Evergreen.V56.Syncthing exposing (..)

{-| The Syncthing app: gets files from the folders that your other devices share with Syncthing
(<https://syncthing.net>), and gives them to the apps that can use them, as Elm OS has no files of
its own: songs to Music, pictures to the Media viewer, games to the Game Boy, and text to the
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

import Bytes exposing (Bytes)
import Bytes.Encode
import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Syncthing.Protobuf
import Evergreen.V56.Syncthing.Protocol
import Evergreen.V56.Syncthing.Types
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import Time


{-| What the app remembers, also after a restart. Devices are by their id, and folders by theirs.
-}
type alias Model =
    { -- What makes this computer the device it is. Made when the app is first opened, and
      -- nothing happens before it is there.
      identity : Maybe Identity
    , devices : SeqDict String Device
    , folders : SeqDict String Folder
    , -- Devices heard on the local network.
      nearby : SeqDict String Nearby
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
      listed : Maybe String
    , error : String
    }


type alias Identity =
    { certificate : Bytes, key : Bytes, id : String }


type alias Address =
    { host : String, portNumber : Int }


type alias Nearby =
    { address : Address, heardAt : Int }


type alias Opening =
    { connection : String, address : Address, since : Int }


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
      offers : SeqDict String String
    }


type Link
    = NotConnected
    | Connecting Opening
    | Connected Connection


type alias Connection =
    { id : String
    , incoming : Evergreen.V56.Syncthing.Protocol.Incoming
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
      progress : SeqDict String { indexId : Evergreen.V56.Syncthing.Protobuf.Long, sequence : Int }
    }


type alias Entry =
    { version : Evergreen.V56.Syncthing.Protocol.Version
    , modified : Int
    , size : Int
    , blocks : List Evergreen.V56.Syncthing.Protocol.Block
    , -- The devices that have this version.
      sources : List String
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


{-| The file being fetched: one at a time, a few blocks of it at once. `pending` is where the
blocks asked for start, by the request's id.
-}
type alias Download =
    { folder : String
    , path : String
    , device : String
    , version : Evergreen.V56.Syncthing.Protocol.Version
    , left : List Evergreen.V56.Syncthing.Protocol.Block
    , pending : SeqDict Int Evergreen.V56.Syncthing.Protocol.Block
    , got : SeqDict Int (LargeData Bytes)
    }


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
-- FETCHING
-- CONNECTIONS
-- EVENTS (see App.Handlers)
-- VIEW
