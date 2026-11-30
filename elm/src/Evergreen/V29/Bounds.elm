module Evergreen.V29.Bounds exposing (..)

import Evergreen.V29.Coord exposing (Coord)
import Quantity exposing (Quantity)


type alias Bounds units =
    { topLeft : Coord units, bottomRight : Coord units }
