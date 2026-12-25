module Atlas exposing (Write, glyphsBottom, glyphsTop, height, width, writes)

{-| The texture atlas that every triangle samples (see Sprite.elm): 2048 x 4096 pixels,
one byte each, how much of the pixel is covered, 0 to 255. A triangle's colour is
multiplied by it, so the atlas only holds shapes. Elm makes it, from the files in
elm/assets, and sends it to the host (Effect.WriteTexture) each time a program starts; the
host only keeps it, as it does the image texture.

    x 0-300, y 0-200     town-collab's 10 x 18 pixel font (elm/assets/Fonts/pixel-font.webp),
                         25 glyphs to a row, each in a 12 x 20 cell, at 1, 1 in it
                         (Sprite.asciiChars says which is which)
    y 256-3584           the glyphs of Noto Sans that have been on the screen, each drawn the
                         first time it is (ImageCache.elm, Fonts.elm)
    y 3584-4096          the sprites (Sprites.elm, elm/assets/Sprites)

Every glyph of the pixel font and every sprite has its edge pixels repeated once more around it. A
triangle sampled bilinearly blends in the pixels just outside what it shows, and these make those
the shape's own edge rather than a neighbour or nothing. Noto Sans's glyphs have empty pixels around
them, as their boxes have a bit of room.

-}

import Assets.Fonts
import Bytes exposing (Bytes)
import Bytes.Encode
import LargeData
import Sprites
import WebP


width : Int
width =
    2048


height : Int
height =
    4096


{-| The rows that ImageCache puts glyphs in, up to but not including the second.
-}
glyphsTop : Int
glyphsTop =
    256


glyphsBottom : Int
glyphsBottom =
    Sprites.top


{-| Coverage, one byte a pixel, `width` to a row, with the top left one at left, top.
-}
type alias Write =
    { left : Int, top : Int, width : Int, pixels : Bytes }


{-| The atlas as a program starts, without any glyphs of Noto Sans, as writes to make in order.
-}
writes : () -> List Write
writes () =
    pixelFont (LargeData.get Assets.Fonts.pixel_font_webp) :: Sprites.atlasWrites ()



-- THE PIXEL FONT


{-| town-collab's pixel font, its glyphs 10 x 18 and 25 to a row (white on black, in
elm/assets/Fonts/pixel-font.webp), each moved into a 12 x 20 cell at 1, 1, its edge
pixels repeated around it: the atlas's top left 300 x 200.
-}
pixelFont : Bytes -> Write
pixelFont file =
    let
        image =
            WebP.decode file

        cellsWidth =
            300

        cellsHeight =
            200

        glyphs =
            case image of
                Just i ->
                    (i.width // 10) * (i.height // 18)

                Nothing ->
                    0

        cover x y =
            let
                index =
                    (y // 20) * 25 + x // 12

                gx =
                    clamp 0 9 (modBy 12 x - 1)

                gy =
                    clamp 0 17 (modBy 20 y - 1)
            in
            case image of
                Just i ->
                    if index < glyphs && (WebP.pixel (modBy 25 index * 10 + gx) ((index // 25) * 18 + gy) i).green >= 128 then
                        255

                    else
                        0

                Nothing ->
                    0
    in
    { left = 0
    , top = 0
    , width = cellsWidth
    , pixels =
        Bytes.Encode.encode
            (Bytes.Encode.sequence
                (List.concatMap
                    (\y -> List.map (\x -> Bytes.Encode.unsignedInt8 (cover x y)) (List.range 0 (cellsWidth - 1)))
                    (List.range 0 (cellsHeight - 1))
                )
            )
    }
