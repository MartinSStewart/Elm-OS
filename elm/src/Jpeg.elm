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

Samples go around four to an Int, in lists that are built from a row's left to its right (so
they have the right first), and the pixels are made from its right to its left. A picture
that is shrunk to half its size or less is decoded at half its size to begin with: a block
then has 4 x 4 samples, each the average of the four it stands for.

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
    Bytes.Decode.decode (Bytes.Decode.map2 Tuple.pair Bytes.Decode.unsignedInt8 Bytes.Decode.unsignedInt8) bytes
        == Just ( 0xFF, 0xD8 )


{-| The picture, shrunk to at most `limit` pixels across and down (Image.rows).
-}
decode : Int -> Bytes -> Result String Image.Pixels
decode limit bytes =
    if not (isJpeg bytes) then
        Err "not a JPEG"

    else
        markers
            limit
            { words = ByteWords.fromBytes bytes, length = Bytes.width bytes }
            2
            { quant = Dict.empty
            , dc = Dict.empty
            , ac = Dict.empty
            , frame = Nothing
            , restart = 0
            , progressive = False
            , planes = Array.empty
            , scans = 0
            }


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
                max (pos + 1) (pos + 2 + length)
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
                    if
                        found.width
                            <= 0
                            || found.height
                            <= 0
                            || found.width
                            * found.height
                            > maxPixels (marker == 0xC2)
                    then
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
                        markers limit data (max (pos + 1) end) state2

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
                huffman
                    (FlatArray.append (FlatArray.fromList [ 0 ]) counts)
                    (FlatArray.slice (pos + 17) (pos + 17 + total) segment)

            id =
                Bitwise.and info 15

            state2 =
                if Bitwise.shiftRightBy 4 info == 0 then
                    { state | dc = Dict.insert id table state.dc }

                else
                    { state | ac = Dict.insert id table state.ac }
        in
        huffmanTables segment (pos + 17 + max 0 total) state2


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
    if
        at 0 segment
            /= 8
            || not (count == 1 || count == 3)
            || List.any (\c -> c.h < 1 || c.v < 1 || c.h > 4 || c.v > 4) components
    then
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
                slowSymbol
                    counts
                    symbols
                    (\i -> Bitwise.and 1 (Bitwise.shiftRightBy (fastBits - 1 - i) bitsAhead))
                    fastBits
                    1
                    0
                    0
                    0
                    |> max 0
            )
    }


{-| The next symbol and its code's length, as `symbol + 1024 * length`; -1 if the bits
there aren't a code.
-}
decodeSymbol : FlatArray Int -> Huffman -> Int -> Int
decodeSymbol words table pos =
    symbolIn words table pos (at (Bitwise.shiftRightBy 4 pos) words)


{-| `decodeSymbol`, given the word that `pos` is in.
-}
symbolIn : FlatArray Int -> Huffman -> Int -> Int -> Int
symbolIn words table pos window =
    let
        fast =
            at (Bitwise.and 511 (Bitwise.shiftRightZfBy (32 - fastBits - Bitwise.and pos 15) window)) table.fast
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


{-| `n` bits (at most 16) from this bit on, the first the highest. Word `i` of the
entropy-coded data holds its 32 bits from bit `16 * i` on, so they are all in one.
-}
peek : FlatArray Int -> Int -> Int -> Int
peek words pos n =
    bitsIn (at (Bitwise.shiftRightBy 4 pos) words) (Bitwise.and pos 15) n


{-| `n` bits of a word, from its bit `first` on (0 is the highest).
-}
bitsIn : Int -> Int -> Int -> Int
bitsIn window first n =
    Bitwise.and (Bitwise.shiftLeftBy n 1 - 1) (Bitwise.shiftRightZfBy (32 - first - n) window)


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
marker, each part as words for `peek`. Also gives where the data ends (the marker after it).
`halves` are the 16-bit words so far of the part being read, last first, and `odd` a byte that
is still without its second half, or -1.
-}
segments : Data -> Int -> Int -> List Int -> List (FlatArray Int) -> ( List (FlatArray Int), Int )
segments data pos odd halves done =
    if pos >= data.length then
        ( List.reverse (finish odd halves done), data.length )

    else
        let
            four =
                if Bitwise.and pos 3 == 0 && pos + 4 <= data.length then
                    at (Bitwise.shiftRightBy 2 pos) data.words

                else
                    0xFF

            first =
                Bitwise.and 255 four

            second =
                Bitwise.and 255 (Bitwise.shiftRightZfBy 8 four)

            third =
                Bitwise.and 255 (Bitwise.shiftRightZfBy 16 four)

            fourth =
                Bitwise.and 255 (Bitwise.shiftRightZfBy 24 four)
        in
        if first /= 0xFF && second /= 0xFF && third /= 0xFF && fourth /= 0xFF then
            if odd < 0 then
                segments data (pos + 4) -1 ((third * 256 + fourth) :: (first * 256 + second) :: halves) done

            else
                segments data (pos + 4) fourth ((second * 256 + third) :: (odd * 256 + first) :: halves) done

        else
            let
                b =
                    byte data pos

                next =
                    byte data (pos + 1)
            in
            if b == 0xFF && next /= 0 then
                if next >= 0xD0 && next <= 0xD7 then
                    segments data (pos + 2) -1 [] (finish odd halves done)

                else if next == 0xFF then
                    segments data (pos + 1) odd halves done

                else
                    ( List.reverse (finish odd halves done), pos )

            else
                let
                    after =
                        if b == 0xFF then
                            pos + 2

                        else
                            pos + 1
                in
                if odd < 0 then
                    segments data after b halves done

                else
                    segments data after -1 ((odd * 256 + b) :: halves) done


{-| Ends the part being read.
-}
finish : Int -> List Int -> List (FlatArray Int) -> List (FlatArray Int)
finish odd halves done =
    FlatArray.fromList
        (overlapping 0
            (if odd < 0 then
                halves

             else
                (odd * 256) :: halves
            )
            []
        )
        :: done


{-| Each 16-bit word with the one after it, from the last (`after` comes after it) to the first.
-}
overlapping : Int -> List Int -> List Int -> List Int
overlapping after halves done =
    case halves of
        half :: rest ->
            overlapping half rest (half * 65536 + after :: done)

        [] ->
            done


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
                decodeFrame limit found components state.restart (Tuple.first (segments data next -1 [] []))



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


{-| Eight rows of a component's samples so far (four when it is decoded at half its height), or
those of one row of its blocks: each row's words of four samples, the last (the rightmost) first,
and in each the leftmost sample the highest byte.
-}
type alias Strip =
    { a : List Int
    , b : List Int
    , c : List Int
    , d : List Int
    , e : List Int
    , f : List Int
    , g : List Int
    , h : List Int
    }


emptyStrip : Strip
emptyStrip =
    Strip [] [] [] [] [] [] [] []


{-| A component in a baseline scan, with how it is decoded.
-}
type alias Part =
    { scan : ScanComponent
    , shape : Shape
    }


decodeFrame : Int -> Frame -> List ScanComponent -> Int -> List (FlatArray Int) -> Result String Image.Pixels
decodeFrame limit found components restart parts =
    let
        output =
            outputOf limit found (List.map .component components)

        picture =
            output.picture

        decoded : List Part
        decoded =
            List.map2 Part components output.shapes

        perPart =
            if restart > 0 then
                restart

            else
                picture.mcusAcross * picture.mcusDown

        startReader : List (FlatArray Int) -> Maybe Reader
        startReader rest =
            case rest of
                words :: more ->
                    Just
                        { words = words
                        , rest = more
                        , pos = 0
                        , left = perPart
                        , predictions = List.map (\_ -> 0) components
                        }

                [] ->
                    Nothing

        -- A row of MCUs: each component's strips of blocks.
        mcuRow : Int -> Reader -> List (List Strip) -> Result String ( Reader, List (List Strip) )
        mcuRow left before strips =
            if left <= 0 then
                Ok ( before, strips )

            else
                let
                    reader : Reader
                    reader =
                        if before.left <= 0 then
                            startReader before.rest
                                |> Maybe.withDefault { before | words = FlatArray.empty, left = perPart }

                        else
                            before
                in
                case readMcu reader.words decoded reader.pos reader.predictions strips [] [] of
                    Just after ->
                        mcuRow (left - 1)
                            { reader | pos = after.pos, predictions = after.predictions, left = reader.left - 1 }
                            after.strips

                    Nothing ->
                        Err "broken JPEG data"

        noStrips : List (List Strip)
        noStrips =
            List.map (\shape -> List.repeat shape.high emptyStrip) output.shapes

        rowsLoop : Int -> Maybe Reader -> Image.Rows -> Result String Image.Rows
        rowsLoop my maybeReader shrinking =
            if my >= picture.mcusDown then
                Ok shrinking

            else
                case maybeReader of
                    Just reader ->
                        case mcuRow picture.mcusAcross reader noStrips of
                            Ok ( after, strips ) ->
                                rowsLoop (my + 1) (Just after) (pixelRows output my strips shrinking)

                            Err error ->
                                Err error

                    Nothing ->
                        -- Data cut short: the rest stays grey.
                        rowsLoop (my + 1) Nothing (pixelRows output my (greyStrips output) shrinking)
    in
    rowsLoop 0 (startReader parts) output.rows
        |> Result.map Image.toPixels


{-| One MCU: each component's blocks, in the order they come, at the end of its strips. The
predictions and strips done are last first.
-}
readMcu :
    FlatArray Int
    -> List Part
    -> Int
    -> List Int
    -> List (List Strip)
    -> List Int
    -> List (List Strip)
    -> Maybe { pos : Int, predictions : List Int, strips : List (List Strip) }
readMcu words parts pos predictions strips predictionsDone stripsDone =
    case parts of
        part :: otherParts ->
            case predictions of
                prediction :: otherPredictions ->
                    case strips of
                        partStrips :: otherStrips ->
                            case componentBlocks words part pos prediction partStrips [] of
                                Just after ->
                                    readMcu words
                                        otherParts
                                        after.pos
                                        otherPredictions
                                        otherStrips
                                        (after.prediction :: predictionsDone)
                                        (after.strips :: stripsDone)

                                Nothing ->
                                    Nothing

                        [] ->
                            Nothing

                [] ->
                    Nothing

        [] ->
            Just { pos = pos, predictions = List.reverse predictionsDone, strips = List.reverse stripsDone }


componentBlocks :
    FlatArray Int
    -> Part
    -> Int
    -> Int
    -> List Strip
    -> List Strip
    -> Maybe { pos : Int, prediction : Int, strips : List Strip }
componentBlocks words part pos prediction strips done =
    case strips of
        strip :: rest ->
            case blocks words part part.shape.wide pos prediction strip of
                Just after ->
                    componentBlocks words part after.pos after.prediction rest (after.strip :: done)

                Nothing ->
                    Nothing

        [] ->
            Just { pos = pos, prediction = prediction, strips = List.reverse done }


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


{-| How a component is decoded: how many blocks an MCU has of it, across and down, whether the
samples of a block are averaged two and two (across, down), and how the pixels' places give the
sample's: `x * across.times // across.per`.
-}
type alias Shape =
    { wide : Int
    , high : Int
    , halfWide : Bool
    , halfHigh : Bool
    , across : Ratio
    , down : Ratio
    }


type alias Ratio =
    { times : Int, per : Int }


{-| What the pixels are made with. The picture is decoded at 1 / `scale` of its size (1 or 2), which
is `width` x `height`.
-}
type alias Output =
    { picture : Geometry
    , shapes : List Shape
    , scale : Int
    , width : Int
    , height : Int
    , rows : Image.Rows
    }


outputOf : Int -> Frame -> List Component -> Output
outputOf limit found components =
    let
        picture =
            geometry found components

        factor =
            Image.shrinkFactor limit found.width found.height

        canHalve =
            picture.single || List.all (\c -> powerOfTwo picture.hMax c.h && powerOfTwo picture.vMax c.v) components

        scale =
            if modBy 2 factor == 0 && canHalve then
                2

            else
                1

        width =
            found.width // scale

        height =
            found.height // scale
    in
    { picture = picture
    , shapes = List.map (shapeOf picture scale) components
    , scale = scale
    , width = width
    , height = height
    , rows = Image.shrunkBy (factor // scale) width height
    }


{-| Whether the component with the most samples has 1, 2 or 4 for each of this one's.
-}
powerOfTwo : Int -> Int -> Bool
powerOfTwo most sampling =
    most == sampling || most == 2 * sampling || most == 4 * sampling


shapeOf : Geometry -> Int -> Component -> Shape
shapeOf picture scale c =
    let
        ratio : Int -> Int -> Ratio
        ratio sampling most =
            if picture.single || (scale == 2 && most <= 2 * sampling) then
                { times = 1, per = 1 }

            else
                { times = sampling * scale, per = most }

        half : Int -> Int -> Bool
        half sampling most =
            scale == 2 && (picture.single || sampling == most)
    in
    { wide =
        if picture.single then
            1

        else
            c.h
    , high =
        if picture.single then
            1

        else
            c.v
    , halfWide = half c.h picture.hMax
    , halfHigh = half c.v picture.vMax
    , across = ratio c.h picture.hMax
    , down = ratio c.v picture.vMax
    }


{-| A row of MCUs whose data is missing.
-}
greyStrips : Output -> List (List Strip)
greyStrips output =
    List.map
        (\shape ->
            let
                row =
                    List.repeat (output.picture.mcusAcross * wordsWide shape) 0x80808080
            in
            List.repeat shape.high (Strip row row row row row row row row)
        )
        output.shapes


{-| How many words of four samples an MCU has across.
-}
wordsWide : Shape -> Int
wordsWide shape =
    if shape.halfWide then
        shape.wide

    else
        2 * shape.wide


{-| Adds the pixels of the `my`th row of MCUs, from each component's strips of blocks in it.
-}
pixelRows : Output -> Int -> List (List Strip) -> Image.Rows -> Image.Rows
pixelRows output my strips shrinking =
    let
        mcuHeight =
            output.picture.mcuHeight // output.scale

        planes : List Plane
        planes =
            List.map2 (planeOf output) output.shapes strips
    in
    List.foldl (\y acc -> Image.addRow (pixelRow output.width planes y) acc)
        shrinking
        (List.range 0 (min mcuHeight (output.height - my * mcuHeight) - 1))


{-| A component's rows of samples in a row of MCUs, as Strip has them, each `words` long.
-}
type alias Plane =
    { shape : Shape
    , words : Int
    , rows : FlatArray (List Int)
    }


planeOf : Output -> Shape -> List Strip -> Plane
planeOf output shape strips =
    { shape = shape
    , words = output.picture.mcusAcross * wordsWide shape
    , rows =
        strips
            |> List.concatMap
                (\strip ->
                    if shape.halfHigh then
                        [ strip.a, strip.b, strip.c, strip.d ]

                    else
                        [ strip.a, strip.b, strip.c, strip.d, strip.e, strip.f, strip.g, strip.h ]
                )
            |> FlatArray.fromList
    }


{-| The pixels of row `y` of a row of MCUs, from left to right.
-}
pixelRow : Int -> List Plane -> Int -> List Int
pixelRow width planes y =
    let
        rowOf : Plane -> List Int
        rowOf plane =
            FlatArray.get (y * plane.shape.down.times // plane.shape.down.per) plane.rows |> Maybe.withDefault []

        -- The last pixels of a row come out with those past the picture's edge.
        words =
            (width + 3) // 4

        pairs =
            (width + 7) // 8
    in
    case planes of
        [ grey ] ->
            case List.drop (grey.words - words) (rowOf grey) of
                last :: rest ->
                    greyPixels rest (List.take (width - 4 * (words - 1)) (fourGreys last []))

                [] ->
                    []

        [ luma, blue, red ] ->
            if isWhole luma && isHalf blue && isHalf red then
                case List.drop (luma.words - 2 * pairs) (rowOf luma) of
                    right :: left :: lumaRest ->
                        case List.drop (blue.words - pairs) (rowOf blue) of
                            cb :: blueRest ->
                                case List.drop (red.words - pairs) (rowOf red) of
                                    cr :: redRest ->
                                        halfColors
                                            lumaRest
                                            blueRest
                                            redRest
                                            (List.take (width - 8 * (pairs - 1)) (eightColors left right cb cr []))

                                    [] ->
                                        []

                            [] ->
                                []

                    _ ->
                        []

            else
                let
                    -- As many words as the picture has.
                    whole : Plane -> List Int
                    whole plane =
                        if isWhole plane then
                            List.drop (plane.words - words) (rowOf plane)

                        else
                            stretched plane (rowOf plane) words
                in
                case ( whole luma, whole blue, whole red ) of
                    ( last :: lumaRest, cb :: blueRest, cr :: redRest ) ->
                        wholeColors
                            lumaRest
                            blueRest
                            redRest
                            (List.take (width - 4 * (words - 1)) (fourColors last cb cr []))

                    _ ->
                        []

        _ ->
            List.repeat width 0


{-| Whether the plane has a sample for each pixel across, or one for two.
-}
isWhole : Plane -> Bool
isWhole plane =
    plane.shape.across.times == plane.shape.across.per


isHalf : Plane -> Bool
isHalf plane =
    2 * plane.shape.across.times == plane.shape.across.per


{-| A row with a sample for each pixel, from one with fewer: `words` of them.
-}
stretched : Plane -> List Int -> Int -> List Int
stretched plane row words =
    let
        samples =
            FlatArray.fromList (List.reverse row)

        { times, per } =
            plane.shape.across

        sample x =
            let
                place =
                    x * times // per
            in
            byteOf (24 - 8 * Bitwise.and 3 place) (at (Bitwise.shiftRightBy 2 place) samples)
    in
    List.foldl
        (\i done -> fourSamples (sample (4 * i)) (sample (4 * i + 1)) (sample (4 * i + 2)) (sample (4 * i + 3)) :: done)
        []
        (List.range 0 (words - 1))


fourSamples : Int -> Int -> Int -> Int -> Int
fourSamples first second third fourth =
    first * 16777216 + second * 65536 + third * 256 + fourth


byteOf : Int -> Int -> Int
byteOf shift word_ =
    Bitwise.and 255 (Bitwise.shiftRightZfBy shift word_)


greyPixels : List Int -> List Int -> List Int
greyPixels luma done =
    case luma of
        four :: rest ->
            greyPixels rest (fourGreys four done)

        [] ->
            done


fourGreys : Int -> List Int -> List Int
fourGreys four done =
    let
        pixel grey =
            grey * 0x01010100 + 255
    in
    pixel (byteOf 24 four) :: pixel (byteOf 16 four) :: pixel (byteOf 8 four) :: pixel (byteOf 0 four) :: done


{-| The pixels left of `done`, from rows with a sample for each pixel.
-}
wholeColors : List Int -> List Int -> List Int -> List Int -> List Int
wholeColors luma blue red done =
    case luma of
        four :: lumaRest ->
            case blue of
                cb :: blueRest ->
                    case red of
                        cr :: redRest ->
                            wholeColors lumaRest blueRest redRest (fourColors four cb cr done)

                        [] ->
                            done

                [] ->
                    done

        [] ->
            done


fourColors : Int -> Int -> Int -> List Int -> List Int
fourColors luma blue red done =
    color (byteOf 24 luma) (byteOf 24 blue) (byteOf 24 red)
        :: color (byteOf 16 luma) (byteOf 16 blue) (byteOf 16 red)
        :: color (byteOf 8 luma) (byteOf 8 blue) (byteOf 8 red)
        :: color (byteOf 0 luma) (byteOf 0 blue) (byteOf 0 red)
        :: done


color : Int -> Int -> Int -> Int
color luma blue red =
    addColor luma (redOf red) (greenOf blue red) (blueOf blue)


{-| The pixels left of `done`, from rows of blue and red with a sample for two pixels.
-}
halfColors : List Int -> List Int -> List Int -> List Int -> List Int
halfColors luma blue red done =
    case luma of
        right :: left :: lumaRest ->
            case blue of
                cb :: blueRest ->
                    case red of
                        cr :: redRest ->
                            halfColors lumaRest blueRest redRest (eightColors left right cb cr done)

                        [] ->
                            done

                [] ->
                    done

        _ ->
            done


eightColors : Int -> Int -> Int -> Int -> List Int -> List Int
eightColors left right blue red done =
    twoColors (byteOf 24 left)
        (byteOf 16 left)
        (byteOf 24 blue)
        (byteOf 24 red)
        (twoColors (byteOf 8 left)
            (byteOf 0 left)
            (byteOf 16 blue)
            (byteOf 16 red)
            (twoColors (byteOf 24 right)
                (byteOf 16 right)
                (byteOf 8 blue)
                (byteOf 8 red)
                (twoColors (byteOf 8 right) (byteOf 0 right) (byteOf 0 blue) (byteOf 0 red) done)
            )
        )


twoColors : Int -> Int -> Int -> Int -> List Int -> List Int
twoColors first second blue red done =
    let
        addRed =
            redOf red

        addGreen =
            greenOf blue red

        addBlue =
            blueOf blue
    in
    addColor first addRed addGreen addBlue :: addColor second addRed addGreen addBlue :: done


{-| What the colours add to a pixel's brightness for its red, green and blue: 1.402 cr,
-0.344136 cb - 0.714136 cr and 1.772 cb, rounded, where cb and cr are 128 less than the samples.
-}
redOf : Int -> Int
redOf red =
    Bitwise.shiftRightBy 16 (91881 * red - 91881 * 128 + 32768)


greenOf : Int -> Int -> Int
greenOf blue red =
    Bitwise.shiftRightBy 16 ((22553 + 46802) * 128 + 32768 - 22553 * blue - 46802 * red)


blueOf : Int -> Int
blueOf blue =
    Bitwise.shiftRightBy 16 (116130 * blue - 116130 * 128 + 32768)


addColor : Int -> Int -> Int -> Int -> Int
addColor luma red green blue =
    clampByte (luma + red) * 16777216 + clampByte (luma + green) * 65536 + clampByte (luma + blue) * 256 + 255


clampByte : Int -> Int
clampByte value =
    if value < 0 then
        0

    else if value > 255 then
        255

    else
        value



-- PROGRESSIVE
--
-- Each scan adds some of the coefficients (the DC values, or a band of the others in
-- zigzag order), or one more bit of ones given before (T.81 annex G).


{-| A block's coefficients so far, not yet dequantized: the first one, and those of the others that
aren't zero, by their place in zigzag order (each as `coefficient` packs it).
-}
type alias Block =
    { dc : Int
    , ac : List Int
    }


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
                                    { dc = 0, ac = [] }
                            )
                            found.components
                            |> Array.fromList

                ( parts, end ) =
                    segments data next -1 [] []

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
                            { words = words
                            , rest = more
                            , pos = 0
                            , left = perPart
                            , predictions = Array.repeat count 0
                            , emptyRun = 0
                            , planes = planes2
                            }

                        [] ->
                            { words = FlatArray.empty
                            , rest = []
                            , pos = 0
                            , left = perPart
                            , predictions = Array.repeat count 0
                            , emptyRun = 0
                            , planes = planes2
                            }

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
                                            store
                                                (pos2 + size)
                                                0
                                                { block | dc = prediction * Bitwise.shiftLeftBy band.low 1 }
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
                                    { block | dc = Bitwise.or block.dc (Bitwise.shiftLeftBy band.low 1) }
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
                                        firstAc reader.words table band band.start reader.pos []
                                            |> Maybe.map
                                                (\result ->
                                                    store
                                                        result.pos
                                                        result.emptyRun
                                                        { block | ac = insertBand band result.ac block.ac }
                                                )

                                else if reader.emptyRun > 0 then
                                    let
                                        { old, done } =
                                            beforeBand band block.ac []

                                        ( pos, ac ) =
                                            refineRest reader.words band reader.pos old done
                                    in
                                    Just (store pos (reader.emptyRun - 1) { block | ac = ac })

                                else
                                    let
                                        { old, done } =
                                            beforeBand band block.ac []
                                    in
                                    refineAc reader.words table band band.start reader.pos old done
                                        |> Maybe.map
                                            (\result -> store result.pos result.emptyRun { block | ac = result.ac })

                            Nothing ->
                                Nothing

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


{-| The `k`th coefficient in zigzag order and its value, in one Int.
-}
coefficient : Int -> Int -> Int
coefficient k value =
    k + 64 * (clamp -1048575 1048575 value + 1048576)


placeOf : Int -> Int
placeOf packed =
    Bitwise.and 63 packed


valueOf : Int -> Int
valueOf packed =
    Bitwise.shiftRightBy 6 packed - 1048576


{-| The first scan of a band, for one block, from coefficient `k` on: `ac` is what it adds, the last
first.
-}
firstAc :
    FlatArray Int
    -> Huffman
    -> Band
    -> Int
    -> Int
    -> List Int
    -> Maybe { pos : Int, emptyRun : Int, ac : List Int }
firstAc words table band k pos ac =
    if k > band.end then
        Just { pos = pos, emptyRun = 0, ac = ac }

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
                firstAc words table band (k + 16) pos2 ac

            else
                -- This block and the next ones have nothing more.
                Just { pos = pos2 + run, emptyRun = Bitwise.shiftLeftBy run 1 + peek words pos2 run - 1, ac = ac }

        else if k + run > 63 then
            Nothing

        else
            firstAc words
                table
                band
                (k + run + 1)
                (pos2 + size)
                (coefficient (k + run) (extend size (peek words pos2 size) * Bitwise.shiftLeftBy band.low 1) :: ac)


{-| A block's coefficients with those a band's first scan added (the last first).
-}
insertBand : Band -> List Int -> List Int -> List Int
insertBand band added ac =
    let
        { old, done } =
            beforeBand band ac []
    in
    putBack done (putBack added (afterBand band old))


{-| Takes the coefficients before a band off the front of a block's, and puts them, the last first,
on `done`.
-}
beforeBand : Band -> List Int -> List Int -> { old : List Int, done : List Int }
beforeBand band old done =
    case old of
        first :: rest ->
            if placeOf first < band.start then
                beforeBand band rest (first :: done)

            else
                { old = old, done = done }

        [] ->
            { old = old, done = done }


afterBand : Band -> List Int -> List Int
afterBand band old =
    case old of
        first :: rest ->
            if placeOf first <= band.end then
                afterBand band rest

            else
                old

        [] ->
            old


{-| `done`, whose last comes first, turned around in front of `rest`.
-}
putBack : List Int -> List Int -> List Int
putBack done rest =
    case done of
        last :: others ->
            putBack others (last :: rest)

        [] ->
            rest


{-| A later scan of a band, for one block, from coefficient `k` on: the next bit of each
coefficient that isn't zero, and between them the ones that stop being zero. `old` are the block's
coefficients from there on, and `done` the ones before, the last first.
-}
refineAc :
    FlatArray Int
    -> Huffman
    -> Band
    -> Int
    -> Int
    -> List Int
    -> List Int
    -> Maybe { pos : Int, emptyRun : Int, ac : List Int }
refineAc words table band k pos old done =
    if k > band.end then
        Just { pos = pos, emptyRun = 0, ac = putBack done old }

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

                ( end, ac ) =
                    refineRest words band (pos2 + run) old done
            in
            Just { pos = end, emptyRun = emptyRun, ac = ac }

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
                    skipZeros words band run k (pos2 + size) old done
            in
            refineAc words
                table
                band
                (max (k + 1) (skipped.k + 1))
                skipped.pos
                skipped.old
                (if value /= 0 && skipped.k <= band.end then
                    coefficient skipped.k value :: skipped.done

                 else
                    skipped.done
                )


{-| Goes past `zeros` coefficients that are zero, to the one after them that is, adding a
bit to those passed that aren't.
-}
skipZeros :
    FlatArray Int
    -> Band
    -> Int
    -> Int
    -> Int
    -> List Int
    -> List Int
    -> { k : Int, pos : Int, old : List Int, done : List Int }
skipZeros words band zeros_ k pos old done =
    if k > band.end then
        { k = k, pos = pos, old = old, done = done }

    else
        case old of
            first :: rest ->
                if placeOf first == k then
                    skipZeros words band zeros_ (k + 1) (pos + 1) rest (refine words band pos first :: done)

                else if zeros_ == 0 then
                    { k = k, pos = pos, old = old, done = done }

                else
                    skipZeros words band (zeros_ - 1) (k + 1) pos old done

            [] ->
                -- Only zeros from here on.
                { k = min (k + zeros_) (band.end + 1), pos = pos, old = old, done = done }


{-| Adds a bit to every coefficient left in the band: the position after the bits, and all the
block's coefficients.
-}
refineRest : FlatArray Int -> Band -> Int -> List Int -> List Int -> ( Int, List Int )
refineRest words band pos old done =
    case old of
        first :: rest ->
            if placeOf first <= band.end then
                refineRest words band (pos + 1) rest (refine words band pos first :: done)

            else
                ( pos, putBack done old )

        [] ->
            ( pos, putBack done old )


{-| A coefficient that isn't zero, with the bit at `pos`: a 1 takes it further from 0.
-}
refine : FlatArray Int -> Band -> Int -> Int -> Int
refine words band pos packed =
    let
        bit =
            Bitwise.shiftLeftBy band.low 1

        value =
            valueOf packed
    in
    if peek words pos 1 == 1 && Bitwise.and value bit == 0 then
        coefficient (placeOf packed)
            (if value > 0 then
                value + bit

             else
                value - bit
            )

    else
        packed


{-| The picture from a progressive file's coefficients.
-}
progressivePixels : Int -> State -> Result String Image.Pixels
progressivePixels limit state =
    case state.frame of
        Nothing ->
            Err "JPEG without pixels"

        Just found ->
            let
                output =
                    outputOf limit found found.components

                quants =
                    List.filterMap (\c -> Dict.get c.quant state.quant) found.components

                -- A component's strips of blocks in the `my`th row of MCUs.
                strips : Int -> Shape -> FlatArray Int -> Array Block -> List Strip
                strips my shape quant plane =
                    let
                        across =
                            output.picture.mcusAcross * shape.wide
                    in
                    List.range (my * shape.high) ((my + 1) * shape.high - 1)
                        |> List.map (\y -> addBlocks shape quant (Array.slice (y * across) ((y + 1) * across) plane))

                rowsLoop : Int -> Image.Rows -> Image.Rows
                rowsLoop my shrinking =
                    if my >= output.picture.mcusDown then
                        shrinking

                    else
                        rowsLoop (my + 1)
                            (pixelRows output
                                my
                                (List.map3 (strips my) output.shapes quants (Array.toList state.planes))
                                shrinking
                            )
            in
            if List.length quants /= List.length found.components then
                Err "unsupported JPEG"

            else
                rowsLoop 0 output.rows
                    |> Image.toPixels
                    |> Ok


addBlocks : Shape -> FlatArray Int -> Array Block -> Strip
addBlocks shape quant row =
    Array.foldl
        (\block strip ->
            let
                others =
                    dequantized quant block.ac []
            in
            addBlock shape (toFloat (block.dc * at 0 quant)) (columnsOf others 0) others strip
        )
        emptyStrip
        row


{-| A block's coefficients as `addBlock` takes them (in no order).
-}
dequantized : FlatArray Int -> List Int -> List Int -> List Int
dequantized quant ac done =
    case ac of
        packed :: rest ->
            let
                k =
                    placeOf packed
            in
            dequantized quant rest (packCoefficient k (valueOf packed * at k quant) :: done)

        [] ->
            done



-- BLOCKS


{-| `n` blocks of a component, added to `strip`: the position after them, and the last DC value
(the next block's prediction).
-}
blocks : FlatArray Int -> Part -> Int -> Int -> Int -> Strip -> Maybe { pos : Int, prediction : Int, strip : Strip }
blocks words part n pos prediction strip =
    if n <= 0 then
        Just { pos = pos, prediction = prediction, strip = strip }

    else
        let
            c =
                part.scan

            found =
                decodeSymbol words c.dc pos

            size =
                Bitwise.and found 1023

            pos2 =
                pos + Bitwise.shiftRightBy 10 found

            dc =
                prediction + extend size (peek words pos2 size)
        in
        if found < 0 || size > 16 then
            Nothing

        else
            case acCoefficients words c.ac c.quant (pos2 + size) 1 [] of
                Just { pos3, nonzero } ->
                    blocks
                        words
                        part
                        (n - 1)
                        pos3
                        dc
                        (addBlock part.shape (toFloat (dc * at 0 c.quant)) (columnsOf nonzero 0) nonzero strip)

                Nothing ->
                    Nothing


{-| The AC coefficients of a block, from the `k`th (in zigzag order) on: those not zero,
each as `row * 8 + column + 64 * (its value, dequantized, + 2^20)` (one number below 2^27,
so there is nothing to allocate but the list).
-}
acCoefficients :
    FlatArray Int
    -> Huffman
    -> FlatArray Int
    -> Int
    -> Int
    -> List Int
    -> Maybe { pos3 : Int, nonzero : List Int }
acCoefficients words table quant pos k nonzero =
    if k >= 64 then
        Just { pos3 = pos, nonzero = nonzero }

    else
        let
            window =
                at (Bitwise.shiftRightBy 4 pos) words

            found =
                symbolIn words table pos window

            length =
                Bitwise.shiftRightBy 10 found

            run =
                Bitwise.and 15 (Bitwise.shiftRightBy 4 found)

            size =
                Bitwise.and 15 found
        in
        if found < 0 then
            Nothing

        else if size == 0 then
            if run == 15 then
                acCoefficients words table quant (pos + length) (k + 16) nonzero

            else
                Just { pos3 = pos + length, nonzero = nonzero }

        else if k + run >= 64 then
            Nothing

        else
            let
                first =
                    Bitwise.and pos 15 + length

                value =
                    if first + size <= 32 then
                        bitsIn window first size

                    else
                        peek words (pos + length) size
            in
            acCoefficients words
                table
                quant
                (pos + length + size)
                (k + run + 1)
                (packCoefficient (k + run) (extend size value * at (k + run) quant) :: nonzero)


{-| A dequantized coefficient, the `k`th in zigzag order, as inverseDct takes it.
-}
packCoefficient : Int -> Int -> Int
packCoefficient k value =
    at k zigzag + 64 * (clamp -1048575 1048575 value + 1048576)


{-| Which columns the coefficients are in, a bit each.
-}
columnsOf : List Int -> Int -> Int
columnsOf nonzero columns =
    case nonzero of
        packed :: rest ->
            columnsOf rest (Bitwise.or columns (Bitwise.shiftLeftBy (Bitwise.and packed 7) 1))

        [] ->
            columns


zigzag : FlatArray Int
zigzag =
    FlatArray.fromList
        [ 0
        , 1
        , 8
        , 16
        , 9
        , 2
        , 3
        , 10
        , 17
        , 24
        , 32
        , 25
        , 18
        , 11
        , 4
        , 5
        , 12
        , 19
        , 26
        , 33
        , 40
        , 48
        , 41
        , 34
        , 27
        , 20
        , 13
        , 6
        , 7
        , 14
        , 21
        , 28
        , 35
        , 42
        , 49
        , 56
        , 57
        , 50
        , 43
        , 36
        , 29
        , 22
        , 15
        , 23
        , 30
        , 37
        , 44
        , 51
        , 58
        , 59
        , 52
        , 45
        , 38
        , 31
        , 39
        , 46
        , 53
        , 60
        , 61
        , 54
        , 47
        , 55
        , 62
        , 63
        ]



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


{-| Adds a block's samples to the right of a strip, from its DC value and its other coefficients (as
acCoefficients gives them), dequantized, and which columns those are in.
-}
addBlock : Shape -> Float -> Int -> List Int -> Strip -> Strip
addBlock shape dc columns nonzero strip =
    if columns == 0 then
        let
            word_ =
                toSample (dc / 8) * 0x01010101

            add : List Int -> List Int
            add row =
                if shape.halfWide then
                    word_ :: row

                else
                    word_ :: word_ :: row
        in
        { a = add strip.a
        , b = add strip.b
        , c = add strip.c
        , d = add strip.d
        , e = add strip.e
        , f = add strip.f
        , g = add strip.g
        , h = add strip.h
        }

    else
        let
            column : Int -> Eight
            column u =
                if u == 0 || Bitwise.and columns (Bitwise.shiftLeftBy u 1) /= 0 then
                    let
                        coefficients =
                            columnCoefficients u
                                nonzero
                                (if u == 0 then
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
                    in
                    if shape.halfHigh then
                        idct4 coefficients

                    else
                        idct8 coefficients

                else
                    zeros

            first =
                column 0

            second =
                column 1

            third =
                column 2

            fourth =
                column 3

            fifth =
                column 4

            sixth =
                column 5

            seventh =
                column 6

            eighth =
                column 7

            half =
                shape.halfWide
        in
        if shape.halfHigh then
            { a =
                addSamples
                    half
                    (Eight first.a0 second.a0 third.a0 fourth.a0 fifth.a0 sixth.a0 seventh.a0 eighth.a0)
                    strip.a
            , b =
                addSamples
                    half
                    (Eight first.a1 second.a1 third.a1 fourth.a1 fifth.a1 sixth.a1 seventh.a1 eighth.a1)
                    strip.b
            , c =
                addSamples
                    half
                    (Eight first.a2 second.a2 third.a2 fourth.a2 fifth.a2 sixth.a2 seventh.a2 eighth.a2)
                    strip.c
            , d =
                addSamples
                    half
                    (Eight first.a3 second.a3 third.a3 fourth.a3 fifth.a3 sixth.a3 seventh.a3 eighth.a3)
                    strip.d
            , e = []
            , f = []
            , g = []
            , h = []
            }

        else
            { a =
                addSamples
                    half
                    (Eight first.a0 second.a0 third.a0 fourth.a0 fifth.a0 sixth.a0 seventh.a0 eighth.a0)
                    strip.a
            , b =
                addSamples
                    half
                    (Eight first.a1 second.a1 third.a1 fourth.a1 fifth.a1 sixth.a1 seventh.a1 eighth.a1)
                    strip.b
            , c =
                addSamples
                    half
                    (Eight first.a2 second.a2 third.a2 fourth.a2 fifth.a2 sixth.a2 seventh.a2 eighth.a2)
                    strip.c
            , d =
                addSamples
                    half
                    (Eight first.a3 second.a3 third.a3 fourth.a3 fifth.a3 sixth.a3 seventh.a3 eighth.a3)
                    strip.d
            , e =
                addSamples
                    half
                    (Eight first.a4 second.a4 third.a4 fourth.a4 fifth.a4 sixth.a4 seventh.a4 eighth.a4)
                    strip.e
            , f =
                addSamples
                    half
                    (Eight first.a5 second.a5 third.a5 fourth.a5 fifth.a5 sixth.a5 seventh.a5 eighth.a5)
                    strip.f
            , g =
                addSamples
                    half
                    (Eight first.a6 second.a6 third.a6 fourth.a6 fifth.a6 sixth.a6 seventh.a6 eighth.a6)
                    strip.g
            , h =
                addSamples
                    half
                    (Eight first.a7 second.a7 third.a7 fourth.a7 fifth.a7 sixth.a7 seventh.a7 eighth.a7)
                    strip.h
            }


{-| A row of a block, added to the right of a strip's row.
-}
addSamples : Bool -> Eight -> List Int -> List Int
addSamples half coefficients row =
    if half then
        let
            e =
                idct4 coefficients
        in
        fourSamples (toSample e.a0) (toSample e.a1) (toSample e.a2) (toSample e.a3) :: row

    else
        let
            e =
                idct8 coefficients
        in
        fourSamples (toSample e.a4) (toSample e.a5) (toSample e.a6) (toSample e.a7)
            :: fourSamples (toSample e.a0) (toSample e.a1) (toSample e.a2) (toSample e.a3)
            :: row


toSample : Float -> Int
toSample value =
    if value <= -128 then
        0

    else if value >= 127 then
        255

    else
        truncate (value + 128.5)


{-| Column `u`'s coefficients, from the list of those that aren't zero.
-}
columnCoefficients : Int -> List Int -> Float -> Float -> Float -> Float -> Float -> Float -> Float -> Float -> Eight
columnCoefficients u nonzero zero one two three four five six seven =
    case nonzero of
        packed :: rest ->
            if Bitwise.and packed 7 /= u then
                columnCoefficients u rest zero one two three four five six seven

            else
                let
                    value =
                        toFloat (Bitwise.shiftRightBy 6 packed - 1048576)
                in
                case Bitwise.and 7 (Bitwise.shiftRightBy 3 packed) of
                    0 ->
                        columnCoefficients u rest value one two three four five six seven

                    1 ->
                        columnCoefficients u rest zero value two three four five six seven

                    2 ->
                        columnCoefficients u rest zero one value three four five six seven

                    3 ->
                        columnCoefficients u rest zero one two value four five six seven

                    4 ->
                        columnCoefficients u rest zero one two three value five six seven

                    5 ->
                        columnCoefficients u rest zero one two three four value six seven

                    6 ->
                        columnCoefficients u rest zero one two three four five value seven

                    _ ->
                        columnCoefficients u rest zero one two three four five six value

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
    Eight
        (evenA + oddA)
        (evenB + oddB)
        (evenC + oddC)
        (evenD + oddD)
        (evenD - oddD)
        (evenC - oddC)
        (evenB - oddB)
        (evenA - oddA)


{-| What `idct8` gives, averaged two and two, in the first four. Two neighbours' cosines add up to
2 cos (u pi / 16) cos ((2x + 1) u pi / 8) for x from 0 to 3, which for u and 8 - u are the same but
for their sign (and 0 for 4), so what is left is a 4-point inverse DCT.
-}
idct4 : Eight -> Eight
idct4 e =
    let
        dc =
            e.a0 * cos4

        one =
            2 * (e.a1 * cos1 - e.a7 * cos7)

        two =
            2 * (e.a2 * cos2 - e.a6 * cos6) * cos4

        three =
            2 * (e.a3 * cos3 - e.a5 * cos5)

        oddA =
            one * cos2 + three * cos6

        oddB =
            one * cos6 - three * cos2
    in
    Eight (dc + two + oddA) (dc - two + oddB) (dc - two - oddB) (dc + two - oddA) 0 0 0 0
