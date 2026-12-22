module Image exposing
    ( Chunk
    , Image
    , Pixels
    , Rows
    , addRow
    , chunkFromPixels
    , chunkPixels
    , chunkSize
    , fromPixels
    , rows
    , shrink
    , toPixels
    , turn
    )

{-| Pictures in colour, such as the paint program's canvas: a grid of 32 x 32 pixel
chunks. Each chunk is its pixels as `Bytes`, row by row, 4 bytes a pixel (red, green,
blue, alpha: what Effect.WriteTexture takes for the image texture), with a hash of them.

Sprite.image draws one. Its chunks go to the image texture when they are on screen
(ImageCache.elm), found there by their hashes: a chunk that changes gets a new hash and
goes again, and the same pixels anywhere, in another picture or a screenshot, share a
place. So drawing an image never sends anything that the texture has already.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import FlatArray exposing (FlatArray)
import PictureInfo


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
    , pixels = Bytes.Encode.encode (Bytes.Encode.sequence (List.map (Bytes.Encode.unsignedInt32 Bytes.BE) (Array.toList pixels)))
    }


{-| A chunk's pixels, as `chunkFromPixels` takes them.
-}
chunkPixels : Chunk -> Array Int
chunkPixels chunk =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( chunkSize * chunkSize, [] )
            (\( n, pixels ) ->
                if n <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse pixels))

                else
                    Bytes.Decode.map (\pixel -> Bytes.Decode.Loop ( n - 1, pixel :: pixels )) (Bytes.Decode.unsignedInt32 Bytes.BE)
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


{-| A decoded picture's rows on their way to `Pixels`, shrunk as they come so the
picture is at most `limit` pixels across and down: each square of pixels (of a whole
number of them a side) is averaged into one. A picture that fits is left as it is. Only
the shrunk rows are kept, so a big picture never has all its pixels in memory at once.
-}
type alias Rows =
    { factor : Int
    , width : Int
    , height : Int
    , sums : FlatArray Int
    , inGroup : Int
    , seen : Int
    , rows : List (FlatArray Int)
    }


{-| Ready for the rows of a `width` x `height` picture.
-}
rows : Int -> Int -> Int -> Rows
rows limit width height =
    let
        factor =
            max 1 ((max width height + limit - 1) // limit)
    in
    { factor = factor
    , width = width // factor
    , height = height // factor
    , sums = FlatArray.empty
    , inGroup = 0
    , seen = 0
    , rows = []
    }


{-| The next row, top to bottom: 4 numbers a pixel, red, green, blue and alpha, each 0
to 255.
-}
addRow : FlatArray Int -> Rows -> Rows
addRow row shrinking =
    let
        factor =
            shrinking.factor
    in
    if factor == 1 then
        { shrinking | rows = row :: shrinking.rows, seen = shrinking.seen + 1 }

    else if shrinking.seen >= shrinking.height * factor then
        shrinking

    else
        let
            sums =
                FlatArray.initialize (shrinking.width * 4)
                    (\i ->
                        (FlatArray.get i shrinking.sums |> Maybe.withDefault 0)
                            + sumAcross row ((i // 4) * factor * 4 + modBy 4 i) factor 0
                    )
        in
        if shrinking.inGroup + 1 == factor then
            { shrinking
                | rows = FlatArray.map (\sum -> sum // (factor * factor)) sums :: shrinking.rows
                , sums = FlatArray.empty
                , inGroup = 0
                , seen = shrinking.seen + 1
            }

        else
            { shrinking | sums = sums, inGroup = shrinking.inGroup + 1, seen = shrinking.seen + 1 }


{-| `count` of a row's numbers, every 4th from `at`, added up.
-}
sumAcross : FlatArray Int -> Int -> Int -> Int -> Int
sumAcross row at count sum =
    if count <= 0 then
        sum

    else
        sumAcross row (at + 4) (count - 1) (sum + (FlatArray.get at row |> Maybe.withDefault 0))


{-| The picture, once every row is in.
-}
toPixels : Rows -> Pixels
toPixels shrinking =
    let
        all =
            FlatArray.fromList (List.reverse shrinking.rows)

        width =
            shrinking.width

        pixel i =
            case FlatArray.get (i // width) all of
                Just row ->
                    let
                        at =
                            modBy width i * 4

                        channel c =
                            FlatArray.get (at + c) row |> Maybe.withDefault 0
                    in
                    channel 0 * 16777216 + channel 1 * 65536 + channel 2 * 256 + channel 3

                Nothing ->
                    0
    in
    { width = width
    , height = shrinking.height
    , pixels = Array.initialize (width * shrinking.height) pixel
    }


{-| A picture's pixels shrunk to at most `limit` across and down, as `rows` does it.
-}
shrink : Int -> Pixels -> Pixels
shrink limit picture =
    let
        rowAt : Int -> FlatArray Int
        rowAt y =
            FlatArray.initialize (picture.width * 4)
                (\i ->
                    let
                        pixel : Int
                        pixel =
                            Array.get (y * picture.width + i // 4) picture.pixels |> Maybe.withDefault 0
                    in
                    case modBy 4 i of
                        0 ->
                            pixel // 16777216

                        1 ->
                            modBy 256 (pixel // 65536)

                        2 ->
                            modBy 256 (pixel // 256)

                        _ ->
                            modBy 256 pixel
                )
    in
    if max picture.width picture.height <= limit then
        picture

    else
        List.range 0 (picture.height - 1)
            |> List.foldl (\y shrinking -> addRow (rowAt y) shrinking) (rows limit picture.width picture.height)
            |> toPixels


{-| A picture whose pixels are as the camera's sensor had them, turned upright.
-}
turn : PictureInfo.Orientation -> Pixels -> Pixels
turn orientation picture =
    let
        lastX : Int
        lastX =
            picture.width - 1

        lastY : Int
        lastY =
            picture.height - 1

        -- `from` is where in the file the pixel at x, y of the upright picture is.
        rearranged : Int -> Int -> (Int -> Int -> ( Int, Int )) -> Pixels
        rearranged width height from =
            { width = width
            , height = height
            , pixels =
                Array.initialize (width * height)
                    (\i ->
                        let
                            ( x, y ) =
                                from (modBy width i) (i // width)
                        in
                        Array.get (y * picture.width + x) picture.pixels |> Maybe.withDefault 0
                    )
            }
    in
    case orientation of
        PictureInfo.TopLeft ->
            picture

        PictureInfo.TopRight ->
            rearranged picture.width picture.height (\x y -> ( lastX - x, y ))

        PictureInfo.BottomRight ->
            rearranged picture.width picture.height (\x y -> ( lastX - x, lastY - y ))

        PictureInfo.BottomLeft ->
            rearranged picture.width picture.height (\x y -> ( x, lastY - y ))

        PictureInfo.LeftTop ->
            rearranged picture.height picture.width (\x y -> ( y, x ))

        PictureInfo.RightTop ->
            rearranged picture.height picture.width (\x y -> ( y, lastY - x ))

        PictureInfo.RightBottom ->
            rearranged picture.height picture.width (\x y -> ( lastX - y, lastY - x ))

        PictureInfo.LeftBottom ->
            rearranged picture.height picture.width (\x y -> ( lastX - y, x ))
