module Bounds exposing (Bounds, fromTopLeftAndSize, intersection, shrink)

import Coord
import Quantity


type alias Bounds units =
    { topLeft : Coord.Coord units, bottomRight : Coord.Coord units }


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


fromTopLeftAndSize : Coord.Coord units -> Coord.Coord units -> Bounds units
fromTopLeftAndSize topLeft size =
    { topLeft = topLeft
    , bottomRight = Coord.plus size topLeft
    }
        |> fix


shrink : Quantity.Quantity Int units -> Bounds units -> Bounds units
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
