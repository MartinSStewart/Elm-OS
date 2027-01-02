module Bits exposing
    ( bitWords, peek
    , CodeTable, noCodes, makeTable, lookUp, findCode
    )

{-| Reading numbers of any number of bits, and Huffman codes, out of bytes whose first bits are the high
ones: for the sound decoders (Mp3.elm, Aac.elm).

@docs bitWords, peek
@docs CodeTable, noCodes, makeTable, lookUp, findCode

-}

import Bitwise
import ByteWords
import Bytes exposing (Bytes)
import FlatArray exposing (FlatArray)


at : Int -> FlatArray Int -> Int
at i array =
    FlatArray.get i array |> Maybe.withDefault 0


{-| Bytes as 16-bit words, the first byte the high one, for `peek`.
-}
bitWords : Bytes -> FlatArray Int
bitWords bytes =
    let
        words : FlatArray Int
        words =
            ByteWords.fromBytes bytes
    in
    FlatArray.initialize (2 * FlatArray.length words)
        (\i ->
            let
                word : Int
                word =
                    Bitwise.shiftRightZfBy (16 * Bitwise.and i 1) (at (Bitwise.shiftRightBy 1 i) words)
            in
            256 * Bitwise.and 255 word + Bitwise.and 255 (Bitwise.shiftRightZfBy 8 word)
        )


{-| `n` bits (at most 16) from this bit on, the first the highest.
-}
peek : FlatArray Int -> Int -> Int -> Int
peek words pos n =
    let
        k : Int
        k =
            Bitwise.shiftRightBy 4 pos
    in
    Bitwise.and (Bitwise.shiftLeftBy n 1 - 1)
        (Bitwise.shiftRightZfBy (32 - Bitwise.and pos 15 - n) (at k words * 65536 + at (k + 1) words))


{-| A table of Huffman codes. The codes, as 19-bit numbers (filled up with zeros at the end),
in order in `starts`; for each, `length + 32 * value` in `entries`; and in `fast`, for each
9 bits, the entry of the code they start with, or 0 when it is longer.
-}
type alias CodeTable =
    { starts : FlatArray Int, entries : FlatArray Int, fast : FlatArray Int }


noCodes : CodeTable
noCodes =
    { starts = FlatArray.empty, entries = FlatArray.empty, fast = FlatArray.empty }


longestCode : Int
longestCode =
    19


fastBits : Int
fastBits =
    9


lookUp : FlatArray Int -> CodeTable -> Int -> Int
lookUp words table pos =
    let
        fast : Int
        fast =
            at (peek words pos fastBits) table.fast
    in
    if fast > 0 then
        fast

    else
        at
            (findCode
                table.starts
                (1024 * peek words pos fastBits + peek words (pos + fastBits) 10)
                0
                (FlatArray.length table.starts)
            )
            table.entries


{-| The last code (from `low` up to before `high`) not after this one.
-}
findCode : FlatArray Int -> Int -> Int -> Int -> Int
findCode starts code low high =
    if high - low <= 1 then
        low

    else
        let
            middle : Int
            middle =
                low + (high - low) // 2
        in
        if at middle starts <= code then
            findCode starts code middle high

        else
            findCode starts code low middle


{-| The codes `text` has: for each, in order, its length (a digit in base 32) and its value
(two in base 32). Every bit string starts with one of a table's codes, so the lengths alone
give the codes.
-}
makeTable : String -> CodeTable
makeTable text =
    let
        digit : Char -> Int
        digit char =
            if Char.isDigit char then
                Char.toCode char - 48

            else
                Char.toCode char - 87

        go : List Char -> Int -> List Int -> List Int -> ( List Int, List Int )
        go chars start starts entries =
            case chars of
                length :: high :: low :: rest ->
                    go rest
                        (start + Bitwise.shiftLeftBy (longestCode - digit length) 1)
                        (start :: starts)
                        ((digit length + 32 * (32 * digit high + digit low)) :: entries)

                _ ->
                    ( List.reverse starts, List.reverse entries )

        ( allStarts, allEntries ) =
            go (String.toList text) 0 [] []

        startArray : FlatArray Int
        startArray =
            FlatArray.fromList allStarts

        entryArray : FlatArray Int
        entryArray =
            FlatArray.fromList allEntries
    in
    { starts = startArray
    , entries = entryArray
    , fast =
        FlatArray.initialize (2 ^ fastBits)
            (\bits ->
                let
                    entry : Int
                    entry =
                        at (findCode startArray (1024 * bits) 0 (FlatArray.length startArray)) entryArray
                in
                if Bitwise.and 31 entry <= fastBits then
                    entry

                else
                    0
            )
    }
