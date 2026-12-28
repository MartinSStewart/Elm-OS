module Evergreen.V67.Syncthing.Protocol exposing (..)

{-| Syncthing's Block Exchange Protocol, version 1 (<https://docs.syncthing.net/specs/bep-v1.html>),
and its local discovery (<https://docs.syncthing.net/specs/localdisco-v4.html>): only what the
messages are, and not what to do about them, which is Syncthing.elm's.

A connection starts with a Hello each way, and messages follow. The host tells them apart and
unpacks the compressed ones (host/init/src/bep.rs), and writes the parts of files in them to the
disk without them coming here.

Elm OS only receives files, so the messages it can send are few: there is none here that says
that a file changed or was deleted, so it can't do either to another device's files.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V56.Syncthing.Protobuf
import Evergreen.V63.Syncthing.DeviceId
import Evergreen.V63.Syncthing.FolderId
import LargeData exposing (LargeData)


{-| How often each device has changed a file: a version that has counted at least as far as
another for every device is as new or newer.
-}
type alias Version =
    List ( Evergreen.V56.Syncthing.Protobuf.Long, Int )


{-| A block asked for, by the number the answer comes with.
-}
type RequestId
    = RequestId Int


{-| What a file is made of: blocks of `blockSize` bytes, the last of them shorter. Their SHA-256s
are one after another in `hashes`, from `start` on. A long list of files has far more of these than of
anything else, and they are only needed when a file is fetched: so they stay on the disk, those
of a whole list (`FileList`) together.
-}
type alias Blocks =
    { blockSize : Int, hashes : LargeData Bytes, start : Int }



-- READING
-- WRITING
-- DISCOVERY
