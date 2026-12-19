module Coord exposing
    ( Coord
    , componentMax
    , componentMin
    , minus
    , origin
    , plus
    , scaleBy
    , toDevice
    , toLocal
    , toTuple
    , toUi
    , x
    , xRaw
    , xy
    , y
    , yRaw
    )

{-| Integer coordinates and sizes in some kind of pixel (Units.UiPixels or
Units.DevicePixels), like town-collab's Coord.
-}

import Quantity
import Units


type alias Coord units =
    ( Quantity.Quantity Int units, Quantity.Quantity Int units )


xy : Int -> Int -> Coord units
xy x_ y_ =
    ( Quantity.Quantity x_, Quantity.Quantity y_ )


scaleBy : Int -> Coord units -> Coord units
scaleBy scale coord =
    xy (xRaw coord * scale) (yRaw coord * scale)


origin : Coord units
origin =
    xy 0 0


x : Coord units -> Quantity.Quantity Int units
x =
    Tuple.first


y : Coord units -> Quantity.Quantity Int units
y =
    Tuple.second


xRaw : Coord units -> Int
xRaw ( Quantity.Quantity x_, _ ) =
    x_


yRaw : Coord units -> Int
yRaw ( _, Quantity.Quantity y_ ) =
    y_


toTuple : Coord units -> ( Int, Int )
toTuple ( Quantity.Quantity x_, Quantity.Quantity y_ ) =
    ( x_, y_ )


plus : Coord units -> Coord units -> Coord units
plus ( dx, dy ) ( px, py ) =
    ( Quantity.plus dx px, Quantity.plus dy py )


{-| `minus a b` is `b - a`, so it reads well in a pipeline: `size |> minus pad`.
-}
minus : Coord units -> Coord units -> Coord units
minus ( dx, dy ) ( px, py ) =
    ( Quantity.minus dx px, Quantity.minus dy py )


toDevice : Units.UiScale -> Coord Units.UiPixels -> Coord Units.DevicePixels
toDevice scale ( px, py ) =
    ( Units.toDevice scale px, Units.toDevice scale py )


toUi : Units.UiScale -> Coord Units.DevicePixels -> Coord Units.UiPixels
toUi scale ( px, py ) =
    ( Units.toUi scale px, Units.toUi scale py )


toLocal : Coord Units.UiPixels -> Coord Units.UiPixels -> Coord Units.LocalUiPixels
toLocal ( Quantity.Quantity uiX, Quantity.Quantity uiY ) ( Quantity.Quantity cursorX, Quantity.Quantity cursorY ) =
    ( cursorX - uiX |> Quantity.Quantity
    , cursorY - uiY |> Quantity.Quantity
    )


componentMin : Coord units -> Coord units -> Coord units
componentMin ( dx, dy ) ( px, py ) =
    ( Quantity.min dx px, Quantity.min dy py )


componentMax : Coord units -> Coord units -> Coord units
componentMax ( dx, dy ) ( px, py ) =
    ( Quantity.max dx px, Quantity.max dy py )
