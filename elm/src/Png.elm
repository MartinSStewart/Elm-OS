module Png exposing (decode, isPng)

{-| Reads PNG pictures (<https://www.w3.org/TR/png-3/>): every colour type and bit
depth, interlaced (Adam7) or not, transparency from `tRNS`.

The pixels come out of Inflate a row at a time; each row is unfiltered, turned into
red, green, blue and alpha, and handed to Image.Rows, which shrinks the picture as it
goes. So only a row or two of the full-size picture is ever in memory (all of it for an
interlaced one, whose rows come in seven passes).

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import FlatArray exposing (FlatArray)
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
    , data : List Bytes
    }


noBytes : Bytes
noBytes =
    Bytes.Encode.encode (Bytes.Encode.sequence [])


signature : List Int
signature =
    [ 137, 80, 78, 71, 13, 10, 26, 10 ]


{-| Whether the bytes start like a PNG file.
-}
isPng : Bytes -> Bool
isPng bytes =
    Bytes.Decode.decode (bytesList 8) bytes == Just signature


{-| The picture, shrunk to at most `limit` pixels across and down (Image.rows).
-}
decode : Int -> Bytes -> Result String Image.Pixels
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
                                        , palette = paletteColors found.palette found.transparency []
                                        , transparentGrey = transparentGrey header found.transparency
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
                                    Bytes.Encode.encode
                                        (Bytes.Encode.sequence (List.map Bytes.Encode.bytes (List.reverse found.data)))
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
                                        Bytes.Decode.bytes length
                                            |> Bytes.Decode.map (\data -> chunk kind [] data found)

                                     else
                                        bytesList length |> Bytes.Decode.map (\data -> chunk kind data noBytes found)
                                    )
                                        |> Bytes.Decode.andThen
                                            (\step ->
                                                Bytes.Decode.unsignedInt32 Bytes.BE |> Bytes.Decode.map (\_ -> step)
                                            )
                                )
                    )
        )


chunk : String -> List Int -> Bytes -> Chunks -> Bytes.Decode.Step Chunks Chunks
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
above, unfiltered (its pixels, if `isWhole`, or else its bytes). An interlaced picture's passes are kept (`passRows` the rows of this
one, last first, `passes` the finished ones, last first) and put together at the end.
-}
type alias Unfiltering =
    { header : Header
    , palette : FlatArray Int
    , transparentGrey : Int
    , pass : Int
    , passWidth : Int
    , passHeight : Int
    , y : Int
    , previous : List Int
    , passRows : List (FlatArray Int)
    , passes : List (List (FlatArray Int))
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
        { state
            | pass = 0
            , passWidth = header.width
            , passHeight = header.height
            , y = 0
            , previous = noRow header header.width
        }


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
                , previous = noRow state.header width
            }


{-| Whether every pixel is 3 or 4 whole bytes: red, green, blue and maybe alpha.
-}
isWhole : Header -> Bool
isWhole header =
    header.depth == 8 && (header.colorType == 2 || header.colorType == 6)


{-| What the first row of a pass has above it.
-}
noRow : Header -> Int -> List Int
noRow header width =
    if isWhole header then
        List.repeat width 0

    else
        List.repeat (rowBytes header width) 0


addRow : List Int -> Unfiltering -> Unfiltering
addRow raw state =
    let
        header =
            state.header

        current =
            case raw of
                filter :: bytes ->
                    if isWhole header then
                        List.reverse (unfilterPixels (header.colorType == 6) filter bytes state.previous 0 0 [])

                    else
                        unfilter filter bytes (max 1 (channels header.colorType * header.depth // 8)) state.previous

                [] ->
                    []

        pixels =
            if isWhole header then
                current

            else if header.colorType == 3 && header.depth == 8 then
                List.map (\index -> FlatArray.get index state.palette |> Maybe.withDefault 0xFF) current

            else
                toPixels state (FlatArray.fromList current) state.passWidth
    in
    if header.interlaced then
        let
            passRows =
                FlatArray.fromList pixels :: state.passRows
        in
        if state.y + 1 >= state.passHeight then
            startPass (state.pass + 1) { state | passes = List.reverse passRows :: state.passes, passRows = [] }

        else
            { state | y = state.y + 1, previous = current, passRows = passRows }

    else
        { state
            | y = state.y + 1
            , previous = current
            , shrinking = Image.addRow pixels state.shrinking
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

        passes : FlatArray (FlatArray (FlatArray Int))
        passes =
            FlatArray.fromList (List.map FlatArray.fromList (List.reverse state.passes))

        -- Which pass each pixel of an 8 x 8 square is in.
        passOf : FlatArray Int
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
                        |> List.filter
                            (\( _, p ) ->
                                modBy p.dx (x - p.x) == 0 && x >= p.x && modBy p.dy (y - p.y) == 0 && y >= p.y
                            )
                        |> List.head
                        |> Maybe.map Tuple.first
                        |> Maybe.withDefault 0
                )

        row y =
            List.map
                (\x ->
                    let
                        p =
                            FlatArray.get (modBy 8 y * 8 + modBy 8 x) passOf |> Maybe.withDefault 0

                        pass =
                            passAt p
                    in
                    FlatArray.get p passes
                        |> Maybe.andThen (FlatArray.get ((y - pass.y) // pass.dy))
                        |> Maybe.andThen (FlatArray.get ((x - pass.x) // pass.dx))
                        |> Maybe.withDefault 0
                )
                (List.range 0 (header.width - 1))
    in
    List.foldl (\y shrinking -> Image.addRow (row y) shrinking) state.shrinking (List.range 0 (header.height - 1))


{-| A row's pixels before its filter (each 0xRRGGBBAA), the last first. `ups` are the pixels of the
row above from here on, and `left` and `upLeft` the ones before this one in both.
-}
unfilterPixels : Bool -> Int -> List Int -> List Int -> Int -> Int -> List Int -> List Int
unfilterPixels hasAlpha filter bytes ups left upLeft done =
    case ups of
        up :: upRest ->
            case bytes of
                red :: green :: blue :: rest ->
                    let
                        color =
                            (unfiltered filter red (byteOf 24 left) (byteOf 24 up) (byteOf 24 upLeft) * 16777216)
                                + (unfiltered filter green (byteOf 16 left) (byteOf 16 up) (byteOf 16 upLeft) * 65536)
                                + (unfiltered filter blue (byteOf 8 left) (byteOf 8 up) (byteOf 8 upLeft) * 256)
                    in
                    if hasAlpha then
                        case rest of
                            alpha :: alphaRest ->
                                let
                                    pixel =
                                        color + unfiltered filter alpha (byteOf 0 left) (byteOf 0 up) (byteOf 0 upLeft)
                                in
                                unfilterPixels hasAlpha filter alphaRest upRest pixel up (pixel :: done)

                            [] ->
                                done

                    else
                        unfilterPixels hasAlpha filter rest upRest (color + 255) up (color + 255 :: done)

                _ ->
                    done

        [] ->
            done


byteOf : Int -> Int -> Int
byteOf shift pixel =
    Bitwise.and 255 (Bitwise.shiftRightZfBy shift pixel)


{-| A byte before its filter, from the ones to its left, above it, and above that to the left.
-}
unfiltered : Int -> Int -> Int -> Int -> Int -> Int
unfiltered filter byte left up upLeft =
    Bitwise.and 255
        (byte
            + (case filter of
                1 ->
                    left

                2 ->
                    up

                3 ->
                    (left + up) // 2

                4 ->
                    paeth left up upLeft

                _ ->
                    0
              )
        )


{-| A row's bytes before its filter, `previous` being those of the row above, already unfiltered.
-}
unfilter : Int -> List Int -> Int -> List Int -> List Int
unfilter filter bytes step previous =
    case filter of
        0 ->
            bytes

        2 ->
            List.map2 (\byte up -> Bitwise.and 0xFF (byte + up)) bytes previous

        _ ->
            List.reverse (unfilterBytes filter step bytes previous previous 0 [])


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

                                upLeft =
                                    if started then
                                        upLeft0

                                    else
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
                                (unfiltered filter byte left up upLeft :: done)

                        [] ->
                            done

                [] ->
                    done

        [] ->
            done


at : Int -> FlatArray Int -> Int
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


{-| The palette's colours, each 0xRRGGBBAA, from its bytes and tRNS's.
-}
paletteColors : List Int -> List Int -> List Int -> FlatArray Int
paletteColors palette transparency done =
    case palette of
        red :: green :: blue :: rest ->
            paletteColors rest
                (List.drop 1 transparency)
                (red
                    * 16777216
                    + green
                    * 65536
                    + blue
                    * 256
                    + (List.head transparency |> Maybe.withDefault 255)
                    :: done
                )

        _ ->
            FlatArray.fromList (List.reverse done)


{-| The grey that tRNS makes transparent, 16 bits wide, or -1.
-}
transparentGrey : Header -> List Int -> Int
transparentGrey header transparency =
    case transparency of
        high :: low :: _ ->
            if header.colorType == 0 then
                high * 256 + low

            else
                -1

        _ ->
            -1


{-| A row's pixels, each 0xRRGGBBAA, from its unfiltered bytes.
-}
toPixels : Unfiltering -> FlatArray Int -> Int -> List Int
toPixels state row width =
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

        greyAlpha value =
            if state.transparentGrey < 0 then
                255

            else if depth == 16 then
                if state.transparentGrey // 256 == value then
                    0

                else
                    255

            else if state.transparentGrey == value then
                0

            else
                255

        pixel : Int -> Int
        pixel p =
            case header.colorType of
                0 ->
                    let
                        value =
                            sample p
                    in
                    scale value * 0x01010100 + greyAlpha value

                2 ->
                    sample (p * 3) * 16777216 + sample (p * 3 + 1) * 65536 + sample (p * 3 + 2) * 256 + 255

                3 ->
                    FlatArray.get (sample p) state.palette |> Maybe.withDefault 0xFF

                4 ->
                    sample (p * 2) * 0x01010100 + sample (p * 2 + 1)

                _ ->
                    sample (p * 4)
                        * 16777216
                        + sample (p * 4 + 1)
                        * 65536
                        + sample (p * 4 + 2)
                        * 256
                        + sample (p * 4 + 3)
    in
    List.map pixel (List.range 0 (width - 1))
