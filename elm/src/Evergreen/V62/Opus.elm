module Evergreen.V62.Opus exposing (..)

{-| Decodes Opus (RFC 6716) packets into sound, as at-chat's calls send them: mono, 48 kHz.

A port of libopus 1.5.2's float decoder (BSD licence, see THIRD_PARTY.md), cut down to what one
channel needs. Only its CELT mode is done so far: a packet of the SILK or hybrid modes, which
speech can give, decodes to silence of the right length.

Each packet also depends on the ones before it, so they must be given in order to one `Decoder`.

@docs Decoder, init, decode

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import FlatArray exposing (FlatArray)



-- THE DECODER


{-| What the next packet needs from the ones before it.
-}
type alias Decoder =
    { -- The last 2048 samples made, and the 120 the next frame overlaps.
      history : Array Float
    , -- Each band's energy (log2 of its amplitude), and the last two frames'.
      bandEnergy : Array Float
    , lastEnergy : Array Float
    , lastEnergy2 : Array Float
    , postfilterPeriod : Int
    , postfilterGain : Float
    , postfilterTapset : Int
    , postfilterPeriodOld : Int
    , postfilterGainOld : Float
    , postfilterTapsetOld : Int
    , deemphasis : Float
    , seed : Int
    }


init : Decoder
init =
    { history = Array.repeat (historySize + overlap) 0
    , bandEnergy = Array.repeat bandCount 0
    , lastEnergy = Array.repeat bandCount -28
    , lastEnergy2 = Array.repeat bandCount -28
    , postfilterPeriod = 0
    , postfilterGain = 0
    , postfilterTapset = 0
    , postfilterPeriodOld = 0
    , postfilterGainOld = 0
    , postfilterTapsetOld = 0
    , deemphasis = 0
    , seed = 0
    }


historySize : Int
historySize =
    2048


overlap : Int
overlap =
    120


bandCount : Int
bandCount =
    21



-- THE RANGE DECODER (entdec.c)
-- TABLES (modes.c, static_modes_float.h, quant_bands.c, celt.c)
-- ENERGY (quant_bands.c)
-- TIME-FREQUENCY RESOLUTION (celt_decoder.c)
-- BIT ALLOCATION (rate.c)
-- PULSES (cwrs.c, vq.c)
-- BANDS (bands.c)
-- SYNTHESIS (celt_decoder.c, mdct.c, celt.c)
-- A FRAME (celt_decode_with_ec)
