module Evergreen.V58.Coord exposing (..)

{-| Integer coordinates and sizes in some kind of pixel (Units.UiPixels or
Units.DevicePixels), like town-collab's Coord.
-}

import Evergreen.V54.Units
import Evergreen.V57.Coord exposing (Coord, origin, xRaw, xy)
import Quantity exposing (Quantity(..))


yRaw : Coord units -> Int
yRaw ( _, Quantity y_ ) =
    y_
