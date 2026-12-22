module Evergreen.V57.Layout exposing (..)

{-| Where the apps' windows go on a display. An app says which `Size`s its window can be,
and each window fills a `Slot`: the whole screen, a half, a quarter or an eighth of it.

    +-------+-------+
    |   |   |       |
    |   |   |       |      two eighths over a quarter in the left half,
    +---+---+       |      and a window filling the right half
    |       |       |
    |       |       |
    +-------+-------+

Everything here counts in eighths of the screen, `cells`: any windows that add up to at
most 8 cells can be put side by side, as each size is half the next.

-}

import Bitwise
import Evergreen.V54.Units
import Evergreen.V57.Coord exposing (Coord)


{-| A place on the screen that a window can fill.
-}
type Slot
    = Full
    | Half Side
    | Quarter Side Row
    | -- The left or right half (the last one) of a quarter.
      Eighth Side Row Side


type Side
    = Left
    | Right


type Row
    = Top
    | Bottom



-- SLOTS
