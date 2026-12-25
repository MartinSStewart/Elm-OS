module Evergreen.V63.Coord exposing (..)

{-| Integer coordinates and sizes in some kind of pixel (Units.UiPixels or
Units.DevicePixels), like town-collab's Coord.
-}

import Evergreen.V54.Units
import Evergreen.V59.Coord exposing (Coord)
import Quantity exposing (Quantity(..))


xy : Int -> Int -> Coord units
xy x_ y_ =
    ( Quantity x_, Quantity y_ )


origin : Coord units
origin =
    xy 0 0
