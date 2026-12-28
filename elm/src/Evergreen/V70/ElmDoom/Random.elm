module Evergreen.V70.ElmDoom.Random exposing (..)

{-| Doom's random numbers (m\_random.c): two indexes into one fixed table of 256 bytes.
The game's own (`pRandom`) is part of its state, so demos replay exactly; the other
(`mRandom`) is for things that don't change the game, such as sound pitch.

@docs Rng, init, pRandom, mRandom, table

-}

import Array exposing (Array)


{-| `prndindex` (the game's) and `rndindex` (everything else's).
-}
type alias Rng =
    { prndindex : Int
    , rndindex : Int
    }


{-| M\_ClearRandom: both at the start of the table.
-}
init : Rng
init =
    { prndindex = 0, rndindex = 0 }
