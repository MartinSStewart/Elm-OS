module Evergreen.V61.Xm exposing (..)

{-| Plays XM songs, FastTracker 2's: not recorded sound, but short samples of instruments and the notes
to play them with, up to 32 at once. The sound is worked out here a tick (some 20 ms) at a time, as the
song is played.

Xm/File.elm reads the file, Xm/Timeline.elm finds the order its rows are played in and
Xm/Channel.elm what each channel does in a tick; this mixes what they come to.

A song is played once, up to where it would start to repeat itself.

@docs isXm, Info, info, title, sampleRate, samplesPerBlock
@docs Decoder, startAt, next

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)


{-| How many samples (of each of its two channels) a song is.
-}
type alias Info =
    { samples : Int }



-- PLAYING
-- MIXING
