module Evergreen.V56.Paint.ColorSpace exposing (..)

{-| A colour as three numbers in each space the paint program's sliders can show: RGB, HSL,
HSV and CIELAB (D65). Every number is from 0 to 1, so a slider is the same in every space.
The hue is its degrees / 360, CIELAB's L its value / 100 and its a and b their values / 256 + 0.5.
A colour that CIELAB has but the screen can't show is cut to the nearest one that it can.
-}

import Evergreen.V29.Color exposing (Color)
import Evergreen.V56.Color
import Evergreen.V56.Paint.Types


{-| The channels of a colour (its transparency isn't one of them).
-}
toChannels : Evergreen.V56.Paint.Types.Space -> Color -> ( Float, Float, Float )
toChannels space color =
    let
        ( r, g, b ) =
            rgbOf color
    in
    case space of
        Evergreen.V56.Paint.Types.Rgb ->
            ( r, g, b )

        Evergreen.V56.Paint.Types.Hsl ->
            rgbToHsl r g b

        Evergreen.V56.Paint.Types.Hsv ->
            rgbToHsv r g b

        Evergreen.V56.Paint.Types.Lab ->
            rgbToLab r g b


rgbOf : Color -> ( Float, Float, Float )
rgbOf color =
    let
        n =
            Evergreen.V56.Color.toInt color // 256
    in
    ( toFloat (n // 65536) / 255, toFloat (modBy 256 (n // 256)) / 255, toFloat (modBy 256 n) / 255 )



-- HSL AND HSV


{-| The hue (0 to 1) of a colour, and its largest and smallest channel.
-}
hueOf : Float -> Float -> Float -> ( Float, Float, Float )
hueOf r g b =
    let
        high =
            max r (max g b)

        low =
            min r (min g b)

        d =
            high - low

        sector =
            if d == 0 then
                0

            else if high == r then
                (g - b) / d

            else if high == g then
                (b - r) / d + 2

            else
                (r - g) / d + 4

        hue =
            sector / 6
    in
    ( if hue < 0 then
        hue + 1

      else
        hue
    , high
    , low
    )


rgbToHsl : Float -> Float -> Float -> ( Float, Float, Float )
rgbToHsl r g b =
    let
        ( hue, high, low ) =
            hueOf r g b

        l =
            (high + low) / 2

        s =
            if high == low then
                0

            else
                (high - low) / (1 - abs (2 * l - 1))
    in
    ( hue, s, l )


rgbToHsv : Float -> Float -> Float -> ( Float, Float, Float )
rgbToHsv r g b =
    let
        ( hue, high, low ) =
            hueOf r g b
    in
    ( hue
    , if high == 0 then
        0

      else
        (high - low) / high
    , high
    )



-- CIELAB


{-| The D65 white point.
-}
whiteX : Float
whiteX =
    0.95047


whiteZ : Float
whiteZ =
    1.08883


toLinear : Float -> Float
toLinear c =
    if c <= 0.04045 then
        c / 12.92

    else
        ((c + 0.055) / 1.055) ^ 2.4


labF : Float -> Float
labF t =
    if t > 216 / 24389 then
        t ^ (1 / 3)

    else
        (24389 / 27 * t + 16) / 116


rgbToLab : Float -> Float -> Float -> ( Float, Float, Float )
rgbToLab r g b =
    let
        lr =
            toLinear r

        lg =
            toLinear g

        lb =
            toLinear b

        x =
            0.4124564 * lr + 0.3575761 * lg + 0.1804375 * lb

        y =
            0.2126729 * lr + 0.7151522 * lg + 0.072175 * lb

        z =
            0.0193339 * lr + 0.119192 * lg + 0.9503041 * lb

        fx =
            labF (x / whiteX)

        fy =
            labF y

        fz =
            labF (z / whiteZ)
    in
    ( (116 * fy - 16) / 100, (500 * (fx - fy)) / 256 + 0.5, (200 * (fy - fz)) / 256 + 0.5 )
