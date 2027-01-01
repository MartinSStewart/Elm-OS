module WebPEncode exposing (encode)

{-| Writes pictures as lossless WebP files (VP8L, RFC 9649), which WebP.elm, Pillow, browsers
and GitHub read. What Paint saves pictures as.

There are no transforms. The pixels are coded with one group of Huffman codes made for
them, a colour cache (so a colour seen lately costs a few bits) and the only repeats that
it looks for are the ones drawings are full of: a run of pixels the same as the one to
their left, or the same as the ones above them.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Encode
import Image
import WebP


{-| The WebP file of the pixels (each 0xRRGGBBAA, row by row; at most 16384 across and
down).
-}
encode : Image.Pixels -> Bytes
encode picture =
    let
        pixels : Array Int
        pixels =
            Image.toArray picture

        argb : Array Int
        argb =
            Array.map (\p -> p // 256 + modBy 256 p * 16777216) pixels

        opaque : Bool
        opaque =
            List.all (\p -> modBy 256 p == 255) (Array.toList pixels)

        tokens : List Token
        tokens =
            tokenize picture.width argb

        codes : Codes
        codes =
            makeCodes tokens

        bits : Writer
        bits =
            { pending = 0, count = 0, out = [] }
                |> writeBits 8 0x2F
                |> writeBits 14 (picture.width - 1)
                |> writeBits 14 (picture.height - 1)
                |> writeBits 1
                    (if opaque then
                        0

                     else
                        1
                    )
                |> writeBits 3 0
                -- No transforms.
                |> writeBits 1 0
                -- A colour cache.
                |> writeBits 1 1
                |> writeBits 4 cacheBits
                -- One group of codes for the whole picture.
                |> writeBits 1 0
                |> writeLengths codes.green.lengths
                |> writeLengths codes.red.lengths
                |> writeLengths codes.blue.lengths
                |> writeLengths codes.alpha.lengths
                |> writeLengths codes.distance.lengths
                |> (\w -> List.foldl (writeToken codes) w tokens)
                |> toByte

        data : List Int
        data =
            List.reverse bits.out

        size : Int
        size =
            List.length data

        pad : List Int
        pad =
            List.repeat (modBy 2 size) 0
    in
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            [ Bytes.Encode.string "RIFF"
            , Bytes.Encode.unsignedInt32 Bytes.LE (4 + 8 + size + List.length pad)
            , Bytes.Encode.string "WEBP"
            , Bytes.Encode.string "VP8L"
            , Bytes.Encode.unsignedInt32 Bytes.LE size
            , Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 (data ++ pad))
            ]
        )


{-| The colour cache has 2 ^ cacheBits colours.
-}
cacheBits : Int
cacheBits =
    6



-- PIXELS AS SYMBOLS


{-| How many of the plane distance codes (the nearest pixels above and to the left first)
copies are looked for from.
-}
nearbyCodes : Int
nearbyCodes =
    24


{-| A pixel as itself (0xAARRGGBB) or by its place in the colour cache, or a copy of
`length` pixels from the ones a plane distance code back (1 for a row up, 2 for one to
the left, and so on).
-}
type Token
    = Literal Int
    | Cached Int
    | Copy Int Int


tokenize : Int -> Array Int -> List Token
tokenize width pixels =
    let
        total : Int
        total =
            Array.length pixels

        at : Int -> Int
        at i =
            Array.get i pixels |> Maybe.withDefault 0

        -- How many pixels from `i` on are the same as `back` pixels before (at most 4096, the longest copy).
        runFrom : Int -> Int -> Int -> Int
        runFrom back i count =
            if count < 4096 && i < total && at i == at (i - back) then
                runFrom back (i + 1) (count + 1)

            else
                count

        -- The plane distance codes of the pixels nearby, with how far back each is.
        nearby : List ( Int, Int )
        nearby =
            List.range 1 nearbyCodes
                |> List.map (\code -> ( code, WebP.planeDistance width code ))

        remember : Int -> Array Int -> Array Int
        remember p cache =
            Array.set (WebP.cacheIndex cacheBits p) p cache

        rememberRun : Int -> Int -> Array Int -> Array Int
        rememberRun from length cache =
            if length <= 0 then
                cache

            else
                rememberRun (from + 1) (length - 1) (remember (at from) cache)

        go : Int -> Array Int -> List Token -> List Token
        go i cache done =
            if i >= total then
                List.reverse done

            else
                let
                    -- The longest copy from one of the nearby places, the first of those as long.
                    best : { length : Int, code : Int }
                    best =
                        List.foldl
                            (\( code, back ) found ->
                                if back <= i then
                                    let
                                        length : Int
                                        length =
                                            runFrom back i 0
                                    in
                                    if length > found.length then
                                        { length = length, code = code }

                                    else
                                        found

                                else
                                    found
                            )
                            { length = 0, code = 0 }
                            nearby
                in
                if best.length >= 2 then
                    go (i + best.length) (rememberRun i best.length cache) (Copy best.length best.code :: done)

                else
                    let
                        p : Int
                        p =
                            at i

                        index : Int
                        index =
                            WebP.cacheIndex cacheBits p
                    in
                    if Array.get index cache == Just p then
                        go (i + 1) cache (Cached index :: done)

                    else
                        go (i + 1) (Array.set index p cache) (Literal p :: done)
    in
    go 0 (Array.repeat (2 ^ cacheBits) 0) []


{-| A length or distance (1 or more) as its prefix symbol, and the width and value of
the extra bits after it.
-}
prefixOf : Int -> { symbol : Int, extraBits : Int, extra : Int }
prefixOf value =
    if value <= 4 then
        { symbol = value - 1, extraBits = 0, extra = 0 }

    else
        let
            d : Int
            d =
                value - 1

            high : Int
            high =
                highBit d 0

            second : Int
            second =
                modBy 2 (d // 2 ^ (high - 1))
        in
        { symbol = 2 * high + second
        , extraBits = high - 1
        , extra = d - (2 + second) * 2 ^ (high - 1)
        }


{-| The place of n's highest set bit.
-}
highBit : Int -> Int -> Int
highBit n place =
    if n < 2 then
        place

    else
        highBit (n // 2) (place + 1)


channel : Int -> Int -> Int
channel place p =
    modBy 256 (p // 2 ^ place)



-- HUFFMAN CODES


{-| A prefix code: each symbol's code length (0 for one not used), and its bits as
written (the width is 0 when there is only one symbol, which takes no bits).
-}
type alias Code =
    { lengths : Array Int
    , bits : Array ( Int, Int )
    }


type alias Codes =
    { green : Code, red : Code, blue : Code, alpha : Code, distance : Code }


makeCodes : List Token -> Codes
makeCodes tokens =
    let
        add : Int -> Array Int -> Array Int
        add symbol counts =
            Array.set symbol ((Array.get symbol counts |> Maybe.withDefault 0) + 1) counts

        counted =
            List.foldl
                (\token c ->
                    case token of
                        Literal p ->
                            { c
                                | green = add (channel 8 p) c.green
                                , red = add (channel 16 p) c.red
                                , blue = add (channel 0 p) c.blue
                                , alpha = add (channel 24 p) c.alpha
                            }

                        Cached index ->
                            { c | green = add (280 + index) c.green }

                        Copy length distance ->
                            { c
                                | green = add (256 + (prefixOf length).symbol) c.green
                                , distance = add (prefixOf distance).symbol c.distance
                            }
                )
                { green = Array.repeat (280 + 2 ^ cacheBits) 0
                , red = Array.repeat 256 0
                , blue = Array.repeat 256 0
                , alpha = Array.repeat 256 0
                , distance = Array.repeat 40 0
                }
                tokens
    in
    { green = codeOf 15 counted.green
    , red = codeOf 15 counted.red
    , blue = codeOf 15 counted.blue
    , alpha = codeOf 15 counted.alpha
    , distance = codeOf 15 counted.distance
    }


codeOf : Int -> Array Int -> Code
codeOf limit counts =
    let
        lengths : Array Int
        lengths =
            codeLengths 64 limit counts

        used : List ( Int, Int )
        used =
            Array.toIndexedList lengths
                |> List.filter (\( _, length ) -> length > 0)
                |> List.map (\( symbol, length ) -> ( length, symbol ))
                |> List.sort

        assign : List ( Int, Int ) -> Int -> Int -> Array ( Int, Int ) -> Array ( Int, Int )
        assign left code previous done =
            case left of
                ( length, symbol ) :: rest ->
                    let
                        next : Int
                        next =
                            code * 2 ^ (length - previous)
                    in
                    assign rest (next + 1) length (Array.set symbol ( length, next ) done)

                [] ->
                    done
    in
    { lengths = lengths
    , bits =
        case used of
            [ _ ] ->
                Array.repeat (Array.length counts) ( 0, 0 )

            _ ->
                assign used 0 0 (Array.repeat (Array.length counts) ( 0, 0 ))
    }


{-| Huffman code lengths for these counts, at most `limit` long (counts are halved until
they fit). A single symbol gets length 1.
-}
codeLengths : Int -> Int -> Array Int -> Array Int
codeLengths stepsLeft limit counts =
    if stepsLeft <= 0 then
        Array.repeat (Array.length counts) 0

    else
        let
            none : Array Int
            none =
                Array.repeat (Array.length counts) 0

            leaves : List ( Int, List Int )
            leaves =
                Array.toIndexedList counts
                    |> List.filter (\( _, n ) -> n > 0)
                    |> List.map (\( symbol, n ) -> ( n, [ symbol ] ))
                    |> List.sortBy Tuple.first

            deeper : List Int -> Array Int -> Array Int
            deeper symbols depths =
                List.foldl (\s d -> Array.set s ((Array.get s d |> Maybe.withDefault 0) + 1) d) depths symbols

            merge : List ( Int, List Int ) -> Array Int -> Array Int
            merge trees depths =
                case trees of
                    ( a, aSymbols ) :: ( b, bSymbols ) :: rest ->
                        merge (insert ( a + b, aSymbols ++ bSymbols ) rest) (deeper aSymbols (deeper bSymbols depths))

                    _ ->
                        depths

            lengths : Array Int
            lengths =
                case leaves of
                    [ ( _, [ symbol ] ) ] ->
                        Array.set symbol 1 none

                    _ ->
                        merge leaves none
        in
        if Array.foldl max 0 lengths > limit then
            codeLengths (stepsLeft - 1) limit (Array.map (\n -> (n + 1) // 2) counts)

        else
            lengths


{-| Into a list sorted by weight, after the others of the same weight.
-}
insert : ( Int, List Int ) -> List ( Int, List Int ) -> List ( Int, List Int )
insert (( weight, _ ) as tree) trees =
    case trees of
        (( w, _ ) as first) :: rest ->
            if w <= weight then
                first :: insert tree rest

            else
                tree :: trees

        [] ->
            [ tree ]


codeLengthOrder : List Int
codeLengthOrder =
    [ 17, 18, 0, 1, 2, 3, 4, 5, 16, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 ]


{-| A code, as its symbols' lengths: a "simple" code for one symbol below 256 (or none),
otherwise the lengths themselves, run-length coded with a code of their own.
-}
writeLengths : Array Int -> Writer -> Writer
writeLengths lengths writer =
    let
        used : List Int
        used =
            Array.toIndexedList lengths
                |> List.filter (\( _, length ) -> length > 0)
                |> List.map Tuple.first
    in
    case used of
        [] ->
            writer |> writeBits 1 1 |> writeBits 1 0 |> writeBits 1 0 |> writeBits 1 0

        [ symbol ] ->
            if symbol < 2 then
                writer |> writeBits 1 1 |> writeBits 1 0 |> writeBits 1 0 |> writeBits 1 symbol

            else if symbol < 256 then
                writer |> writeBits 1 1 |> writeBits 1 0 |> writeBits 1 1 |> writeBits 8 symbol

            else
                writeNormal lengths writer

        _ ->
            writeNormal lengths writer


writeNormal : Array Int -> Writer -> Writer
writeNormal lengths writer =
    let
        runs : List { symbol : Int, extraBits : Int, extra : Int }
        runs =
            runLengths 8 (Array.toList lengths) []

        lengthCode : Code
        lengthCode =
            codeOf 7
                (List.foldl
                    (\run counts ->
                        Array.set run.symbol ((Array.get run.symbol counts |> Maybe.withDefault 0) + 1) counts
                    )
                    (Array.repeat 19 0)
                    runs
                )

        inOrder : List Int
        inOrder =
            List.map (\symbol -> Array.get symbol lengthCode.lengths |> Maybe.withDefault 0) codeLengthOrder

        written : Int
        written =
            max 4 (List.length (dropWhileZero (List.reverse inOrder)))
    in
    List.foldl
        (\run w ->
            w
                |> writeSymbol lengthCode run.symbol
                |> writeBits run.extraBits run.extra
        )
        (List.foldl (writeBits 3)
            (writer |> writeBits 1 0 |> writeBits 4 (written - 4))
            (List.take written inOrder)
            -- No max_symbol: lengths for the whole alphabet follow.
            |> writeBits 1 0
        )
        runs


dropWhileZero : List Int -> List Int
dropWhileZero list =
    case list of
        0 :: rest ->
            dropWhileZero rest

        _ ->
            list


{-| The code lengths as code length symbols: 0 to 15 for themselves, 16 to repeat the
last length that wasn't 0 (3 to 6 times), 17 and 18 for 3 to 10 and 11 to 138 zeros.
-}
runLengths :
    Int
    -> List Int
    -> List { symbol : Int, extraBits : Int, extra : Int }
    -> List { symbol : Int, extraBits : Int, extra : Int }
runLengths previous lengths done =
    case lengths of
        [] ->
            List.reverse done

        length :: _ ->
            let
                run : Int
                run =
                    countSame length lengths 0
            in
            if length == 0 && run >= 11 then
                let
                    n : Int
                    n =
                        min run 138
                in
                runLengths
                    previous
                    (List.drop (max 1 n) lengths)
                    ({ symbol = 18, extraBits = 7, extra = n - 11 } :: done)

            else if length == 0 && run >= 3 then
                let
                    n : Int
                    n =
                        min run 10
                in
                runLengths
                    previous
                    (List.drop (max 1 n) lengths)
                    ({ symbol = 17, extraBits = 3, extra = n - 3 } :: done)

            else if length /= 0 && length == previous && run >= 3 then
                let
                    n : Int
                    n =
                        min run 6
                in
                runLengths
                    previous
                    (List.drop (max 1 n) lengths)
                    ({ symbol = 16, extraBits = 2, extra = n - 3 } :: done)

            else
                runLengths
                    (if length /= 0 then
                        length

                     else
                        previous
                    )
                    (List.drop 1 lengths)
                    ({ symbol = length, extraBits = 0, extra = 0 } :: done)


countSame : Int -> List Int -> Int -> Int
countSame value list count =
    case list of
        first :: rest ->
            if first == value then
                countSame value rest (count + 1)

            else
                count

        [] ->
            count



-- WRITING BITS


{-| Bits on their way out, first bit lowest: `pending` holds `count` of them (fewer
than 8 between writes), `out` the bytes so far, last first.
-}
type alias Writer =
    { pending : Int
    , count : Int
    , out : List Int
    }


writeBits : Int -> Int -> Writer -> Writer
writeBits width value writer =
    flush
        { writer
            | pending = writer.pending + value * 2 ^ writer.count
            , count = writer.count + width
        }


flush : Writer -> Writer
flush writer =
    if writer.count >= 8 then
        flush
            { pending = writer.pending // 256
            , count = writer.count - 8
            , out = modBy 256 writer.pending :: writer.out
            }

    else
        writer


{-| Zero bits up to the end of the byte.
-}
toByte : Writer -> Writer
toByte writer =
    writeBits (modBy 8 (8 - writer.count)) 0 writer


{-| A symbol's code, which is read first bit highest.
-}
writeSymbol : Code -> Int -> Writer -> Writer
writeSymbol code symbol writer =
    let
        ( width, bits ) =
            Array.get symbol code.bits |> Maybe.withDefault ( 0, 0 )
    in
    writeBits width (reverseBits width bits 0) writer


reverseBits : Int -> Int -> Int -> Int
reverseBits width code reversed =
    if width <= 0 then
        reversed

    else
        reverseBits (width - 1) (code // 2) (reversed * 2 + modBy 2 code)


writeToken : Codes -> Token -> Writer -> Writer
writeToken codes token writer =
    case token of
        Literal p ->
            writer
                |> writeSymbol codes.green (channel 8 p)
                |> writeSymbol codes.red (channel 16 p)
                |> writeSymbol codes.blue (channel 0 p)
                |> writeSymbol codes.alpha (channel 24 p)

        Cached index ->
            writeSymbol codes.green (280 + index) writer

        Copy length distance ->
            let
                l =
                    prefixOf length

                d =
                    prefixOf distance
            in
            writer
                |> writeSymbol codes.green (256 + l.symbol)
                |> writeBits l.extraBits l.extra
                |> writeSymbol codes.distance d.symbol
                |> writeBits d.extraBits d.extra
