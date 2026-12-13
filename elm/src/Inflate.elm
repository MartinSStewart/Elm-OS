module Inflate exposing (zlib)

{-| DEFLATE decompression (RFC 1951), as in zlib streams (RFC 1950) such as a PNG's
pixels. Written after Mark Adler's puff.c: Huffman codes are decoded a bit at a time
from canonical code lengths, which is short and simple rather than fast.

The input is the compressed bytes as an Array of Ints, read by bit position, and the
output is the decompressed bytes, also an Array of Ints.

-}

import Array exposing (Array)
import Bitwise


{-| A zlib stream: a 2-byte header, the DEFLATE data, and a checksum (not checked).
Nothing if the header isn't zlib's, the data is broken or cut short, or it comes to more
than `limit` bytes.
-}
zlib : Int -> Array Int -> Maybe (Array Int)
zlib limit input =
    case ( Array.get 0 input, Array.get 1 input ) of
        ( Just cmf, Just flg ) ->
            if Bitwise.and cmf 0x0F == 8 && modBy 31 (cmf * 256 + flg) == 0 && Bitwise.and flg 0x20 == 0 then
                inflate limit input 16

            else
                Nothing

        _ ->
            Nothing


{-| Raw DEFLATE data, starting at this bit of the input, at most `limit` bytes of it.
-}
inflate : Int -> Array Int -> Int -> Maybe (Array Int)
inflate limit input start =
    blocks limit input start Array.empty


blocks : Int -> Array Int -> Int -> Array Int -> Maybe (Array Int)
blocks limit input pos output =
    let
        last =
            bits input pos 1

        kind =
            bits input (pos + 1) 2

        next result =
            case result of
                Just ( pos2, output2 ) ->
                    if Array.length output2 > limit then
                        Nothing

                    else if last == 1 then
                        Just output2

                    else
                        blocks limit input pos2 output2

                Nothing ->
                    Nothing
    in
    if pos + 3 > Array.length input * 8 then
        Nothing

    else
        case kind of
            0 ->
                next (stored input (pos + 3) output)

            1 ->
                next (codes limit input (pos + 3) fixedLengths fixedDistances output)

            2 ->
                case dynamicTables input (pos + 3) of
                    Just ( pos2, lengths, distances ) ->
                        next (codes limit input pos2 lengths distances output)

                    Nothing ->
                        Nothing

            _ ->
                Nothing



-- READING BITS


{-| The bit at this position: bits are taken from each byte lowest first.
-}
bit : Array Int -> Int -> Int
bit input pos =
    case Array.get (pos // 8) input of
        Just byte ->
            Bitwise.and 1 (Bitwise.shiftRightBy (modBy 8 pos) byte)

        Nothing ->
            0


{-| `n` bits from this position, the first the lowest.
-}
bits : Array Int -> Int -> Int -> Int
bits input pos n =
    bitsHelp input pos n 0 0


bitsHelp : Array Int -> Int -> Int -> Int -> Int -> Int
bitsHelp input pos n i value =
    if i >= n then
        value

    else
        bitsHelp input pos n (i + 1) (value + Bitwise.shiftLeftBy i (bit input (pos + i)))


byteAt : Array Int -> Int -> Int
byteAt input i =
    Array.get i input |> Maybe.withDefault 0



-- STORED BLOCKS


stored : Array Int -> Int -> Array Int -> Maybe ( Int, Array Int )
stored input pos output =
    let
        byte =
            (pos + 7) // 8

        length =
            byteAt input byte + 256 * byteAt input (byte + 1)

        complement =
            byteAt input (byte + 2) + 256 * byteAt input (byte + 3)
    in
    if length + complement /= 0xFFFF || byte + 4 + length > Array.length input then
        Nothing

    else
        Just
            ( (byte + 4 + length) * 8
            , Array.append output (Array.slice (byte + 4) (byte + 4 + length) input)
            )



-- HUFFMAN CODES


{-| A canonical Huffman code: how many codes of each length (1 to 15), and the symbols
in order of their codes.
-}
type alias Huffman =
    { counts : Array Int
    , symbols : Array Int
    }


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
    in
    { counts =
        List.foldl
            (\( length, _ ) counts -> Array.set length (byteAt counts length + 1) counts)
            (Array.repeat 16 0)
            used
    , symbols = Array.fromList (List.map Tuple.second used)
    }


{-| The next symbol, and the position after it.
-}
decodeSymbol : Array Int -> Huffman -> Int -> Maybe ( Int, Int )
decodeSymbol input table pos =
    decodeSymbolHelp input table pos 1 0 0 0


decodeSymbolHelp : Array Int -> Huffman -> Int -> Int -> Int -> Int -> Int -> Maybe ( Int, Int )
decodeSymbolHelp input table pos length code0 first index =
    if length > 15 || pos >= Array.length input * 8 then
        Nothing

    else
        let
            code =
                code0 + bit input pos

            count =
                byteAt table.counts length
        in
        if code - count < first then
            Array.get (index + code - first) table.symbols |> Maybe.map (\symbol -> ( symbol, pos + 1 ))

        else
            decodeSymbolHelp input table (pos + 1) (length + 1) (code * 2) ((first + count) * 2) (index + count)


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


dynamicTables : Array Int -> Int -> Maybe ( Int, Huffman, Huffman )
dynamicTables input pos =
    let
        literals =
            bits input pos 5 + 257

        distances =
            bits input (pos + 5) 5 + 1

        codeLengthCount =
            bits input (pos + 10) 4 + 4

        codeLengthLengths : Array Int
        codeLengthLengths =
            List.foldl
                (\( i, symbol ) array -> Array.set symbol (bits input (pos + 14 + 3 * i) 3) array)
                (Array.repeat 19 0)
                (List.indexedMap Tuple.pair (List.take codeLengthCount codeLengthOrder))

        codeLengths =
            huffman (Array.toList codeLengthLengths)
    in
    if literals > 286 || distances > 30 then
        Nothing

    else
        case readLengths input codeLengths (pos + 14 + 3 * codeLengthCount) (literals + distances) [] of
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
readLengths : Array Int -> Huffman -> Int -> Int -> List Int -> Maybe ( Int, List Int )
readLengths input table pos n reversed =
    if n <= 0 then
        if n == 0 then
            Just ( pos, List.reverse reversed )

        else
            Nothing

    else
        case decodeSymbol input table pos of
            Just ( symbol, pos2 ) ->
                if symbol < 16 then
                    readLengths input table pos2 (n - 1) (symbol :: reversed)

                else if symbol == 16 then
                    case reversed of
                        previous :: _ ->
                            let
                                repeat =
                                    3 + bits input pos2 2
                            in
                            readLengths input table (pos2 + 2) (n - repeat) (List.repeat repeat previous ++ reversed)

                        [] ->
                            Nothing

                else if symbol == 17 then
                    let
                        repeat =
                            3 + bits input pos2 3
                    in
                    readLengths input table (pos2 + 3) (n - repeat) (List.repeat repeat 0 ++ reversed)

                else
                    let
                        repeat =
                            11 + bits input pos2 7
                    in
                    readLengths input table (pos2 + 7) (n - repeat) (List.repeat repeat 0 ++ reversed)

            Nothing ->
                Nothing



-- COMPRESSED DATA


lengthBases : Array Int
lengthBases =
    Array.fromList [ 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 ]


lengthExtras : Array Int
lengthExtras =
    Array.fromList [ 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 ]


distanceBases : Array Int
distanceBases =
    Array.fromList [ 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 ]


distanceExtras : Array Int
distanceExtras =
    Array.fromList [ 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 ]


codes : Int -> Array Int -> Int -> Huffman -> Huffman -> Array Int -> Maybe ( Int, Array Int )
codes limit input pos lengths distances output =
    if Array.length output > limit then
        Nothing

    else
        case decodeSymbol input lengths pos of
            Just ( symbol, pos2 ) ->
                if symbol < 256 then
                    codes limit input pos2 lengths distances (Array.push symbol output)

                else if symbol == 256 then
                    Just ( pos2, output )

                else if symbol - 257 >= Array.length lengthBases then
                    Nothing

                else
                    let
                        lengthExtra =
                            byteAt lengthExtras (symbol - 257)

                        length =
                            byteAt lengthBases (symbol - 257) + bits input pos2 lengthExtra
                    in
                    case decodeSymbol input distances (pos2 + lengthExtra) of
                        Just ( distanceSymbol, pos3 ) ->
                            if distanceSymbol >= Array.length distanceBases then
                                Nothing

                            else
                                let
                                    distanceExtra =
                                        byteAt distanceExtras distanceSymbol

                                    distance =
                                        byteAt distanceBases distanceSymbol + bits input pos3 distanceExtra
                                in
                                if distance > Array.length output then
                                    Nothing

                                else
                                    codes limit input (pos3 + distanceExtra) lengths distances (copy distance length output)

                        Nothing ->
                            Nothing

            Nothing ->
                Nothing


{-| Adds `length` bytes copied from `distance` back (which may overlap what is added).
-}
copy : Int -> Int -> Array Int -> Array Int
copy distance length output =
    if length <= 0 then
        output

    else
        copy distance (length - 1) (Array.push (byteAt output (Array.length output - distance)) output)
