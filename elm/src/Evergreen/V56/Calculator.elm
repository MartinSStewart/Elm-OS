module Evergreen.V56.Calculator exposing (..)

{-| A basic calculator: digits, a decimal point, + − × ÷, ±, delete, clear and equals.

It works like a pocket calculator, one operation at a time: 2 + 3 × 4 = is (2 + 3) × 4 = 20.
Pressing = again repeats the last operation (2 + 3 = = gives 8).

Numbers are Floats, shown with at most 12 significant digits, so 0.1 + 0.2 shows 0.3.
Very big or very small results are shown like 1.5e15.

The Model is plain data (no functions), like the rest of Elm OS's model.

-}

import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V51.Calculator.Types
import Evergreen.V54.Calculator exposing (Entry(..), Model)
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Sprite
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Quantity



-- MODEL


init : Model
init =
    { entry = Typed "0", pending = Nothing, repeat = Nothing }



-- UPDATE
-- SHOWING NUMBERS
-- KEYBOARD
-- VIEW
