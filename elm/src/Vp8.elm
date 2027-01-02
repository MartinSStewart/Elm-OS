module Vp8 exposing (decode, size)

{-| Lossy WebP pictures: a key frame of VP8 video (RFC 6386,
<https://www.rfc-editor.org/rfc/rfc6386>, whose sections the comments below name). WebP.elm finds
it in the file. The pixels are the same as those of Google's own decoder, libwebp (`dwebp`), its
smoothing of the colours between their samples included.

A picture is cut into macroblocks of 16 x 16 pixels, each predicted from the pixels above it and
to its left, plus a cosine transform of what the prediction missed. The pixels are kept as 4 x 4
`Block`s, four pixels to an Int, so a block is made or changed whole and none of this needs an
array that changes. A row of macroblocks is read, its edges are smoothed (which also changes the
last pixels of the row above), and then the row above is turned into rows of colours for
Image.Rows (shrunk as they come), so only two rows of macroblocks are ever in memory.

-}

import Bitwise
import ByteWords
import FlatArray exposing (FlatArray)
import Image


{-| The most pixels a picture can have: as for a JPEG, it is shrunk as it comes.
-}
maxPixels : Int
maxPixels =
    64000000


{-| The width and height of the picture that starts at this byte of the file's words, if one does
(section 9.1).
-}
size : FlatArray Int -> Int -> Maybe { width : Int, height : Int }
size words at =
    let
        byte : Int -> Int
        byte i =
            ByteWords.byteAt (at + i) words
    in
    if Bitwise.and 1 (byte 0) == 0 && byte 3 == 0x9D && byte 4 == 1 && byte 5 == 0x2A then
        Just
            { width = Bitwise.and 0x3FFF (byte 6 + 256 * byte 7)
            , height = Bitwise.and 0x3FFF (byte 8 + 256 * byte 9)
            }

    else
        Nothing


{-| The picture in the `length` bytes from `at` of the file's words (ByteWords.elm), shrunk to at
most `limit` pixels across and down (Image.rows). `alpha` is how solid its pixels are, a row at a
time, or no rows for a picture that is solid all over.
-}
decode : Int -> List (FlatArray Int) -> FlatArray Int -> Int -> Int -> Result String Image.Pixels
decode limit alpha words at length =
    case size words at of
        Just picture ->
            let
                tag : Int
                tag =
                    ByteWords.byteAt at words
                        + 256
                        * ByteWords.byteAt (at + 1) words
                        + 65536
                        * ByteWords.byteAt (at + 2) words

                firstLength : Int
                firstLength =
                    Bitwise.shiftRightBy 5 tag
            in
            if picture.width == 0 || picture.height == 0 then
                Err "broken WebP"

            else if picture.width * picture.height > maxPixels then
                Err "WebP too big"

            else if 10 + firstLength > length then
                Err "WebP cut short"

            else
                let
                    ( frame, modes ) =
                        readHeader
                            (FlatArray.map swapBytes words)
                            words
                            picture
                            (at + 10)
                            (at + 10 + firstLength)
                            (at + length)
                in
                Image.toPixels
                    (rowsFrom frame
                        0
                        modes
                        frame.partitions
                        FlatArray.empty
                        FlatArray.empty
                        { above = Nothing, alpha = alpha, rows = Image.rows limit picture.width picture.height }
                    )
                    |> Ok

        Nothing ->
            Err "broken WebP"



-- THE ARITHMETIC DECODER
--
-- Everything is read as yes or no with a known probability (section 7). Where reading has got to
-- is one Int, so nothing is allocated for a bit: from the lowest bit up, the bit read last (1),
-- the value (8 bits), the range (8 bits) and the place in the file of the next bit.


type alias Position =
    Int


{-| At the start of the data at this byte.
-}
startAt : FlatArray Int -> Int -> Position
startAt bits at =
    (8 * at + 8) * 131072 + 255 * 512 + 2 * bitsAt bits (8 * at) 8


{-| The bit just read.
-}
lastBit : Position -> Int
lastBit =
    Bitwise.and 1


{-| Reads a bit that is 0 with the probability `probability` / 256.
-}
readBit : FlatArray Int -> Int -> Position -> Position
readBit bits probability position =
    let
        range : Int
        range =
            Bitwise.and 255 (Bitwise.shiftRightBy 9 position)

        value : Int
        value =
            Bitwise.and 255 (Bitwise.shiftRightBy 1 position)

        split : Int
        split =
            1 + Bitwise.shiftRightBy 8 ((range - 1) * probability)
    in
    if value >= split then
        renormalize bits (range - split) (value - split) (position // 131072) 1

    else
        renormalize bits split value (position // 131072) 0


{-| Doubles the range until it is at least 128 again, with as many bits more of the value.
-}
renormalize : FlatArray Int -> Int -> Int -> Int -> Int -> Position
renormalize bits range value next bit =
    if range >= 128 then
        next * 131072 + range * 512 + value * 2 + bit

    else
        let
            shift : Int
            shift =
                if range >= 64 then
                    1

                else if range >= 32 then
                    2

                else if range >= 16 then
                    3

                else if range >= 8 then
                    4

                else if range >= 4 then
                    5

                else if range >= 2 then
                    6

                else
                    7
        in
        (next + shift)
            * 131072
            + Bitwise.shiftLeftBy (shift + 9) range
            + 2
            * (Bitwise.shiftLeftBy shift value + bitsAt bits next shift)
            + bit


{-| `n` bits (at most 8) of the file from this one on, the first the highest; zeros past its end.
-}
bitsAt : FlatArray Int -> Int -> Int -> Int
bitsAt bits at n =
    let
        index : Int
        index =
            Bitwise.shiftRightBy 5 at

        left : Int
        left =
            32 - Bitwise.and 31 at - n

        mask : Int
        mask =
            Bitwise.shiftLeftBy n 1 - 1
    in
    if left >= 0 then
        Bitwise.and mask (Bitwise.shiftRightZfBy left (get index bits))

    else
        Bitwise.and mask
            (Bitwise.shiftLeftBy -left (Bitwise.and 255 (get index bits))
                + Bitwise.shiftRightZfBy (32 + left) (get (index + 1) bits)
            )


{-| A word of ByteWords.elm with its first byte the highest, as the decoder reads them.
-}
swapBytes : Int -> Int
swapBytes word =
    pixels (byteOf 0 word) (byteOf 8 word) (byteOf 16 word) (byteOf 24 word)


get : Int -> FlatArray Int -> Int
get i array =
    FlatArray.get i array |> Maybe.withDefault 0



-- THE HEADER


{-| What the header says. `probabilities` has the 11 of each kind of block, place in the block (17
of them, for the one after the last) and context.
-}
type alias Frame =
    { width : Int
    , height : Int
    , across : Int
    , down : Int
    , bits : FlatArray Int
    , segmented : Maybe (List Int)
    , steps : FlatArray Steps
    , strengths : FlatArray Strength
    , probabilities : FlatArray Int
    , skipProbability : Maybe Int
    , partitions : FlatArray Position
    }


{-| What the coefficients are multiplied by: those of the 4 x 4 blocks, of the block that holds
their averages, and of the colours; the first of the block and the others.
-}
type alias Steps =
    { lumaDc : Int
    , lumaAc : Int
    , averageDc : Int
    , averageAc : Int
    , colorDc : Int
    , colorAc : Int
    }


{-| A value read from the header, and where the next one is.
-}
type alias Read a =
    ( a, Position )


readNumber : FlatArray Int -> Int -> Position -> Read Int
readNumber bits count position =
    readNumberFrom bits count 0 position


readNumberFrom : FlatArray Int -> Int -> Int -> Position -> Read Int
readNumberFrom bits count number position =
    if count <= 0 then
        ( number, position )

    else
        let
            next : Position
            next =
                readBit bits 128 position
        in
        readNumberFrom bits (count - 1) (2 * number + lastBit next) next


{-| A number and its sign, which is there only after a 1.
-}
readOptional : FlatArray Int -> Int -> Position -> Read Int
readOptional bits count position =
    let
        ( isThere, afterFlag ) =
            readNumber bits 1 position
    in
    if isThere == 1 then
        let
            ( number, afterNumber ) =
                readNumber bits count afterFlag

            ( negative, afterSign ) =
                readNumber bits 1 afterNumber
        in
        ( if negative == 1 then
            -number

          else
            number
        , afterSign
        )

    else
        ( 0, afterFlag )


{-| `count` things read one after another.
-}
readMany : Int -> (Position -> Read a) -> Position -> Read (List a)
readMany count readOne position =
    List.foldl
        (\_ ( done, at ) ->
            let
                ( one, next ) =
                    readOne at
            in
            ( one :: done, next )
        )
        ( [], position )
        (List.range 1 count)
        |> Tuple.mapFirst List.reverse


{-| Sections 9.2 to 9.11. `words` are the file's words and `bits` the same with their bytes
swapped. The first part starts at the byte `start` and ends at `firstEnd`, and the others go on
from there to `end`. Gives the frame and where the macroblocks' modes start.
-}
readHeader : FlatArray Int -> FlatArray Int -> { width : Int, height : Int } -> Int -> Int -> Int -> ( Frame, Position )
readHeader bits words picture start firstEnd end =
    let
        number : Int -> Position -> Read Int
        number =
            readNumber bits

        optional : Int -> Position -> Read Int
        optional =
            readOptional bits

        -- The colour space and whether pixels need clamping (they always are here).
        ( _, afterColors ) =
            number 2 (startAt bits start)

        ( segments, afterSegments ) =
            readSegments bits afterColors

        ( simple, afterSimple ) =
            number 1 afterSegments

        ( level, afterLevel ) =
            number 6 afterSimple

        ( sharpness, afterSharpness ) =
            number 3 afterLevel

        ( hasAdjustments, afterHasAdjustments ) =
            number 1 afterSharpness

        ( givesAdjustments, afterGivesAdjustments ) =
            if hasAdjustments == 1 then
                number 1 afterHasAdjustments

            else
                ( 0, afterHasAdjustments )

        ( adjustments, afterAdjustments ) =
            if givesAdjustments == 1 then
                readMany 8 (optional 6) afterGivesAdjustments

            else
                ( [], afterGivesAdjustments )

        ( partitionBits, afterPartitions ) =
            number 2 afterAdjustments

        ( baseIndex, afterBase ) =
            number 7 afterPartitions

        ( indexChanges, afterIndexChanges ) =
            readMany 5 (optional 4) afterBase

        -- Whether the probabilities are kept for the next frame: there is none.
        ( _, afterKeep ) =
            number 1 afterIndexChanges

        ( probabilities, afterProbabilities ) =
            readProbabilities bits afterKeep

        ( canSkip, afterCanSkip ) =
            number 1 afterProbabilities

        ( skipProbability, afterSkipProbability ) =
            if canSkip == 1 then
                number 8 afterCanSkip |> Tuple.mapFirst Just

            else
                ( Nothing, afterCanSkip )

        segmentIndexes : List Int
        segmentIndexes =
            forSegments baseIndex (Maybe.map (\s -> ( s.absolute, s.quantizers )) segments)

        segmentLevels : List Int
        segmentLevels =
            if level == 0 then
                -- The whole picture's level turns the filter off, whatever the segments say.
                [ 0, 0, 0, 0 ]

            else
                forSegments level (Maybe.map (\s -> ( s.absolute, s.levels )) segments)

        -- The changes for a picture that isn't predicted from another, and for its macroblocks
        -- predicted 4 x 4 pixels at a time.
        ( wholeChange, smallChange ) =
            case adjustments of
                key :: _ :: _ :: _ :: small :: _ ->
                    ( key, small )

                _ ->
                    ( 0, 0 )

        strengthsOf : Int -> List Strength
        strengthsOf segmentLevel =
            if level == 0 then
                [ noStrength, noStrength ]

            else
                [ strength (simple == 1) sharpness (segmentLevel + wholeChange)
                , strength (simple == 1) sharpness (segmentLevel + wholeChange + smallChange)
                ]
    in
    ( { width = picture.width
      , height = picture.height
      , across = (picture.width + 15) // 16
      , down = (picture.height + 15) // 16
      , bits = bits
      , segmented = Maybe.andThen .map segments
      , steps = FlatArray.fromList (List.map (stepsOf indexChanges) segmentIndexes)
      , strengths = FlatArray.fromList (List.concatMap strengthsOf segmentLevels)
      , probabilities = probabilities
      , skipProbability = skipProbability
      , partitions = partitionStarts bits words (2 ^ partitionBits) firstEnd end
      }
    , afterSkipProbability
    )


{-| The picture can have up to four kinds of macroblocks with their own quantizer index and filter
level: `map` is the probabilities of the bits that say which kind each one is.
-}
type alias Segments =
    { map : Maybe (List Int)
    , absolute : Bool
    , quantizers : List Int
    , levels : List Int
    }


readSegments : FlatArray Int -> Position -> Read (Maybe Segments)
readSegments bits position =
    let
        ( enabled, afterEnabled ) =
            readNumber bits 1 position
    in
    if enabled == 0 then
        ( Nothing, afterEnabled )

    else
        let
            ( hasMap, afterHasMap ) =
                readNumber bits 1 afterEnabled

            ( hasData, afterHasData ) =
                readNumber bits 1 afterHasMap

            ( data, afterData ) =
                if hasData == 1 then
                    let
                        ( absolute, afterAbsolute ) =
                            readNumber bits 1 afterHasData

                        ( quantizers, afterQuantizers ) =
                            readMany 4 (readOptional bits 7) afterAbsolute

                        ( levels, afterLevels ) =
                            readMany 4 (readOptional bits 6) afterQuantizers
                    in
                    ( { absolute = absolute == 1, quantizers = quantizers, levels = levels }, afterLevels )

                else
                    ( { absolute = True, quantizers = [ 0, 0, 0, 0 ], levels = [ 0, 0, 0, 0 ] }, afterHasData )

            probability : Position -> Read Int
            probability at =
                let
                    ( isThere, afterFlag ) =
                        readNumber bits 1 at
                in
                if isThere == 1 then
                    readNumber bits 8 afterFlag

                else
                    ( 255, afterFlag )

            ( map, afterMap ) =
                if hasMap == 1 then
                    readMany 3 probability afterData |> Tuple.mapFirst Just

                else
                    ( Nothing, afterData )
        in
        ( Just { map = map, absolute = data.absolute, quantizers = data.quantizers, levels = data.levels }
        , afterMap
        )


{-| Each segment's value, from the whole picture's and what the segments say.
-}
forSegments : Int -> Maybe ( Bool, List Int ) -> List Int
forSegments base segments =
    case segments of
        Just ( True, values ) ->
            values

        Just ( False, values ) ->
            List.map (\value -> base + value) values

        Nothing ->
            [ base, base, base, base ]


{-| Where each of the parts with the coefficients starts (section 9.5): their lengths come first, 3
bytes each, the last one's left out.
-}
partitionStarts : FlatArray Int -> FlatArray Int -> Int -> Int -> Int -> FlatArray Position
partitionStarts bits words count at end =
    let
        byte : Int -> Int
        byte i =
            ByteWords.byteAt (at + i) words

        lengths : List Int
        lengths =
            List.map (\i -> byte (3 * i) + 256 * byte (3 * i + 1) + 65536 * byte (3 * i + 2)) (List.range 0 (count - 2))
    in
    List.foldl (\length ( next, done ) -> ( min end (next + length), startAt bits next :: done ))
        ( at + 3 * (count - 1), [] )
        (lengths ++ [ 0 ])
        |> Tuple.second
        |> List.reverse
        |> FlatArray.fromList


{-| Section 9.6.
-}
stepsOf : List Int -> Int -> Steps
stepsOf changes index =
    let
        dc : Int -> Int
        dc change =
            get (clamp 0 127 (index + change)) dcSteps

        ac : Int -> Int
        ac change =
            get (clamp 0 127 (index + change)) acSteps
    in
    case changes of
        [ lumaDc, averageDc, averageAc, colorDc, colorAc ] ->
            { lumaDc = dc lumaDc
            , lumaAc = ac 0
            , averageDc = 2 * dc averageDc
            , averageAc = max 8 (ac averageAc * 155 // 100)
            , colorDc = min 132 (dc colorDc)
            , colorAc = ac colorAc
            }

        _ ->
            { lumaDc = 0, lumaAc = 0, averageDc = 0, averageAc = 0, colorDc = 0, colorAc = 0 }


{-| The probabilities of the tokens (section 13.4), each new or the default, laid out by place in
the block instead of by band.
-}
readProbabilities : FlatArray Int -> Position -> Read (FlatArray Int)
readProbabilities bits position =
    let
        ( byBand, next ) =
            FlatArray.foldl
                (\updateProbability ( done, i, at ) ->
                    let
                        afterFlag : Position
                        afterFlag =
                            readBit bits updateProbability at
                    in
                    if lastBit afterFlag == 1 then
                        let
                            ( probability, afterNumber ) =
                                readNumber bits 8 afterFlag
                        in
                        ( probability :: done, i + 1, afterNumber )

                    else
                        ( get i defaultProbabilities :: done, i + 1, afterFlag )
                )
                ( [], 0, position )
                updateProbabilities
                |> (\( done, _, at ) -> ( FlatArray.fromList (List.reverse done), at ))
    in
    ( List.concatMap
        (\kind ->
            List.concatMap
                (\band ->
                    FlatArray.toList (FlatArray.slice ((kind * 8 + band) * 33) ((kind * 8 + band + 1) * 33) byBand)
                )
                bands
        )
        [ 0, 1, 2, 3 ]
        |> FlatArray.fromList
    , next
    )


{-| The band of each place in a block, and of the one after the last.
-}
bands : List Int
bands =
    [ 0, 1, 2, 3, 6, 4, 5, 6, 6, 6, 6, 6, 6, 6, 6, 7, 0 ]



-- PIXELS


{-| 4 x 4 pixels: four rows of four, the leftmost pixel the highest byte.
-}
type alias Block =
    { a : Int, b : Int, c : Int, d : Int }


{-| Four blocks: a row of them, or, for a colour of a macroblock, two rows of two.
-}
type alias Four =
    { a : Block, b : Block, c : Block, d : Block }


{-| The four rows of blocks of a macroblock's brightness.
-}
type alias Luma =
    { a : Four, b : Four, c : Four, d : Four }


pixels : Int -> Int -> Int -> Int -> Int
pixels a b c d =
    a * 16777216 + b * 65536 + c * 256 + d


{-| The byte `shift` bits up.
-}
byteOf : Int -> Int -> Int
byteOf shift word =
    Bitwise.and 255 (Bitwise.shiftRightZfBy shift word)


{-| Four pixels the same.
-}
same : Int -> Int
same value =
    value * 0x01010101


sameBlock : Int -> Block
sameBlock word =
    { a = word, b = word, c = word, d = word }


{-| The sum of four pixels.
-}
sum : Int -> Int
sum word =
    byteOf 24 word + byteOf 16 word + byteOf 8 word + byteOf 0 word


clampPixel : Int -> Int
clampPixel value =
    if value < 0 then
        0

    else if value > 255 then
        255

    else
        value


{-| The rightmost pixels of a block, the top one first.
-}
rightColumn : Block -> Int
rightColumn block =
    pixels (byteOf 0 block.a) (byteOf 0 block.b) (byteOf 0 block.c) (byteOf 0 block.d)


transpose : Block -> Block
transpose { a, b, c, d } =
    { a = pixels (byteOf 24 a) (byteOf 24 b) (byteOf 24 c) (byteOf 24 d)
    , b = pixels (byteOf 16 a) (byteOf 16 b) (byteOf 16 c) (byteOf 16 d)
    , c = pixels (byteOf 8 a) (byteOf 8 b) (byteOf 8 c) (byteOf 8 d)
    , d = pixels (byteOf 0 a) (byteOf 0 b) (byteOf 0 c) (byteOf 0 d)
    }


transposeRow : Four -> Four
transposeRow { a, b, c, d } =
    { a = transpose a, b = transpose b, c = transpose c, d = transpose d }


transposeLuma : Luma -> Luma
transposeLuma { a, b, c, d } =
    { a = { a = transpose a.a, b = transpose b.a, c = transpose c.a, d = transpose d.a }
    , b = { a = transpose a.b, b = transpose b.b, c = transpose c.b, d = transpose d.b }
    , c = { a = transpose a.c, b = transpose b.c, c = transpose c.c, d = transpose d.c }
    , d = { a = transpose a.d, b = transpose b.d, c = transpose c.d, d = transpose d.d }
    }


transposeColor : Four -> Four
transposeColor { a, b, c, d } =
    { a = transpose a, b = transpose c, c = transpose b, d = transpose d }



-- COEFFICIENTS


{-| A block's 16 coefficients, row by row, times their steps.
-}
type alias Coefficients =
    { a : Int
    , b : Int
    , c : Int
    , d : Int
    , e : Int
    , f : Int
    , g : Int
    , h : Int
    , i : Int
    , j : Int
    , k : Int
    , l : Int
    , m : Int
    , n : Int
    , o : Int
    , p : Int
    }


zeros : Coefficients
zeros =
    { a = 0, b = 0, c = 0, d = 0, e = 0, f = 0, g = 0, h = 0, i = 0, j = 0, k = 0, l = 0, m = 0, n = 0, o = 0, p = 0 }


{-| Sets the coefficient that comes in this place in the file (they go zigzag from the top left).
-}
set : Int -> Int -> Coefficients -> Coefficients
set place value coefficients =
    case place of
        0 ->
            { coefficients | a = value }

        1 ->
            { coefficients | b = value }

        2 ->
            { coefficients | e = value }

        3 ->
            { coefficients | i = value }

        4 ->
            { coefficients | f = value }

        5 ->
            { coefficients | c = value }

        6 ->
            { coefficients | d = value }

        7 ->
            { coefficients | g = value }

        8 ->
            { coefficients | j = value }

        9 ->
            { coefficients | m = value }

        10 ->
            { coefficients | n = value }

        11 ->
            { coefficients | k = value }

        12 ->
            { coefficients | h = value }

        13 ->
            { coefficients | l = value }

        14 ->
            { coefficients | o = value }

        _ ->
            { coefficients | p = value }


{-| `end` is the place after the last coefficient that was read.
-}
type alias Tokens =
    { next : Position, end : Int, coefficients : Coefficients }


{-| Which of the four sets of probabilities a block uses.
-}
type alias Kind =
    Int


{-| The probabilities of a 4 x 4 block without its average, which is in another block.
-}
lumaWithoutAverage : Kind
lumaWithoutAverage =
    0


averages : Kind
averages =
    1


color : Kind
color =
    2


lumaWithAverage : Kind
lumaWithAverage =
    3


{-| Reads a block's coefficients from `place` on (section 13). `context` is how many of the blocks
above and to the left had any.
-}
readTokens : Frame -> Kind -> Int -> Int -> Int -> Int -> Position -> Tokens
readTokens frame kind dcStep acStep place context position =
    tokensFrom frame.bits frame.probabilities (kind * 561) dcStep acStep place context False position zeros


tokensFrom :
    FlatArray Int
    -> FlatArray Int
    -> Int
    -> Int
    -> Int
    -> Int
    -> Int
    -> Bool
    -> Position
    -> Coefficients
    -> Tokens
tokensFrom bits probabilities base dcStep acStep place context afterZero position coefficients =
    if place >= 16 then
        { next = position, end = 16, coefficients = coefficients }

    else
        let
            at : Int
            at =
                base + place * 33 + context * 11

            -- After a zero there is always another coefficient.
            afterMore : Position
            afterMore =
                if afterZero then
                    position

                else
                    readBit bits (get at probabilities) position
        in
        if not afterZero && lastBit afterMore == 0 then
            { next = afterMore, end = place, coefficients = coefficients }

        else
            let
                afterNonzero : Position
                afterNonzero =
                    readBit bits (get (at + 1) probabilities) afterMore
            in
            if lastBit afterNonzero == 0 then
                tokensFrom bits probabilities base dcStep acStep (place + 1) 0 True afterNonzero coefficients

            else
                let
                    afterLarge : Position
                    afterLarge =
                        readBit bits (get (at + 2) probabilities) afterNonzero

                    step : Int
                    step =
                        if place == 0 then
                            dcStep

                        else
                            acStep
                in
                if lastBit afterLarge == 0 then
                    let
                        afterSign : Position
                        afterSign =
                            readBit bits 128 afterLarge
                    in
                    tokensFrom
                        bits
                        probabilities
                        base
                        dcStep
                        acStep
                        (place + 1)
                        1
                        False
                        afterSign
                        (set place (signed afterSign step) coefficients)

                else
                    let
                        ( value, afterValue ) =
                            largeValue bits probabilities at afterLarge

                        afterSign : Position
                        afterSign =
                            readBit bits 128 afterValue
                    in
                    tokensFrom
                        bits
                        probabilities
                        base
                        dcStep
                        acStep
                        (place + 1)
                        2
                        False
                        afterSign
                        (set place (signed afterSign (value * step)) coefficients)


signed : Position -> Int -> Int
signed afterSign value =
    if lastBit afterSign == 1 then
        -value

    else
        value


{-| A coefficient of at least 2.
-}
largeValue : FlatArray Int -> FlatArray Int -> Int -> Position -> Read Int
largeValue bits probabilities at position =
    let
        read : Int -> Position -> Position
        read i =
            readBit bits (get (at + i) probabilities)

        overFour : Position
        overFour =
            read 3 position
    in
    if lastBit overFour == 0 then
        let
            overTwo : Position
            overTwo =
                read 4 overFour
        in
        if lastBit overTwo == 0 then
            ( 2, overTwo )

        else
            let
                isFour : Position
                isFour =
                    read 5 overTwo
            in
            ( 3 + lastBit isFour, isFour )

    else
        let
            overTen : Position
            overTen =
                read 6 overFour
        in
        if lastBit overTen == 0 then
            let
                overSix : Position
                overSix =
                    read 7 overTen
            in
            if lastBit overSix == 0 then
                extraBits bits [ 159 ] 0 overSix |> Tuple.mapFirst (\extra -> 5 + extra)

            else
                extraBits bits [ 165, 145 ] 0 overSix |> Tuple.mapFirst (\extra -> 7 + extra)

        else
            let
                high : Position
                high =
                    read 8 overTen

                low : Position
                low =
                    read (9 + lastBit high) high
            in
            case 2 * lastBit high + lastBit low of
                0 ->
                    extraBits bits [ 173, 148, 140 ] 0 low |> Tuple.mapFirst (\extra -> 11 + extra)

                1 ->
                    extraBits bits [ 176, 155, 140, 135 ] 0 low |> Tuple.mapFirst (\extra -> 19 + extra)

                2 ->
                    extraBits bits [ 180, 157, 141, 134, 130 ] 0 low |> Tuple.mapFirst (\extra -> 35 + extra)

                _ ->
                    extraBits bits [ 254, 254, 243, 230, 196, 177, 153, 140, 133, 130, 129 ] 0 low
                        |> Tuple.mapFirst (\extra -> 67 + extra)


{-| A number whose bits have these probabilities.
-}
extraBits : FlatArray Int -> List Int -> Int -> Position -> Read Int
extraBits bits probabilities number position =
    case probabilities of
        probability :: rest ->
            let
                next : Position
                next =
                    readBit bits probability position
            in
            extraBits bits rest (2 * number + lastBit next) next

        [] ->
            ( number, position )



-- TRANSFORMS


{-| What is added to a predicted block: nothing, the same everywhere (only the first coefficient
isn't 0), or the inverse cosine transform of the coefficients.
-}
type Residual
    = NoChange
    | Flat Int
    | Full Coefficients


{-| The residual of what `readTokens` read.
-}
residualOf : Tokens -> Residual
residualOf tokens =
    if tokens.end > 1 then
        Full tokens.coefficients

    else
        flat tokens.coefficients.a


flat : Int -> Residual
flat average =
    if average == 0 then
        NoChange

    else
        Flat average


isChange : Residual -> Bool
isChange residual =
    case residual of
        NoChange ->
            False

        Flat _ ->
            True

        Full _ ->
            True


add : Residual -> Block -> Block
add residual block =
    case residual of
        NoChange ->
            block

        Flat average ->
            let
                change : Int
                change =
                    Bitwise.shiftRightBy 3 (average + 4)
            in
            { a = addToRow block.a change change change change
            , b = addToRow block.b change change change change
            , c = addToRow block.c change change change change
            , d = addToRow block.d change change change change
            }

        Full coefficients ->
            addTransform coefficients block


addToRow : Int -> Int -> Int -> Int -> Int -> Int
addToRow row a b c d =
    pixels
        (clampPixel (byteOf 24 row + a))
        (clampPixel (byteOf 16 row + b))
        (clampPixel (byteOf 8 row + c))
        (clampPixel (byteOf 0 row + d))


{-| `value` times the square root of 2 times the cosine of an eighth turn's half (section 14.3).
-}
timesCosine : Int -> Int
timesCosine value =
    value + Bitwise.shiftRightBy 16 (value * 20091)


{-| The same with the sine.
-}
timesSine : Int -> Int
timesSine value =
    Bitwise.shiftRightBy 16 (value * 35468)


{-| Four numbers.
-}
type alias Line =
    { a : Int, b : Int, c : Int, d : Int }


{-| The four-point inverse transform.
-}
transformLine : Int -> Int -> Int -> Int -> Line
transformLine first second third fourth =
    let
        plus : Int
        plus =
            first + third

        minus : Int
        minus =
            first - third

        inner : Int
        inner =
            timesSine second - timesCosine fourth

        outer : Int
        outer =
            timesCosine second + timesSine fourth
    in
    { a = plus + outer, b = minus + inner, c = minus - inner, d = plus - outer }


addTransform : Coefficients -> Block -> Block
addTransform coefficients block =
    let
        left : Line
        left =
            transformLine coefficients.a coefficients.e coefficients.i coefficients.m

        leftMiddle : Line
        leftMiddle =
            transformLine coefficients.b coefficients.f coefficients.j coefficients.n

        rightMiddle : Line
        rightMiddle =
            transformLine coefficients.c coefficients.g coefficients.k coefficients.o

        right : Line
        right =
            transformLine coefficients.d coefficients.h coefficients.l coefficients.p
    in
    { a = addLine block.a (transformLine (left.a + 4) leftMiddle.a rightMiddle.a right.a)
    , b = addLine block.b (transformLine (left.b + 4) leftMiddle.b rightMiddle.b right.b)
    , c = addLine block.c (transformLine (left.c + 4) leftMiddle.c rightMiddle.c right.c)
    , d = addLine block.d (transformLine (left.d + 4) leftMiddle.d rightMiddle.d right.d)
    }


addLine : Int -> Line -> Int
addLine row line =
    addToRow row
        (Bitwise.shiftRightBy 3 line.a)
        (Bitwise.shiftRightBy 3 line.b)
        (Bitwise.shiftRightBy 3 line.c)
        (Bitwise.shiftRightBy 3 line.d)


{-| The averages of a macroblock's 16 blocks, from their own transform (section 14.3, the inverse
Walsh-Hadamard transform).
-}
averagesOf : Coefficients -> Coefficients
averagesOf coefficients =
    let
        left : Line
        left =
            hadamardLine coefficients.a coefficients.e coefficients.i coefficients.m

        leftMiddle : Line
        leftMiddle =
            hadamardLine coefficients.b coefficients.f coefficients.j coefficients.n

        rightMiddle : Line
        rightMiddle =
            hadamardLine coefficients.c coefficients.g coefficients.k coefficients.o

        right : Line
        right =
            hadamardLine coefficients.d coefficients.h coefficients.l coefficients.p

        first : Line
        first =
            hadamardLine (left.a + 3) leftMiddle.a rightMiddle.a right.a

        second : Line
        second =
            hadamardLine (left.b + 3) leftMiddle.b rightMiddle.b right.b

        third : Line
        third =
            hadamardLine (left.c + 3) leftMiddle.c rightMiddle.c right.c

        fourth : Line
        fourth =
            hadamardLine (left.d + 3) leftMiddle.d rightMiddle.d right.d
    in
    { a = Bitwise.shiftRightBy 3 first.a
    , b = Bitwise.shiftRightBy 3 first.b
    , c = Bitwise.shiftRightBy 3 first.c
    , d = Bitwise.shiftRightBy 3 first.d
    , e = Bitwise.shiftRightBy 3 second.a
    , f = Bitwise.shiftRightBy 3 second.b
    , g = Bitwise.shiftRightBy 3 second.c
    , h = Bitwise.shiftRightBy 3 second.d
    , i = Bitwise.shiftRightBy 3 third.a
    , j = Bitwise.shiftRightBy 3 third.b
    , k = Bitwise.shiftRightBy 3 third.c
    , l = Bitwise.shiftRightBy 3 third.d
    , m = Bitwise.shiftRightBy 3 fourth.a
    , n = Bitwise.shiftRightBy 3 fourth.b
    , o = Bitwise.shiftRightBy 3 fourth.c
    , p = Bitwise.shiftRightBy 3 fourth.d
    }


hadamardLine : Int -> Int -> Int -> Int -> Line
hadamardLine first second third fourth =
    { a = first + fourth + second + third
    , b = first - fourth + second - third
    , c = first + fourth - second - third
    , d = first - fourth - second + third
    }



-- PREDICTION


{-| How a macroblock's brightness, or its colours, are predicted (section 12.2): from the average of
the pixels around it, those above, those to the left, or both and the corner between them.
-}
type Mode
    = Average
    | Vertical
    | Horizontal
    | TrueMotion


{-| A block of a macroblock predicted whole. `average` is the average as four pixels, `above` and
`left` the pixels above and to the left of the macroblock in the block's column and row, and
`corner` the one above and to the left of the macroblock.
-}
predictWhole : Mode -> Int -> Int -> Int -> Int -> Block
predictWhole mode average above left corner =
    case mode of
        Average ->
            sameBlock average

        Vertical ->
            sameBlock above

        Horizontal ->
            { a = same (byteOf 24 left), b = same (byteOf 16 left), c = same (byteOf 8 left), d = same (byteOf 0 left) }

        TrueMotion ->
            trueMotion above left corner


trueMotion : Int -> Int -> Int -> Block
trueMotion above left corner =
    let
        row : Int -> Int
        row leftPixel =
            addToRow above (leftPixel - corner) (leftPixel - corner) (leftPixel - corner) (leftPixel - corner)
    in
    { a = row (byteOf 24 left), b = row (byteOf 16 left), c = row (byteOf 8 left), d = row (byteOf 0 left) }


{-| The average of the pixels around a macroblock (`above` and `left` are their sums, of `count`
pixels each), or of the ones that are inside the picture.
-}
averageAround : Bool -> Bool -> Int -> Int -> Int -> Int
averageAround hasAbove hasLeft count above left =
    same
        (if hasAbove && hasLeft then
            (above + left + count) // (2 * count)

         else if hasAbove then
            (above + count // 2) // count

         else if hasLeft then
            (left + count // 2) // count

         else
            128
        )


{-| A 4 x 4 block predicted by itself (section 12.3), from the four pixels above it, the four after
those, the four to its left and the one in the corner. The modes are numbered as in the RFC.
-}
predictSmall : Int -> Int -> Int -> Int -> Int -> Block
predictSmall mode above aboveRight left corner =
    let
        -- The pixels around the block, named as in the RFC: from the bottom left up and then right.
        l : Int
        l =
            byteOf 0 left

        k : Int
        k =
            byteOf 8 left

        j : Int
        j =
            byteOf 16 left

        i : Int
        i =
            byteOf 24 left

        a : Int
        a =
            byteOf 24 above

        b : Int
        b =
            byteOf 16 above

        c : Int
        c =
            byteOf 8 above

        d : Int
        d =
            byteOf 0 above

        e : Int
        e =
            byteOf 24 aboveRight
    in
    case mode of
        0 ->
            sameBlock (same (Bitwise.shiftRightBy 3 (sum above + sum left + 4)))

        1 ->
            trueMotion above left corner

        2 ->
            sameBlock (pixels (smooth corner a b) (smooth a b c) (smooth b c d) (smooth c d e))

        3 ->
            { a = same (smooth corner i j)
            , b = same (smooth i j k)
            , c = same (smooth j k l)
            , d = same (smooth k l l)
            }

        4 ->
            let
                first : Int
                first =
                    smooth j k l

                second : Int
                second =
                    smooth i j k

                third : Int
                third =
                    smooth corner i j

                middle : Int
                middle =
                    smooth a corner i

                fifth : Int
                fifth =
                    smooth b a corner

                sixth : Int
                sixth =
                    smooth c b a
            in
            { a = pixels middle fifth sixth (smooth d c b)
            , b = pixels third middle fifth sixth
            , c = pixels second third middle fifth
            , d = pixels first second third middle
            }

        5 ->
            let
                first : Int
                first =
                    between corner a

                second : Int
                second =
                    between a b

                third : Int
                third =
                    between b c

                fourth : Int
                fourth =
                    smooth i corner a

                fifth : Int
                fifth =
                    smooth corner a b

                sixth : Int
                sixth =
                    smooth a b c
            in
            { a = pixels first second third (between c d)
            , b = pixels fourth fifth sixth (smooth b c d)
            , c = pixels (smooth j i corner) first second third
            , d = pixels (smooth k j i) fourth fifth sixth
            }

        6 ->
            let
                f : Int
                f =
                    byteOf 16 aboveRight

                g : Int
                g =
                    byteOf 8 aboveRight

                h : Int
                h =
                    byteOf 0 aboveRight

                second : Int
                second =
                    smooth b c d

                third : Int
                third =
                    smooth c d e

                middle : Int
                middle =
                    smooth d e f

                fifth : Int
                fifth =
                    smooth e f g

                sixth : Int
                sixth =
                    smooth f g h
            in
            { a = pixels (smooth a b c) second third middle
            , b = pixels second third middle fifth
            , c = pixels third middle fifth sixth
            , d = pixels middle fifth sixth (smooth g h h)
            }

        7 ->
            let
                f : Int
                f =
                    byteOf 16 aboveRight

                g : Int
                g =
                    byteOf 8 aboveRight

                h : Int
                h =
                    byteOf 0 aboveRight

                second : Int
                second =
                    between b c

                third : Int
                third =
                    between c d

                fourth : Int
                fourth =
                    between d e

                fifth : Int
                fifth =
                    smooth b c d

                sixth : Int
                sixth =
                    smooth c d e

                seventh : Int
                seventh =
                    smooth d e f
            in
            { a = pixels (between a b) second third fourth
            , b = pixels (smooth a b c) fifth sixth seventh
            , c = pixels second third fourth (smooth e f g)
            , d = pixels fifth sixth seventh (smooth f g h)
            }

        8 ->
            let
                first : Int
                first =
                    between i corner

                second : Int
                second =
                    smooth i corner a

                third : Int
                third =
                    between j i

                fourth : Int
                fourth =
                    smooth j i corner

                fifth : Int
                fifth =
                    between k j

                sixth : Int
                sixth =
                    smooth k j i
            in
            { a = pixels first second (smooth corner a b) (smooth a b c)
            , b = pixels third fourth first second
            , c = pixels fifth sixth third fourth
            , d = pixels (between l k) (smooth l k j) fifth sixth
            }

        _ ->
            let
                first : Int
                first =
                    between j k

                second : Int
                second =
                    smooth j k l

                third : Int
                third =
                    between k l

                fourth : Int
                fourth =
                    smooth k l l
            in
            { a = pixels (between i j) (smooth i j k) first second
            , b = pixels first second third fourth
            , c = pixels third fourth l l
            , d = same l
            }


{-| The average of three pixels, the middle one counted twice.
-}
smooth : Int -> Int -> Int -> Int
smooth a b c =
    Bitwise.shiftRightBy 2 (a + 2 * b + c + 2)


between : Int -> Int -> Int
between a b =
    Bitwise.shiftRightBy 1 (a + b + 1)



-- MACROBLOCKS


{-| 16 x 16 pixels: the brightness of each, and the two colours at half the size.
-}
type alias Planes =
    { luma : Luma, u : Four, v : Four }


{-| A macroblock as it was read, before its edges are smoothed: the ones after it are predicted
from these pixels. The rest is what reading those needs to know: the modes of the blocks at its
bottom and right (4 bits each, the leftmost and the top one the lowest), and whether they had any
coefficients (a bit each: 4 of brightness, 2 and 2 of colour, and the averages).
-}
type alias Macroblock =
    { planes : Planes
    , strength : Strength
    , bottomModes : Int
    , rightModes : Int
    , bottomFilled : Int
    , rightFilled : Int
    }


{-| How a macroblock's brightness is predicted: whole, or each of its blocks by itself, with the
modes of each row of them (4 bits each, the leftmost the lowest).
-}
type LumaMode
    = Whole Mode
    | Small Int Int Int Int


{-| What the first part of the file says about a macroblock.
-}
type alias Header =
    { segment : Int
    , skipped : Bool
    , luma : LumaMode
    , colors : Mode
    , next : Position
    }


{-| Section 11. `above` and `left` are the modes of the blocks next to it.
-}
readMacroblockHeader : Frame -> Int -> Int -> Position -> Header
readMacroblockHeader frame above left position =
    let
        bits : FlatArray Int
        bits =
            frame.bits

        ( segment, afterSegment ) =
            case frame.segmented of
                Just [ whichHalf, inFirst, inSecond ] ->
                    let
                        half : Position
                        half =
                            readBit bits whichHalf position
                    in
                    if lastBit half == 0 then
                        let
                            next : Position
                            next =
                                readBit bits inFirst half
                        in
                        ( lastBit next, next )

                    else
                        let
                            next : Position
                            next =
                                readBit bits inSecond half
                        in
                        ( 2 + lastBit next, next )

                _ ->
                    ( 0, position )

        ( skipped, afterSkipped ) =
            case frame.skipProbability of
                Just probability ->
                    let
                        next : Position
                        next =
                            readBit bits probability afterSegment
                    in
                    ( lastBit next == 1, next )

                Nothing ->
                    ( False, afterSegment )

        isWhole : Position
        isWhole =
            readBit bits 145 afterSkipped

        ( luma, afterLuma ) =
            if lastBit isWhole == 1 then
                let
                    first : Position
                    first =
                        readBit bits 156 isWhole

                    second : Position
                    second =
                        readBit bits
                            (if lastBit first == 1 then
                                128

                             else
                                163
                            )
                            first
                in
                ( Whole
                    (if lastBit first == 1 then
                        if lastBit second == 1 then
                            TrueMotion

                        else
                            Horizontal

                     else if lastBit second == 1 then
                        Vertical

                     else
                        Average
                    )
                , second
                )

            else
                let
                    ( firstRow, afterFirst ) =
                        readModes bits above (Bitwise.and 15 left) 0 0 isWhole

                    ( secondRow, afterSecond ) =
                        readModes bits firstRow (Bitwise.and 15 (Bitwise.shiftRightBy 4 left)) 0 0 afterFirst

                    ( thirdRow, afterThird ) =
                        readModes bits secondRow (Bitwise.and 15 (Bitwise.shiftRightBy 8 left)) 0 0 afterSecond

                    ( fourthRow, afterFourth ) =
                        readModes bits thirdRow (Bitwise.shiftRightBy 12 left) 0 0 afterThird
                in
                ( Small firstRow secondRow thirdRow fourthRow, afterFourth )

        notAverage : Position
        notAverage =
            readBit bits 142 afterLuma

        ( colors, afterColors ) =
            if lastBit notAverage == 0 then
                ( Average, notAverage )

            else
                let
                    notVertical : Position
                    notVertical =
                        readBit bits 114 notAverage
                in
                if lastBit notVertical == 0 then
                    ( Vertical, notVertical )

                else
                    let
                        isTrueMotion : Position
                        isTrueMotion =
                            readBit bits 183 notVertical
                    in
                    ( if lastBit isTrueMotion == 1 then
                        TrueMotion

                      else
                        Horizontal
                    , isTrueMotion
                    )
    in
    { segment = segment, skipped = skipped, luma = luma, colors = colors, next = afterColors }


{-| The modes of a row of 4 x 4 blocks, from the ones above and the one to the left.
-}
readModes : FlatArray Int -> Int -> Int -> Int -> Int -> Position -> Read Int
readModes bits above left column done position =
    if column >= 4 then
        ( done, position )

    else
        let
            base : Int
            base =
                Bitwise.and 15 (Bitwise.shiftRightBy (4 * column) above) * 90 + left * 9

            ( mode, next ) =
                readMode bits base 0 position
        in
        readModes bits above mode (column + 1) (done + Bitwise.shiftLeftBy (4 * column) mode) next


{-| Goes down the tree of modes (section 11.2) from the `node`th probability.
-}
readMode : FlatArray Int -> Int -> Int -> Position -> Read Int
readMode bits base node position =
    let
        next : Position
        next =
            readBit bits (get (base + node) modeProbabilities) position

        ( whenNot, whenSo ) =
            case node of
                0 ->
                    ( 0, -1 )

                1 ->
                    ( 1, -2 )

                2 ->
                    ( 2, -3 )

                3 ->
                    ( -4, -6 )

                4 ->
                    ( 3, -5 )

                5 ->
                    ( 4, 5 )

                6 ->
                    ( 6, -7 )

                7 ->
                    ( 7, -8 )

                _ ->
                    ( 8, 9 )

        chosen : Int
        chosen =
            if lastBit next == 1 then
                whenSo

            else
                whenNot
    in
    if chosen >= 0 || -chosen <= node || node > 8 then
        ( chosen, next )

    else
        readMode bits base -chosen next


{-| The mode of 4 x 4 blocks that a whole macroblock's mode counts as, for the ones next to it, four
times.
-}
asSmallModes : Mode -> Int
asSmallModes mode =
    case mode of
        Average ->
            0

        TrueMotion ->
            0x1111

        Vertical ->
            0x2222

        Horizontal ->
            0x3333


{-| What the blocks of a macroblock have in common while they are read.
-}
type alias Reading =
    { frame : Frame
    , skipped : Bool
    , steps : Steps

    -- The averages of the blocks of brightness, if they have a block of their own.
    , averages : Maybe Coefficients
    }


{-| A block's residual, and 1 if it had coefficients (0 if not; its average doesn't count when that
is in another block).
-}
type alias ReadBlock =
    { residual : Residual, filled : Int, next : Position }


readLumaBlock : Reading -> Int -> Int -> Position -> ReadBlock
readLumaBlock reading average context position =
    if reading.skipped then
        { residual = NoChange, filled = 0, next = position }

    else
        case reading.averages of
            Just _ ->
                let
                    tokens : Tokens
                    tokens =
                        readTokens reading.frame lumaWithoutAverage 0 reading.steps.lumaAc 1 context position

                    coefficients : Coefficients
                    coefficients =
                        tokens.coefficients
                in
                if tokens.end > 1 then
                    { residual = Full { coefficients | a = average }, filled = 1, next = tokens.next }

                else
                    { residual = flat average, filled = 0, next = tokens.next }

            Nothing ->
                let
                    tokens : Tokens
                    tokens =
                        readTokens
                            reading.frame
                            lumaWithAverage
                            reading.steps.lumaDc
                            reading.steps.lumaAc
                            0
                            context
                            position
                in
                { residual = residualOf tokens, filled = min 1 tokens.end, next = tokens.next }


readColorBlock : Reading -> Int -> Position -> ReadBlock
readColorBlock reading context position =
    if reading.skipped then
        { residual = NoChange, filled = 0, next = position }

    else
        let
            tokens : Tokens
            tokens =
                readTokens reading.frame color reading.steps.colorDc reading.steps.colorAc 0 context position
        in
        { residual = residualOf tokens, filled = min 1 tokens.end, next = tokens.next }


{-| A row of blocks, whether each had coefficients (the leftmost the lowest bit), and whether the
last one did. `changed` is whether anything was added to the prediction.
-}
type alias ReadRow =
    { row : Four, filled : Int, lastFilled : Int, changed : Bool, next : Position }


{-| Four pixels of each of the four blocks above, and of the one after them.
-}
type alias Above =
    { a : Int, b : Int, c : Int, d : Int, after : Int }


{-| A row of blocks of brightness. `predict` makes the prediction of the one in a column from the
pixels above it, above it to the right, to its left and in the corner.
-}
readLumaRow :
    Reading
    -> (Int -> Int -> Int -> Int -> Int -> Block)
    -> Line
    -> Above
    -> Int
    -> Int
    -> Int
    -> Int
    -> Position
    -> ReadRow
readLumaRow reading predict averagesRow above left corner aboveFilled leftFilled position =
    let
        first : ReadBlock
        first =
            readLumaBlock reading averagesRow.a (leftFilled + Bitwise.and 1 aboveFilled) position

        firstBlock : Block
        firstBlock =
            add first.residual (predict 0 above.a above.b left corner)

        second : ReadBlock
        second =
            readLumaBlock
                reading
                averagesRow.b
                (first.filled + Bitwise.and 1 (Bitwise.shiftRightBy 1 aboveFilled))
                first.next

        secondBlock : Block
        secondBlock =
            add second.residual (predict 1 above.b above.c (rightColumn firstBlock) (byteOf 0 above.a))

        third : ReadBlock
        third =
            readLumaBlock
                reading
                averagesRow.c
                (second.filled + Bitwise.and 1 (Bitwise.shiftRightBy 2 aboveFilled))
                second.next

        thirdBlock : Block
        thirdBlock =
            add third.residual (predict 2 above.c above.d (rightColumn secondBlock) (byteOf 0 above.b))

        fourth : ReadBlock
        fourth =
            readLumaBlock
                reading
                averagesRow.d
                (third.filled + Bitwise.and 1 (Bitwise.shiftRightBy 3 aboveFilled))
                third.next
    in
    { row =
        { a = firstBlock
        , b = secondBlock
        , c = thirdBlock
        , d = add fourth.residual (predict 3 above.d above.after (rightColumn thirdBlock) (byteOf 0 above.c))
        }
    , filled = first.filled + 2 * second.filled + 4 * third.filled + 8 * fourth.filled
    , lastFilled = fourth.filled
    , changed =
        isChange first.residual
            || isChange second.residual
            || isChange third.residual
            || isChange fourth.residual
    , next = fourth.next
    }


{-| The pixels at the bottom of a row of blocks.
-}
bottomOf : Int -> Four -> Above
bottomOf after row =
    { a = row.a.d, b = row.b.d, c = row.c.d, d = row.d.d, after = after }


{-| A macroblock's brightness or one of its colours, and where the blocks at its bottom and right had
coefficients.
-}
type alias ReadPlane plane =
    { plane : plane, bottomFilled : Int, rightFilled : Int, changed : Bool, next : Position }


{-| The pixels around a macroblock or one of its colours: the pixels to the left are by rows of
blocks. A colour has only the first two of each.
-}
type alias Around =
    { above : Above, left : Line, corner : Int, hasAbove : Bool, hasLeft : Bool }


readLuma : Reading -> LumaMode -> Around -> Int -> Int -> Position -> ReadPlane Luma
readLuma reading mode around aboveFilled leftFilled position =
    let
        above : Above
        above =
            around.above

        left : Line
        left =
            around.left

        averagesRows : { a : Line, b : Line, c : Line, d : Line }
        averagesRows =
            case reading.averages of
                Just all ->
                    { a = { a = all.a, b = all.b, c = all.c, d = all.d }
                    , b = { a = all.e, b = all.f, c = all.g, d = all.h }
                    , c = { a = all.i, b = all.j, c = all.k, d = all.l }
                    , d = { a = all.m, b = all.n, c = all.o, d = all.p }
                    }

                Nothing ->
                    { a = noLine, b = noLine, c = noLine, d = noLine }

        readRow : Int -> Line -> Above -> Int -> Int -> Int -> Int -> Position -> ReadRow
        readRow modes averagesRow aboveRow leftPixels corner aboveRowFilled leftRowFilled at =
            case mode of
                Whole whole ->
                    let
                        average : Int
                        average =
                            averageAround around.hasAbove
                                around.hasLeft
                                16
                                (sum above.a + sum above.b + sum above.c + sum above.d)
                                (sum left.a + sum left.b + sum left.c + sum left.d)
                    in
                    readLumaRow reading
                        (\_ abovePixels _ _ _ -> predictWhole whole average abovePixels leftPixels around.corner)
                        averagesRow
                        above
                        leftPixels
                        corner
                        aboveRowFilled
                        leftRowFilled
                        at

                Small _ _ _ _ ->
                    readLumaRow reading
                        (\column -> predictSmall (Bitwise.and 15 (Bitwise.shiftRightBy (4 * column) modes)))
                        averagesRow
                        aboveRow
                        leftPixels
                        corner
                        aboveRowFilled
                        leftRowFilled
                        at

        modesOf : { a : Int, b : Int, c : Int, d : Int }
        modesOf =
            case mode of
                Whole _ ->
                    noLine

                Small a b c d ->
                    { a = a, b = b, c = c, d = d }

        first : ReadRow
        first =
            readRow modesOf.a averagesRows.a above left.a around.corner aboveFilled (Bitwise.and 1 leftFilled) position

        second : ReadRow
        second =
            readRow
                modesOf.b
                averagesRows.b
                (bottomOf above.after first.row)
                left.b
                (byteOf 0 left.a)
                first.filled
                (Bitwise.and 1 (Bitwise.shiftRightBy 1 leftFilled))
                first.next

        third : ReadRow
        third =
            readRow
                modesOf.c
                averagesRows.c
                (bottomOf above.after second.row)
                left.c
                (byteOf 0 left.b)
                second.filled
                (Bitwise.and 1 (Bitwise.shiftRightBy 2 leftFilled))
                second.next

        fourth : ReadRow
        fourth =
            readRow
                modesOf.d
                averagesRows.d
                (bottomOf above.after third.row)
                left.d
                (byteOf 0 left.c)
                third.filled
                (Bitwise.and 1 (Bitwise.shiftRightBy 3 leftFilled))
                third.next
    in
    { plane = { a = first.row, b = second.row, c = third.row, d = fourth.row }
    , bottomFilled = fourth.filled
    , rightFilled = first.lastFilled + 2 * second.lastFilled + 4 * third.lastFilled + 8 * fourth.lastFilled
    , changed = first.changed || second.changed || third.changed || fourth.changed
    , next = fourth.next
    }


noLine : Line
noLine =
    { a = 0, b = 0, c = 0, d = 0 }


readColor : Reading -> Mode -> Around -> Int -> Int -> Position -> ReadPlane Four
readColor reading mode around aboveFilled leftFilled position =
    let
        average : Int
        average =
            averageAround around.hasAbove
                around.hasLeft
                8
                (sum around.above.a + sum around.above.b)
                (sum around.left.a + sum around.left.b)

        first : ReadBlock
        first =
            readColorBlock reading (Bitwise.and 1 aboveFilled + Bitwise.and 1 leftFilled) position

        second : ReadBlock
        second =
            readColorBlock reading (Bitwise.shiftRightBy 1 aboveFilled + first.filled) first.next

        third : ReadBlock
        third =
            readColorBlock reading (first.filled + Bitwise.shiftRightBy 1 leftFilled) second.next

        fourth : ReadBlock
        fourth =
            readColorBlock reading (second.filled + third.filled) third.next
    in
    { plane =
        { a = add first.residual (predictWhole mode average around.above.a around.left.a around.corner)
        , b = add second.residual (predictWhole mode average around.above.b around.left.a around.corner)
        , c = add third.residual (predictWhole mode average around.above.a around.left.b around.corner)
        , d = add fourth.residual (predictWhole mode average around.above.b around.left.b around.corner)
        }
    , bottomFilled = third.filled + 2 * fourth.filled
    , rightFilled = second.filled + 2 * fourth.filled
    , changed =
        isChange first.residual
            || isChange second.residual
            || isChange third.residual
            || isChange fourth.residual
    , next = fourth.next
    }


{-| The pixels around a macroblock's brightness, or around one of its colours (`rows` gives the
macroblock's bottom pixels, and its rightmost ones, of either). Outside the picture they are 127
above and 129 to the left (section 12.2).
-}
aroundOf : FlatArray Macroblock -> Maybe Macroblock -> Int -> (Planes -> Above) -> (Planes -> Line) -> Around
aroundOf aboveRow maybeLeft column bottom right =
    let
        left : Line
        left =
            case maybeLeft of
                Just macroblock ->
                    right macroblock.planes

                Nothing ->
                    { a = same 129, b = same 129, c = same 129, d = same 129 }
    in
    case FlatArray.get column aboveRow of
        Just macroblock ->
            let
                above : Above
                above =
                    bottom macroblock.planes
            in
            { above =
                { above
                    | after =
                        case FlatArray.get (column + 1) aboveRow of
                            Just next ->
                                (bottom next.planes).a

                            Nothing ->
                                same (byteOf 0 above.d)
                }
            , left = left
            , corner =
                case FlatArray.get (column - 1) aboveRow of
                    Just before ->
                        byteOf 0 (bottom before.planes).d

                    Nothing ->
                        129
            , hasAbove = True
            , hasLeft = maybeLeft /= Nothing
            }

        Nothing ->
            { above = { a = same 127, b = same 127, c = same 127, d = same 127, after = same 127 }
            , left = left
            , corner = 127
            , hasAbove = False
            , hasLeft = maybeLeft /= Nothing
            }


{-| A colour has two blocks at its bottom: the second is also given as the last, where the corner of
the next macroblock is taken from.
-}
bottomOfColor : Four -> Above
bottomOfColor plane =
    { a = plane.c.d, b = plane.d.d, c = 0, d = plane.d.d, after = 0 }


rightOfColor : Four -> Line
rightOfColor plane =
    { a = rightColumn plane.b, b = rightColumn plane.d, c = 0, d = 0 }


{-| The macroblock in this column, from the row above (empty for the first) and the one to the left,
and where the next one's coefficients start.
-}
readMacroblock :
    Frame
    -> FlatArray Macroblock
    -> Maybe Macroblock
    -> Int
    -> Header
    -> Position
    -> ( Macroblock, Position )
readMacroblock frame aboveRow maybeLeft column header position =
    let
        around : (Planes -> Above) -> (Planes -> Line) -> Around
        around =
            aroundOf aboveRow maybeLeft column

        aboveFilled : Int
        aboveFilled =
            FlatArray.get column aboveRow |> Maybe.map .bottomFilled |> Maybe.withDefault 0

        leftFilled : Int
        leftFilled =
            Maybe.map .rightFilled maybeLeft |> Maybe.withDefault 0

        filledAt : Int -> Int -> Int -> Int
        filledAt shift mask filled =
            Bitwise.and mask (Bitwise.shiftRightBy shift filled)

        steps : Steps
        steps =
            FlatArray.get header.segment frame.steps
                |> Maybe.withDefault { lumaDc = 0, lumaAc = 0, averageDc = 0, averageAc = 0, colorDc = 0, colorAc = 0 }

        -- The block of averages comes first. A macroblock without one leaves what is known of the
        -- last one's coefficients as it was.
        averagesBlock : { all : Maybe Coefficients, above : Int, left : Int, next : Position }
        averagesBlock =
            case header.luma of
                Whole _ ->
                    if header.skipped then
                        { all = Just zeros, above = 0, left = 0, next = position }

                    else
                        let
                            tokens : Tokens
                            tokens =
                                readTokens
                                    frame
                                    averages
                                    steps.averageDc
                                    steps.averageAc
                                    0
                                    (filledAt 8 1 aboveFilled + filledAt 8 1 leftFilled)
                                    position

                            filled : Int
                            filled =
                                min 1 tokens.end
                        in
                        { all = Just (averagesOf tokens.coefficients)
                        , above = filled
                        , left = filled
                        , next = tokens.next
                        }

                Small _ _ _ _ ->
                    { all = Nothing, above = filledAt 8 1 aboveFilled, left = filledAt 8 1 leftFilled, next = position }

        reading : Reading
        reading =
            { frame = frame, skipped = header.skipped, steps = steps, averages = averagesBlock.all }

        luma : ReadPlane Luma
        luma =
            readLuma reading
                header.luma
                (around (\planes -> bottomOf 0 planes.luma.d)
                    (\planes ->
                        { a = rightColumn planes.luma.a.d
                        , b = rightColumn planes.luma.b.d
                        , c = rightColumn planes.luma.c.d
                        , d = rightColumn planes.luma.d.d
                        }
                    )
                )
                (filledAt 0 15 aboveFilled)
                (filledAt 0 15 leftFilled)
                averagesBlock.next

        u : ReadPlane Four
        u =
            readColor reading
                header.colors
                (around (\planes -> bottomOfColor planes.u) (\planes -> rightOfColor planes.u))
                (filledAt 4 3 aboveFilled)
                (filledAt 4 3 leftFilled)
                luma.next

        v : ReadPlane Four
        v =
            readColor reading
                header.colors
                (around (\planes -> bottomOfColor planes.v) (\planes -> rightOfColor planes.v))
                (filledAt 6 3 aboveFilled)
                (filledAt 6 3 leftFilled)
                u.next

        ( isSmall, bottomModes, rightModes ) =
            case header.luma of
                Whole mode ->
                    ( 0, asSmallModes mode, asSmallModes mode )

                Small first second third fourth ->
                    ( 1
                    , fourth
                    , Bitwise.shiftRightBy 12 first
                        + Bitwise.shiftLeftBy 4 (Bitwise.shiftRightBy 12 second)
                        + Bitwise.shiftLeftBy 8 (Bitwise.shiftRightBy 12 third)
                        + Bitwise.shiftLeftBy 12 (Bitwise.shiftRightBy 12 fourth)
                    )

        baseStrength : Strength
        baseStrength =
            FlatArray.get (2 * header.segment + isSmall) frame.strengths |> Maybe.withDefault noStrength
    in
    ( { planes = { luma = luma.plane, u = u.plane, v = v.plane }
      , strength = { baseStrength | inside = isSmall == 1 || luma.changed || u.changed || v.changed }
      , bottomModes = bottomModes
      , rightModes = rightModes
      , bottomFilled = luma.bottomFilled + 16 * u.bottomFilled + 64 * v.bottomFilled + 256 * averagesBlock.above
      , rightFilled = luma.rightFilled + 16 * u.rightFilled + 64 * v.rightFilled + 256 * averagesBlock.left
      }
    , v.next
    )


type alias MacroblockRow =
    { row : FlatArray Macroblock, modes : Position, coefficients : Position }


{-| Reads a row of macroblocks: `modes` is where the first part of the file has got to, and
`coefficients` where the one with this row's coefficients has.
-}
readMacroblockRow :
    Frame
    -> FlatArray Macroblock
    -> Int
    -> Maybe Macroblock
    -> List Macroblock
    -> Position
    -> Position
    -> MacroblockRow
readMacroblockRow frame aboveRow column maybeLeft done modes coefficients =
    if column >= frame.across then
        { row = FlatArray.fromList (List.reverse done), modes = modes, coefficients = coefficients }

    else
        let
            header : Header
            header =
                readMacroblockHeader frame
                    (FlatArray.get column aboveRow |> Maybe.map .bottomModes |> Maybe.withDefault 0)
                    (Maybe.map .rightModes maybeLeft |> Maybe.withDefault 0)
                    modes

            ( macroblock, next ) =
                readMacroblock frame aboveRow maybeLeft column header coefficients
        in
        readMacroblockRow frame aboveRow (column + 1) (Just macroblock) (macroblock :: done) header.next next



-- SMOOTHING THE EDGES
--
-- The loop filter (section 15): the edges between macroblocks, and between the blocks in them, are
-- smoothed where the pixels on the two sides differ a little, but not where they differ a lot. An
-- edge is smoothed in place, so the next one sees what it changed.


{-| How much is smoothed: edges whose pixels differ by at most `limit`, and with neighbours that
differ by at most `interior`. A difference of more than `highVariance` between the two pixels
next to an edge makes it change fewer pixels. `simple` filters look at fewer pixels and leave the
colours alone. The edges inside the macroblock are smoothed only if it is `inside`.
-}
type alias Strength =
    { limit : Int, interior : Int, highVariance : Int, simple : Bool, inside : Bool }


noStrength : Strength
noStrength =
    { limit = 0, interior = 0, highVariance = 0, simple = False, inside = False }


strength : Bool -> Int -> Int -> Strength
strength simple sharpness unclampedLevel =
    let
        level : Int
        level =
            clamp 0 63 unclampedLevel

        interior : Int
        interior =
            max 1
                (if sharpness == 0 then
                    level

                 else if sharpness > 4 then
                    min (9 - sharpness) (level // 4)

                 else
                    min (9 - sharpness) (level // 2)
                )
    in
    if level == 0 then
        noStrength

    else
        { limit = 2 * level + interior
        , interior = interior
        , highVariance =
            if level >= 40 then
                2

            else if level >= 15 then
                1

            else
                0
        , simple = simple
        , inside = False
        }


{-| Four pixels before an edge (the last one next to it) and four after it.
-}
type alias Sides =
    { before : Int, after : Int }


{-| Smooths across an edge, where `outer` is one between macroblocks.
-}
smoothPixels : Strength -> Bool -> Int -> Int -> Sides
smoothPixels strengthHere outer before after =
    let
        limit : Int
        limit =
            if outer then
                2 * strengthHere.limit + 9

            else
                2 * strengthHere.limit + 1

        beforeEdge : Int
        beforeEdge =
            byteOf 0 before

        afterEdge : Int
        afterEdge =
            byteOf 24 after

        secondBefore : Int
        secondBefore =
            byteOf 8 before

        secondAfter : Int
        secondAfter =
            byteOf 16 after
    in
    if 4 * abs (beforeEdge - afterEdge) + abs (secondBefore - secondAfter) > limit then
        { before = before, after = after }

    else if strengthHere.simple then
        smoothTwo before after beforeEdge afterEdge (clampSigned (secondBefore - secondAfter))

    else
        let
            interior : Int
            interior =
                strengthHere.interior

            thirdBefore : Int
            thirdBefore =
                byteOf 16 before

            thirdAfter : Int
            thirdAfter =
                byteOf 8 after

            stepBefore : Int
            stepBefore =
                abs (secondBefore - beforeEdge)

            stepAfter : Int
            stepAfter =
                abs (secondAfter - afterEdge)
        in
        if
            (stepBefore > interior)
                || (stepAfter > interior)
                || (abs (thirdBefore - secondBefore) > interior)
                || (abs (thirdAfter - secondAfter) > interior)
                || (abs (byteOf 24 before - thirdBefore) > interior)
                || (abs (byteOf 0 after - thirdAfter) > interior)
        then
            { before = before, after = after }

        else if stepBefore > strengthHere.highVariance || stepAfter > strengthHere.highVariance then
            smoothTwo before after beforeEdge afterEdge (clampSigned (secondBefore - secondAfter))

        else if outer then
            let
                change : Int
                change =
                    clampSigned (3 * (afterEdge - beforeEdge) + clampSigned (secondBefore - secondAfter))

                nearest : Int
                nearest =
                    Bitwise.shiftRightBy 7 (27 * change + 63)

                second : Int
                second =
                    Bitwise.shiftRightBy 7 (18 * change + 63)

                third : Int
                third =
                    Bitwise.shiftRightBy 7 (9 * change + 63)
            in
            { before = addToRow before 0 third second nearest
            , after = addToRow after -nearest -second -third 0
            }

        else
            let
                change : Int
                change =
                    3 * (afterEdge - beforeEdge)

                nearest : Int
                nearest =
                    clampSmall (Bitwise.shiftRightBy 3 (change + 4))

                second : Int
                second =
                    Bitwise.shiftRightBy 1 (nearest + 1)
            in
            { before = addToRow before 0 0 second (clampSmall (Bitwise.shiftRightBy 3 (change + 3)))
            , after = addToRow after -nearest -second 0 0
            }


{-| Changes only the two pixels next to the edge.
-}
smoothTwo : Int -> Int -> Int -> Int -> Int -> Sides
smoothTwo before after beforeEdge afterEdge outerDifference =
    let
        change : Int
        change =
            3 * (afterEdge - beforeEdge) + outerDifference
    in
    { before = addToRow before 0 0 0 (clampSmall (Bitwise.shiftRightBy 3 (change + 3)))
    , after = addToRow after -(clampSmall (Bitwise.shiftRightBy 3 (change + 4))) 0 0 0
    }


clampSigned : Int -> Int
clampSigned =
    clamp -128 127


clampSmall : Int -> Int
clampSmall =
    clamp -16 15


{-| The blocks on the two sides of an edge.
-}
type alias BlockSides =
    { before : Block, after : Block }


{-| Smooths the edge between two blocks next to each other.
-}
smoothBlocks : Strength -> Bool -> Block -> Block -> BlockSides
smoothBlocks strengthHere outer before after =
    let
        first : Sides
        first =
            smoothPixels strengthHere outer before.a after.a

        second : Sides
        second =
            smoothPixels strengthHere outer before.b after.b

        third : Sides
        third =
            smoothPixels strengthHere outer before.c after.c

        fourth : Sides
        fourth =
            smoothPixels strengthHere outer before.d after.d
    in
    { before = { a = first.before, b = second.before, c = third.before, d = fourth.before }
    , after = { a = first.after, b = second.after, c = third.after, d = fourth.after }
    }


{-| Smooths the edge before a macroblock, if there is anything there.
-}
smoothOuter : Strength -> Maybe Block -> Block -> BlockSides
smoothOuter strengthHere maybeBefore after =
    case maybeBefore of
        Just before ->
            smoothBlocks strengthHere True before after

        Nothing ->
            { before = after, after = after }


{-| Blocks smoothed, and the ones before them (to the left or above), whose last pixels changed too.
-}
type alias Smoothed before blocks =
    { before : before, blocks : blocks }


{-| Smooths a row of four blocks from left to right.
-}
smoothFour : Strength -> Maybe Block -> Four -> Smoothed Block Four
smoothFour strengthHere maybeBefore row =
    let
        first : BlockSides
        first =
            smoothOuter strengthHere maybeBefore row.a
    in
    if strengthHere.inside then
        let
            second : BlockSides
            second =
                smoothBlocks strengthHere False first.after row.b

            third : BlockSides
            third =
                smoothBlocks strengthHere False second.after row.c

            fourth : BlockSides
            fourth =
                smoothBlocks strengthHere False third.after row.d
        in
        { before = first.before
        , blocks = { a = second.before, b = third.before, c = fourth.before, d = fourth.after }
        }

    else
        { before = first.before, blocks = { row | a = first.after } }


smoothLuma : Strength -> Maybe Four -> Luma -> Smoothed Four Luma
smoothLuma strengthHere maybeBefore luma =
    let
        first : Smoothed Block Four
        first =
            smoothFour strengthHere (Maybe.map .a maybeBefore) luma.a

        second : Smoothed Block Four
        second =
            smoothFour strengthHere (Maybe.map .b maybeBefore) luma.b

        third : Smoothed Block Four
        third =
            smoothFour strengthHere (Maybe.map .c maybeBefore) luma.c

        fourth : Smoothed Block Four
        fourth =
            smoothFour strengthHere (Maybe.map .d maybeBefore) luma.d
    in
    { before = { a = first.before, b = second.before, c = third.before, d = fourth.before }
    , blocks = { a = first.blocks, b = second.blocks, c = third.blocks, d = fourth.blocks }
    }


{-| The same for a colour, whose macroblocks are two blocks across: `before` has the second blocks of
its two rows as they are in a `Four`, and its others are left alone.
-}
smoothColor : Strength -> Maybe Four -> Four -> Smoothed (Maybe Four) Four
smoothColor strengthHere maybeBefore plane =
    let
        above : BlockSides
        above =
            smoothOuter strengthHere (Maybe.map .b maybeBefore) plane.a

        below : BlockSides
        below =
            smoothOuter strengthHere (Maybe.map .d maybeBefore) plane.c

        smoothedBefore : Maybe Four
        smoothedBefore =
            Maybe.map (\before -> { before | b = above.before, d = below.before }) maybeBefore
    in
    if strengthHere.inside then
        let
            aboveInside : BlockSides
            aboveInside =
                smoothBlocks strengthHere False above.after plane.b

            belowInside : BlockSides
            belowInside =
                smoothBlocks strengthHere False below.after plane.d
        in
        { before = smoothedBefore
        , blocks = { a = aboveInside.before, b = aboveInside.after, c = belowInside.before, d = belowInside.after }
        }

    else
        { before = smoothedBefore, blocks = { plane | a = above.after, c = below.after } }


{-| A macroblock with its edges smoothed, and the ones to its left and above, if there are any.
-}
type alias Neighbours =
    { left : Maybe Planes, above : Maybe Planes, planes : Planes }


smoothMacroblock : Strength -> Neighbours -> Neighbours
smoothMacroblock strengthHere { left, above, planes } =
    if strengthHere.limit == 0 then
        { left = left, above = above, planes = planes }

    else
        let
            -- The edges from top to bottom first, and then, with everything turned on its side, the
            -- ones from left to right.
            acrossLuma : Smoothed Four Luma
            acrossLuma =
                smoothLuma strengthHere
                    (Maybe.map (\{ luma } -> { a = luma.a.d, b = luma.b.d, c = luma.c.d, d = luma.d.d }) left)
                    planes.luma

            downLuma : Smoothed Four Luma
            downLuma =
                smoothLuma
                    strengthHere
                    (Maybe.map (\{ luma } -> transposeRow luma.d) above)
                    (transposeLuma acrossLuma.blocks)

            withLeftLuma : Planes -> Luma
            withLeftLuma { luma } =
                let
                    { a, b, c, d } =
                        luma

                    before : Four
                    before =
                        acrossLuma.before
                in
                { a = { a | d = before.a }
                , b = { b | d = before.b }
                , c = { c | d = before.c }
                , d = { d | d = before.d }
                }

            withAboveLuma : Planes -> Luma
            withAboveLuma { luma } =
                { luma | d = transposeRow downLuma.before }
        in
        if strengthHere.simple then
            { left = Maybe.map (\old -> { old | luma = withLeftLuma old }) left
            , above = Maybe.map (\old -> { old | luma = withAboveLuma old }) above
            , planes = { planes | luma = transposeLuma downLuma.blocks }
            }

        else
            let
                u : { left : Maybe Four, above : Maybe Four, plane : Four }
                u =
                    smoothColorBothWays strengthHere (Maybe.map .u left) (Maybe.map .u above) planes.u

                v : { left : Maybe Four, above : Maybe Four, plane : Four }
                v =
                    smoothColorBothWays strengthHere (Maybe.map .v left) (Maybe.map .v above) planes.v
            in
            { left =
                Maybe.map3
                    (\old leftU leftV -> { luma = withLeftLuma old, u = leftU, v = leftV })
                    left
                    u.left
                    v.left
            , above =
                Maybe.map3
                    (\old aboveU aboveV -> { luma = withAboveLuma old, u = aboveU, v = aboveV })
                    above
                    u.above
                    v.above
            , planes = { luma = transposeLuma downLuma.blocks, u = u.plane, v = v.plane }
            }


smoothColorBothWays :
    Strength
    -> Maybe Four
    -> Maybe Four
    -> Four
    -> { left : Maybe Four, above : Maybe Four, plane : Four }
smoothColorBothWays strengthHere left above plane =
    let
        across : Smoothed (Maybe Four) Four
        across =
            smoothColor strengthHere left plane

        down : Smoothed (Maybe Four) Four
        down =
            smoothColor strengthHere (Maybe.map transposeColor above) (transposeColor across.blocks)
    in
    { left = across.before
    , above = Maybe.map transposeColor down.before
    , plane = transposeColor down.blocks
    }


{-| Smooths a row of macroblocks, from left to right: the row, and the one above (`above`, already
smoothed itself), whose last pixels change too.
-}
smoothRow :
    FlatArray Macroblock
    -> FlatArray Planes
    -> Int
    -> Maybe Planes
    -> List Planes
    -> List Planes
    -> { above : FlatArray Planes, row : FlatArray Planes }
smoothRow row above column left doneAbove done =
    case FlatArray.get column row of
        Just macroblock ->
            let
                smoothed : Neighbours
                smoothed =
                    smoothMacroblock
                        macroblock.strength
                        { left = left, above = FlatArray.get column above, planes = macroblock.planes }
            in
            smoothRow row
                above
                (column + 1)
                (Just smoothed.planes)
                (consMaybe smoothed.above doneAbove)
                (consMaybe smoothed.left done)

        Nothing ->
            { above = FlatArray.fromList (List.reverse doneAbove)
            , row = FlatArray.fromList (List.reverse (consMaybe left done))
            }


consMaybe : Maybe a -> List a -> List a
consMaybe maybe list =
    case maybe of
        Just item ->
            item :: list

        Nothing ->
            list



-- ROWS OF COLOURS


{-| The picture's rows on their way out: the rows of `alpha` still to come, and the last row of the
colours above, which the next row of pixels is blended with.
-}
type alias Output =
    { above : Maybe (FlatArray Int), alpha : List (FlatArray Int), rows : Image.Rows }


{-| Everything from the `down`th row of macroblocks on. `aboveRead` is the row above as it was read,
and `aboveSmoothed` with its edges smoothed: it goes to the output once this row has changed its
last pixels.
-}
rowsFrom :
    Frame
    -> Int
    -> Position
    -> FlatArray Position
    -> FlatArray Macroblock
    -> FlatArray Planes
    -> Output
    -> Image.Rows
rowsFrom frame down modes partitions aboveRead aboveSmoothed output =
    if down >= frame.down then
        (addPlanes frame (down - 1) aboveSmoothed Nothing output).rows

    else
        let
            partition : Int
            partition =
                modBy (FlatArray.length partitions) down

            read : MacroblockRow
            read =
                readMacroblockRow frame aboveRead 0 Nothing [] modes (get partition partitions)

            smoothed : { above : FlatArray Planes, row : FlatArray Planes }
            smoothed =
                smoothRow read.row aboveSmoothed 0 Nothing [] []
        in
        rowsFrom frame
            (down + 1)
            read.modes
            (FlatArray.indexedMap
                (\i old ->
                    if i == partition then
                        read.coefficients

                    else
                        old
                )
                partitions
            )
            read.row
            smoothed.row
            (if down == 0 then
                output

             else
                addPlanes frame (down - 1) smoothed.above (Just (colorRow 0 smoothed.row)) output
            )


{-| The 16 rows of pixels of a row of macroblocks. `below` is the first row of the colours after it.
-}
addPlanes : Frame -> Int -> FlatArray Planes -> Maybe (FlatArray Int) -> Output -> Output
addPlanes frame down planes below output =
    let
        colorRows : FlatArray (FlatArray Int)
        colorRows =
            FlatArray.initialize 8 (\y -> colorRow y planes)

        colorsAt : Int -> Maybe (FlatArray Int)
        colorsAt y =
            if y < 0 then
                output.above

            else if y >= 8 then
                below

            else
                FlatArray.get y colorRows

        addRow : Int -> Output -> Output
        addRow y old =
            let
                -- The row of the colours this one of pixels is in, and the next nearest: the
                -- same one at the picture's edge.
                nearest : FlatArray Int
                nearest =
                    colorsAt (y // 2) |> Maybe.withDefault FlatArray.empty

                other : FlatArray Int
                other =
                    (if modBy 2 y == 0 then
                        colorsAt (y // 2 - 1)

                     else if 16 * down + y + 1 >= frame.height then
                        Nothing

                     else
                        colorsAt (y // 2 + 1)
                    )
                        |> Maybe.withDefault nearest

                ( alpha, alphaLeft ) =
                    case old.alpha of
                        first :: rest ->
                            ( first, rest )

                        [] ->
                            ( FlatArray.empty, [] )
            in
            { old
                | alpha = alphaLeft
                , rows = Image.addRow (colorPixels frame.width (lumaRow y planes) nearest other alpha) old.rows
            }
    in
    List.foldl addRow output (List.range 0 (min 16 (frame.height - 16 * down) - 1))
        |> (\done -> { done | above = FlatArray.get 7 colorRows })


{-| A row of pixels of brightness, four to an Int.
-}
lumaRow : Int -> FlatArray Planes -> FlatArray Int
lumaRow y planes =
    let
        blocksOf : Luma -> Four
        blocksOf =
            case y // 4 of
                0 ->
                    .a

                1 ->
                    .b

                2 ->
                    .c

                _ ->
                    .d

        pixelsOf : Block -> Int
        pixelsOf =
            blockRow y
    in
    FlatArray.foldr
        (\{ luma } done ->
            let
                blocks : Four
                blocks =
                    blocksOf luma
            in
            pixelsOf blocks.a :: pixelsOf blocks.b :: pixelsOf blocks.c :: pixelsOf blocks.d :: done
        )
        []
        planes
        |> FlatArray.fromList


blockRow : Int -> Block -> Int
blockRow y =
    case Bitwise.and 3 y of
        0 ->
            .a

        1 ->
            .b

        2 ->
            .c

        _ ->
            .d


{-| A row of the colours, half as many as there are pixels: each is u + 65536 v, so the two are
blended together.
-}
colorRow : Int -> FlatArray Planes -> FlatArray Int
colorRow y planes =
    let
        pixelsOf : Block -> Int
        pixelsOf =
            blockRow y

        addBlock : Int -> Int -> List Int -> List Int
        addBlock u v done =
            (byteOf 24 u + 65536 * byteOf 24 v)
                :: (byteOf 16 u + 65536 * byteOf 16 v)
                :: (byteOf 8 u + 65536 * byteOf 8 v)
                :: (byteOf 0 u + 65536 * byteOf 0 v)
                :: done
    in
    FlatArray.foldr
        (\{ u, v } done ->
            if y < 4 then
                addBlock (pixelsOf u.a) (pixelsOf v.a) (addBlock (pixelsOf u.b) (pixelsOf v.b) done)

            else
                addBlock (pixelsOf u.c) (pixelsOf v.c) (addBlock (pixelsOf u.d) (pixelsOf v.d) done)
        )
        []
        planes
        |> FlatArray.fromList


{-| A row of pixels as Image.addRow takes them. The colours are blended from the nearest four, 9
parts of the nearest, 3 of each of the two next to it, and 1 of the one across, in libwebp's
order of rounding.
-}
colorPixels : Int -> FlatArray Int -> FlatArray Int -> FlatArray Int -> FlatArray Int -> List Int
colorPixels width luma nearest other alpha =
    let
        atEdge : Int -> Int -> List Int -> List Int
        atEdge x column done =
            addPixel luma alpha x (Bitwise.shiftRightBy 2 (3 * get column nearest + get column other + 0x00020002)) done

        lastPair : Int
        lastPair =
            (width - 1) // 2
    in
    colorPairs luma
        nearest
        other
        alpha
        lastPair
        (get lastPair nearest)
        (get lastPair other)
        (if modBy 2 width == 0 then
            atEdge (width - 1) lastPair []

         else
            []
        )
        |> atEdge 0 0


{-| The pixels between the `column`th sample of the colours and the one before it, and all those
before them, from the last to the second.
-}
colorPairs :
    FlatArray Int
    -> FlatArray Int
    -> FlatArray Int
    -> FlatArray Int
    -> Int
    -> Int
    -> Int
    -> List Int
    -> List Int
colorPairs luma nearest other alpha column right otherRight done =
    if column <= 0 then
        done

    else
        let
            left : Int
            left =
                get (column - 1) nearest

            otherLeft : Int
            otherLeft =
                get (column - 1) other

            total : Int
            total =
                left + right + otherLeft + otherRight + 0x00080008
        in
        colorPairs luma
            nearest
            other
            alpha
            (column - 1)
            left
            otherLeft
            (addPixel luma
                alpha
                (2 * column - 1)
                (Bitwise.shiftRightBy 1 (Bitwise.shiftRightBy 3 (total + 2 * (right + otherLeft)) + left))
                (addPixel luma
                    alpha
                    (2 * column)
                    (Bitwise.shiftRightBy 1 (Bitwise.shiftRightBy 3 (total + 2 * (left + otherRight)) + right))
                    done
                )
            )


{-| Puts the pixel at `x` (0xRRGGBBAA) in front of `done`, from its brightness and `colors` (u + 65536
v).
-}
addPixel : FlatArray Int -> FlatArray Int -> Int -> Int -> List Int -> List Int
addPixel luma alpha x colors done =
    let
        y : Int
        y =
            Bitwise.shiftRightBy 8 (19077 * byteOf (24 - 8 * Bitwise.and 3 x) (get (Bitwise.shiftRightBy 2 x) luma))

        u : Int
        u =
            Bitwise.and 255 colors

        v : Int
        v =
            Bitwise.and 255 (Bitwise.shiftRightBy 16 colors)
    in
    (clampPixel (Bitwise.shiftRightBy 6 (y + Bitwise.shiftRightBy 8 (26149 * v) - 14234)) * 16777216)
        + (clampPixel
            (Bitwise.shiftRightBy 6 (y - Bitwise.shiftRightBy 8 (6419 * u) - Bitwise.shiftRightBy 8 (13320 * v) + 8708))
            * 65536
          )
        + (clampPixel (Bitwise.shiftRightBy 6 (y + Bitwise.shiftRightBy 8 (33050 * u) - 17685)) * 256)
        + (FlatArray.get x alpha |> Maybe.withDefault 255)
        :: done



-- TABLES


{-| The probabilities of the tokens unless the file gives others (section 13.5): 11 for each kind of
block (4), band of coefficients (8, a row here for each) and context (3).
-}
defaultProbabilities : FlatArray Int
defaultProbabilities =
    FlatArray.fromList
        (List.concat
            [ [ 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 253
              , 136
              , 254
              , 255
              , 228
              , 219
              , 128
              , 128
              , 128
              , 128
              , 128
              , 189
              , 129
              , 242
              , 255
              , 227
              , 213
              , 255
              , 219
              , 128
              , 128
              , 128
              , 106
              , 126
              , 227
              , 252
              , 214
              , 209
              , 255
              , 255
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 98
              , 248
              , 255
              , 236
              , 226
              , 255
              , 255
              , 128
              , 128
              , 128
              , 181
              , 133
              , 238
              , 254
              , 221
              , 234
              , 255
              , 154
              , 128
              , 128
              , 128
              , 78
              , 134
              , 202
              , 247
              , 198
              , 180
              , 255
              , 219
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 185
              , 249
              , 255
              , 243
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 184
              , 150
              , 247
              , 255
              , 236
              , 224
              , 128
              , 128
              , 128
              , 128
              , 128
              , 77
              , 110
              , 216
              , 255
              , 236
              , 230
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 101
              , 251
              , 255
              , 241
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 170
              , 139
              , 241
              , 252
              , 236
              , 209
              , 255
              , 255
              , 128
              , 128
              , 128
              , 37
              , 116
              , 196
              , 243
              , 228
              , 255
              , 255
              , 255
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 204
              , 254
              , 255
              , 245
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 207
              , 160
              , 250
              , 255
              , 238
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 102
              , 103
              , 231
              , 255
              , 211
              , 171
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 152
              , 252
              , 255
              , 240
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 177
              , 135
              , 243
              , 255
              , 234
              , 225
              , 128
              , 128
              , 128
              , 128
              , 128
              , 80
              , 129
              , 211
              , 255
              , 194
              , 224
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 1
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 246
              , 1
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 198
              , 35
              , 237
              , 223
              , 193
              , 187
              , 162
              , 160
              , 145
              , 155
              , 62
              , 131
              , 45
              , 198
              , 221
              , 172
              , 176
              , 220
              , 157
              , 252
              , 221
              , 1
              , 68
              , 47
              , 146
              , 208
              , 149
              , 167
              , 221
              , 162
              , 255
              , 223
              , 128
              ]
            , [ 1
              , 149
              , 241
              , 255
              , 221
              , 224
              , 255
              , 255
              , 128
              , 128
              , 128
              , 184
              , 141
              , 234
              , 253
              , 222
              , 220
              , 255
              , 199
              , 128
              , 128
              , 128
              , 81
              , 99
              , 181
              , 242
              , 176
              , 190
              , 249
              , 202
              , 255
              , 255
              , 128
              ]
            , [ 1
              , 129
              , 232
              , 253
              , 214
              , 197
              , 242
              , 196
              , 255
              , 255
              , 128
              , 99
              , 121
              , 210
              , 250
              , 201
              , 198
              , 255
              , 202
              , 128
              , 128
              , 128
              , 23
              , 91
              , 163
              , 242
              , 170
              , 187
              , 247
              , 210
              , 255
              , 255
              , 128
              ]
            , [ 1
              , 200
              , 246
              , 255
              , 234
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 109
              , 178
              , 241
              , 255
              , 231
              , 245
              , 255
              , 255
              , 128
              , 128
              , 128
              , 44
              , 130
              , 201
              , 253
              , 205
              , 192
              , 255
              , 255
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 132
              , 239
              , 251
              , 219
              , 209
              , 255
              , 165
              , 128
              , 128
              , 128
              , 94
              , 136
              , 225
              , 251
              , 218
              , 190
              , 255
              , 255
              , 128
              , 128
              , 128
              , 22
              , 100
              , 174
              , 245
              , 186
              , 161
              , 255
              , 199
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 182
              , 249
              , 255
              , 232
              , 235
              , 128
              , 128
              , 128
              , 128
              , 128
              , 124
              , 143
              , 241
              , 255
              , 227
              , 234
              , 128
              , 128
              , 128
              , 128
              , 128
              , 35
              , 77
              , 181
              , 251
              , 193
              , 211
              , 255
              , 205
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 157
              , 247
              , 255
              , 236
              , 231
              , 255
              , 255
              , 128
              , 128
              , 128
              , 121
              , 141
              , 235
              , 255
              , 225
              , 227
              , 255
              , 255
              , 128
              , 128
              , 128
              , 45
              , 99
              , 188
              , 251
              , 195
              , 217
              , 255
              , 224
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 1
              , 251
              , 255
              , 213
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 203
              , 1
              , 248
              , 255
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 137
              , 1
              , 177
              , 255
              , 224
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 253
              , 9
              , 248
              , 251
              , 207
              , 208
              , 255
              , 192
              , 128
              , 128
              , 128
              , 175
              , 13
              , 224
              , 243
              , 193
              , 185
              , 249
              , 198
              , 255
              , 255
              , 128
              , 73
              , 17
              , 171
              , 221
              , 161
              , 179
              , 236
              , 167
              , 255
              , 234
              , 128
              ]
            , [ 1
              , 95
              , 247
              , 253
              , 212
              , 183
              , 255
              , 255
              , 128
              , 128
              , 128
              , 239
              , 90
              , 244
              , 250
              , 211
              , 209
              , 255
              , 255
              , 128
              , 128
              , 128
              , 155
              , 77
              , 195
              , 248
              , 188
              , 195
              , 255
              , 255
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 24
              , 239
              , 251
              , 218
              , 219
              , 255
              , 205
              , 128
              , 128
              , 128
              , 201
              , 51
              , 219
              , 255
              , 196
              , 186
              , 128
              , 128
              , 128
              , 128
              , 128
              , 69
              , 46
              , 190
              , 239
              , 201
              , 218
              , 255
              , 228
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 191
              , 251
              , 255
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 223
              , 165
              , 249
              , 255
              , 213
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 141
              , 124
              , 248
              , 255
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 16
              , 248
              , 255
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 190
              , 36
              , 230
              , 255
              , 236
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 149
              , 1
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 226
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 247
              , 192
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 240
              , 128
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 134
              , 252
              , 255
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 213
              , 62
              , 250
              , 255
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 55
              , 93
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            , [ 202
              , 24
              , 213
              , 235
              , 186
              , 191
              , 220
              , 160
              , 240
              , 175
              , 255
              , 126
              , 38
              , 182
              , 232
              , 169
              , 184
              , 228
              , 174
              , 255
              , 187
              , 128
              , 61
              , 46
              , 138
              , 219
              , 151
              , 178
              , 240
              , 170
              , 255
              , 216
              , 128
              ]
            , [ 1
              , 112
              , 230
              , 250
              , 199
              , 191
              , 247
              , 159
              , 255
              , 255
              , 128
              , 166
              , 109
              , 228
              , 252
              , 211
              , 215
              , 255
              , 174
              , 128
              , 128
              , 128
              , 39
              , 77
              , 162
              , 232
              , 172
              , 180
              , 245
              , 178
              , 255
              , 255
              , 128
              ]
            , [ 1
              , 52
              , 220
              , 246
              , 198
              , 199
              , 249
              , 220
              , 255
              , 255
              , 128
              , 124
              , 74
              , 191
              , 243
              , 183
              , 193
              , 250
              , 221
              , 255
              , 255
              , 128
              , 24
              , 71
              , 130
              , 219
              , 154
              , 170
              , 243
              , 182
              , 255
              , 255
              , 128
              ]
            , [ 1
              , 182
              , 225
              , 249
              , 219
              , 240
              , 255
              , 224
              , 128
              , 128
              , 128
              , 149
              , 150
              , 226
              , 252
              , 216
              , 205
              , 255
              , 171
              , 128
              , 128
              , 128
              , 28
              , 108
              , 170
              , 242
              , 183
              , 194
              , 254
              , 223
              , 255
              , 255
              , 128
              ]
            , [ 1
              , 81
              , 230
              , 252
              , 204
              , 203
              , 255
              , 192
              , 128
              , 128
              , 128
              , 123
              , 102
              , 209
              , 247
              , 188
              , 196
              , 255
              , 233
              , 128
              , 128
              , 128
              , 20
              , 95
              , 153
              , 243
              , 164
              , 173
              , 255
              , 203
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 222
              , 248
              , 255
              , 216
              , 213
              , 128
              , 128
              , 128
              , 128
              , 128
              , 168
              , 175
              , 246
              , 252
              , 235
              , 205
              , 255
              , 255
              , 128
              , 128
              , 128
              , 47
              , 116
              , 215
              , 255
              , 211
              , 212
              , 255
              , 255
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 121
              , 236
              , 253
              , 212
              , 214
              , 255
              , 255
              , 128
              , 128
              , 128
              , 141
              , 84
              , 213
              , 252
              , 201
              , 202
              , 255
              , 219
              , 128
              , 128
              , 128
              , 42
              , 80
              , 160
              , 240
              , 162
              , 185
              , 255
              , 205
              , 128
              , 128
              , 128
              ]
            , [ 1
              , 1
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 244
              , 1
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 238
              , 1
              , 255
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              , 128
              ]
            ]
        )


{-| How likely it is that the file gives each of those (section 13.4).
-}
updateProbabilities : FlatArray Int
updateProbabilities =
    FlatArray.fromList
        (List.concat
            [ [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 176
              , 246
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 223
              , 241
              , 252
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 249
              , 253
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 244
              , 252
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 234
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 246
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 239
              , 253
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 248
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 251
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 253
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 251
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 254
              , 253
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 250
              , 255
              , 254
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 217
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 225
              , 252
              , 241
              , 253
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 234
              , 250
              , 241
              , 250
              , 253
              , 255
              , 253
              , 254
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 223
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 238
              , 253
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 248
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 249
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 247
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 253
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 252
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 254
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 250
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 186
              , 251
              , 250
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 234
              , 251
              , 244
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 251
              , 251
              , 243
              , 253
              , 254
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 253
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 236
              , 253
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 251
              , 253
              , 253
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 248
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 250
              , 254
              , 252
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 248
              , 254
              , 249
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 253
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 246
              , 253
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 252
              , 254
              , 251
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 254
              , 252
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 248
              , 254
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 253
              , 255
              , 254
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 251
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 245
              , 251
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 253
              , 253
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 251
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 252
              , 253
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 252
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 249
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 253
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 250
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            , [ 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 254
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              , 255
              ]
            ]
        )


{-| The probabilities of a 4 x 4 block's mode (section 11.5): 9 for each mode of the block above (a
row here for each) and the one to the left.
-}
modeProbabilities : FlatArray Int
modeProbabilities =
    FlatArray.fromList
        (List.concat
            [ [ 231
              , 120
              , 48
              , 89
              , 115
              , 113
              , 120
              , 152
              , 112
              , 152
              , 179
              , 64
              , 126
              , 170
              , 118
              , 46
              , 70
              , 95
              , 175
              , 69
              , 143
              , 80
              , 85
              , 82
              , 72
              , 155
              , 103
              , 56
              , 58
              , 10
              , 171
              , 218
              , 189
              , 17
              , 13
              , 152
              , 114
              , 26
              , 17
              , 163
              , 44
              , 195
              , 21
              , 10
              , 173
              , 121
              , 24
              , 80
              , 195
              , 26
              , 62
              , 44
              , 64
              , 85
              , 144
              , 71
              , 10
              , 38
              , 171
              , 213
              , 144
              , 34
              , 26
              , 170
              , 46
              , 55
              , 19
              , 136
              , 160
              , 33
              , 206
              , 71
              , 63
              , 20
              , 8
              , 114
              , 114
              , 208
              , 12
              , 9
              , 226
              , 81
              , 40
              , 11
              , 96
              , 182
              , 84
              , 29
              , 16
              , 36
              ]
            , [ 134
              , 183
              , 89
              , 137
              , 98
              , 101
              , 106
              , 165
              , 148
              , 72
              , 187
              , 100
              , 130
              , 157
              , 111
              , 32
              , 75
              , 80
              , 66
              , 102
              , 167
              , 99
              , 74
              , 62
              , 40
              , 234
              , 128
              , 41
              , 53
              , 9
              , 178
              , 241
              , 141
              , 26
              , 8
              , 107
              , 74
              , 43
              , 26
              , 146
              , 73
              , 166
              , 49
              , 23
              , 157
              , 65
              , 38
              , 105
              , 160
              , 51
              , 52
              , 31
              , 115
              , 128
              , 104
              , 79
              , 12
              , 27
              , 217
              , 255
              , 87
              , 17
              , 7
              , 87
              , 68
              , 71
              , 44
              , 114
              , 51
              , 15
              , 186
              , 23
              , 47
              , 41
              , 14
              , 110
              , 182
              , 183
              , 21
              , 17
              , 194
              , 66
              , 45
              , 25
              , 102
              , 197
              , 189
              , 23
              , 18
              , 22
              ]
            , [ 88
              , 88
              , 147
              , 150
              , 42
              , 46
              , 45
              , 196
              , 205
              , 43
              , 97
              , 183
              , 117
              , 85
              , 38
              , 35
              , 179
              , 61
              , 39
              , 53
              , 200
              , 87
              , 26
              , 21
              , 43
              , 232
              , 171
              , 56
              , 34
              , 51
              , 104
              , 114
              , 102
              , 29
              , 93
              , 77
              , 39
              , 28
              , 85
              , 171
              , 58
              , 165
              , 90
              , 98
              , 64
              , 34
              , 22
              , 116
              , 206
              , 23
              , 34
              , 43
              , 166
              , 73
              , 107
              , 54
              , 32
              , 26
              , 51
              , 1
              , 81
              , 43
              , 31
              , 68
              , 25
              , 106
              , 22
              , 64
              , 171
              , 36
              , 225
              , 114
              , 34
              , 19
              , 21
              , 102
              , 132
              , 188
              , 16
              , 76
              , 124
              , 62
              , 18
              , 78
              , 95
              , 85
              , 57
              , 50
              , 48
              , 51
              ]
            , [ 193
              , 101
              , 35
              , 159
              , 215
              , 111
              , 89
              , 46
              , 111
              , 60
              , 148
              , 31
              , 172
              , 219
              , 228
              , 21
              , 18
              , 111
              , 112
              , 113
              , 77
              , 85
              , 179
              , 255
              , 38
              , 120
              , 114
              , 40
              , 42
              , 1
              , 196
              , 245
              , 209
              , 10
              , 25
              , 109
              , 88
              , 43
              , 29
              , 140
              , 166
              , 213
              , 37
              , 43
              , 154
              , 61
              , 63
              , 30
              , 155
              , 67
              , 45
              , 68
              , 1
              , 209
              , 100
              , 80
              , 8
              , 43
              , 154
              , 1
              , 51
              , 26
              , 71
              , 142
              , 78
              , 78
              , 16
              , 255
              , 128
              , 34
              , 197
              , 171
              , 41
              , 40
              , 5
              , 102
              , 211
              , 183
              , 4
              , 1
              , 221
              , 51
              , 50
              , 17
              , 168
              , 209
              , 192
              , 23
              , 25
              , 82
              ]
            , [ 138
              , 31
              , 36
              , 171
              , 27
              , 166
              , 38
              , 44
              , 229
              , 67
              , 87
              , 58
              , 169
              , 82
              , 115
              , 26
              , 59
              , 179
              , 63
              , 59
              , 90
              , 180
              , 59
              , 166
              , 93
              , 73
              , 154
              , 40
              , 40
              , 21
              , 116
              , 143
              , 209
              , 34
              , 39
              , 175
              , 47
              , 15
              , 16
              , 183
              , 34
              , 223
              , 49
              , 45
              , 183
              , 46
              , 17
              , 33
              , 183
              , 6
              , 98
              , 15
              , 32
              , 183
              , 57
              , 46
              , 22
              , 24
              , 128
              , 1
              , 54
              , 17
              , 37
              , 65
              , 32
              , 73
              , 115
              , 28
              , 128
              , 23
              , 128
              , 205
              , 40
              , 3
              , 9
              , 115
              , 51
              , 192
              , 18
              , 6
              , 223
              , 87
              , 37
              , 9
              , 115
              , 59
              , 77
              , 64
              , 21
              , 47
              ]
            , [ 104
              , 55
              , 44
              , 218
              , 9
              , 54
              , 53
              , 130
              , 226
              , 64
              , 90
              , 70
              , 205
              , 40
              , 41
              , 23
              , 26
              , 57
              , 54
              , 57
              , 112
              , 184
              , 5
              , 41
              , 38
              , 166
              , 213
              , 30
              , 34
              , 26
              , 133
              , 152
              , 116
              , 10
              , 32
              , 134
              , 39
              , 19
              , 53
              , 221
              , 26
              , 114
              , 32
              , 73
              , 255
              , 31
              , 9
              , 65
              , 234
              , 2
              , 15
              , 1
              , 118
              , 73
              , 75
              , 32
              , 12
              , 51
              , 192
              , 255
              , 160
              , 43
              , 51
              , 88
              , 31
              , 35
              , 67
              , 102
              , 85
              , 55
              , 186
              , 85
              , 56
              , 21
              , 23
              , 111
              , 59
              , 205
              , 45
              , 37
              , 192
              , 55
              , 38
              , 70
              , 124
              , 73
              , 102
              , 1
              , 34
              , 98
              ]
            , [ 125
              , 98
              , 42
              , 88
              , 104
              , 85
              , 117
              , 175
              , 82
              , 95
              , 84
              , 53
              , 89
              , 128
              , 100
              , 113
              , 101
              , 45
              , 75
              , 79
              , 123
              , 47
              , 51
              , 128
              , 81
              , 171
              , 1
              , 57
              , 17
              , 5
              , 71
              , 102
              , 57
              , 53
              , 41
              , 49
              , 38
              , 33
              , 13
              , 121
              , 57
              , 73
              , 26
              , 1
              , 85
              , 41
              , 10
              , 67
              , 138
              , 77
              , 110
              , 90
              , 47
              , 114
              , 115
              , 21
              , 2
              , 10
              , 102
              , 255
              , 166
              , 23
              , 6
              , 101
              , 29
              , 16
              , 10
              , 85
              , 128
              , 101
              , 196
              , 26
              , 57
              , 18
              , 10
              , 102
              , 102
              , 213
              , 34
              , 20
              , 43
              , 117
              , 20
              , 15
              , 36
              , 163
              , 128
              , 68
              , 1
              , 26
              ]
            , [ 102
              , 61
              , 71
              , 37
              , 34
              , 53
              , 31
              , 243
              , 192
              , 69
              , 60
              , 71
              , 38
              , 73
              , 119
              , 28
              , 222
              , 37
              , 68
              , 45
              , 128
              , 34
              , 1
              , 47
              , 11
              , 245
              , 171
              , 62
              , 17
              , 19
              , 70
              , 146
              , 85
              , 55
              , 62
              , 70
              , 37
              , 43
              , 37
              , 154
              , 100
              , 163
              , 85
              , 160
              , 1
              , 63
              , 9
              , 92
              , 136
              , 28
              , 64
              , 32
              , 201
              , 85
              , 75
              , 15
              , 9
              , 9
              , 64
              , 255
              , 184
              , 119
              , 16
              , 86
              , 6
              , 28
              , 5
              , 64
              , 255
              , 25
              , 248
              , 1
              , 56
              , 8
              , 17
              , 132
              , 137
              , 255
              , 55
              , 116
              , 128
              , 58
              , 15
              , 20
              , 82
              , 135
              , 57
              , 26
              , 121
              , 40
              ]
            , [ 164
              , 50
              , 31
              , 137
              , 154
              , 133
              , 25
              , 35
              , 218
              , 51
              , 103
              , 44
              , 131
              , 131
              , 123
              , 31
              , 6
              , 158
              , 86
              , 40
              , 64
              , 135
              , 148
              , 224
              , 45
              , 183
              , 128
              , 22
              , 26
              , 17
              , 131
              , 240
              , 154
              , 14
              , 1
              , 209
              , 45
              , 16
              , 21
              , 91
              , 64
              , 222
              , 7
              , 1
              , 197
              , 56
              , 21
              , 39
              , 155
              , 60
              , 138
              , 23
              , 102
              , 213
              , 83
              , 12
              , 13
              , 54
              , 192
              , 255
              , 68
              , 47
              , 28
              , 85
              , 26
              , 85
              , 85
              , 128
              , 128
              , 32
              , 146
              , 171
              , 18
              , 11
              , 7
              , 63
              , 144
              , 171
              , 4
              , 4
              , 246
              , 35
              , 27
              , 10
              , 146
              , 174
              , 171
              , 12
              , 26
              , 128
              ]
            , [ 190
              , 80
              , 35
              , 99
              , 180
              , 80
              , 126
              , 54
              , 45
              , 85
              , 126
              , 47
              , 87
              , 176
              , 51
              , 41
              , 20
              , 32
              , 101
              , 75
              , 128
              , 139
              , 118
              , 146
              , 116
              , 128
              , 85
              , 56
              , 41
              , 15
              , 176
              , 236
              , 85
              , 37
              , 9
              , 62
              , 71
              , 30
              , 17
              , 119
              , 118
              , 255
              , 17
              , 18
              , 138
              , 101
              , 38
              , 60
              , 138
              , 55
              , 70
              , 43
              , 26
              , 142
              , 146
              , 36
              , 19
              , 30
              , 171
              , 255
              , 97
              , 27
              , 20
              , 138
              , 45
              , 61
              , 62
              , 219
              , 1
              , 81
              , 188
              , 64
              , 32
              , 41
              , 20
              , 117
              , 151
              , 142
              , 20
              , 21
              , 163
              , 112
              , 19
              , 12
              , 61
              , 195
              , 128
              , 48
              , 4
              , 24
              ]
            ]
        )


{-| The size of a step of a DC coefficient, for each quantizer index (section 14.1).
-}
dcSteps : FlatArray Int
dcSteps =
    FlatArray.fromList
        (List.concat
            [ [ 4
              , 5
              , 6
              , 7
              , 8
              , 9
              , 10
              , 10
              , 11
              , 12
              , 13
              , 14
              , 15
              , 16
              , 17
              , 17
              , 18
              , 19
              , 20
              , 20
              , 21
              , 21
              , 22
              , 22
              , 23
              , 23
              , 24
              , 25
              , 25
              , 26
              , 27
              , 28
              ]
            , [ 29
              , 30
              , 31
              , 32
              , 33
              , 34
              , 35
              , 36
              , 37
              , 37
              , 38
              , 39
              , 40
              , 41
              , 42
              , 43
              , 44
              , 45
              , 46
              , 46
              , 47
              , 48
              , 49
              , 50
              , 51
              , 52
              , 53
              , 54
              , 55
              , 56
              , 57
              , 58
              ]
            , [ 59
              , 60
              , 61
              , 62
              , 63
              , 64
              , 65
              , 66
              , 67
              , 68
              , 69
              , 70
              , 71
              , 72
              , 73
              , 74
              , 75
              , 76
              , 76
              , 77
              , 78
              , 79
              , 80
              , 81
              , 82
              , 83
              , 84
              , 85
              , 86
              , 87
              , 88
              , 89
              ]
            , [ 91
              , 93
              , 95
              , 96
              , 98
              , 100
              , 101
              , 102
              , 104
              , 106
              , 108
              , 110
              , 112
              , 114
              , 116
              , 118
              , 122
              , 124
              , 126
              , 128
              , 130
              , 132
              , 134
              , 136
              , 138
              , 140
              , 143
              , 145
              , 148
              , 151
              , 154
              , 157
              ]
            ]
        )


{-| The same for the other coefficients.
-}
acSteps : FlatArray Int
acSteps =
    FlatArray.fromList
        (List.concat
            [ [ 4
              , 5
              , 6
              , 7
              , 8
              , 9
              , 10
              , 11
              , 12
              , 13
              , 14
              , 15
              , 16
              , 17
              , 18
              , 19
              , 20
              , 21
              , 22
              , 23
              , 24
              , 25
              , 26
              , 27
              , 28
              , 29
              , 30
              , 31
              , 32
              , 33
              , 34
              , 35
              ]
            , [ 36
              , 37
              , 38
              , 39
              , 40
              , 41
              , 42
              , 43
              , 44
              , 45
              , 46
              , 47
              , 48
              , 49
              , 50
              , 51
              , 52
              , 53
              , 54
              , 55
              , 56
              , 57
              , 58
              , 60
              , 62
              , 64
              , 66
              , 68
              , 70
              , 72
              , 74
              , 76
              ]
            , [ 78
              , 80
              , 82
              , 84
              , 86
              , 88
              , 90
              , 92
              , 94
              , 96
              , 98
              , 100
              , 102
              , 104
              , 106
              , 108
              , 110
              , 112
              , 114
              , 116
              , 119
              , 122
              , 125
              , 128
              , 131
              , 134
              , 137
              , 140
              , 143
              , 146
              , 149
              , 152
              ]
            , [ 155
              , 158
              , 161
              , 164
              , 167
              , 170
              , 173
              , 177
              , 181
              , 185
              , 189
              , 193
              , 197
              , 201
              , 205
              , 209
              , 213
              , 217
              , 221
              , 225
              , 229
              , 234
              , 239
              , 245
              , 249
              , 254
              , 259
              , 264
              , 269
              , 274
              , 279
              , 284
              ]
            ]
        )
