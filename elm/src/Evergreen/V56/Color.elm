module Evergreen.V56.Color exposing (..)

{-| Colours, packed as 0xRRGGBBAA, which is how the render port carries them.
The palette started as town-collab's and is now a dark theme.
-}

import Evergreen.V29.Color exposing (Color(..))


{-| Plain arithmetic rather than Bitwise, whose operations are 32-bit signed and
would turn red values over 127 negative.
-}
rgba255 : Int -> Int -> Int -> Int -> Color
rgba255 r g b a =
    Color (clamp 0 255 r * 16777216 + clamp 0 255 g * 65536 + clamp 0 255 b * 256 + clamp 0 255 a)


rgb255 : Int -> Int -> Int -> Color
rgb255 r g b =
    rgba255 r g b 255


toInt : Color -> Int
toInt (Color c) =
    c


black : Color
black =
    rgb255 0 0 0


white : Color
white =
    rgb255 255 255 255



-- The palette. Everything outside this module picks its colours from here, so
-- that the whole OS changes theme in one place. It is a dark theme.


outlineColor : Color
outlineColor =
    rgb255 108 99 93


{-| Windows.
-}
fillColor : Color
fillColor =
    rgb255 44 41 39


{-| The faint dots over windows (Ui.windowBorderAndFill), a little lighter than `fillColor`.
-}
dotGridColor : Color
dotGridColor =
    rgb255 78 73 69


{-| Buttons.
-}
fillColor2 : Color
fillColor2 =
    rgb255 64 59 56


{-| Text inputs.
-}
fillColor3 : Color
fillColor3 =
    rgb255 30 28 27


focusedUiColor : Color
focusedUiColor =
    rgb255 90 140 255



-- Elm code in the Code app (ElmSyntax.elm), on fillColor3 or focusedInputColor (the cursor's line). Names
-- and everything else are textColor.
