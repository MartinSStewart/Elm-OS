module Evergreen.V63.Audio exposing (..)

{-| Sound, the way elm-audio (MartinSStewart/elm-audio) describes it: the program says
what should be playing, as a function of its Model (`Persist.Config`'s `audio`), and
never fills a buffer itself. Each sound has the wall-clock time it started at, so what
is heard at any moment follows from the description alone, however late the program
is to update it.

Unlike elm-audio, the playback rate isn't a setting that can be changed while a sound
plays (where the sound is would then depend on when the change happened, which isn't in
the description). It is a timeline instead (`playbackRateAt`), which has every change in
it, so where a sound is follows from the description alone here too.

The samples are worked out in Elm too, by a process of their own (AudioMix.elm), which
the host asks for the next few milliseconds at a time, so a slow frame in the program
doesn't make the sound stutter.


# Play audio

@docs Audio, audio, audioWithConfig, audioDefaultConfig, PlayAudioConfig, LoopConfig, group, silence


# Effects

@docs scaleVolume, scaleVolumeAt, offsetBy, playbackRateAt, PlaybackRatePoint


# Sources

@docs Source, length, fromFile, fromWav, fromSamples


# For Persist.elm and AudioMix.elm

@docs SourceContents, SourceData, sourceContents, Voice, voices

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import Evergreen.V63.Audio.SourceId
import Evergreen.V63.AudioFile exposing (AudioFile)
import SeqDict exposing (SeqDict)
import Time


{-| Something to play: samples (16-bit, at some sample rate, mono or stereo), or a file that
is decoded as it plays.
-}
type Source
    = Source SourceContents


type SourceContents
    = Samples SourceData
    | File AudioFile


{-| A source's samples (16-bit little-endian, the channels interleaved), and an id
worked out from them, by which the description refers to it (`Voice`).
-}
type alias SourceData =
    { id : Evergreen.V63.Audio.SourceId.SourceId, sampleRate : Int, channels : Int, samples : Bytes }
