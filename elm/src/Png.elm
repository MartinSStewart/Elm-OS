module Png exposing (decode, isPng)

{-| Reads PNG pictures (<https://www.w3.org/TR/png-3/>): every colour type and bit
depth, transparency from `tRNS`, but not interlaced (Adam7) ones.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes, Endianness(..))
import Bytes.Decode as BD
import Image exposing (Pixels)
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
    , palette : Array Int
    , transparency : List Int
    , data : List (List Int)
    }


signature : List Int
signature =
    [ 137, 80, 78, 71, 13, 10, 26, 10 ]


{-| Whether the bytes start like a PNG file.
-}
isPng : Bytes -> Bool
isPng bytes =
    BD.decode (bytesList 8) bytes == Just signature


decode : Bytes -> Result String Pixels
decode bytes =
    if not (isPng bytes) then
        Err "not a PNG"

    else
        case BD.decode (BD.bytes 8 |> BD.andThen (\_ -> chunks)) bytes of
            Just found ->
                case found.header of
                    Just header ->
                        if header.interlaced then
                            Err "interlaced PNG"

                        else if header.width <= 0 || header.height <= 0 || header.width * header.height > 16000000 then
                            Err "PNG too big"

                        else
                            case Inflate.zlib (expectedBytes header) (Array.fromList (List.concat (List.reverse found.data))) of
                                Just raw ->
                                    pixelsOf header found raw

                                Nothing ->
                                    Err "broken PNG data"

                    Nothing ->
                        Err "PNG without a header"

            Nothing ->
                Err "broken PNG"


{-| How many bytes the pixels are before compression: each row's filter byte and its bytes.
-}
expectedBytes : Header -> Int
expectedBytes header =
    ((header.width * channels header.colorType * header.depth + 7) // 8 + 1) * header.height


bytesList : Int -> BD.Decoder (List Int)
bytesList n =
    BD.loop ( n, [] )
        (\( left, acc ) ->
            if left <= 0 then
                BD.succeed (BD.Done (List.reverse acc))

            else
                BD.map (\byte -> BD.Loop ( left - 1, byte :: acc )) BD.unsignedInt8
        )


{-| The chunks up to IEND (or the end of the file).
-}
chunks : BD.Decoder Chunks
chunks =
    BD.loop { header = Nothing, palette = Array.empty, transparency = [], data = [] }
        (\found ->
            BD.unsignedInt32 BE
                |> BD.andThen
                    (\length ->
                        BD.string 4
                            |> BD.andThen
                                (\kind ->
                                    bytesList length
                                        |> BD.andThen
                                            (\data ->
                                                BD.unsignedInt32 BE
                                                    |> BD.map (\_ -> chunk kind data found)
                                            )
                                )
                    )
        )


chunk : String -> List Int -> Chunks -> BD.Step Chunks Chunks
chunk kind data found =
    case kind of
        "IHDR" ->
            case data of
                wa :: wb :: wc :: wd :: ha :: hb :: hc :: hd :: depth :: colorType :: _ :: _ :: interlace :: _ ->
                    BD.Loop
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
                    BD.Done found

        "PLTE" ->
            BD.Loop { found | palette = Array.fromList (paletteColors data) }

        "tRNS" ->
            BD.Loop { found | transparency = data }

        "IDAT" ->
            BD.Loop { found | data = data :: found.data }

        "IEND" ->
            BD.Done found

        _ ->
            BD.Loop found


paletteColors : List Int -> List Int
paletteColors data =
    case data of
        r :: g :: b :: rest ->
            rgba r g b 255 :: paletteColors rest

        _ ->
            []


rgba : Int -> Int -> Int -> Int -> Int
rgba r g b a =
    r * 16777216 + g * 65536 + b * 256 + a



-- PIXELS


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


pixelsOf : Header -> Chunks -> Array Int -> Result String Pixels
pixelsOf header found raw =
    let
        bitsPerPixel =
            channels header.colorType * header.depth

        rowBytes =
            (header.width * bitsPerPixel + 7) // 8

        -- For the filters: the byte this many before is the same channel of the pixel to the left.
        step =
            max 1 (bitsPerPixel // 8)

        validDepth =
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
    in
    if not validDepth then
        Err "unknown PNG colour type"

    else if Array.length raw < (rowBytes + 1) * header.height then
        Err "PNG data cut short"

    else
        let
            rows : Int -> Array Int -> List (List Int) -> List (List Int)
            rows y previous acc =
                if y >= header.height then
                    List.reverse acc

                else
                    let
                        start =
                            y * (rowBytes + 1)

                        row =
                            unfilter
                                (Array.get start raw |> Maybe.withDefault 0)
                                step
                                previous
                                (Array.slice (start + 1) (start + 1 + rowBytes) raw)
                    in
                    rows (y + 1) row (rowPixels header found row :: acc)
        in
        Ok
            { width = header.width
            , height = header.height
            , pixels = Array.fromList (List.concat (rows 0 (Array.repeat rowBytes 0) []))
            }


{-| A row's bytes before its filter: `previous` is the row above, already unfiltered.
-}
unfilter : Int -> Int -> Array Int -> Array Int -> Array Int
unfilter filter step previous row =
    let
        at array i =
            Array.get i array |> Maybe.withDefault 0
    in
    case filter of
        0 ->
            row

        2 ->
            Array.indexedMap (\i byte -> Bitwise.and 0xFF (byte + at previous i)) row

        _ ->
            Array.foldl
                (\byte ( i, out ) ->
                    let
                        left =
                            if i >= step then
                                at out (i - step)

                            else
                                0

                        up =
                            at previous i

                        upLeft =
                            if i >= step then
                                at previous (i - step)

                            else
                                0

                        predicted =
                            case filter of
                                1 ->
                                    left

                                3 ->
                                    (left + up) // 2

                                _ ->
                                    paeth left up upLeft
                    in
                    ( i + 1, Array.push (Bitwise.and 0xFF (byte + predicted)) out )
                )
                ( 0, Array.empty )
                row
                |> Tuple.second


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


{-| A row's pixels from its unfiltered bytes.
-}
rowPixels : Header -> Chunks -> Array Int -> List Int
rowPixels header found row =
    let
        bytes =
            Array.toList row

        samples : List Int
        samples =
            if header.depth == 16 then
                -- The high byte of each.
                List.indexedMap Tuple.pair bytes
                    |> List.filterMap
                        (\( i, byte ) ->
                            if modBy 2 i == 0 then
                                Just byte

                            else
                                Nothing
                        )

            else if header.depth == 8 then
                bytes

            else
                List.concatMap (unpack header.depth) bytes |> List.take (header.width * channels header.colorType)

        scale : Int -> Int
        scale sample =
            case header.depth of
                1 ->
                    sample * 255

                2 ->
                    sample * 85

                4 ->
                    sample * 17

                _ ->
                    sample

        transparentGrey : Maybe Int
        transparentGrey =
            case found.transparency of
                high :: low :: _ ->
                    if header.colorType == 0 then
                        Just (high * 256 + low)

                    else
                        Nothing

                _ ->
                    Nothing

        grey sample =
            let
                value =
                    scale sample

                alpha =
                    -- tRNS for greyscale holds the transparent sample, 16-bit wide.
                    case transparentGrey of
                        Just t ->
                            if (header.depth == 16 && t // 256 == sample) || (header.depth < 16 && t == sample) then
                                0

                            else
                                255

                        Nothing ->
                            255
            in
            rgba value value value alpha

        transparency : Array Int
        transparency =
            Array.fromList found.transparency
    in
    case header.colorType of
        0 ->
            List.map grey samples

        3 ->
            List.map
                (\index ->
                    let
                        color =
                            Array.get index found.palette |> Maybe.withDefault 255

                        alpha =
                            Array.get index transparency |> Maybe.withDefault 255
                    in
                    color - 255 + alpha
                )
                samples

        2 ->
            groups3 samples []

        4 ->
            greyAlpha samples []

        _ ->
            groups4 samples []


unpack : Int -> Int -> List Int
unpack depth byte =
    let
        perByte =
            8 // depth

        mask =
            Bitwise.shiftLeftBy depth 1 - 1
    in
    List.map
        (\i -> Bitwise.and mask (Bitwise.shiftRightBy (8 - depth * (i + 1)) byte))
        (List.range 0 (perByte - 1))


groups3 : List Int -> List Int -> List Int
groups3 samples acc =
    case samples of
        r :: g :: b :: rest ->
            groups3 rest (rgba r g b 255 :: acc)

        _ ->
            List.reverse acc


groups4 : List Int -> List Int -> List Int
groups4 samples acc =
    case samples of
        r :: g :: b :: a :: rest ->
            groups4 rest (rgba r g b a :: acc)

        _ ->
            List.reverse acc


greyAlpha : List Int -> List Int -> List Int
greyAlpha samples acc =
    case samples of
        v :: a :: rest ->
            greyAlpha rest (rgba v v v a :: acc)

        _ ->
            List.reverse acc
