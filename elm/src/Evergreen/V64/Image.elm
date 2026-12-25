module Evergreen.V64.Image exposing (..)

{-| Pictures in colour, such as the paint program's canvas: a grid of 32 x 32 pixel
chunks. Each chunk is its pixels as `Bytes`, row by row, 4 bytes a pixel (red, green,
blue, alpha: what Effect.WriteTexture takes), with a hash of them.

Sprite.image draws one. Its chunks go to the texture atlas when they are on screen
(ImageCache.elm), found there by their hashes: a chunk that changes gets a new hash and
goes again, and the same pixels anywhere, in another picture or a screenshot, share a
place. So drawing an image never sends anything that the texture has already.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V56.PictureInfo
import FlatArray exposing (FlatArray)


{-| `across` chunks to a row, row by row.
-}
type alias Image =
    { across : Int
    , chunks : Array Chunk
    }


type alias Chunk =
    { hash : ( Int, Int )
    , pixels : Bytes
    }


chunkSize : Int
chunkSize =
    32


{-| A chunk from its 1024 pixels, row by row, each 0xRRGGBBAA (as Color.toInt).
-}
chunkFromPixels : Array Int -> Chunk
chunkFromPixels pixels =
    chunkFromList (Array.toList pixels)


chunkFromList : List Int -> Chunk
chunkFromList pixels =
    { hash = hash pixels 1 7 13
    , pixels = Bytes.Encode.encode (Bytes.Encode.sequence (List.map (Bytes.Encode.unsignedInt32 Bytes.BE) pixels))
    }


{-| A hash of the pixels: three polynomial hashes modulo primes just under 2^26 (about 78
bits), the first two side by side in one Int. Not cryptographic, but different pixels
colliding by chance is so unlikely that the same hash is taken to mean the same pixels.
Plain arithmetic whose every step stays below 2^53, so JavaScript and eco's native code
agree (Bitwise is 32-bit in one and 64-bit in the other).
-}
hash : List Int -> Int -> Int -> Int -> ( Int, Int )
hash pixels first second third =
    case pixels of
        pixel :: rest ->
            hash rest
                (modBy 67108859 (first * 16777619 + pixel))
                (modBy 67108837 (second * 31415821 + pixel))
                (modBy 67108819 (third * 22695477 + pixel))

        [] ->
            ( first * 67108864 + second, third )
