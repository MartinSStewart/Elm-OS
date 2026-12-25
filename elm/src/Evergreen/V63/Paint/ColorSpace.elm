module Evergreen.V63.Paint.ColorSpace exposing (..)

{-| A colour as three numbers in each space the paint program's sliders can show: RGB, HSL,
HSV and CIELAB (D65). Every number is from 0 to 1, so a slider is the same in every space.
The hue is its degrees / 360, CIELAB's L its value / 100 and its a and b their values / 256 + 0.5.
A colour that CIELAB has but the screen can't show is cut to the nearest one that it can.
-}

import Evergreen.V57.Color exposing (Color)
import Evergreen.V58.Paint.ColorSpace exposing (hueOf, labF, rgbToHsl, rgbToHsv, rgbToLab, toLinear, whiteX, whiteZ)
import Evergreen.V60.Paint.Types


{-| The channels of a colour (its transparency isn't one of them).
-}
toChannels : Evergreen.V60.Paint.Types.Space -> Color -> ( Float, Float, Float )
toChannels space color =
    let
        ( r, g, b ) =
            rgbOf color
    in
    case space of
        Evergreen.V60.Paint.Types.Rgb ->
            ( r, g, b )

        Evergreen.V60.Paint.Types.Hsl ->
            rgbToHsl r g b

        Evergreen.V60.Paint.Types.Hsv ->
            rgbToHsv r g b

        Evergreen.V60.Paint.Types.Lab ->
            rgbToLab r g b


rgbOf : Color -> ( Float, Float, Float )
rgbOf color =
    let
        n =
            Evergreen.V57.Color.toInt color // 256
    in
    ( toFloat (n // 65536) / 255, toFloat (modBy 256 (n // 256)) / 255, toFloat (modBy 256 n) / 255 )



-- HSL AND HSV
-- CIELAB
