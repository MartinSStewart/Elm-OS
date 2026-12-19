module Png exposing (decode, isPng)

{-| Reads PNG pictures (<https://www.w3.org/TR/png-3/>): every colour type and bit
depth, interlaced (Adam7) or not, transparency from `tRNS`.

The pixels come out of Inflate a row at a time; each row is unfiltered, turned into
red, green, blue and alpha, and handed to Image.Rows, which shrinks the picture as it
goes. So only a row or two of the full-size picture is ever in memory (all of it for an
interlaced one, whose rows come in seven passes).

-}

import Bitwise
import Bytes
import Bytes.Decode
import Bytes.Encode
import FlatArray
import Image
import Inflate


type alias Header =
    { width : Int
    , height : Int
    , depth : Int
    , colorType : Int
    , interlaced : Bool
    }


type alias Chunks =
    { header : Maybe Header
    , palette : List Int
    , transparency : List Int
    , data : List Bytes.Bytes
    }


noBytes : Bytes.Bytes
noBytes =
    Bytes.Encode.encode (Bytes.Encode.sequence [])


signature : List Int
signature =
    [ 137, 80, 78, 71, 13, 10, 26, 10 ]


{-| Whether the bytes start like a PNG file.
-}
isPng : Bytes.Bytes -> Bool
isPng bytes =
    Bytes.Decode.decode (bytesList 8) bytes == Just signature


{-| The picture, shrunk to at most `limit` pixels across and down (Image.rows).
-}
decode : Int -> Bytes.Bytes -> Result String Image.Pixels
decode limit bytes =
    if not (isPng bytes) then
        Err "not a PNG"

    else
        case Bytes.Decode.decode (Bytes.Decode.bytes 8 |> Bytes.Decode.andThen (\_ -> chunks)) bytes of
            Just found ->
                case found.header of
                    Just header ->
                        if header.width <= 0 || header.height <= 0 || header.width * header.height > 16000000 then
                            Err "PNG too big"

                        else if not (validDepth header) then
                            Err "unknown PNG colour type"

                        else
                            let
                                start =
                                    firstPass header
                                        { header = header
                                        , palette = FlatArray.fromList found.palette
                                        , transparency = FlatArray.fromList found.transparency
                                        , pass = 0
                                        , passWidth = 0
                                        , passHeight = 0
                                        , y = 0
                                        , previous = []
                                        , passRows = []
                                        , passes = []
                                        , shrinking = Image.rows limit header.width header.height
                                        }

                                data =
                                    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.bytes (List.reverse found.data)))
                            in
                            case Inflate.zlib (rowBytes header header.width + 1) unfiltering start data of
                                Just done ->
                                    if header.interlaced then
                                        Ok (Image.toPixels (deinterlace done))

                                    else
                                        Ok (Image.toPixels done.shrinking)

                                Nothing ->
                                    Err "broken PNG data"

                    Nothing ->
                        Err "PNG without a header"

            Nothing ->
                Err "broken PNG"


bytesList : Int -> Bytes.Decode.Decoder (List Int)
bytesList n =
    Bytes.Decode.loop ( n, [] )
        (\( left, acc ) ->
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

            else
                Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: acc )) Bytes.Decode.unsignedInt8
        )


{-| The chunks up to IEND (or the end of the file).
-}
chunks : Bytes.Decode.Decoder Chunks
chunks =
    Bytes.Decode.loop { header = Nothing, palette = [], transparency = [], data = [] }
        (\found ->
            Bytes.Decode.unsignedInt32 Bytes.BE
                |> Bytes.Decode.andThen
                    (\length ->
                        Bytes.Decode.string 4
                            |> Bytes.Decode.andThen
                                (\kind ->
                                    (if kind == "IDAT" then
                                        Bytes.Decode.bytes length |> Bytes.Decode.map (\data -> chunk kind [] data found)

                                     else
                                        bytesList length |> Bytes.Decode.map (\data -> chunk kind data noBytes found)
                                    )
                                        |> Bytes.Decode.andThen (\step -> Bytes.Decode.unsignedInt32 Bytes.BE |> Bytes.Decode.map (\_ -> step))
                                )
                    )
        )


chunk : String -> List Int -> Bytes.Bytes -> Chunks -> Bytes.Decode.Step Chunks Chunks
chunk kind data bytes found =
    case kind of
        "IHDR" ->
            case data of
                wa :: wb :: wc :: wd :: ha :: hb :: hc :: hd :: depth :: colorType :: _ :: _ :: interlace :: _ ->
                    Bytes.Decode.Loop
                        { found
                            | header =
                                Just
                                    { width = ((wa * 256 + wb) * 256 + wc) * 256 + wd
                                    , height = ((ha * 256 + hb) * 256 + hc) * 256 + hd
                                    , depth = depth
                                    , colorType = colorType
                                    , interlaced = interlace /= 0
                                    }
                        }

                _ ->
                    Bytes.Decode.Done found

        "PLTE" ->
            Bytes.Decode.Loop { found | palette = data }

        "tRNS" ->
            Bytes.Decode.Loop { found | transparency = data }

        "IDAT" ->
            Bytes.Decode.Loop { found | data = bytes :: found.data }

        "IEND" ->
            Bytes.Decode.Done found

        _ ->
            Bytes.Decode.Loop found


channels : Int -> Int
channels colorType =
    case colorType of
        2 ->
            3

        4 ->
            2

        6 ->
            4

        _ ->
            1


validDepth : Header -> Bool
validDepth header =
    case header.colorType of
        0 ->
            List.member header.depth [ 1, 2, 4, 8, 16 ]

        3 ->
            List.member header.depth [ 1, 2, 4, 8 ]

        2 ->
            List.member header.depth [ 8, 16 ]

        4 ->
            List.member header.depth [ 8, 16 ]

        6 ->
            List.member header.depth [ 8, 16 ]

        _ ->
            False


{-| The bytes of a row `width` pixels wide, without its filter byte.
-}
rowBytes : Header -> Int -> Int
rowBytes header width =
    (width * channels header.colorType * header.depth + 7) // 8



-- ROWS


{-| What is done with the rows as they come out of Inflate. `pass` is the Adam7 pass (0
for a picture that isn't interlaced, then 7 once every row is in), `previous` the row
above, unfiltered. An interlaced picture's passes are kept (`passRows` the rows of this
one, last first, `passes` the finished ones, last first) and put together at the end.
-}
type alias Unfiltering =
    { header : Header
    , palette : FlatArray.FlatArray Int
    , transparency : FlatArray.FlatArray Int
    , pass : Int
    , passWidth : Int
    , passHeight : Int
    , y : Int
    , previous : List Int
    , passRows : List (FlatArray.FlatArray Int)
    , passes : List (List (FlatArray.FlatArray Int))
    , shrinking : Image.Rows
    }


unfiltering : Inflate.Rows Unfiltering
unfiltering =
    { next =
        \state ->
            if state.pass >= 7 then
                0

            else
                rowBytes state.header state.passWidth + 1
    , row = addRow
    }


{-| The passes of Adam7: where each starts, across and down, and how far apart its
pixels are.
-}
type alias Pass =
    { x : Int, y : Int, dx : Int, dy : Int }


adam7 : List Pass
adam7 =
    [ { x = 0, y = 0, dx = 8, dy = 8 }
    , { x = 4, y = 0, dx = 8, dy = 8 }
    , { x = 0, y = 4, dx = 4, dy = 8 }
    , { x = 2, y = 0, dx = 4, dy = 4 }
    , { x = 0, y = 2, dx = 2, dy = 4 }
    , { x = 1, y = 0, dx = 2, dy = 2 }
    , { x = 0, y = 1, dx = 1, dy = 2 }
    ]


passAt : Int -> Pass
passAt i =
    List.drop i adam7 |> List.head |> Maybe.withDefault { x = 0, y = 0, dx = 1, dy = 1 }


{-| The size of the pass, in pixels.
-}
passSize : Header -> Int -> ( Int, Int )
passSize header i =
    let
        pass =
            passAt i
    in
    ( max 0 ((header.width - pass.x + pass.dx - 1) // pass.dx)
    , max 0 ((header.height - pass.y + pass.dy - 1) // pass.dy)
    )


{-| Gets ready for the first rows: the whole picture, or Adam7's first pass that has any.
-}
firstPass : Header -> Unfiltering -> Unfiltering
firstPass header state =
    if header.interlaced then
        startPass 0 state

    else
        { state | pass = 0, passWidth = header.width, passHeight = header.height, y = 0, previous = List.repeat (rowBytes header header.width) 0 }


{-| Starts pass `i`, or the first after it that has pixels (passes without any have no
rows in the data); 7 once there are none left.
-}
startPass : Int -> Unfiltering -> Unfiltering
startPass i state =
    if i >= 7 then
        { state | pass = 7 }

    else
        let
            ( width, height ) =
                passSize state.header i
        in
        if width == 0 || height == 0 then
            startPass (i + 1) { state | passes = [] :: state.passes }

        else
            { state
                | pass = i
                , passWidth = width
                , passHeight = height
                , y = 0
                , previous = List.repeat (rowBytes state.header width) 0
            }


addRow : List Int -> Unfiltering -> Unfiltering
addRow raw state =
    let
        header =
            state.header

        bytesPerPixel =
            max 1 (channels header.colorType * header.depth // 8)

        unfiltered =
            unfilter raw bytesPerPixel state.previous

        rgba =
            toRgba state (FlatArray.fromList unfiltered) state.passWidth
    in
    if header.interlaced then
        if state.y + 1 >= state.passHeight then
            startPass (state.pass + 1) { state | passes = List.reverse (rgba :: state.passRows) :: state.passes, passRows = [] }

        else
            { state | y = state.y + 1, previous = unfiltered, passRows = rgba :: state.passRows }

    else
        { state
            | y = state.y + 1
            , previous = unfiltered
            , shrinking = Image.addRow rgba state.shrinking
            , pass =
                if state.y + 1 >= state.passHeight then
                    7

                else
                    0
        }


{-| An interlaced picture's rows, from its seven passes.
-}
deinterlace : Unfiltering -> Image.Rows
deinterlace state =
    let
        header =
            state.header

        passes : FlatArray.FlatArray (FlatArray.FlatArray (FlatArray.FlatArray Int))
        passes =
            FlatArray.fromList (List.map FlatArray.fromList (List.reverse state.passes))

        -- Which pass each pixel of an 8 x 8 square is in.
        passOf : FlatArray.FlatArray Int
        passOf =
            FlatArray.initialize 64
                (\i ->
                    let
                        x =
                            modBy 8 i

                        y =
                            i // 8
                    in
                    List.indexedMap Tuple.pair adam7
                        |> List.filter (\( _, p ) -> modBy p.dx (x - p.x) == 0 && x >= p.x && modBy p.dy (y - p.y) == 0 && y >= p.y)
                        |> List.head
                        |> Maybe.map Tuple.first
                        |> Maybe.withDefault 0
                )

        row y =
            FlatArray.initialize (header.width * 4)
                (\i ->
                    let
                        x =
                            i // 4

                        p =
                            FlatArray.get (modBy 8 y * 8 + modBy 8 x) passOf |> Maybe.withDefault 0

                        pass =
                            passAt p
                    in
                    FlatArray.get p passes
                        |> Maybe.andThen (FlatArray.get ((y - pass.y) // pass.dy))
                        |> Maybe.andThen (FlatArray.get (((x - pass.x) // pass.dx) * 4 + modBy 4 i))
                        |> Maybe.withDefault 0
                )
    in
    List.foldl (\y shrinking -> Image.addRow (row y) shrinking) state.shrinking (List.range 0 (header.height - 1))


{-| A row's bytes before its filter: `raw` is its filter byte and its bytes, `previous`
the row above, already unfiltered.
-}
unfilter : List Int -> Int -> List Int -> List Int
unfilter raw step previous =
    case raw of
        filter :: bytes ->
            case filter of
                0 ->
                    bytes

                2 ->
                    List.map2 (\byte up -> Bitwise.and 0xFF (byte + up)) bytes previous

                _ ->
                    List.reverse (unfilterBytes filter step bytes previous previous 0 [])

        [] ->
            []


{-| The bytes of a row filtered with Sub, Average or Paeth, which each depend on the one
before (`step` bytes back, the same channel of the pixel to the left): the last first.
`ups` are the bytes of the row above from here on, `upLefts` from `step` bytes back
(from the start, for the first `step` bytes).
-}
unfilterBytes : Int -> Int -> List Int -> List Int -> List Int -> Int -> List Int -> List Int
unfilterBytes filter step bytes ups upLefts i done =
    case bytes of
        byte :: rest ->
            case ups of
                up :: upRest ->
                    case upLefts of
                        upLeft0 :: upLeftRest ->
                            let
                                started =
                                    i >= step

                                left =
                                    if started then
                                        listAt (step - 1) done

                                    else
                                        0

                                predicted =
                                    case filter of
                                        1 ->
                                            left

                                        3 ->
                                            (left + up) // 2

                                        4 ->
                                            paeth left
                                                up
                                                (if started then
                                                    upLeft0

                                                 else
                                                    0
                                                )

                                        _ ->
                                            0
                            in
                            unfilterBytes filter
                                step
                                rest
                                upRest
                                (if started then
                                    upLeftRest

                                 else
                                    upLefts
                                )
                                (i + 1)
                                (Bitwise.and 0xFF (byte + predicted) :: done)

                        [] ->
                            done

                [] ->
                    done

        [] ->
            done


at : Int -> FlatArray.FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


listAt : Int -> List Int -> Int
listAt i list =
    case list of
        x :: rest ->
            if i <= 0 then
                x

            else
                listAt (i - 1) rest

        [] ->
            0


paeth : Int -> Int -> Int -> Int
paeth a b c =
    let
        p =
            a + b - c

        pa =
            abs (p - a)

        pb =
            abs (p - b)

        pc =
            abs (p - c)
    in
    if pa <= pb && pa <= pc then
        a

    else if pb <= pc then
        b

    else
        c


{-| A row's pixels from its unfiltered bytes: red, green, blue and alpha, 4 numbers a
pixel.
-}
toRgba : Unfiltering -> FlatArray.FlatArray Int -> Int -> FlatArray.FlatArray Int
toRgba state row width =
    let
        header =
            state.header

        depth =
            header.depth

        -- Sample `k` of the row (the high byte of a 16-bit one).
        sample k =
            if depth == 8 then
                at k row

            else if depth == 16 then
                at (2 * k) row

            else
                let
                    perByte =
                        8 // depth
                in
                Bitwise.and (Bitwise.shiftLeftBy depth 1 - 1)
                    (Bitwise.shiftRightBy (8 - depth * (modBy perByte k + 1)) (at (k // perByte) row))

        scale value =
            case depth of
                1 ->
                    value * 255

                2 ->
                    value * 85

                4 ->
                    value * 17

                _ ->
                    value

        -- tRNS for greyscale holds the transparent sample, 16 bits wide.
        transparentGrey =
            if header.colorType == 0 && FlatArray.length state.transparency >= 2 then
                at 0 state.transparency * 256 + at 1 state.transparency

            else
                -1

        greyAlpha k =
            if transparentGrey < 0 then
                255

            else if depth == 16 then
                if transparentGrey // 256 == sample k then
                    0

                else
                    255

            else if transparentGrey == sample k then
                0

            else
                255

        channel : Int -> Int -> Int
        channel p c =
            case header.colorType of
                0 ->
                    if c == 3 then
                        greyAlpha p

                    else
                        scale (sample p)

                2 ->
                    if c == 3 then
                        255

                    else
                        sample (p * 3 + c)

                3 ->
                    let
                        index =
                            sample p
                    in
                    if c == 3 then
                        FlatArray.get index state.transparency |> Maybe.withDefault 255

                    else
                        at (index * 3 + c) state.palette

                4 ->
                    if c == 3 then
                        sample (p * 2 + 1)

                    else
                        sample (p * 2)

                _ ->
                    sample (p * 4 + c)
    in
    if header.colorType == 6 && depth == 8 then
        row

    else
        FlatArray.initialize (width * 4) (\i -> channel (Bitwise.shiftRightBy 2 i) (Bitwise.and i 3))
