module Inflate exposing (Rows, zlib)

{-| DEFLATE decompression (RFC 1951), as in zlib streams (RFC 1950) such as a PNG's
pixels. After Mark Adler's puff.c, with a table for the short Huffman codes.

The compressed bytes are read as 32-bit words (ByteWords.elm). What comes out is handed
over a row at a time, as soon as each row is there (`Rows`), and only the last 32 KiB
(what a back reference can reach) and the row being made are kept: a big picture never
has all its bytes in memory at once.

-}

import Array
import Bitwise
import ByteWords
import Bytes
import FlatArray


{-| How the output is cut into rows: how long the next row is (0 when no more are
wanted, which ends decompression there), and what to do with each row.
-}
type alias Rows acc =
    { next : acc -> Int
    , row : List Int -> acc -> acc
    }


{-| A zlib stream: a 2-byte header, the DEFLATE data, and a checksum (not checked).
`longestRow` is the longest row `next` asks for. Nothing if the header isn't zlib's, or the
data is broken or ends before all the rows are there.
-}
zlib : Int -> Rows acc -> acc -> Bytes.Bytes -> Maybe acc
zlib longestRow rows acc bytes =
    let
        words =
            ByteWords.fromBytes bytes

        cmf =
            ByteWords.byteAt 0 words

        flg =
            ByteWords.byteAt 1 words

        slots =
            (32768 + longestRow) // pageSize + 3

        context =
            { words = words, bits = Bytes.width bytes * 8, rows = rows, slots = slots }
    in
    if Bytes.width bytes >= 2 && Bitwise.and cmf 0x0F == 8 && modBy 31 (cmf * 256 + flg) == 0 && Bitwise.and flg 0x20 == 0 then
        let
            out =
                { ring = Array.repeat slots FlatArray.empty
                , size = 0
                , rowStart = 0
                , rowLength = rows.next acc
                , acc = acc
                }
        in
        if out.rowLength <= 0 then
            Just acc

        else
            blocks context { pos = 16, cur = [], curLen = 0, out = out }

    else
        Nothing


type alias Context acc =
    { words : FlatArray.FlatArray Int
    , bits : Int
    , rows : Rows acc
    , slots : Int
    }


{-| The output so far: its last pages (page `p` at `modBy slots p`, its bytes last
first), how many bytes are in them, and where the next row starts.
-}
type alias Out acc =
    { ring : Array.Array (FlatArray.FlatArray Int)
    , size : Int
    , rowStart : Int
    , rowLength : Int
    , acc : acc
    }


{-| Where decoding is: the bit it reads next, the bytes of the page being filled (the
last first), and the output before them.
-}
type alias State acc =
    { pos : Int
    , cur : List Int
    , curLen : Int
    , out : Out acc
    }


type Progress acc
    = Going (State acc)
    | Finished acc
    | Broken


{-| Bytes a page holds.
-}
pageSize : Int
pageSize =
    64


blocks : Context acc -> State acc -> Maybe acc
blocks context state =
    if state.pos + 3 > context.bits then
        Nothing

    else
        let
            last =
                peek context.words state.pos 1

            progress =
                case peek context.words (state.pos + 1) 2 of
                    0 ->
                        stored context { state | pos = state.pos + 3 }

                    1 ->
                        codes context fixedLengths fixedDistances (state.pos + 3) state.cur state.curLen state.out 0 0

                    2 ->
                        case dynamicTables context.words (state.pos + 3) of
                            Just ( pos, lengths, distances ) ->
                                codes context lengths distances pos state.cur state.curLen state.out 0 0

                            Nothing ->
                                Broken

                    _ ->
                        Broken
        in
        case progress of
            Going next ->
                if last == 1 then
                    -- The rest of the last page.
                    case flush context next.cur next.curLen next.out of
                        Finished acc ->
                            Just acc

                        _ ->
                            Nothing

                else
                    blocks context next

            Finished acc ->
                Just acc

            Broken ->
                Nothing


{-| Ends the page being filled: it goes into the ring, and every row now complete goes out.
Finished once no more rows are wanted.
-}
flush : Context acc -> List Int -> Int -> Out acc -> Progress acc
flush context cur curLen out =
    let
        filled =
            rowsOut context
                { out
                    | ring = Array.set (modBy context.slots (out.size // pageSize)) (FlatArray.fromList cur) out.ring
                    , size = out.size + curLen
                }
    in
    if filled.rowLength <= 0 then
        Finished filled.acc

    else
        Going { pos = 0, cur = [], curLen = 0, out = filled }


rowsOut : Context acc -> Out acc -> Out acc
rowsOut context out =
    if out.rowLength > 0 && out.rowStart + out.rowLength <= out.size then
        let
            acc =
                context.rows.row (ringSlice context.slots out.ring out.rowStart (out.rowStart + out.rowLength)) out.acc
        in
        rowsOut context
            { out
                | acc = acc
                , rowStart = out.rowStart + out.rowLength
                , rowLength = context.rows.next acc
            }

    else
        out


{-| The output from `start` up to `end`, from the ring, as a list: made from its end
back, a page at a time.
-}
ringSlice : Int -> Array.Array (FlatArray.FlatArray Int) -> Int -> Int -> List Int
ringSlice slots ring start end =
    ringSliceHelp slots ring start ((end - 1) // pageSize) end []


ringSliceHelp : Int -> Array.Array (FlatArray.FlatArray Int) -> Int -> Int -> Int -> List Int -> List Int
ringSliceHelp slots ring start page end done =
    let
        first =
            page * pageSize
    in
    if first + pageSize <= start then
        done

    else
        case Array.get (modBy slots page) ring of
            Just reversed ->
                let
                    -- The page's bytes are last first: byte `first + i` is at `length - 1 - i`.
                    last =
                        FlatArray.length reversed - 1
                in
                ringSliceHelp slots
                    ring
                    start
                    (page - 1)
                    end
                    (FlatArray.foldl (::) done (FlatArray.slice (last - (min end (first + pageSize) - 1 - first)) (last - (max start first - first) + 1) reversed))

            Nothing ->
                done


{-| The output byte at this index, from the ring (so one of the last pages).
-}
ringByte : Int -> Array.Array (FlatArray.FlatArray Int) -> Int -> Int
ringByte slots ring index =
    case Array.get (modBy slots (index // pageSize)) ring of
        Just reversed ->
            FlatArray.get (FlatArray.length reversed - 1 - modBy pageSize index) reversed |> Maybe.withDefault 0

        Nothing ->
            0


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



-- READING BITS


word : Int -> FlatArray.FlatArray Int -> Int
word k words =
    FlatArray.get k words |> Maybe.withDefault 0


{-| `n` bits (at most 16) from this bit on, the first the lowest: bits are taken from each
byte lowest first.
-}
peek : FlatArray.FlatArray Int -> Int -> Int -> Int
peek words pos n =
    let
        k =
            Bitwise.shiftRightBy 5 pos

        off =
            Bitwise.and pos 31

        low =
            Bitwise.shiftRightZfBy off (word k words)

        value =
            if off + n > 32 then
                low + Bitwise.shiftLeftBy (32 - off) (Bitwise.and 0xFFFF (word (k + 1) words))

            else
                low
    in
    Bitwise.and value (Bitwise.shiftLeftBy n 1 - 1)



-- STORED BLOCKS


stored : Context acc -> State acc -> Progress acc
stored context state =
    let
        byte =
            (state.pos + 7) // 8

        length =
            peek context.words (byte * 8) 16

        complement =
            peek context.words (byte * 8 + 16) 16
    in
    if length + complement /= 0xFFFF || (byte + 4 + length) * 8 > context.bits then
        Broken

    else
        storedBytes context (byte + 4) length state.cur state.curLen state.out


storedBytes : Context acc -> Int -> Int -> List Int -> Int -> Out acc -> Progress acc
storedBytes context at left cur curLen out =
    if left <= 0 then
        Going { pos = at * 8, cur = cur, curLen = curLen, out = out }

    else
        let
            byte =
                ByteWords.byteAt at context.words
        in
        if curLen == pageSize - 1 then
            case flush context (byte :: cur) pageSize out of
                Going flushed ->
                    storedBytes context (at + 1) (left - 1) [] 0 flushed.out

                done ->
                    done

        else
            storedBytes context (at + 1) (left - 1) (byte :: cur) (curLen + 1) out



-- HUFFMAN CODES


{-| A canonical Huffman code: how many codes of each length (1 to 15), the symbols in
order of their codes, and `fast`: for each 9 bits, `symbol + 1024 * length` of the code
they start with, or 0 when that code is longer.
-}
type alias Huffman =
    { counts : FlatArray.FlatArray Int
    , symbols : FlatArray.FlatArray Int
    , fast : FlatArray.FlatArray Int
    }


fastBits : Int
fastBits =
    9


{-| The code from each symbol's code length (0 for a symbol not used).
-}
huffman : List Int -> Huffman
huffman lengths =
    let
        used : List ( Int, Int )
        used =
            List.indexedMap (\symbol length -> ( length, symbol )) lengths
                |> List.filter (\( length, _ ) -> length > 0)
                |> List.sort

        counts =
            List.foldl
                (\( length, _ ) array -> Array.set length ((Array.get length array |> Maybe.withDefault 0) + 1) array)
                (Array.repeat 16 0)
                used
                |> FlatArray.fromArray

        symbols =
            FlatArray.fromList (List.map Tuple.second used)
    in
    { counts = counts
    , symbols = symbols
    , fast =
        FlatArray.initialize (2 ^ fastBits)
            (\bitsAhead ->
                slowSymbol counts symbols (\i -> Bitwise.and 1 (Bitwise.shiftRightBy i bitsAhead)) fastBits 1 0 0 0
                    |> max 0
            )
    }


{-| The next symbol and its code's length, as `symbol + 1024 * length`; -1 if the bits
there aren't a code.
-}
decodeSymbol : FlatArray.FlatArray Int -> Huffman -> Int -> Int
decodeSymbol words table pos =
    let
        fast =
            word (peek words pos fastBits) table.fast
    in
    if fast > 0 then
        fast

    else
        slowSymbol table.counts table.symbols (\i -> peek words (pos + i) 1) 15 1 0 0 0


{-| A code read a bit at a time (`bitAt i` is its bit `i`), at most `maxLength` bits.
-}
slowSymbol : FlatArray.FlatArray Int -> FlatArray.FlatArray Int -> (Int -> Int) -> Int -> Int -> Int -> Int -> Int -> Int
slowSymbol counts symbols bitAt maxLength length code0 first index =
    if length > maxLength then
        -1

    else
        let
            code =
                code0 + bitAt (length - 1)

            count =
                word length counts
        in
        if code - count < first then
            case FlatArray.get (index + code - first) symbols of
                Just symbol ->
                    symbol + 1024 * length

                Nothing ->
                    -1

        else
            slowSymbol counts symbols bitAt maxLength (length + 1) (code * 2) ((first + count) * 2) (index + count)


fixedLengths : Huffman
fixedLengths =
    huffman
        (List.repeat 144 8 ++ List.repeat 112 9 ++ List.repeat 24 7 ++ List.repeat 8 8)


fixedDistances : Huffman
fixedDistances =
    huffman (List.repeat 30 5)


{-| The order code length codes' lengths come in.
-}
codeLengthOrder : List Int
codeLengthOrder =
    [ 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 ]


dynamicTables : FlatArray.FlatArray Int -> Int -> Maybe ( Int, Huffman, Huffman )
dynamicTables words pos =
    let
        literals =
            peek words pos 5 + 257

        distances =
            peek words (pos + 5) 5 + 1

        codeLengthCount =
            peek words (pos + 10) 4 + 4

        codeLengthLengths : Array.Array Int
        codeLengthLengths =
            List.foldl
                (\( i, symbol ) array -> Array.set symbol (peek words (pos + 14 + 3 * i) 3) array)
                (Array.repeat 19 0)
                (List.indexedMap Tuple.pair (List.take codeLengthCount codeLengthOrder))

        codeLengths =
            huffman (Array.toList codeLengthLengths)
    in
    if literals > 286 || distances > 30 then
        Nothing

    else
        case readLengths words codeLengths (pos + 14 + 3 * codeLengthCount) (literals + distances) [] of
            Just ( pos2, lengths ) ->
                Just
                    ( pos2
                    , huffman (List.take literals lengths)
                    , huffman (List.drop literals lengths)
                    )

            Nothing ->
                Nothing


{-| `n` code lengths, coded with the code length code (with its repeats and runs of zeros).
-}
readLengths : FlatArray.FlatArray Int -> Huffman -> Int -> Int -> List Int -> Maybe ( Int, List Int )
readLengths words table pos n reversed =
    if n <= 0 then
        if n == 0 then
            Just ( pos, List.reverse reversed )

        else
            Nothing

    else
        let
            found =
                decodeSymbol words table pos

            symbol =
                Bitwise.and found 1023

            pos2 =
                pos + Bitwise.shiftRightBy 10 found
        in
        if found < 0 then
            Nothing

        else if symbol < 16 then
            readLengths words table pos2 (n - 1) (symbol :: reversed)

        else if symbol == 16 then
            case reversed of
                previous :: _ ->
                    let
                        repeat =
                            3 + peek words pos2 2
                    in
                    readLengths words table (pos2 + 2) (n - repeat) (List.repeat repeat previous ++ reversed)

                [] ->
                    Nothing

        else if symbol == 17 then
            let
                repeat =
                    3 + peek words pos2 3
            in
            readLengths words table (pos2 + 3) (n - repeat) (List.repeat repeat 0 ++ reversed)

        else
            let
                repeat =
                    11 + peek words pos2 7
            in
            readLengths words table (pos2 + 7) (n - repeat) (List.repeat repeat 0 ++ reversed)



-- COMPRESSED DATA


lengthBases : FlatArray.FlatArray Int
lengthBases =
    FlatArray.fromList [ 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 ]


lengthExtras : FlatArray.FlatArray Int
lengthExtras =
    FlatArray.fromList [ 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 ]


distanceBases : FlatArray.FlatArray Int
distanceBases =
    FlatArray.fromList [ 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 ]


distanceExtras : FlatArray.FlatArray Int
distanceExtras =
    FlatArray.fromList [ 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 ]


{-| A block's codes, up to its end code. While `left` is above 0 it is copying a back
reference: `left` more bytes from `distance` back. (One function rather than two that
call each other, so that it is a loop in JavaScript too.)
-}
codes : Context acc -> Huffman -> Huffman -> Int -> List Int -> Int -> Out acc -> Int -> Int -> Progress acc
codes context lengths distances pos cur curLen out distance left =
    if left > 0 then
        let
            byte =
                if distance <= curLen then
                    listAt (distance - 1) cur

                else
                    ringByte context.slots out.ring (out.size + curLen - distance)
        in
        if curLen == pageSize - 1 then
            case flush context (byte :: cur) pageSize out of
                Going flushed ->
                    codes context lengths distances pos [] 0 flushed.out distance (left - 1)

                done ->
                    done

        else
            codes context lengths distances pos (byte :: cur) (curLen + 1) out distance (left - 1)

    else if pos > context.bits then
        Broken

    else
        let
            found =
                decodeSymbol context.words lengths pos

            symbol =
                Bitwise.and found 1023

            pos2 =
                pos + Bitwise.shiftRightBy 10 found
        in
        if found < 0 then
            Broken

        else if symbol < 256 then
            if curLen == pageSize - 1 then
                case flush context (symbol :: cur) pageSize out of
                    Going flushed ->
                        codes context lengths distances pos2 [] 0 flushed.out 0 0

                    done ->
                        done

            else
                codes context lengths distances pos2 (symbol :: cur) (curLen + 1) out 0 0

        else if symbol == 256 then
            Going { pos = pos2, cur = cur, curLen = curLen, out = out }

        else
            let
                lengthExtra =
                    word (symbol - 257) lengthExtras

                length =
                    word (symbol - 257) lengthBases + peek context.words pos2 lengthExtra

                foundDistance =
                    decodeSymbol context.words distances (pos2 + lengthExtra)

                distanceSymbol =
                    Bitwise.and foundDistance 1023

                pos3 =
                    pos2 + lengthExtra + Bitwise.shiftRightBy 10 foundDistance

                distanceExtra =
                    word distanceSymbol distanceExtras

                back =
                    word distanceSymbol distanceBases + peek context.words pos3 distanceExtra
            in
            if symbol > 285 || foundDistance < 0 || distanceSymbol >= 30 || back > out.size + curLen then
                Broken

            else
                codes context lengths distances (pos3 + distanceExtra) cur curLen out back length
