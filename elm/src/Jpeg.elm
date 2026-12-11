module Jpeg exposing (decode, isJpeg)

{-| Reads baseline JPEG pictures (<https://www.w3.org/Graphics/JPEG/itu-t81.pdf>): Huffman
coded, 8-bit, greyscale or YCbCr with any chroma subsampling, with restart markers. Not
progressive ones (an error), nor CMYK.

The inverse DCT is the plain separable one, with a shortcut for blocks that are one flat
colour, so it is correct rather than fast.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Dict exposing (Dict)
import Image exposing (Pixels)


type alias Component =
    { id : Int
    , h : Int
    , v : Int
    , quant : Int
    }


type alias Huffman =
    { counts : Array Int
    , symbols : Array Int
    }


type alias Frame =
    { width : Int
    , height : Int
    , components : List Component
    }


type alias State =
    { quant : Dict Int (Array Int)
    , dc : Dict Int Huffman
    , ac : Dict Int Huffman
    , frame : Maybe Frame
    , restart : Int
    }


{-| Whether the bytes start like a JPEG file.
-}
isJpeg : Bytes -> Bool
isJpeg bytes =
    BD.decode (BD.map2 Tuple.pair BD.unsignedInt8 BD.unsignedInt8) bytes == Just ( 0xFF, 0xD8 )


decode : Bytes -> Result String Pixels
decode bytes =
    if not (isJpeg bytes) then
        Err "not a JPEG"

    else
        case BD.decode (allBytes (Bytes.width bytes)) bytes of
            Just data ->
                markers data 2 { quant = Dict.empty, dc = Dict.empty, ac = Dict.empty, frame = Nothing, restart = 0 }

            Nothing ->
                Err "broken JPEG"


allBytes : Int -> BD.Decoder (Array Int)
allBytes n =
    BD.loop ( n, [] )
        (\( left, acc ) ->
            if left <= 0 then
                BD.succeed (BD.Done (Array.fromList (List.reverse acc)))

            else
                BD.map (\byte -> BD.Loop ( left - 1, byte :: acc )) BD.unsignedInt8
        )


at : Array Int -> Int -> Int
at array i =
    Array.get i array |> Maybe.withDefault 0


word : Array Int -> Int -> Int
word data i =
    at data i * 256 + at data (i + 1)



-- MARKERS


markers : Array Int -> Int -> State -> Result String Pixels
markers data pos state =
    if pos + 4 > Array.length data then
        Err "JPEG cut short"

    else if at data pos /= 0xFF then
        Err "broken JPEG"

    else
        let
            marker =
                at data (pos + 1)

            length =
                word data (pos + 2)

            segment =
                Array.slice (pos + 4) (pos + 2 + length) data

            next =
                pos + 2 + length
        in
        if marker == 0xFF then
            -- Fill bytes.
            markers data (pos + 1) state

        else if marker == 0xDB then
            markers data next { state | quant = quantTables segment 0 state.quant }

        else if marker == 0xC4 then
            markers data next (huffmanTables segment 0 state)

        else if marker == 0xC0 || marker == 0xC1 then
            case frame segment of
                Just found ->
                    if found.width <= 0 || found.height <= 0 || found.width * found.height > 16000000 then
                        Err "JPEG too big"

                    else
                        markers data next { state | frame = Just found }

                Nothing ->
                    Err "unsupported JPEG"

        else if marker == 0xC2 || marker == 0xC6 || marker == 0xCA || marker == 0xCE then
            Err "progressive JPEG"

        else if List.member marker [ 0xC3, 0xC5, 0xC7, 0xC9, 0xCB, 0xCD, 0xCF ] then
            Err "unsupported JPEG"

        else if marker == 0xDD then
            markers data next { state | restart = word segment 0 }

        else if marker == 0xDA then
            scan data segment next state

        else if marker == 0xD9 then
            Err "JPEG without pixels"

        else
            -- APPn, COM and the rest: skipped.
            markers data next state


quantTables : Array Int -> Int -> Dict Int (Array Int) -> Dict Int (Array Int)
quantTables segment pos tables =
    if pos >= Array.length segment then
        tables

    else
        let
            info =
                at segment pos

            wide =
                Bitwise.shiftRightBy 4 info == 1

            table =
                if wide then
                    Array.initialize 64 (\k -> word segment (pos + 1 + 2 * k))

                else
                    Array.slice (pos + 1) (pos + 65) segment
        in
        quantTables segment
            (pos
                + 1
                + (if wide then
                    128

                   else
                    64
                  )
            )
            (Dict.insert (Bitwise.and info 15) table tables)


huffmanTables : Array Int -> Int -> State -> State
huffmanTables segment pos state =
    if pos >= Array.length segment then
        state

    else
        let
            info =
                at segment pos

            counts =
                Array.slice (pos + 1) (pos + 17) segment

            total =
                Array.foldl (+) 0 counts

            table =
                { counts = Array.append (Array.fromList [ 0 ]) counts
                , symbols = Array.slice (pos + 17) (pos + 17 + total) segment
                }

            id =
                Bitwise.and info 15

            state2 =
                if Bitwise.shiftRightBy 4 info == 0 then
                    { state | dc = Dict.insert id table state.dc }

                else
                    { state | ac = Dict.insert id table state.ac }
        in
        huffmanTables segment (pos + 17 + total) state2


frame : Array Int -> Maybe Frame
frame segment =
    let
        count =
            at segment 5

        components =
            List.map
                (\i ->
                    let
                        base =
                            6 + 3 * i
                    in
                    { id = at segment base
                    , h = Bitwise.shiftRightBy 4 (at segment (base + 1))
                    , v = Bitwise.and 15 (at segment (base + 1))
                    , quant = at segment (base + 2)
                    }
                )
                (List.range 0 (count - 1))
    in
    if at segment 0 /= 8 || not (count == 1 || count == 3) || List.any (\c -> c.h < 1 || c.v < 1 || c.h > 4 || c.v > 4) components then
        Nothing

    else
        Just { height = word segment 1, width = word segment 3, components = components }



-- THE SCAN


{-| The entropy-coded data after SOS, without the stuffed zero bytes, cut at each restart
marker.
-}
segments : Array Int -> Int -> List Int -> List (Array Int) -> List (Array Int)
segments data pos current done =
    if pos >= Array.length data then
        List.reverse (finish current done)

    else
        let
            byte =
                at data pos
        in
        if byte == 0xFF then
            let
                next =
                    at data (pos + 1)
            in
            if next == 0 then
                segments data (pos + 2) (0xFF :: current) done

            else if next >= 0xD0 && next <= 0xD7 then
                segments data (pos + 2) [] (finish current done)

            else if next == 0xFF then
                segments data (pos + 1) current done

            else
                List.reverse (finish current done)

        else
            segments data (pos + 1) (byte :: current) done


{-| Ends the segment being read, whose bytes are in `current` last first.
-}
finish : List Int -> List (Array Int) -> List (Array Int)
finish current done =
    Array.fromList (List.reverse current) :: done


type alias ScanComponent =
    { component : Component
    , index : Int
    , dc : Huffman
    , ac : Huffman
    , quant : Array Int
    }


scan : Array Int -> Array Int -> Int -> State -> Result String Pixels
scan data header next state =
    case state.frame of
        Nothing ->
            Err "JPEG scan before its frame"

        Just found ->
            let
                count =
                    at header 0

                scanned : List (Maybe ScanComponent)
                scanned =
                    List.map
                        (\i ->
                            let
                                id =
                                    at header (1 + 2 * i)

                                tables =
                                    at header (2 + 2 * i)
                            in
                            List.filter (\( _, c ) -> c.id == id) (List.indexedMap Tuple.pair found.components)
                                |> List.head
                                |> Maybe.andThen
                                    (\( index, component ) ->
                                        Maybe.map3 (ScanComponent component index)
                                            (Dict.get (Bitwise.shiftRightBy 4 tables) state.dc)
                                            (Dict.get (Bitwise.and 15 tables) state.ac)
                                            (Dict.get component.quant state.quant)
                                    )
                        )
                        (List.range 0 (count - 1))

                components =
                    List.filterMap identity scanned
            in
            if List.length components /= count || count /= List.length found.components then
                Err "unsupported JPEG"

            else
                decodeFrame found components state.restart (segments data next [] [])


decodeFrame : Frame -> List ScanComponent -> Int -> List (Array Int) -> Result String Pixels
decodeFrame found components restart parts =
    let
        hMax =
            List.foldl (\c m -> max c.component.h m) 1 components

        vMax =
            List.foldl (\c m -> max c.component.v m) 1 components

        single =
            List.length components == 1

        -- A single component's MCU is one block, whatever its sampling factors.
        mcusAcross =
            if single then
                (found.width + 7) // 8

            else
                (found.width + 8 * hMax - 1) // (8 * hMax)

        mcusDown =
            if single then
                (found.height + 7) // 8

            else
                (found.height + 8 * vMax - 1) // (8 * vMax)

        mcuCount =
            mcusAcross * mcusDown

        perPart =
            if restart > 0 then
                restart

            else
                mcuCount

        blocksAcross c =
            if single then
                mcusAcross

            else
                mcusAcross * c.component.h

        -- Each component's blocks, by their place in its grid of blocks.
        decodePart : Array Int -> Int -> Dict Int (List ( Int, Array Int )) -> Result String (Dict Int (List ( Int, Array Int )))
        decodePart part firstMcu blocks0 =
            let
                lastMcu =
                    min mcuCount (firstMcu + perPart)

                mcuLoop : Int -> Int -> Array Int -> Dict Int (List ( Int, Array Int )) -> Result String (Dict Int (List ( Int, Array Int )))
                mcuLoop mcu pos predictions blocks =
                    if mcu >= lastMcu then
                        Ok blocks

                    else
                        let
                            mx =
                                modBy mcusAcross mcu

                            my =
                                mcu // mcusAcross

                            placesOf c =
                                if single then
                                    [ ( 0, 0 ) ]

                                else
                                    List.concatMap (\bv -> List.map (\bh -> ( bh, bv )) (List.range 0 (c.component.h - 1))) (List.range 0 (c.component.v - 1))

                            step : ScanComponent -> Result String ( Int, Array Int, Dict Int (List ( Int, Array Int )) ) -> Result String ( Int, Array Int, Dict Int (List ( Int, Array Int )) )
                            step c result =
                                case result of
                                    Ok ( pos1, predictions1, blocks1 ) ->
                                        List.foldl
                                            (\( bh, bv ) inner ->
                                                case inner of
                                                    Ok ( pos2, predictions2, blocks2 ) ->
                                                        case block part c (at predictions2 c.index) pos2 of
                                                            Just ( pos3, prediction, samples ) ->
                                                                let
                                                                    placeIndex =
                                                                        if single then
                                                                            mcu

                                                                        else
                                                                            (my * c.component.v + bv) * blocksAcross c + mx * c.component.h + bh
                                                                in
                                                                Ok
                                                                    ( pos3
                                                                    , Array.set c.index prediction predictions2
                                                                    , Dict.update c.index
                                                                        (\list -> Just (( placeIndex, samples ) :: Maybe.withDefault [] list))
                                                                        blocks2
                                                                    )

                                                            Nothing ->
                                                                Err "broken JPEG data"

                                                    Err error ->
                                                        Err error
                                            )
                                            (Ok ( pos1, predictions1, blocks1 ))
                                            (placesOf c)

                                    Err error ->
                                        Err error
                        in
                        case List.foldl step (Ok ( pos, predictions, blocks )) components of
                            Ok ( pos2, predictions2, blocks2 ) ->
                                mcuLoop (mcu + 1) pos2 predictions2 blocks2

                            Err error ->
                                Err error
            in
            mcuLoop firstMcu 0 (Array.repeat (List.length components) 0) blocks0

        decodeParts : List (Array Int) -> Int -> Dict Int (List ( Int, Array Int )) -> Result String (Dict Int (List ( Int, Array Int )))
        decodeParts rest firstMcu blocks =
            if firstMcu >= mcuCount then
                Ok blocks

            else
                case rest of
                    part :: more ->
                        case decodePart part firstMcu blocks of
                            Ok blocks2 ->
                                decodeParts more (firstMcu + perPart) blocks2

                            Err error ->
                                Err error

                    [] ->
                        -- Data cut short: the rest stays grey.
                        Ok blocks
    in
    case decodeParts parts 0 Dict.empty of
        Ok blocks ->
            let
                planes : List ( ScanComponent, Dict Int (Array Int) )
                planes =
                    List.map (\c -> ( c, Dict.fromList (Dict.get c.index blocks |> Maybe.withDefault []) )) components

                sample : ( ScanComponent, Dict Int (Array Int) ) -> Int -> Int -> Int
                sample ( c, plane ) x y =
                    let
                        cx =
                            if single then
                                x

                            else
                                x * c.component.h // hMax

                        cy =
                            if single then
                                y

                            else
                                y * c.component.v // vMax
                    in
                    case Dict.get ((cy // 8) * blocksAcross c + cx // 8) plane of
                        Just samples ->
                            at samples (modBy 8 cy * 8 + modBy 8 cx)

                        Nothing ->
                            128

                pixel : Int -> Int
                pixel i =
                    let
                        x =
                            modBy found.width i

                        y =
                            i // found.width
                    in
                    case planes of
                        [ grey ] ->
                            let
                                g =
                                    sample grey x y
                            in
                            rgba g g g

                        [ luma, blue, red ] ->
                            let
                                yy =
                                    toFloat (sample luma x y)

                                cb =
                                    toFloat (sample blue x y - 128)

                                cr =
                                    toFloat (sample red x y - 128)
                            in
                            rgba
                                (clamp255 (yy + 1.402 * cr))
                                (clamp255 (yy - 0.344136 * cb - 0.714136 * cr))
                                (clamp255 (yy + 1.772 * cb))

                        _ ->
                            0
            in
            Ok
                { width = found.width
                , height = found.height
                , pixels = Array.initialize (found.width * found.height) pixel
                }

        Err error ->
            Err error


clamp255 : Float -> Int
clamp255 value =
    clamp 0 255 (round value)


rgba : Int -> Int -> Int -> Int
rgba r g b =
    r * 16777216 + g * 65536 + b * 256 + 255



-- BLOCKS


{-| The bit at this position, the highest of each byte first.
-}
bit : Array Int -> Int -> Int
bit data pos =
    Bitwise.and 1 (Bitwise.shiftRightBy (7 - modBy 8 pos) (at data (pos // 8)))


bits : Array Int -> Int -> Int -> Int
bits data pos n =
    bitsHelp data pos n 0


bitsHelp : Array Int -> Int -> Int -> Int -> Int
bitsHelp data pos n value =
    if n <= 0 then
        value

    else
        bitsHelp data (pos + 1) (n - 1) (value * 2 + bit data pos)


{-| A coefficient of `size` bits: their value, or below zero when the first is 0.
-}
extend : Int -> Int -> Int
extend size value =
    if size == 0 then
        0

    else if value < 2 ^ (size - 1) then
        value - 2 ^ size + 1

    else
        value


decodeSymbol : Array Int -> Huffman -> Int -> Maybe ( Int, Int )
decodeSymbol data table pos =
    decodeSymbolHelp data table pos 1 0 0 0


decodeSymbolHelp : Array Int -> Huffman -> Int -> Int -> Int -> Int -> Int -> Maybe ( Int, Int )
decodeSymbolHelp data table pos length code0 first index =
    if length > 16 || pos >= Array.length data * 8 then
        Nothing

    else
        let
            code =
                code0 + bit data pos

            count =
                at table.counts length
        in
        if code - count < first then
            Array.get (index + code - first) table.symbols |> Maybe.map (\symbol -> ( symbol, pos + 1 ))

        else
            decodeSymbolHelp data table (pos + 1) (length + 1) (code * 2) ((first + count) * 2) (index + count)


{-| One 8 x 8 block: the position after it, its DC value (the next block's prediction),
and its 64 samples, row by row.
-}
block : Array Int -> ScanComponent -> Int -> Int -> Maybe ( Int, Int, Array Int )
block data c prediction pos =
    case decodeSymbol data c.dc pos of
        Just ( size, pos2 ) ->
            let
                dc =
                    prediction + extend size (bits data pos2 size)
            in
            case acCoefficients data c (pos2 + size) 1 (Array.set 0 (dc * at c.quant 0) (Array.repeat 64 0)) of
                Just ( pos3, coefficients ) ->
                    Just ( pos3, dc, inverseDct coefficients )

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


acCoefficients : Array Int -> ScanComponent -> Int -> Int -> Array Int -> Maybe ( Int, Array Int )
acCoefficients data c pos k coefficients =
    if k >= 64 then
        Just ( pos, coefficients )

    else
        case decodeSymbol data c.ac pos of
            Just ( rs, pos2 ) ->
                let
                    run =
                        Bitwise.shiftRightBy 4 rs

                    size =
                        Bitwise.and 15 rs
                in
                if size == 0 then
                    if run == 15 then
                        acCoefficients data c pos2 (k + 16) coefficients

                    else
                        Just ( pos2, coefficients )

                else
                    let
                        k2 =
                            k + run
                    in
                    if k2 >= 64 then
                        Nothing

                    else
                        acCoefficients data
                            c
                            (pos2 + size)
                            (k2 + 1)
                            (Array.set (at zigzag k2) (extend size (bits data pos2 size) * at c.quant k2) coefficients)

            Nothing ->
                Nothing


zigzag : Array Int
zigzag =
    Array.fromList
        [ 0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63 ]


{-| cos((2x + 1) u pi / 16), times 1/sqrt 2 for u = 0, halved: at x * 8 + u.
-}
cosines : Array Float
cosines =
    Array.initialize 64
        (\i ->
            let
                x =
                    i // 8

                u =
                    modBy 8 i

                scale =
                    if u == 0 then
                        1 / sqrt 2

                    else
                        1
            in
            scale * cos (toFloat ((2 * x + 1) * u) * pi / 16) / 2
        )


inverseDct : Array Int -> Array Int
inverseDct coefficients =
    let
        flat =
            Array.foldl (\value ( i, isFlat ) -> ( i + 1, isFlat && (i == 0 || value == 0) )) ( 0, True ) coefficients
                |> Tuple.second
    in
    if flat then
        Array.repeat 64 (clamp 0 255 (round (toFloat (at coefficients 0) / 8 + 128)))

    else
        let
            cosAt i =
                Array.get i cosines |> Maybe.withDefault 0

            coefficient i =
                toFloat (at coefficients i)

            -- Along each row first (u), then down (v).
            rows : Array Float
            rows =
                Array.initialize 64
                    (\i ->
                        let
                            v =
                                i // 8

                            x =
                                modBy 8 i
                        in
                        sum8 (\u -> cosAt (x * 8 + u) * coefficient (v * 8 + u))
                    )
        in
        Array.initialize 64
            (\i ->
                let
                    y =
                        i // 8

                    x =
                        modBy 8 i
                in
                clamp 0 255 (round (sum8 (\v -> cosAt (y * 8 + v) * (Array.get (v * 8 + x) rows |> Maybe.withDefault 0)) + 128))
            )


sum8 : (Int -> Float) -> Float
sum8 f =
    f 0 + f 1 + f 2 + f 3 + f 4 + f 5 + f 6 + f 7
