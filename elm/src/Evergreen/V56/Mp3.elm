module Evergreen.V56.Mp3 exposing (..)

{-| Decodes MP3 (MPEG-1, 2 and 2.5 audio, layer 3: ISO 11172-3 and 13818-3), a frame at
a time, so that a song can be decoded as it is played.

The file is read through a function that gives a part of it (`Read`), so it never has to
be in memory whole: `info` goes through its frame headers once, and a `Decoder` reads each
frame when it gets to it.

What a frame sounds like also depends on the frames just before it: some of its bits may be
in them (the "bit reservoir"), and its start overlaps their end. `startAt` therefore
starts a little earlier and throws that away, so a frame decodes to the same samples
wherever decoding started.

Not read: layers 1 and 2, and "free format" files, whose headers don't say their bitrate.

@docs Read, Info, info, samplesPerFrame
@docs Decoder, startAt, next

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)


{-| What `info` finds out about a file, all that is needed to play it from anywhere.
-}
type alias Info =
    { sampleRate : Int
    , channels : Int
    , -- How many frames there are, each `samplesPerFrame` samples (of each channel).
      frames : Int
    , -- The samples to leave out at the start, which the encoder and decoder add, and how
      -- many there are after them, without those the encoder filled the last frame up with.
      -- Only files that say how many there are (LAME's tag) have any to leave out.
      skip : Int
    , samples : Int
    , -- Where every `seekGap`th frame starts in the file, from the first.
      seekPoints : List Int
    }



-- FRAME HEADERS
-- THE WHOLE FILE
-- DECODING
-- BITS
-- SIDE INFORMATION
-- BANDS
-- SCALE FACTORS
-- A GRANULE'S LINES
-- STEREO
-- LINES TO SAMPLES
-- BANDS TO SOUND
-- CODES
