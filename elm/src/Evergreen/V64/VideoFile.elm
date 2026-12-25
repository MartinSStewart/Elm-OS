module Evergreen.V64.VideoFile exposing (..)

{-| A video file (an MP4 with H.264 video) that is decoded as it plays. Show it with `Sprite.video`, at any moment of it,
and play its sound with `Audio.fromFile`.

`fromBytes` reads what is where in the file, once. Keep the VideoFile in the Model: its bytes are
LargeData, so they stay on the disk.

@docs VideoFile, fromBytes, isVideoAddress, duration, size, audio, contents


# Live

@docs live, isLive


# For Streamed.elm

@docs inPieces, pieces, withPiece, withoutPieces, hasPiece


# For VideoStream.elm and Sprite.elm

@docs id, turns, colors, startingAt, picturesUntil, readyUntil, Picture

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Duration exposing (Duration)
import Evergreen.V61.Mp4
import Evergreen.V63.AudioFile exposing (AudioFile)
import Evergreen.V64.LiveVideo exposing (LiveVideo)
import Evergreen.V64.VideoFile.FileId
import LargeData exposing (LargeData)


type VideoFile
    = VideoFile
        { id : Evergreen.V64.VideoFile.FileId.FileId
        , bytes : LargeData Bytes
        , track : Evergreen.V61.Mp4.VideoTrack
        , audio : Maybe AudioFile
        }
      -- One that is played while it is downloaded (Streamed.elm), a piece of some seconds at a time. Its sound is a file of
      -- its own.
    | InPieces
        { id : Evergreen.V64.VideoFile.FileId.FileId
        , track : Evergreen.V61.Mp4.VideoTrack
        , pieces : Evergreen.V61.Mp4.Pieces
        , -- Those that are there, by their number
          have : Dict Int Piece
        }
      -- One that is being filmed. Show it at its `duration`, which is its newest picture.
    | Live LiveVideo


type alias Piece =
    { bytes : LargeData Bytes, pictures : Array Evergreen.V61.Mp4.Picture }



-- IN PIECES
