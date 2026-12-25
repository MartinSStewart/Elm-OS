module Evergreen.V63.Atlas exposing (..)

{-| The texture atlas that every triangle samples (see Sprite.elm): 2048 x 6144 pixels of
4 bytes each: red, green, blue and alpha, not premultiplied. A triangle's colour is multiplied by it.
Elm makes it and sends it to the host (Effect.WriteTexture); the host only keeps it. What is there as a
program starts is from the files in elm/assets.

    x 0-300, y 0-200     town-collab's 10 x 18 pixel font (elm/assets/Fonts/pixel-font.webp),
                         25 glyphs to a row, each in a 12 x 20 cell, at 1, 1 in it
                         (Sprite.asciiChars says which is which)
    y 256-3584           the glyphs of Noto Sans that have been on the screen, each drawn the
                         first time it is (ImageCache.elm, Fonts.elm)
    y 3584-4096          the sprites (Sprites.elm, elm/assets/Sprites)
    y 4096-6144          the pictures on the screen, emoji too, in chunks of 32 x 32 (Image.elm, ImageCache.elm)

Glyphs and sprites are white, with how much of each pixel they cover as its alpha, so that they show in the
triangle's colour.

Every glyph of the pixel font and every sprite has its edge pixels repeated once more around it. A
triangle sampled bilinearly blends in the pixels just outside what it shows, and these make those
the shape's own edge rather than a neighbour or nothing. Noto Sans's glyphs have empty pixels around
them, as their boxes have a bit of room.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Evergreen.V58.Sprites
import LargeData


width : Int
width =
    2048


height : Int
height =
    6144


{-| The rows that ImageCache puts glyphs in, up to but not including the second.
-}
glyphsTop : Int
glyphsTop =
    256


{-| The first row of the pictures, which go on to the end of the atlas.
-}
picturesTop : Int
picturesTop =
    4096



-- THE PIXEL FONT
