module Evergreen.V64.Opus.Encoder exposing (..)

{-| Makes Opus (RFC 6716) packets of sound for at-chat's calls: mono, 48 kHz, 20 ms each, 64 kbit/s.

From libopus 1.5.2's CELT encoder (BSD licence, see THIRD_PARTY.md), with the plainest choice wherever the
format leaves one to the encoder: every packet is as long, is one long block (no short ones for sudden sounds), has no
pitch filter, and gets its bits where the standard allocation puts them.

@docs Encoder, encode, frameSize, init

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Encode
import Evergreen.V62.Opus
import FlatArray


{-| What the next packet needs from the ones before it.
-}
type alias Encoder =
    { -- The last samples of the frame before, which this one overlaps
      overlap : List Float
    , -- The last sample, for making high sounds louder than low ones.
      lastSample : Float
    , -- What the microphone says when all is quiet
      offset : Float
    , -- Each band's energy, as the decoder knows it. Empty before the first packet.
      energy : Array Float
    }


init : Encoder
init =
    { overlap = List.repeat Evergreen.V62.Opus.overlap 0, lastSample = 0, offset = 0, energy = Array.empty }



-- WRITING (entenc.c)
-- ENERGY (quant_bands.c, laplace.c)
-- SHAPES (bands.c, vq.c, cwrs.c)
