module Image exposing
    ( Chunk
    , Image
    , Pixels
    , Rows
    , Sums
    , addRow
    , chunkFromPixels
    , chunkPixels
    , chunkSize
    , fromArray
    , fromPixels
    , pixelAt
    , rows
    , shrink
    , shrinkFactor
    , shrunkBy
    , toArray
    , toPixels
    , turn
    )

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
import FlatArray exposing (FlatArray)
import PictureInfo


{-| `across` chunks to a row, row by row.
-}
type alias Image =
    { across : Int
    , chunks : Array Chunk
    }


{-| A picture as its pixels: a `FlatArray` for each row of them, top to bottom, each 0xRRGGBBAA (as
Color.toInt). What Png, Jpeg and WebP decode, and `fromPixels` makes an Image of.
-}
type alias Pixels =
    { width : Int
    , height : Int
    , rows : FlatArray (FlatArray Int)
    }


{-| A picture from its pixels one after another, row by row, `width` to a row.
-}
fromArray : Int -> Int -> Array Int -> Pixels
fromArray width height pixels =
    { width = width
    , height = height
    , rows =
        FlatArray.initialize height
            (\y -> FlatArray.initialize width (\x -> Array.get (y * width + x) pixels |> Maybe.withDefault 0))
    }


{-| The pixels one after another, as `fromArray` takes them.
-}
toArray : Pixels -> Array Int
toArray picture =
    FlatArray.foldr (\row done -> FlatArray.foldr (::) done row) [] picture.rows
        |> Array.fromList


{-| The pixel at x, y; 0 outside the picture.
-}
pixelAt : Pixels -> Int -> Int -> Int
pixelAt picture x y =
    case FlatArray.get y picture.rows of
        Just row ->
            FlatArray.get x row |> Maybe.withDefault 0

        Nothing ->
            0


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
                    Bytes.Decode.map
                        (\pixel -> Bytes.Decode.Loop ( n - 1, pixel :: pixels ))
                        (Bytes.Decode.unsignedInt32 Bytes.BE)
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


{-| An image from a picture's pixels. The chunks at the right and bottom edges are filled out with
transparent pixels.
-}
fromPixels : Pixels -> Image
fromPixels picture =
    let
        across =
            (picture.width + chunkSize - 1) // chunkSize

        down =
            (picture.height + chunkSize - 1) // chunkSize

        -- A chunk's rows of pixels, from the `y`th up to its `top`, before `done`.
        chunkRows : Int -> Int -> Int -> List Int -> List Int
        chunkRows left top y done =
            if y < top then
                done

            else
                chunkRows left
                    top
                    (y - 1)
                    (rowPart
                        (FlatArray.get y picture.rows |> Maybe.withDefault FlatArray.empty)
                        left
                        (left + chunkSize - 1)
                        done
                    )
    in
    { across = across
    , chunks =
        Array.initialize (across * down)
            (\index ->
                let
                    top =
                        index // across * chunkSize
                in
                chunkFromList (chunkRows (modBy across index * chunkSize) top (top + chunkSize - 1) [])
            )
    }


{-| The pixels of a row from `first` to `x`, before `done`; 0 past its end.
-}
rowPart : FlatArray Int -> Int -> Int -> List Int -> List Int
rowPart row first x done =
    if x < first then
        done

    else
        rowPart row first (x - 1) ((FlatArray.get x row |> Maybe.withDefault 0) :: done)


{-| A decoded picture's rows on their way to `Pixels`, shrunk as they come so the
picture is at most `limit` pixels across and down: each square of pixels (of a whole
number of them a side) is averaged into one. A picture that fits is left as it is. Only
the shrunk rows are kept, so a big picture never has all its pixels in memory at once.
-}
type alias Rows =
    { factor : Int
    , width : Int
    , height : Int
    , sums : List Sums
    , inGroup : Int
    , seen : Int
    , rows : List (FlatArray Int)
    }


{-| The pixels added up so far for one of the shrunk picture's, two numbers in each Int: red times
2^26 plus green, and blue times 2^26 plus alpha. (By arithmetic, as Bitwise is 32-bit in
JavaScript. The sums stay below 2^26 up to a factor of 512.)
-}
type alias Sums =
    { redGreen : Int
    , blueAlpha : Int
    }


{-| Ready for the rows of a `width` x `height` picture.
-}
rows : Int -> Int -> Int -> Rows
rows limit width height =
    shrunkBy (shrinkFactor limit width height) width height


{-| How many pixels across and down become one, for a picture to be at most `limit` across and down.
-}
shrinkFactor : Int -> Int -> Int -> Int
shrinkFactor limit width height =
    max 1 ((max width height + limit - 1) // limit)


{-| Ready for the rows of a `width` x `height` picture, to be shrunk by this factor.
-}
shrunkBy : Int -> Int -> Int -> Rows
shrunkBy factor width height =
    { factor = factor
    , width = width // factor
    , height = height // factor
    , sums = []
    , inGroup = 0
    , seen = 0
    , rows = []
    }


{-| The next row, top to bottom: its pixels from left to right, each 0xRRGGBBAA.
-}
addRow : List Int -> Rows -> Rows
addRow row shrinking =
    let
        factor =
            shrinking.factor
    in
    if factor == 1 then
        { shrinking | rows = FlatArray.fromList row :: shrinking.rows, seen = shrinking.seen + 1 }

    else if shrinking.seen >= shrinking.height * factor then
        shrinking

    else
        let
            -- The last pixel first.
            sums =
                addSums factor factor shrinking.width row 0 0 shrinking.sums []
        in
        if shrinking.inGroup + 1 == factor then
            { shrinking
                | rows = FlatArray.fromList (averages (factor * factor) sums []) :: shrinking.rows
                , sums = []
                , inGroup = 0
                , seen = shrinking.seen + 1
            }

        else
            { shrinking | sums = List.reverse sums, inGroup = shrinking.inGroup + 1, seen = shrinking.seen + 1 }


{-| `sums` with a row's pixels added, `factor` of them to each of the `left` still to do: `count` more
to the one being added up, in `redGreen` and `blueAlpha`. A group's first row has no sums before it.
-}
addSums : Int -> Int -> Int -> List Int -> Int -> Int -> List Sums -> List Sums -> List Sums
addSums factor count left row redGreen blueAlpha sums done =
    if left <= 0 then
        done

    else if count <= 0 then
        case sums of
            sum :: rest ->
                addSums
                    factor
                    factor
                    (left - 1)
                    row
                    0
                    0
                    rest
                    ({ redGreen = redGreen + sum.redGreen, blueAlpha = blueAlpha + sum.blueAlpha } :: done)

            [] ->
                addSums factor factor (left - 1) row 0 0 [] ({ redGreen = redGreen, blueAlpha = blueAlpha } :: done)

    else
        case row of
            pixel :: rest ->
                addSums factor
                    (count - 1)
                    left
                    rest
                    (redGreen
                        + Bitwise.shiftRightZfBy 24 pixel
                        * 67108864
                        + Bitwise.and 255 (Bitwise.shiftRightZfBy 16 pixel)
                    )
                    (blueAlpha + Bitwise.and 255 (Bitwise.shiftRightZfBy 8 pixel) * 67108864 + Bitwise.and 255 pixel)
                    sums
                    done

            [] ->
                addSums factor 0 left [] redGreen blueAlpha sums done


{-| The pixels whose sums (of `count` pixels each) these are, turned around, before `done`.
-}
averages : Int -> List Sums -> List Int -> List Int
averages count sums done =
    case sums of
        { redGreen, blueAlpha } :: rest ->
            averages count
                rest
                ((redGreen // 67108864 // count * 16777216)
                    + (modBy 67108864 redGreen // count * 65536)
                    + (blueAlpha // 67108864 // count * 256)
                    + (modBy 67108864 blueAlpha // count)
                    :: done
                )

        [] ->
            done


{-| The picture, once every row is in.
-}
toPixels : Rows -> Pixels
toPixels shrinking =
    { width = shrinking.width
    , height = shrinking.height
    , rows = FlatArray.fromList (List.reverse shrinking.rows)
    }


{-| A picture's pixels shrunk to at most `limit` across and down, as `rows` does it.
-}
shrink : Int -> Pixels -> Pixels
shrink limit picture =
    if max picture.width picture.height <= limit then
        picture

    else
        FlatArray.foldl (\row shrinking -> addRow (FlatArray.toList row) shrinking)
            (rows limit picture.width picture.height)
            picture.rows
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

        -- `pixel` gives the upright picture's pixel at x, y.
        rearranged : Int -> Int -> (Int -> Int -> Int) -> Pixels
        rearranged width height pixel =
            { width = width
            , height = height
            , rows = FlatArray.initialize height (\y -> FlatArray.initialize width (\x -> pixel x y))
            }
    in
    case orientation of
        PictureInfo.TopLeft ->
            picture

        PictureInfo.TopRight ->
            rearranged picture.width picture.height (\x y -> pixelAt picture (lastX - x) y)

        PictureInfo.BottomRight ->
            rearranged picture.width picture.height (\x y -> pixelAt picture (lastX - x) (lastY - y))

        PictureInfo.BottomLeft ->
            rearranged picture.width picture.height (\x y -> pixelAt picture x (lastY - y))

        PictureInfo.LeftTop ->
            rearranged picture.height picture.width (\x y -> pixelAt picture y x)

        PictureInfo.RightTop ->
            rearranged picture.height picture.width (\x y -> pixelAt picture y (lastY - x))

        PictureInfo.RightBottom ->
            rearranged picture.height picture.width (\x y -> pixelAt picture (lastX - y) (lastY - x))

        PictureInfo.LeftBottom ->
            rearranged picture.height picture.width (\x y -> pixelAt picture (lastX - y) x)
