module Evergreen.V59.AudioFile exposing (..)

{-| A sound file, such as an MP3, that is decoded as it plays (Audio.fromFile) rather than
all at once: a song's samples take ten times the memory of its file.

`fromBytes` checks the file, once, and finds out how long it is and where to start reading
to play it from any moment. Keep the AudioFile in the Model: its bytes are LargeData, so
they stay on the disk.

@docs AudioFile, isSoundFile, fromBytes, fromTrack, duration


# For Audio.elm and the audio process

@docs contentId, id, sampleRate, channels, sampleCount, encode, decode


# Decoding

A file is decoded in blocks (its frames), each a number of samples of every channel.

@docs Decoder, blockAt, decoderAt, nextBlock

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import Evergreen.V56.Mp3
import Evergreen.V59.Aac
import Evergreen.V59.Mp4
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)
import Wire


{-| A sound file that has been checked.
-}
type AudioFile
    = AudioFile
        { id : Int
        , bytes : LargeData Bytes
        , format : Format
        }


type Format
    = Mp3Format Evergreen.V56.Mp3.Info
    | AacFormat AacTrack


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



-- ON ITS WAY TO THE AUDIO PROCESS
-- DECODING
