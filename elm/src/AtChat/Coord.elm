module AtChat.Coord exposing (Coord)

import Quantity exposing (Quantity(..))


type alias Coord units =
    ( Quantity Int units, Quantity Int units )
