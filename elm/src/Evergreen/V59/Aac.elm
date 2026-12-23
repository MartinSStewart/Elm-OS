module Evergreen.V59.Aac exposing (..)

{-| Decodes AAC-LC (ISO 14496-3's General Audio coding), the sound of nearly every MP4 and M4A file, a
frame at a time. Mp4.elm finds the frames in the file, and AudioFile.elm plays them.

HE-AAC adds a description of the high tones to a file with half the samples: that is passed over, so
such a file plays, but dull. Not read: the other kinds of AAC (Main, LTP, xHE-AAC).

@docs Info, info
@docs State, Channel, silent, samplesPerFrame, decodeFrame

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import FlatArray exposing (FlatArray)


{-| What a file says about its frames.
-}
type alias Info =
    { sampleRate : Int
    , -- 1, or 2 also for a file with more, which are mixed together
      channels : Int
    , -- The sample rate's number, by which tables have what goes with it
      rate : Int
    }



-- FRAMES
-- A CHANNEL
-- LINES
-- SHAPING NOISE IN TIME
-- LINES TO SAMPLES
-- WINDOWS
-- TABLES
