module Evergreen.V70.AudioFile exposing (..)

{-| A sound file, such as an MP3, that is decoded as it plays (Audio.fromFile) rather than
all at once: a song's samples take ten times the memory of its file.

`fromBytes` checks the file, once, and finds out how long it is and where to start reading
to play it from any moment. Keep the AudioFile in the Model: its bytes are LargeData, so
they stay on the disk.

@docs AudioFile, isSoundFile, fileEndings, withoutEnding, fromBytes, fromTrack, duration, contents
@docs Tags, tags


# For Streamed.elm

@docs inPieces, pieces, withPiece, withoutPieces, hasPiece, readyUntil


# For Audio.elm and the audio process

@docs contentId, id, sampleRate, channels, sampleCount, encode, decode


# Decoding

A file is decoded in blocks (its frames), each a number of samples of every channel.

@docs Decoder, blockAt, decoderAt, nextBlock

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Duration exposing (Duration)
import Evergreen.V56.Mp3
import Evergreen.V59.Aac
import Evergreen.V61.Mp4
import Evergreen.V61.Vorbis
import Evergreen.V61.Xm
import Evergreen.V63.Audio.SourceId
import Evergreen.V70.ElmDoom.Audio.Music
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)
import Wire


{-| A sound file that has been checked.
-}
type AudioFile
    = AudioFile
        { id : Evergreen.V63.Audio.SourceId.SourceId
        , bytes : LargeData Bytes
        , format : Format
        }


type Format
    = Mp3Format Evergreen.V56.Mp3.Info
    | AacFormat AacTrack
    | OggFormat Evergreen.V61.Vorbis.Info
    | XmFormat Evergreen.V61.Xm.Info
    | DoomFormat Evergreen.V70.ElmDoom.Audio.Music.Info
    | AacPiecesFormat AacPieces


{-| The AAC sound of an MP4 file.
-}
type alias AacTrack =
    { info : Evergreen.V59.Aac.Info
    , -- As `Mp3.Info`'s: the samples to leave out at the start, and how many there are after them.
      skip : Int
    , samples : Int
    , frames : Int
    , -- Where each frame is (Mp4.sampleAt)
      table : LargeData Bytes
    }


{-| The AAC sound of an MP4 file in fragments that is played while it is downloaded (Streamed.elm). The AudioFile's bytes are the
file's start, up to the end of its index.
-}
type alias AacPieces =
    { info : Evergreen.V59.Aac.Info
    , -- As `AacTrack`'s
      skip : Int
    , samples : Int
    , pieces : Evergreen.V61.Mp4.Pieces
    , -- Those that are there, by their number
      have : Dict Int AacPiece
    }


{-| `first` is the number of its first frame in the whole sound.
-}
type alias AacPiece =
    { first : Int, bytes : LargeData Bytes, frames : Array Evergreen.V61.Mp4.Sample }



-- ON ITS WAY TO THE AUDIO PROCESS
-- DECODING
