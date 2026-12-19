module Atlas exposing (Write, height, width, writes)

{-| The texture atlas that every triangle samples (see Sprite.elm): 2048 x 4096 pixels,
one byte each, how much of the pixel is covered, 0 to 255. A triangle's colour is
multiplied by it, so the atlas only holds shapes. Elm makes it, from the files in
elm/assets, and sends it to the host (Effect.WriteTexture) each time a program starts; the
host only keeps it, as it does the image texture.

    x 0-300, y 0-200     town-collab's 10 x 18 pixel font (elm/assets/Fonts/pixel-font.webp),
                         25 glyphs to a row, each in a 12 x 20 cell, at 1, 1 in it
                         (Sprite.asciiChars says which is which)
    y 3584-4096          the sprites (Sprites.elm, elm/assets/Sprites)
    everywhere else      Noto Sans (regular, bold, italic, bold italic) at a few sizes,
                         antialiased, each glyph at four quarter-pixel offsets
                         (elm/assets/Fonts/noto-sans.rle, which tools/make-noto-sans.py
                         draws; it keeps clear of the top left 304 x 256 and of the rows
                         from 3584 down; NotoSans.elm says where each glyph is)

Every glyph and sprite has its edge pixels repeated once more around it. A triangle
sampled bilinearly blends in the pixels just outside what it shows, and these make those
the shape's own edge rather than a neighbour or nothing.

-}

import Assets.Fonts
import Bitwise
import ByteWords
import Bytes
import Bytes.Encode
import FlatArray
import LargeData
import Sprites
import WebP


width : Int
width =
    2048


height : Int
height =
    4096


{-| Coverage, one byte a pixel, `width` to a row, with the top left one at left, top.
-}
type alias Write =
    { left : Int, top : Int, width : Int, pixels : Bytes.Bytes }


{-| The whole atlas, as writes to make in order (later ones over earlier ones). Made
afresh each time it is asked for (it is 8 MiB: a program sends it as it starts, and
doesn't keep it).
-}
writes : () -> List Write
writes () =
    notoSans (LargeData.get Assets.Fonts.noto_sans_rle)
        :: pixelFont (LargeData.get Assets.Fonts.pixel_font_webp)
        :: Sprites.atlasWrites ()



-- NOTO SANS


{-| Noto Sans's glyphs over the whole atlas, run-length coded: a 0 byte is followed by
how many 0s (1-255) it stands for, and any other byte is itself. Read four pixels at a
time into 32-bit words, and written out 64 KiB at a time.
-}
notoSans : Bytes.Bytes -> Write
notoSans rle =
    let
        words =
            ByteWords.fromBytes rle

        size =
            Bytes.width rle

        total =
            width * height
    in
    { left = 0
    , top = 0
    , width = width
    , pixels = Bytes.Encode.encode (Bytes.Encode.sequence (List.reverse (chunks words size total 0 { at = 0, zeros = 0 } [])))
    }


chunkWords : Int
chunkWords =
    16384


{-| The atlas's pixels from `out` on, as chunks (last first), from where `state` has got
to in the run-length coded bytes.
-}
chunks : FlatArray.FlatArray Int -> Int -> Int -> Int -> { at : Int, zeros : Int } -> List Bytes.Encode.Encoder -> List Bytes.Encode.Encoder
chunks words size total out state done =
    if out >= total then
        done

    else
        let
            ( chunk, after ) =
                chunkOf words size (min chunkWords ((total - out) // 4)) state []
        in
        chunks words size total (out + 4 * chunkWords) after (Bytes.Encode.bytes (Bytes.Encode.encode (Bytes.Encode.sequence (List.reverse chunk))) :: done)


{-| `left` more words of pixels, each four pixels, the first the lowest byte.
-}
chunkOf : FlatArray.FlatArray Int -> Int -> Int -> { at : Int, zeros : Int } -> List Bytes.Encode.Encoder -> ( List Bytes.Encode.Encoder, { at : Int, zeros : Int } )
chunkOf words size left state done =
    if left <= 0 then
        ( done, state )

    else if state.zeros >= 4 then
        chunkOf words size (left - 1) { state | zeros = state.zeros - 4 } (Bytes.Encode.unsignedInt32 Bytes.LE 0 :: done)

    else
        let
            ( lowest, s0 ) =
                next words size state

            ( low, s1 ) =
                next words size s0

            ( high, s2 ) =
                next words size s1

            ( highest, s3 ) =
                next words size s2
        in
        chunkOf words size (left - 1) s3 (Bytes.Encode.unsignedInt32 Bytes.LE (lowest + 256 * low + 65536 * high + 16777216 * highest) :: done)


{-| The next pixel.
-}
next : FlatArray.FlatArray Int -> Int -> { at : Int, zeros : Int } -> ( Int, { at : Int, zeros : Int } )
next words size state =
    if state.zeros > 0 then
        ( 0, { state | zeros = state.zeros - 1 } )

    else if state.at >= size then
        ( 0, state )

    else
        let
            b =
                byte state.at words
        in
        if b == 0 then
            ( 0, { at = state.at + 2, zeros = byte (state.at + 1) words - 1 } )

        else
            ( b, { at = state.at + 1, zeros = 0 } )


byte : Int -> FlatArray.FlatArray Int -> Int
byte i words =
    case FlatArray.get (Bitwise.shiftRightBy 2 i) words of
        Just w ->
            Bitwise.and 255 (Bitwise.shiftRightZfBy (8 * Bitwise.and i 3) w)

        Nothing ->
            0



-- THE PIXEL FONT


{-| town-collab's pixel font, its glyphs 10 x 18 and 25 to a row (white on black, in
elm/assets/Fonts/pixel-font.webp), each moved into a 12 x 20 cell at 1, 1, its edge
pixels repeated around it: the atlas's top left 300 x 200.
-}
pixelFont : Bytes.Bytes -> Write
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
