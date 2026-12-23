module Evergreen.V59.VideoFile exposing (..)

{-| A video file (an MP4 with H.264 video) that is decoded as it plays. Show it with `Sprite.video`, at any moment of it,
and play its sound with `Audio.fromFile`.

`fromBytes` reads what is where in the file, once. Keep the VideoFile in the Model: its bytes are
LargeData, so they stay on the disk.

@docs VideoFile, fromBytes, isVideoAddress, duration, size, audio


# For VideoStream.elm and Sprite.elm

@docs id, turns, colors, startingAt, picturesUntil, Picture

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import Evergreen.V59.AudioFile exposing (AudioFile)
import Evergreen.V59.Mp4
import LargeData exposing (LargeData)


type VideoFile
    = VideoFile
        { id : Int
        , bytes : LargeData Bytes
        , track : Evergreen.V59.Mp4.VideoTrack
        , audio : Maybe AudioFile
        }
