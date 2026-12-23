module AtChat.Coord exposing
    ( Coord
    , xRaw
    , yRaw
    )

import Quantity exposing (Quantity(..))


xRaw : Coord units -> Int
xRaw ( Quantity x_, _ ) =
    x_


yRaw : Coord units -> Int
yRaw ( _, Quantity y_ ) =
    y_


type alias Coord units =
    ( Quantity Int units, Quantity Int units )
