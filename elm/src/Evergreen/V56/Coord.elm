module Evergreen.V56.Coord exposing (..)

{-| Integer coordinates and sizes in some kind of pixel (Units.UiPixels or
Units.DevicePixels), like town-collab's Coord.
-}

import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V54.Units
import Quantity exposing (Quantity(..))


xy : Int -> Int -> Coord units
xy x_ y_ =
    ( Quantity x_, Quantity y_ )


origin : Coord units
origin =
    xy 0 0


xRaw : Coord units -> Int
xRaw ( Quantity x_, _ ) =
    x_
