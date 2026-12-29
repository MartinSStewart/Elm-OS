module Evergreen.V70.ElmDoom.Fixed exposing (..)

{-| Doom's 16.16 fixed-point numbers (`fixed_t`, m\_fixed.c): an int32 whose low 16
bits are the fraction, so `fracunit` (65536) is 1.0.

`Fixed` is an alias for `Int` so the game code reads like the C source and costs
nothing; every value is an int32 (see `ElmDoom.Int32`).

@docs Fixed, fracbits, fracunit, fromInt, toInt
@docs mul, div, add, sub
@docs maxInt, minInt

-}


{-| A 16.16 fixed-point number.
-}
type alias Fixed =
    Int


{-| FRACUNIT: 1.0.
-}
fracunit : Fixed
fracunit =
    65536
