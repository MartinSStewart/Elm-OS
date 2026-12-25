module Evergreen.V63.Syncthing.Protocol exposing (..)

{-| Syncthing's Block Exchange Protocol, version 1 (<https://docs.syncthing.net/specs/bep-v1.html>),
and its local discovery (<https://docs.syncthing.net/specs/localdisco-v4.html>): only what the
messages are, and not what to do about them, which is Syncthing.elm's.

A connection starts with a Hello each way. After that each message has a header before it, which
says its type and whether it is compressed.

Elm OS only receives files, so the messages it can send are few: there is none here that says
that a file changed or was deleted, so it can't do either to another device's files.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V56.Syncthing.Protobuf
import Evergreen.V63.Syncthing.DeviceId
import Evergreen.V63.Syncthing.FolderId


{-| How often each device has changed a file: a version that has counted at least as far as
another for every device is as new or newer.
-}
type alias Version =
    List ( Evergreen.V56.Syncthing.Protobuf.Long, Int )


{-| A block asked for, by the number the answer comes with.
-}
type RequestId
    = RequestId Int


type alias Block =
    { offset : Int, size : Int, hash : Bytes }



-- READING


{-| What has come and isn't read yet: the chunks (newest first), how long they are together,
and how long they have to be before there is a whole message.
-}
type alias Incoming =
    { chunks : List Bytes, size : Int, needed : Int, greeted : Bool }


incoming : Incoming
incoming =
    { chunks = [], size = 0, needed = 6, greeted = False }



-- WRITING
-- DISCOVERY
