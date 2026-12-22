module Evergreen.V56.Emoji exposing (..)

{-| Emoji in text: finding them (`pieces`) and their pictures (`chunks`).

The pictures are Twemoji's, as in at-chat. They are colour pictures, so they are drawn from
the image texture rather than the atlas of glyphs: Sprite lays them out in text, and
ImageCache asks for the ones on screen that aren't in the texture yet.

An emoji is often several characters: a flag is two letters, a family is people held
together by joiners (U+200D), and many are a character followed by a skin tone, or by
U+FE0F, which asks for the picture rather than a plain symbol.

tools/make-emoji.py writes Generated/EmojiList.elm (which emoji there are) and
elm/assets/Emoji: 256 pictures to a file, which starts with where each picture ends (256
big-endian 32-bit numbers, counted from the end of these numbers), then the pictures, each
a 64 x 64 lossless WebP.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Dict exposing (Dict)
import Evergreen.V29.Image
import Evergreen.V56.Image
import LargeData exposing (LargeData)


{-| An image chunk's worth of an emoji's picture: the emoji's number, how many pixels
across and down the whole picture is, and which chunk of it (from the top left, row by row).
-}
type alias Part =
    { emoji : Int, size : Int, chunk : Int }



-- FINDING EMOJI
-- MOVING THROUGH TEXT
-- PICTURES
