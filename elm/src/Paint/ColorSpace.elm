module Paint.ColorSpace exposing (channelNames, channelText, fromChannels, toChannels)

{-| A colour as three numbers in each space the paint program's sliders can show: RGB, HSL,
HSV and CIELAB (D65). Every number is from 0 to 1, so a slider is the same in every space.
The hue is its degrees / 360, CIELAB's L its value / 100 and its a and b their values / 256 + 0.5.
A colour that CIELAB has but the screen can't show is cut to the nearest one that it can.
-}

import Color
import Paint.Types


{-| What the three sliders are called.
-}
channelNames : Paint.Types.Space -> ( String, String, String )
channelNames space =
    case space of
        Paint.Types.Rgb ->
            ( "R", "G", "B" )

        Paint.Types.Hsl ->
            ( "H", "S", "L" )

        Paint.Types.Hsv ->
            ( "H", "S", "V" )

        Paint.Types.Lab ->
            ( "L", "a", "b" )


{-| A channel's number (0 to 1) as the text next to its slider: 0 to 255 for RGB, degrees
for a hue, percent for the rest, and CIELAB's own numbers.
-}
channelText : Paint.Types.Space -> Int -> Float -> String
channelText space channel value =
    case ( space, channel ) of
        ( Paint.Types.Rgb, _ ) ->
            String.fromInt (round (value * 255))

        ( Paint.Types.Lab, 0 ) ->
            String.fromInt (round (value * 100))

        ( Paint.Types.Lab, _ ) ->
            String.fromInt (round ((value - 0.5) * 256))

        ( _, 0 ) ->
            String.fromInt (round (value * 360)) ++ "°"

        _ ->
            String.fromInt (round (value * 100)) ++ "%"


{-| The channels of a colour (its transparency isn't one of them).
-}
toChannels : Paint.Types.Space -> Color.Color -> ( Float, Float, Float )
toChannels space color =
    let
        ( r, g, b ) =
            rgbOf color
    in
    case space of
        Paint.Types.Rgb ->
            ( r, g, b )

        Paint.Types.Hsl ->
            rgbToHsl r g b

        Paint.Types.Hsv ->
            rgbToHsv r g b

        Paint.Types.Lab ->
            rgbToLab r g b


{-| The colour with these channels and this transparency (0 to 255).
-}
fromChannels : Paint.Types.Space -> Int -> ( Float, Float, Float ) -> Color.Color
fromChannels space alpha ( a, b, c ) =
    let
        ( r, g, bl ) =
            case space of
                Paint.Types.Rgb ->
                    ( a, b, c )

                Paint.Types.Hsl ->
                    hslToRgb a b c

                Paint.Types.Hsv ->
                    hsvToRgb a b c

                Paint.Types.Lab ->
                    labToRgb a b c

        byte x =
            round (clamp 0 1 x * 255)
    in
    Color.rgba255 (byte r) (byte g) (byte bl) alpha


rgbOf : Color.Color -> ( Float, Float, Float )
rgbOf color =
    let
        n =
            Color.toInt color // 256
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


{-| The red, green and blue of a hue (0 to 1) at full strength.
-}
hueRgb : Float -> ( Float, Float, Float )
hueRgb hue =
    let
        h =
            hue * 6
    in
    ( ramp h, ramp (h + 4), ramp (h + 2) )


{-| 1 for 2 of every 6 steps, 0 for 2 of them, and a slope between.
-}
ramp : Float -> Float
ramp x =
    clamp 0 1 (abs (wrap6 x - 3) - 1)


wrap6 : Float -> Float
wrap6 x =
    x - 6 * toFloat (floor (x / 6))


hslToRgb : Float -> Float -> Float -> ( Float, Float, Float )
hslToRgb h s l =
    let
        ( r, g, b ) =
            hueRgb h

        chroma =
            (1 - abs (2 * l - 1)) * s

        shift x =
            (x - 0.5) * chroma + l
    in
    ( shift r, shift g, shift b )


hsvToRgb : Float -> Float -> Float -> ( Float, Float, Float )
hsvToRgb h s v =
    let
        ( r, g, b ) =
            hueRgb h

        mix x =
            v * (1 - s + s * x)
    in
    ( mix r, mix g, mix b )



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


fromLinear : Float -> Float
fromLinear c =
    if c <= 0.0031308 then
        c * 12.92

    else
        1.055 * (clamp 0 1 c ^ (1 / 2.4)) - 0.055


labF : Float -> Float
labF t =
    if t > 216 / 24389 then
        t ^ (1 / 3)

    else
        (24389 / 27 * t + 16) / 116


labFInverse : Float -> Float
labFInverse t =
    if t ^ 3 > 216 / 24389 then
        t ^ 3

    else
        (116 * t - 16) / (24389 / 27)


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


labToRgb : Float -> Float -> Float -> ( Float, Float, Float )
labToRgb l a b =
    let
        fy =
            (l * 100 + 16) / 116

        fx =
            fy + (a - 0.5) * 256 / 500

        fz =
            fy - (b - 0.5) * 256 / 200

        x =
            whiteX * labFInverse fx

        y =
            labFInverse fy

        z =
            whiteZ * labFInverse fz
    in
    ( fromLinear (3.2404542 * x - 1.5371385 * y - 0.4985314 * z)
    , fromLinear (-0.969266 * x + 1.8760108 * y + 0.041556 * z)
    , fromLinear (0.0556434 * x - 0.2040259 * y + 1.0572252 * z)
    )
