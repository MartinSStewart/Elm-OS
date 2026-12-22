module Bounds exposing (Bounds, contains, fromTopLeftAndSize, intersection, shrink)

import Coord exposing (Coord)
import Quantity exposing (Quantity)


type alias Bounds units =
    { topLeft : Coord units, bottomRight : Coord units }


{-| Whether a point (a pixel) is in it.
-}
contains : Coord units -> Bounds units -> Bool
contains point { topLeft, bottomRight } =
    (Coord.xRaw point >= Coord.xRaw topLeft)
        && (Coord.yRaw point >= Coord.yRaw topLeft)
        && (Coord.xRaw point < Coord.xRaw bottomRight)
        && (Coord.yRaw point < Coord.yRaw bottomRight)


intersection : Bounds units -> Bounds units -> Maybe (Bounds units)
intersection a b =
    let
        ( Quantity.Quantity aLeft, Quantity.Quantity aTop ) =
            a.topLeft

        ( Quantity.Quantity aRight, Quantity.Quantity aBottom ) =
            a.bottomRight

        ( Quantity.Quantity bLeft, Quantity.Quantity bTop ) =
            b.topLeft

        ( Quantity.Quantity bRight, Quantity.Quantity bBottom ) =
            b.bottomRight

        left =
            max aLeft bLeft

        top =
            max aTop bTop

        right =
            min aRight bRight

        bottom =
            min aBottom bBottom
    in
    if left < right && top < bottom then
        Just
            { topLeft = ( Quantity.unsafe left, Quantity.unsafe top )
            , bottomRight = ( Quantity.unsafe right, Quantity.unsafe bottom )
            }

    else
        Nothing


fromTopLeftAndSize : Coord units -> Coord units -> Bounds units
fromTopLeftAndSize topLeft size =
    { topLeft = topLeft
    , bottomRight = Coord.plus size topLeft
    }
        |> fix


shrink : Quantity Int units -> Bounds units -> Bounds units
shrink amount { topLeft, bottomRight } =
    { topLeft = Coord.plus ( amount, amount ) topLeft
    , bottomRight = bottomRight |> Coord.minus ( amount, amount )
    }
        |> fix


fix : Bounds units -> Bounds units
fix { topLeft, bottomRight } =
    { topLeft = Coord.componentMin topLeft bottomRight
    , bottomRight = Coord.componentMax topLeft bottomRight
    }
