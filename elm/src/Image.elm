module Image exposing
    ( Chunk
    , Image
    , Pixels
    , chunkFromPixels
    , chunkPixels
    , chunkSize
    , fromPixels
    , shrinkToFit
    )

{-| Pictures in colour, such as the paint program's canvas: a grid of 32 x 32 pixel
chunks. Each chunk is its pixels as `Bytes`, row by row, 4 bytes a pixel (red, green,
blue, alpha: what Effect.WriteImage takes), with a hash of them.

Sprite.image draws one. Its chunks go to the image texture when they are on screen
(ImageCache.elm), found there by their hashes: a chunk that changes gets a new hash and
goes again, and the same pixels anywhere, in another picture or a screenshot, share a
place. So drawing an image never sends anything that the texture has already.

-}

import Array exposing (Array)
import Bytes exposing (Bytes, Endianness(..))
import Bytes.Decode as BD
import Bytes.Encode as BE


{-| `across` chunks to a row, row by row.
-}
type alias Image =
    { across : Int
    , chunks : Array Chunk
    }


{-| A picture as its pixels, row by row, `width` to a row, each 0xRRGGBBAA (as
Color.toInt): what Png and Jpeg decode, and `fromPixels` makes an Image of.
-}
type alias Pixels =
    { width : Int
    , height : Int
    , pixels : Array Int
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
    { hash = hash pixels
    , pixels = BE.encode (BE.sequence (List.map (BE.unsignedInt32 BE) (Array.toList pixels)))
    }


{-| A chunk's pixels, as `chunkFromPixels` takes them.
-}
chunkPixels : Chunk -> Array Int
chunkPixels chunk =
    BD.decode
        (BD.loop ( chunkSize * chunkSize, [] )
            (\( n, pixels ) ->
                if n <= 0 then
                    BD.succeed (BD.Done (List.reverse pixels))

                else
                    BD.map (\pixel -> BD.Loop ( n - 1, pixel :: pixels )) (BD.unsignedInt32 BE)
            )
        )
        chunk.pixels
        |> Maybe.withDefault []
        |> Array.fromList


{-| A hash of the pixels: three polynomial hashes modulo primes just under 2^26 (about 78
bits), the first two side by side in one Int. Not cryptographic, but different pixels
colliding by chance is so unlikely that the same hash is taken to mean the same pixels.
Plain arithmetic whose every step stays below 2^53, so JavaScript and eco's native code
agree (Bitwise is 32-bit in one and 64-bit in the other).
-}
hash : Array Int -> ( Int, Int )
hash pixels =
    let
        ( ( a, b ), c ) =
            Array.foldl
                (\pixel ( ( first, second ), third ) ->
                    ( ( modBy 67108859 (first * 16777619 + pixel)
                      , modBy 67108837 (second * 31415821 + pixel)
                      )
                    , modBy 67108819 (third * 22695477 + pixel)
                    )
                )
                ( ( 1, 7 ), 13 )
                pixels
    in
    ( a * 67108864 + b, c )


{-| An image from pixels row by row, each 0xRRGGBBAA, `width` to a row. The chunks at the
right and bottom edges are filled out with transparent pixels.
-}
fromPixels : Pixels -> Image
fromPixels picture =
    let
        across =
            (picture.width + chunkSize - 1) // chunkSize

        down =
            (picture.height + chunkSize - 1) // chunkSize

        pixelAt x y =
            if x < picture.width && y < picture.height then
                Array.get (y * picture.width + x) picture.pixels |> Maybe.withDefault 0

            else
                0

        chunkAt index =
            let
                left =
                    modBy across index * chunkSize

                top =
                    index // across * chunkSize
            in
            chunkFromPixels
                (Array.initialize (chunkSize * chunkSize)
                    (\i -> pixelAt (left + modBy chunkSize i) (top + i // chunkSize))
                )
    in
    { across = across
    , chunks = Array.initialize (across * down) chunkAt
    }


{-| Makes a picture at most `limit` pixels across and down, by averaging each square of
pixels (of a whole number of them a side) into one. One that fits is left as it is.
-}
shrinkToFit : Int -> Pixels -> Pixels
shrinkToFit limit picture =
    let
        factor =
            (max picture.width picture.height + limit - 1) // limit
    in
    if factor <= 1 then
        picture

    else
        let
            width =
                picture.width // factor

            height =
                picture.height // factor

            channel shift pixel =
                modBy 256 (pixel // shift)

            average x y =
                let
                    samples =
                        List.concatMap
                            (\dy ->
                                List.map
                                    (\dx ->
                                        Array.get ((y * factor + dy) * picture.width + x * factor + dx) picture.pixels
                                            |> Maybe.withDefault 0
                                    )
                                    (List.range 0 (factor - 1))
                            )
                            (List.range 0 (factor - 1))

                    count =
                        factor * factor

                    mean shift =
                        List.foldl (\pixel sum -> sum + channel shift pixel) 0 samples // count
                in
                mean 16777216 * 16777216 + mean 65536 * 65536 + mean 256 * 256 + mean 1
        in
        { width = width
        , height = height
        , pixels = Array.initialize (width * height) (\i -> average (modBy width i) (i // width))
        }
