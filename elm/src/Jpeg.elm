module Jpeg exposing (decode, isJpeg)

{-| Reads JPEG pictures (<https://www.w3.org/Graphics/JPEG/itu-t81.pdf>): baseline and
progressive, Huffman coded, 8-bit, greyscale or YCbCr with any chroma subsampling, with
restart markers. Not CMYK.

A baseline picture is decoded a row of MCUs at a time and turned into rows of pixels,
which go to Image.Rows (shrunk as they come), so only one row of blocks is ever in
memory. A progressive one comes in several scans, each adding to the coefficients of all
its blocks, so those are all kept until the last scan is read. Huffman codes up to 9 bits
long are looked up in a table; the inverse DCT is the separable one, each 8-point pass
split into its even and odd halves.

-}

import Array exposing (Array)
import Bitwise
import ByteWords
import Bytes exposing (Bytes)
import Bytes.Decode
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import Image


type alias Component =
    { id : Int
    , h : Int
    , v : Int
    , quant : Int
    }


{-| A Huffman table: how many codes of each length (1 to 16), the symbols in order of
their codes, and `fast`: for each 9 bits, `symbol + 1024 * length` of the code they start
with, or 0 when that code is longer.
-}
type alias Huffman =
    { counts : FlatArray Int
    , symbols : FlatArray Int
    , fast : FlatArray Int
    }


type alias Frame =
    { width : Int
    , height : Int
    , components : List Component
    }


type alias State =
    { quant : Dict Int (FlatArray Int)
    , dc : Dict Int Huffman
    , ac : Dict Int Huffman
    , frame : Maybe Frame
    , restart : Int
    , progressive : Bool

    -- A progressive picture's coefficients so far: each component's blocks, row by row,
    -- and how many scans have added to them.
    , planes : Array (Array Block)
    , scans : Int
    }


{-| Whether the bytes start like a JPEG file.
-}
isJpeg : Bytes -> Bool
isJpeg bytes =
    Bytes.Decode.decode (Bytes.Decode.map2 Tuple.pair Bytes.Decode.unsignedInt8 Bytes.Decode.unsignedInt8) bytes == Just ( 0xFF, 0xD8 )


{-| The picture, shrunk to at most `limit` pixels across and down (Image.rows).
-}
decode : Int -> Bytes -> Result String Image.Pixels
decode limit bytes =
    if not (isJpeg bytes) then
        Err "not a JPEG"

    else
        markers limit { words = ByteWords.fromBytes bytes, length = Bytes.width bytes } 2 { quant = Dict.empty, dc = Dict.empty, ac = Dict.empty, frame = Nothing, restart = 0, progressive = False, planes = Array.empty, scans = 0 }


{-| The file's bytes (ByteWords.elm).
-}
type alias Data =
    { words : FlatArray Int
    , length : Int
    }


byte : Data -> Int -> Int
byte data i =
    ByteWords.byteAt i data.words


at : Int -> FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


word : FlatArray Int -> Int -> Int
word segment i =
    at i segment * 256 + at (i + 1) segment



-- MARKERS


{-| The most pixels a picture can have. A baseline one is shrunk as it comes, so it can be as big
as a camera makes them; a progressive one is kept whole until its last scan.
-}
maxPixels : Bool -> Int
maxPixels progressive =
    if progressive then
        16000000

    else
        64000000


markers : Int -> Data -> Int -> State -> Result String Image.Pixels
markers limit data pos state =
    if pos + 4 > data.length then
        -- A progressive picture that stops early is shown as far as it got.
        if state.scans > 0 then
            progressivePixels limit state

        else
            Err "JPEG cut short"

    else if byte data pos /= 0xFF then
        if state.scans > 0 then
            progressivePixels limit state

        else
            Err "broken JPEG"

    else
        let
            marker =
                byte data (pos + 1)

            length =
                byte data (pos + 2) * 256 + byte data (pos + 3)

            segment =
                FlatArray.initialize (length - 2) (\i -> byte data (pos + 4 + i))

            next =
                pos + 2 + length
        in
        if marker == 0xFF then
            -- Fill bytes.
            markers limit data (pos + 1) state

        else if marker == 0xDB then
            markers limit data next { state | quant = quantTables segment 0 state.quant }

        else if marker == 0xC4 then
            markers limit data next (huffmanTables segment 0 state)

        else if marker == 0xC0 || marker == 0xC1 || marker == 0xC2 then
            case frame segment of
                Just found ->
                    if found.width <= 0 || found.height <= 0 || found.width * found.height > maxPixels (marker == 0xC2) then
                        Err "JPEG too big"

                    else
                        markers limit data next { state | frame = Just found, progressive = marker == 0xC2 }

                Nothing ->
                    Err "unsupported JPEG"

        else if List.member marker [ 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF ] then
            Err "unsupported JPEG"

        else if marker == 0xDD then
            markers limit data next { state | restart = word segment 0 }

        else if marker == 0xDA then
            if state.progressive then
                case progressiveScan data segment next state of
                    Ok ( state2, end ) ->
                        markers limit data end state2

                    Err error ->
                        Err error

            else
                scan limit data segment next state

        else if marker == 0xD9 then
            if state.scans > 0 then
                progressivePixels limit state

            else
                Err "JPEG without pixels"

        else
            -- APPn, COM and the rest: skipped.
            markers limit data next state


quantTables : FlatArray Int -> Int -> Dict Int (FlatArray Int) -> Dict Int (FlatArray Int)
quantTables segment pos tables =
    if pos >= FlatArray.length segment then
        tables

    else
        let
            info =
                at pos segment

            wide =
                Bitwise.shiftRightBy 4 info == 1

            table =
                if wide then
                    FlatArray.initialize 64 (\k -> word segment (pos + 1 + 2 * k))

                else
                    FlatArray.slice (pos + 1) (pos + 65) segment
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


huffmanTables : FlatArray Int -> Int -> State -> State
huffmanTables segment pos state =
    if pos >= FlatArray.length segment then
        state

    else
        let
            info =
                at pos segment

            counts =
                FlatArray.slice (pos + 1) (pos + 17) segment

            total =
                FlatArray.foldl (+) 0 counts

            table =
                huffman (FlatArray.append (FlatArray.fromList [ 0 ]) counts) (FlatArray.slice (pos + 17) (pos + 17 + total) segment)

            id =
                Bitwise.and info 15

            state2 =
                if Bitwise.shiftRightBy 4 info == 0 then
                    { state | dc = Dict.insert id table state.dc }

                else
                    { state | ac = Dict.insert id table state.ac }
        in
        huffmanTables segment (pos + 17 + total) state2


frame : FlatArray Int -> Maybe Frame
frame segment =
    let
        count =
            at 5 segment

        components =
            List.map
                (\i ->
                    let
                        base =
                            6 + 3 * i
                    in
                    { id = at base segment
                    , h = Bitwise.shiftRightBy 4 (at (base + 1) segment)
                    , v = Bitwise.and 15 (at (base + 1) segment)
                    , quant = at (base + 2) segment
                    }
                )
                (List.range 0 (count - 1))
    in
    if at 0 segment /= 8 || not (count == 1 || count == 3) || List.any (\c -> c.h < 1 || c.v < 1 || c.h > 4 || c.v > 4) components then
        Nothing

    else
        Just { height = word segment 1, width = word segment 3, components = components }



-- HUFFMAN CODES


fastBits : Int
fastBits =
    9


huffman : FlatArray Int -> FlatArray Int -> Huffman
huffman counts symbols =
    { counts = counts
    , symbols = symbols
    , fast =
        FlatArray.initialize (2 ^ fastBits)
            (\bitsAhead ->
                slowSymbol counts symbols (\i -> Bitwise.and 1 (Bitwise.shiftRightBy (fastBits - 1 - i) bitsAhead)) fastBits 1 0 0 0
                    |> max 0
            )
    }


{-| The next symbol and its code's length, as `symbol + 1024 * length`; -1 if the bits
there aren't a code.
-}
decodeSymbol : FlatArray Int -> Huffman -> Int -> Int
decodeSymbol words table pos =
    let
        fast =
            at (peek words pos fastBits) table.fast
    in
    if fast > 0 then
        fast

    else
        slowSymbol table.counts table.symbols (\i -> peek words (pos + i) 1) 16 1 0 0 0


{-| A code read a bit at a time (`bitAt i` is its bit `i`), at most `maxLength` bits.
-}
slowSymbol : FlatArray Int -> FlatArray Int -> (Int -> Int) -> Int -> Int -> Int -> Int -> Int -> Int
slowSymbol counts symbols bitAt maxLength length code0 first index =
    if length > maxLength then
        -1

    else
        let
            code =
                code0 + bitAt (length - 1)

            count =
                at length counts
        in
        if code - count < first then
            case FlatArray.get (index + code - first) symbols of
                Just symbol ->
                    symbol + 1024 * length

                Nothing ->
                    -1

        else
            slowSymbol counts symbols bitAt maxLength (length + 1) (code * 2) ((first + count) * 2) (index + count)


{-| `n` bits (at most 16) from this bit on, the first the highest. The entropy-coded data
is in 16-bit words, the first byte the high one.
-}
peek : FlatArray Int -> Int -> Int -> Int
peek words pos n =
    let
        k =
            Bitwise.shiftRightBy 4 pos

        value =
            at k words * 65536 + at (k + 1) words
    in
    Bitwise.and (Bitwise.shiftLeftBy n 1 - 1)
        (Bitwise.shiftRightZfBy (32 - Bitwise.and pos 15 - n) value)


{-| A coefficient of `size` bits: their value, or below zero when the first is 0.
-}
extend : Int -> Int -> Int
extend size value =
    if size == 0 then
        0

    else if value < Bitwise.shiftLeftBy (size - 1) 1 then
        value - Bitwise.shiftLeftBy size 1 + 1

    else
        value



-- THE SCAN


{-| The entropy-coded data after SOS, without the stuffed zero bytes, cut at each restart
marker, each part as 16-bit words. Also gives where the data ends (the marker after it).
-}
segments : Data -> Int -> List Int -> List (FlatArray Int) -> ( List (FlatArray Int), Int )
segments data pos current done =
    if pos >= data.length then
        ( List.reverse (finish current done), data.length )

    else
        let
            b =
                byte data pos
        in
        if b == 0xFF then
            let
                next =
                    byte data (pos + 1)
            in
            if next == 0 then
                segments data (pos + 2) (0xFF :: current) done

            else if next >= 0xD0 && next <= 0xD7 then
                segments data (pos + 2) [] (finish current done)

            else if next == 0xFF then
                segments data (pos + 1) current done

            else
                ( List.reverse (finish current done), pos )

        else
            segments data (pos + 1) (b :: current) done


{-| Ends the segment being read, whose bytes are in `current` last first.
-}
finish : List Int -> List (FlatArray Int) -> List (FlatArray Int)
finish current done =
    FlatArray.fromList (pairs (List.reverse current) []) :: done


{-| Bytes two at a time as 16-bit words, the first the high byte (a last odd one with a 0).
-}
pairs : List Int -> List Int -> List Int
pairs bytes done =
    case bytes of
        high :: low :: rest ->
            pairs rest ((high * 256 + low) :: done)

        [ high ] ->
            List.reverse (high * 256 :: done)

        [] ->
            List.reverse done


type alias ScanComponent =
    { component : Component
    , index : Int
    , dc : Huffman
    , ac : Huffman
    , quant : FlatArray Int
    }


scan : Int -> Data -> FlatArray Int -> Int -> State -> Result String Image.Pixels
scan limit data header next state =
    case state.frame of
        Nothing ->
            Err "JPEG scan before its frame"

        Just found ->
            let
                count =
                    at 0 header

                scanned : List (Maybe ScanComponent)
                scanned =
                    List.map
                        (\i ->
                            let
                                id =
                                    at (1 + 2 * i) header

                                tables =
                                    at (2 + 2 * i) header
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
                decodeFrame limit found components state.restart (Tuple.first (segments data next [] []))



-- DECODING


{-| Where decoding is: the segment being read (and those after it), the bit it reads
next, the MCUs left before the next restart marker, and each component's DC prediction.
-}
type alias Reader =
    { words : FlatArray Int
    , rest : List (FlatArray Int)
    , pos : Int
    , left : Int
    , predictions : List Int
    }


decodeFrame : Int -> Frame -> List ScanComponent -> Int -> List (FlatArray Int) -> Result String Image.Pixels
decodeFrame limit found components restart parts =
    let
        { single, mcusAcross, mcusDown } =
            geometry found (List.map .component components)

        ( blocksWide, blocksHigh ) =
            if single then
                ( \_ -> 1, \_ -> 1 )

            else
                ( \c -> c.component.h, \c -> c.component.v )

        perPart =
            if restart > 0 then
                restart

            else
                mcusAcross * mcusDown

        startReader : List (FlatArray Int) -> Maybe Reader
        startReader rest =
            case rest of
                words :: more ->
                    Just { words = words, rest = more, pos = 0, left = perPart, predictions = List.map (\_ -> 0) components }

                [] ->
                    Nothing

        -- One MCU: each component's blocks, in the order they come.
        mcu : Reader -> Result String ( Reader, List (List (FlatArray Int)) )
        mcu reader0 =
            let
                reader =
                    if reader0.left <= 0 then
                        startReader reader0.rest |> Maybe.withDefault { reader0 | words = FlatArray.empty, left = perPart }

                    else
                        reader0

                step : ScanComponent -> ( Result String ( Int, List Int ), List (List (FlatArray Int)) ) -> ( Result String ( Int, List Int ), List (List (FlatArray Int)) )
                step c ( result, done ) =
                    case result of
                        Ok ( pos, predictionsLeft ) ->
                            case predictionsLeft of
                                prediction :: others ->
                                    case blocks reader.words c (blocksWide c * blocksHigh c) pos prediction [] of
                                        Ok ( pos2, prediction2, componentBlocks ) ->
                                            ( Ok ( pos2, others ++ [ prediction2 ] ), componentBlocks :: done )

                                        Err error ->
                                            ( Err error, done )

                                [] ->
                                    ( Ok ( pos, [] ), done )

                        Err error ->
                            ( Err error, done )
            in
            case List.foldl step ( Ok ( reader.pos, reader.predictions ), [] ) components of
                ( Ok ( pos, predictions ), done ) ->
                    Ok ( { reader | pos = pos, predictions = predictions, left = reader.left - 1 }, List.reverse done )

                ( Err error, _ ) ->
                    Err error

        -- A row of MCUs: each component's blocks, row by row of blocks, left to right.
        mcuRow : Reader -> Result String ( Reader, List (FlatArray (FlatArray Int)) )
        mcuRow reader0 =
            let
                loop i reader done =
                    if i >= mcusAcross then
                        Ok ( reader, List.reverse done )

                    else
                        case mcu reader of
                            Ok ( reader2, mcuBlocks ) ->
                                loop (i + 1) reader2 (mcuBlocks :: done)

                            Err error ->
                                Err error
            in
            case loop 0 reader0 [] of
                Ok ( reader, mcus ) ->
                    Ok
                        ( reader
                        , List.indexedMap
                            (\ci c ->
                                let
                                    perMcu =
                                        List.map (\m -> List.drop ci m |> List.head |> Maybe.withDefault []) mcus
                                in
                                -- Block (bx, by) of the MCU is the component's block bx + h * by in it.
                                List.concatMap
                                    (\by -> List.concatMap (\m -> List.take (blocksWide c) (List.drop (by * blocksWide c) m)) perMcu)
                                    (List.range 0 (blocksHigh c - 1))
                                    |> FlatArray.fromList
                            )
                            components
                        )

                Err error ->
                    Err error

        greyBlock =
            FlatArray.repeat 64 128

        picture =
            geometry found (List.map .component components)

        greyRow =
            List.map (\c -> FlatArray.repeat (mcusAcross * blocksWide c * blocksHigh c) greyBlock) components

        rowsLoop : Int -> Maybe Reader -> Image.Rows -> Result String Image.Rows
        rowsLoop my maybeReader shrinking =
            if my >= mcusDown then
                Ok shrinking

            else
                case maybeReader of
                    Just reader ->
                        case mcuRow reader of
                            Ok ( reader2, planes ) ->
                                rowsLoop (my + 1) (Just reader2) (pixelRows found picture (List.map .component components) my planes shrinking)

                            Err error ->
                                Err error

                    Nothing ->
                        -- Data cut short: the rest stays grey.
                        rowsLoop (my + 1) Nothing (pixelRows found picture (List.map .component components) my greyRow shrinking)
    in
    rowsLoop 0 (startReader parts) (Image.rows limit found.width found.height)
        |> Result.map Image.toPixels


clamp255 : Float -> Int
clamp255 value =
    clamp 0 255 (round value)


{-| How a picture is cut into MCUs. `single` is a picture of one component, whose MCU is
one block, whatever its sampling factors.
-}
type alias Geometry =
    { single : Bool
    , hMax : Int
    , vMax : Int
    , mcuHeight : Int
    , mcusAcross : Int
    , mcusDown : Int
    }


geometry : Frame -> List Component -> Geometry
geometry found components =
    let
        hMax =
            List.foldl (\c m -> max c.h m) 1 components

        vMax =
            List.foldl (\c m -> max c.v m) 1 components

        single =
            List.length components == 1

        mcuWidth =
            if single then
                8

            else
                8 * hMax

        mcuHeight =
            if single then
                8

            else
                8 * vMax
    in
    { single = single
    , hMax = hMax
    , vMax = vMax
    , mcuHeight = mcuHeight
    , mcusAcross = (found.width + mcuWidth - 1) // mcuWidth
    , mcusDown = (found.height + mcuHeight - 1) // mcuHeight
    }


{-| Adds the pixels of the `my`th row of MCUs, from each component's blocks in it.
-}
pixelRows : Frame -> Geometry -> List Component -> Int -> List (FlatArray (FlatArray Int)) -> Image.Rows -> Image.Rows
pixelRows found picture components my planes shrinking =
    let
        { single, hMax, vMax, mcuHeight, mcusAcross } =
            { single = picture.single, hMax = picture.hMax, vMax = picture.vMax, mcuHeight = picture.mcuHeight, mcusAcross = picture.mcusAcross }

        blocksWide : Component -> Int
        blocksWide c =
            if single then
                1

            else
                c.h

        top =
            my * mcuHeight

        sample : Component -> FlatArray (FlatArray Int) -> Int -> Int -> Int
        sample c plane x y =
            let
                cx =
                    if single then
                        x

                    else
                        x * c.h // hMax

                cy =
                    if single then
                        y

                    else
                        y * c.v // vMax

                across =
                    mcusAcross * blocksWide c
            in
            case FlatArray.get ((cy // 8) * across + cx // 8) plane of
                Just samples ->
                    at (Bitwise.and cx 7 * 8 + Bitwise.and cy 7) samples

                Nothing ->
                    128

        -- A row's pixels, red, green, blue and alpha, made from its end back.
        row y =
            case List.map2 Tuple.pair components planes of
                [ ( c, plane ) ] ->
                    let
                        greys x done =
                            if x < 0 then
                                done

                            else
                                let
                                    g =
                                        sample c plane x y
                                in
                                greys (x - 1) (g :: g :: g :: 255 :: done)
                    in
                    FlatArray.fromList (greys (found.width - 1) [])

                [ ( lumaC, luma ), ( blueC, blue ), ( redC, red ) ] ->
                    let
                        colors x done =
                            if x < 0 then
                                done

                            else
                                let
                                    yy =
                                        toFloat (sample lumaC luma x y)

                                    cb =
                                        toFloat (sample blueC blue x y - 128)

                                    cr =
                                        toFloat (sample redC red x y - 128)
                                in
                                colors (x - 1)
                                    (clamp255 (yy + 1.402 * cr)
                                        :: clamp255 (yy - 0.344136 * cb - 0.714136 * cr)
                                        :: clamp255 (yy + 1.772 * cb)
                                        :: 255
                                        :: done
                                    )
                    in
                    FlatArray.fromList (colors (found.width - 1) [])

                _ ->
                    FlatArray.repeat (found.width * 4) 0
    in
    List.foldl (\y acc -> Image.addRow (row y) acc)
        shrinking
        (List.range 0 (min mcuHeight (found.height - top) - 1))



-- PROGRESSIVE
--
-- Each scan adds some of the coefficients (the DC values, or a band of the others in
-- zigzag order), or one more bit of ones given before (T.81 annex G).


{-| A block's 64 coefficients so far, in zigzag order, not yet dequantized.
-}
type alias Block =
    Array Int


{-| What a scan adds: coefficients `start` to `end`. `high` is 0 for the first scan of
them, and `low` the bit they are given down to.
-}
type alias Band =
    { start : Int
    , end : Int
    , high : Int
    , low : Int
    }


type alias ProgressiveComponent =
    { plane : Int
    , h : Int
    , v : Int

    -- The blocks across a row of its plane.
    , across : Int
    , dc : Maybe Huffman
    , ac : Maybe Huffman
    }


{-| Where a scan is: like `Reader`, with the DC prediction of each of its components, how
many blocks from here have no more coefficients in the band, and the coefficients.
-}
type alias ScanReader =
    { words : FlatArray Int
    , rest : List (FlatArray Int)
    , pos : Int
    , left : Int
    , predictions : Array Int
    , emptyRun : Int
    , planes : Array (Array Block)
    }


{-| Reads a scan into the coefficients: the new state, and where the next marker is.
-}
progressiveScan : Data -> FlatArray Int -> Int -> State -> Result String ( State, Int )
progressiveScan data header next state =
    case state.frame of
        Nothing ->
            Err "JPEG scan before its frame"

        Just found ->
            let
                count =
                    at 0 header

                picture =
                    geometry found found.components

                approximation =
                    at (3 + 2 * count) header

                band =
                    { start = at (1 + 2 * count) header
                    , end = at (2 + 2 * count) header
                    , high = Bitwise.shiftRightBy 4 approximation
                    , low = Bitwise.and 15 approximation
                    }

                blocksWide c =
                    if picture.single then
                        1

                    else
                        c.h

                blocksHigh c =
                    if picture.single then
                        1

                    else
                        c.v

                components : List ProgressiveComponent
                components =
                    List.filterMap
                        (\i ->
                            let
                                id =
                                    at (1 + 2 * i) header

                                tables =
                                    at (2 + 2 * i) header
                            in
                            List.filter (\( _, c ) -> c.id == id) (List.indexedMap Tuple.pair found.components)
                                |> List.head
                                |> Maybe.map
                                    (\( plane, c ) ->
                                        { plane = plane
                                        , h = blocksWide c
                                        , v = blocksHigh c
                                        , across = picture.mcusAcross * blocksWide c
                                        , dc = Dict.get (Bitwise.shiftRightBy 4 tables) state.dc
                                        , ac = Dict.get (Bitwise.and 15 tables) state.ac
                                        }
                                    )
                        )
                        (List.range 0 (count - 1))

                -- Before the first scan, every coefficient is 0.
                planes =
                    if state.scans > 0 then
                        state.planes

                    else
                        List.map
                            (\c ->
                                Array.repeat
                                    (picture.mcusAcross * blocksWide c * picture.mcusDown * blocksHigh c)
                                    (Array.repeat 64 0)
                            )
                            found.components
                            |> Array.fromList

                ( parts, end ) =
                    segments data next [] []

                -- How many MCUs the scan has, and the blocks of each, as their component's
                -- place in the scan and the block's place in its plane. A scan of one
                -- component goes over just the blocks the picture reaches, one an MCU.
                ( mcus, blocksOf ) =
                    case components of
                        [ c ] ->
                            let
                                reach size sampling largest =
                                    if picture.single then
                                        (size + 7) // 8

                                    else
                                        ((size * sampling + largest - 1) // largest + 7) // 8

                                wide =
                                    reach found.width c.h picture.hMax

                                high =
                                    reach found.height c.v picture.vMax
                            in
                            ( wide * high
                            , \mcu -> [ ( 0, c, (mcu // wide) * c.across + modBy wide mcu ) ]
                            )

                        _ ->
                            ( picture.mcusAcross * picture.mcusDown
                            , \mcu ->
                                let
                                    mx =
                                        modBy picture.mcusAcross mcu

                                    my =
                                        mcu // picture.mcusAcross
                                in
                                List.indexedMap Tuple.pair components
                                    |> List.concatMap
                                        (\( slot, c ) ->
                                            List.range 0 (c.h * c.v - 1)
                                                |> List.map
                                                    (\i ->
                                                        ( slot
                                                        , c
                                                        , (my * c.v + i // c.h) * c.across + mx * c.h + modBy c.h i
                                                        )
                                                    )
                                        )
                            )

                perPart =
                    if state.restart > 0 then
                        state.restart

                    else
                        mcus

                startPart : List (FlatArray Int) -> Array (Array Block) -> ScanReader
                startPart remaining planes2 =
                    case remaining of
                        words :: more ->
                            { words = words, rest = more, pos = 0, left = perPart, predictions = Array.repeat count 0, emptyRun = 0, planes = planes2 }

                        [] ->
                            { words = FlatArray.empty, rest = [], pos = 0, left = perPart, predictions = Array.repeat count 0, emptyRun = 0, planes = planes2 }

                loop : Int -> ScanReader -> Result String (Array (Array Block))
                loop mcu reader0 =
                    if mcu >= mcus then
                        Ok reader0.planes

                    else
                        let
                            reader =
                                if reader0.left <= 0 then
                                    startPart reader0.rest reader0.planes

                                else
                                    reader0
                        in
                        case
                            List.foldl
                                (\( slot, c, index ) result -> Maybe.andThen (scanBlock band slot c index) result)
                                (Just reader)
                                (blocksOf mcu)
                        of
                            Just reader2 ->
                                loop (mcu + 1) { reader2 | left = reader2.left - 1 }

                            Nothing ->
                                Err "broken JPEG data"

                isValid =
                    List.length components
                        == count
                        && count
                        > 0
                        && band.low
                        <= 13
                        && (if band.start == 0 then
                                band.end == 0

                            else
                                count == 1 && band.end >= band.start && band.end <= 63
                           )
            in
            -- A file of endless scans would take forever; encoders make around ten.
            if not isValid || state.scans >= 100 then
                Err "unsupported JPEG"

            else
                loop 0 (startPart parts planes)
                    |> Result.map (\planes2 -> ( { state | planes = planes2, scans = state.scans + 1 }, end ))


{-| What a scan adds to one block; Nothing if the data is broken.
-}
scanBlock : Band -> Int -> ProgressiveComponent -> Int -> ScanReader -> Maybe ScanReader
scanBlock band slot c index reader =
    case Array.get c.plane reader.planes of
        Just plane ->
            case Array.get index plane of
                Just block ->
                    let
                        store : Int -> Int -> Block -> ScanReader
                        store pos emptyRun block2 =
                            { reader
                                | pos = pos
                                , emptyRun = emptyRun
                                , planes = Array.set c.plane (Array.set index block2 plane) reader.planes
                            }
                    in
                    if band.start == 0 then
                        if band.high == 0 then
                            case c.dc of
                                Just table ->
                                    let
                                        found =
                                            decodeSymbol reader.words table reader.pos

                                        size =
                                            Bitwise.and found 1023

                                        pos2 =
                                            reader.pos + Bitwise.shiftRightBy 10 found

                                        prediction =
                                            (Array.get slot reader.predictions |> Maybe.withDefault 0)
                                                + extend size (peek reader.words pos2 size)

                                        stored =
                                            store (pos2 + size) 0 (Array.set 0 (prediction * Bitwise.shiftLeftBy band.low 1) block)
                                    in
                                    if found < 0 || size > 16 then
                                        Nothing

                                    else
                                        Just { stored | predictions = Array.set slot prediction stored.predictions }

                                Nothing ->
                                    Nothing

                        else if peek reader.words reader.pos 1 == 1 then
                            Just
                                (store (reader.pos + 1)
                                    0
                                    (Array.set 0 (Bitwise.or (valueAt 0 block) (Bitwise.shiftLeftBy band.low 1)) block)
                                )

                        else
                            Just { reader | pos = reader.pos + 1 }

                    else
                        case c.ac of
                            Just table ->
                                if band.high == 0 then
                                    if reader.emptyRun > 0 then
                                        Just { reader | emptyRun = reader.emptyRun - 1 }

                                    else
                                        firstAc reader.words table band band.start reader.pos block
                                            |> Maybe.map (\result -> store result.pos result.emptyRun result.block)

                                else if reader.emptyRun > 0 then
                                    let
                                        ( pos, block2 ) =
                                            refineRest reader.words band band.start reader.pos block
                                    in
                                    Just (store pos (reader.emptyRun - 1) block2)

                                else
                                    refineAc reader.words table band band.start reader.pos block
                                        |> Maybe.map (\result -> store result.pos result.emptyRun result.block)

                            Nothing ->
                                Nothing

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


valueAt : Int -> Block -> Int
valueAt k block =
    Array.get k block |> Maybe.withDefault 0


{-| The first scan of a band, for one block, from coefficient `k` on.
-}
firstAc : FlatArray Int -> Huffman -> Band -> Int -> Int -> Block -> Maybe { pos : Int, emptyRun : Int, block : Block }
firstAc words table band k pos block =
    if k > band.end then
        Just { pos = pos, emptyRun = 0, block = block }

    else
        let
            found =
                decodeSymbol words table pos

            rs =
                Bitwise.and found 1023

            pos2 =
                pos + Bitwise.shiftRightBy 10 found

            run =
                Bitwise.shiftRightBy 4 rs

            size =
                Bitwise.and 15 rs
        in
        if found < 0 then
            Nothing

        else if size == 0 then
            if run == 15 then
                firstAc words table band (k + 16) pos2 block

            else
                -- This block and the next ones have nothing more.
                Just { pos = pos2 + run, emptyRun = Bitwise.shiftLeftBy run 1 + peek words pos2 run - 1, block = block }

        else if k + run > 63 then
            Nothing

        else
            firstAc words
                table
                band
                (k + run + 1)
                (pos2 + size)
                (Array.set (k + run) (extend size (peek words pos2 size) * Bitwise.shiftLeftBy band.low 1) block)


{-| A later scan of a band, for one block, from coefficient `k` on: the next bit of each
coefficient that isn't zero, and between them the ones that stop being zero.
-}
refineAc : FlatArray Int -> Huffman -> Band -> Int -> Int -> Block -> Maybe { pos : Int, emptyRun : Int, block : Block }
refineAc words table band k pos block =
    if k > band.end then
        Just { pos = pos, emptyRun = 0, block = block }

    else
        let
            found =
                decodeSymbol words table pos

            rs =
                Bitwise.and found 1023

            pos2 =
                pos + Bitwise.shiftRightBy 10 found

            run =
                Bitwise.shiftRightBy 4 rs

            size =
                Bitwise.and 15 rs
        in
        if found < 0 || size > 1 then
            Nothing

        else if size == 0 && run < 15 then
            let
                -- This block and the next ones have no more new coefficients.
                emptyRun =
                    Bitwise.shiftLeftBy run 1 + peek words pos2 run - 1

                ( end, refined ) =
                    refineRest words band k (pos2 + run) block
            in
            Just { pos = end, emptyRun = emptyRun, block = refined }

        else
            let
                -- What the next zero coefficient after `run` of them becomes.
                value =
                    if size == 0 then
                        0

                    else if peek words pos2 1 == 1 then
                        Bitwise.shiftLeftBy band.low 1

                    else
                        -(Bitwise.shiftLeftBy band.low 1)

                skipped =
                    skipZeros words band run k (pos2 + size) block
            in
            refineAc words
                table
                band
                (skipped.k + 1)
                skipped.pos
                (if value /= 0 && skipped.k <= band.end then
                    Array.set skipped.k value skipped.block

                 else
                    skipped.block
                )


{-| Goes past `zeros` coefficients that are zero, to the one after them that is, adding a
bit to those passed that aren't.
-}
skipZeros : FlatArray Int -> Band -> Int -> Int -> Int -> Block -> { k : Int, pos : Int, block : Block }
skipZeros words band zeros_ k pos block =
    if k > band.end then
        { k = k, pos = pos, block = block }

    else
        let
            value =
                valueAt k block
        in
        if value /= 0 then
            skipZeros words band zeros_ (k + 1) (pos + 1) (refine words band pos k value block)

        else if zeros_ == 0 then
            { k = k, pos = pos, block = block }

        else
            skipZeros words band (zeros_ - 1) (k + 1) pos block


{-| Adds a bit to every coefficient from `k` on that isn't zero: the position after the
bits, and the block.
-}
refineRest : FlatArray Int -> Band -> Int -> Int -> Block -> ( Int, Block )
refineRest words band k pos block =
    if k > band.end then
        ( pos, block )

    else
        let
            value =
                valueAt k block
        in
        if value /= 0 then
            refineRest words band (k + 1) (pos + 1) (refine words band pos k value block)

        else
            refineRest words band (k + 1) pos block


{-| Coefficient `k`, which isn't zero, with the bit at `pos`: a 1 takes it further from 0.
-}
refine : FlatArray Int -> Band -> Int -> Int -> Int -> Block -> Block
refine words band pos k value block =
    let
        bit =
            Bitwise.shiftLeftBy band.low 1
    in
    if peek words pos 1 == 1 && Bitwise.and value bit == 0 then
        Array.set k
            (if value > 0 then
                value + bit

             else
                value - bit
            )
            block

    else
        block


{-| The picture from a progressive file's coefficients.
-}
progressivePixels : Int -> State -> Result String Image.Pixels
progressivePixels limit state =
    case state.frame of
        Nothing ->
            Err "JPEG without pixels"

        Just found ->
            let
                picture =
                    geometry found found.components

                quants =
                    List.filterMap (\c -> Dict.get c.quant state.quant) found.components

                -- Component `c`'s samples in the `my`th row of MCUs, block by block.
                samples : Int -> Component -> FlatArray Int -> Array Block -> FlatArray (FlatArray Int)
                samples my c quant plane =
                    let
                        ( h, v ) =
                            if picture.single then
                                ( 1, 1 )

                            else
                                ( c.h, c.v )

                        across =
                            picture.mcusAcross * h
                    in
                    List.range (my * v * across) ((my + 1) * v * across - 1)
                        |> List.map
                            (\index ->
                                case Array.get index plane of
                                    Just block ->
                                        blockSamples quant block

                                    Nothing ->
                                        FlatArray.repeat 64 128
                            )
                        |> FlatArray.fromList

                rowsLoop : Int -> Image.Rows -> Image.Rows
                rowsLoop my shrinking =
                    if my >= picture.mcusDown then
                        shrinking

                    else
                        rowsLoop (my + 1)
                            (pixelRows found
                                picture
                                found.components
                                my
                                (List.map3 (samples my) found.components quants (Array.toList state.planes))
                                shrinking
                            )
            in
            if List.length quants /= List.length found.components then
                Err "unsupported JPEG"

            else
                rowsLoop 0 (Image.rows limit found.width found.height)
                    |> Image.toPixels
                    |> Ok


blockSamples : FlatArray Int -> Block -> FlatArray Int
blockSamples quant block =
    let
        collect : Int -> List Int -> List Int
        collect k nonzero =
            if k <= 0 then
                nonzero

            else
                let
                    value =
                        valueAt k block
                in
                if value == 0 then
                    collect (k - 1) nonzero

                else
                    collect (k - 1) (packCoefficient k (value * at k quant) :: nonzero)

        others =
            collect 63 []
    in
    inverseDct (toFloat (valueAt 0 block * at 0 quant)) (rowsOf others 0) others



-- BLOCKS


{-| `n` blocks of a component: the position after them, the last DC value (the next
block's prediction), and their samples.
-}
blocks : FlatArray Int -> ScanComponent -> Int -> Int -> Int -> List (FlatArray Int) -> Result String ( Int, Int, List (FlatArray Int) )
blocks words c n pos prediction done =
    if n <= 0 then
        Ok ( pos, prediction, List.reverse done )

    else
        let
            found =
                decodeSymbol words c.dc pos

            size =
                Bitwise.and found 1023

            pos2 =
                pos + Bitwise.shiftRightBy 10 found

            dc =
                prediction + extend size (peek words pos2 size)
        in
        if found < 0 then
            Err "broken JPEG data"

        else
            case acCoefficients words c (pos2 + size) 1 [] of
                Just coefficients ->
                    blocks words c (n - 1) coefficients.pos dc (inverseDct (toFloat (dc * at 0 c.quant)) coefficients.rows coefficients.nonzero :: done)

                Nothing ->
                    Err "broken JPEG data"


{-| The AC coefficients of a block, from the `k`th (in zigzag order) on: those not zero,
each as `row * 8 + column + 64 * (its value, dequantized, + 2^20)` (one number below 2^27,
so there is nothing to allocate but the list), and which rows have any (a bit each).
-}
acCoefficients : FlatArray Int -> ScanComponent -> Int -> Int -> List Int -> Maybe { pos : Int, rows : Int, nonzero : List Int }
acCoefficients words c pos k nonzero =
    if k >= 64 then
        Just { pos = pos, rows = rowsOf nonzero 0, nonzero = nonzero }

    else
        let
            found =
                decodeSymbol words c.ac pos

            rs =
                Bitwise.and found 1023

            pos2 =
                pos + Bitwise.shiftRightBy 10 found

            run =
                Bitwise.shiftRightBy 4 rs

            size =
                Bitwise.and 15 rs
        in
        if found < 0 then
            Nothing

        else if size == 0 then
            if run == 15 then
                acCoefficients words c pos2 (k + 16) nonzero

            else
                Just { pos = pos2, rows = rowsOf nonzero 0, nonzero = nonzero }

        else
            let
                k2 =
                    k + run
            in
            if k2 >= 64 then
                Nothing

            else
                acCoefficients words
                    c
                    (pos2 + size)
                    (k2 + 1)
                    (packCoefficient k2 (extend size (peek words pos2 size) * at k2 c.quant) :: nonzero)


{-| A dequantized coefficient, the `k`th in zigzag order, as inverseDct takes it.
-}
packCoefficient : Int -> Int -> Int
packCoefficient k value =
    at k zigzag + 64 * (clamp -1048575 1048575 value + 1048576)


{-| Which rows the coefficients are in, a bit each.
-}
rowsOf : List Int -> Int -> Int
rowsOf nonzero rows =
    case nonzero of
        coefficient :: rest ->
            rowsOf rest (Bitwise.or rows (Bitwise.shiftLeftBy (Bitwise.shiftRightBy 3 (Bitwise.and coefficient 63)) 1))

        [] ->
            rows


zigzag : FlatArray Int
zigzag =
    FlatArray.fromList
        [ 0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63 ]



-- THE INVERSE DCT


{-| Eight numbers: a row or a column of a block.
-}
type alias Eight =
    { a0 : Float
    , a1 : Float
    , a2 : Float
    , a3 : Float
    , a4 : Float
    , a5 : Float
    , a6 : Float
    , a7 : Float
    }


zeros : Eight
zeros =
    Eight 0 0 0 0 0 0 0 0


{-| A block's 64 samples, column by column (sample (x, y) at x \* 8 + y), from its DC
value and its other coefficients (as acCoefficients gives them), dequantized.
-}
inverseDct : Float -> Int -> List Int -> FlatArray Int
inverseDct dc rows nonzero =
    if List.isEmpty nonzero then
        FlatArray.repeat 64 (clamp 0 255 (round (dc / 8 + 128)))

    else
        let
            rowAt v =
                if v == 0 || Bitwise.and rows (Bitwise.shiftLeftBy v 1) /= 0 then
                    idct8
                        (rowCoefficients v
                            nonzero
                            (if v == 0 then
                                dc

                             else
                                0
                            )
                            0
                            0
                            0
                            0
                            0
                            0
                            0
                        )

                else
                    zeros

            first =
                rowAt 0

            second =
                rowAt 1

            third =
                rowAt 2

            fourth =
                rowAt 3

            fifth =
                rowAt 4

            sixth =
                rowAt 5

            seventh =
                rowAt 6

            eighth =
                rowAt 7

            column x0 x1 x2 x3 x4 x5 x6 x7 =
                idct8 (Eight x0 x1 x2 x3 x4 x5 x6 x7)
        in
        FlatArray.fromList
            (columnSamples (column first.a0 second.a0 third.a0 fourth.a0 fifth.a0 sixth.a0 seventh.a0 eighth.a0)
                (columnSamples (column first.a1 second.a1 third.a1 fourth.a1 fifth.a1 sixth.a1 seventh.a1 eighth.a1)
                    (columnSamples (column first.a2 second.a2 third.a2 fourth.a2 fifth.a2 sixth.a2 seventh.a2 eighth.a2)
                        (columnSamples (column first.a3 second.a3 third.a3 fourth.a3 fifth.a3 sixth.a3 seventh.a3 eighth.a3)
                            (columnSamples (column first.a4 second.a4 third.a4 fourth.a4 fifth.a4 sixth.a4 seventh.a4 eighth.a4)
                                (columnSamples (column first.a5 second.a5 third.a5 fourth.a5 fifth.a5 sixth.a5 seventh.a5 eighth.a5)
                                    (columnSamples (column first.a6 second.a6 third.a6 fourth.a6 fifth.a6 sixth.a6 seventh.a6 eighth.a6)
                                        (columnSamples (column first.a7 second.a7 third.a7 fourth.a7 fifth.a7 sixth.a7 seventh.a7 eighth.a7) [])
                                    )
                                )
                            )
                        )
                    )
                )
            )


{-| A column's samples, put in front of `rest`.
-}
columnSamples : Eight -> List Int -> List Int
columnSamples e rest =
    toSample e.a0 :: toSample e.a1 :: toSample e.a2 :: toSample e.a3 :: toSample e.a4 :: toSample e.a5 :: toSample e.a6 :: toSample e.a7 :: rest


toSample : Float -> Int
toSample value =
    clamp 0 255 (round (value + 128))


{-| Row `v`'s coefficients, from the list of those that aren't zero.
-}
rowCoefficients : Int -> List Int -> Float -> Float -> Float -> Float -> Float -> Float -> Float -> Float -> Eight
rowCoefficients v nonzero zero one two three four five six seven =
    case nonzero of
        coefficient :: rest ->
            let
                place =
                    Bitwise.and coefficient 63
            in
            if Bitwise.shiftRightBy 3 place /= v then
                rowCoefficients v rest zero one two three four five six seven

            else
                let
                    value =
                        toFloat (Bitwise.shiftRightBy 6 coefficient - 1048576)
                in
                case Bitwise.and place 7 of
                    0 ->
                        rowCoefficients v rest value one two three four five six seven

                    1 ->
                        rowCoefficients v rest zero value two three four five six seven

                    2 ->
                        rowCoefficients v rest zero one value three four five six seven

                    3 ->
                        rowCoefficients v rest zero one two value four five six seven

                    4 ->
                        rowCoefficients v rest zero one two three value five six seven

                    5 ->
                        rowCoefficients v rest zero one two three four value six seven

                    6 ->
                        rowCoefficients v rest zero one two three four five value seven

                    _ ->
                        rowCoefficients v rest zero one two three four five six value

        [] ->
            Eight zero one two three four five six seven


{-| cos (k pi / 16) / 2: the 8-point inverse DCT's constants (the DC one also times
1 / sqrt 2).
-}
cos1 : Float
cos1 =
    cos (pi / 16) / 2


cos2 : Float
cos2 =
    cos (2 * pi / 16) / 2


cos3 : Float
cos3 =
    cos (3 * pi / 16) / 2


cos4 : Float
cos4 =
    cos (4 * pi / 16) / 2


cos5 : Float
cos5 =
    cos (5 * pi / 16) / 2


cos6 : Float
cos6 =
    cos (6 * pi / 16) / 2


cos7 : Float
cos7 =
    cos (7 * pi / 16) / 2


{-| The 8-point inverse DCT: out x = sum over u of c(u) cos ((2x + 1) u pi / 16) / 2 times
in u, where c(0) = 1 / sqrt 2 and c(u) = 1 otherwise. The even coefficients give what
x and 7 - x share, the odd ones what they differ by.
-}
idct8 : Eight -> Eight
idct8 e =
    let
        -- cos4 = cos (pi / 4) / 2 is also the DC's 1 / (2 sqrt 2).
        dcPlus =
            (e.a0 + e.a4) * cos4

        dcMinus =
            (e.a0 - e.a4) * cos4

        twoSixA =
            e.a2 * cos2 + e.a6 * cos6

        twoSixB =
            e.a2 * cos6 - e.a6 * cos2

        evenA =
            dcPlus + twoSixA

        evenD =
            dcPlus - twoSixA

        evenB =
            dcMinus + twoSixB

        evenC =
            dcMinus - twoSixB

        oddA =
            e.a1 * cos1 + e.a3 * cos3 + e.a5 * cos5 + e.a7 * cos7

        oddB =
            e.a1 * cos3 - e.a3 * cos7 - e.a5 * cos1 - e.a7 * cos5

        oddC =
            e.a1 * cos5 - e.a3 * cos1 + e.a5 * cos7 + e.a7 * cos3

        oddD =
            e.a1 * cos7 - e.a3 * cos5 + e.a5 * cos3 - e.a7 * cos1
    in
    Eight (evenA + oddA) (evenB + oddB) (evenC + oddC) (evenD + oddD) (evenD - oddD) (evenC - oddC) (evenB - oddB) (evenA - oddA)
