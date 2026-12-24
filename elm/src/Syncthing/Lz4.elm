module Syncthing.Lz4 exposing (decompress)

{-| LZ4's block format, which Syncthing sends its lists of files in: runs of bytes as they are,
each followed by a copy of bytes from earlier in the output.
-}

import Array exposing (Array)
import ByteWords
import Bytes exposing (Bytes)
import Bytes.Encode
import FlatArray exposing (FlatArray)


type alias Context =
    { words : FlatArray Int, end : Int, size : Int }


{-| Decompresses a block that is `size` bytes long when decompressed. Nothing if it is broken.
-}
decompress : Int -> Bytes -> Maybe Bytes
decompress size bytes =
    sequences { words = ByteWords.fromBytes bytes, end = Bytes.width bytes, size = size } 0 Array.empty
        |> Maybe.map (\out -> Bytes.Encode.encode (Bytes.Encode.sequence (Array.foldr (\byte list -> Bytes.Encode.unsignedInt8 byte :: list) [] out)))


sequences : Context -> Int -> Array Int -> Maybe (Array Int)
sequences context position out =
    if position >= context.end then
        Nothing

    else
        let
            token : Int
            token =
                ByteWords.byteAt position context.words

            ( literals, start ) =
                length context (token // 16) (position + 1)

            afterLiterals : Int
            afterLiterals =
                start + literals
        in
        if afterLiterals > context.end || Array.length out + literals > context.size then
            Nothing

        else
            let
                withLiterals : Array Int
                withLiterals =
                    copyLiterals context start afterLiterals out
            in
            if afterLiterals == context.end then
                -- The last sequence has no copy.
                if Array.length withLiterals == context.size then
                    Just withLiterals

                else
                    Nothing

            else
                let
                    distance : Int
                    distance =
                        ByteWords.byteAt afterLiterals context.words + 256 * ByteWords.byteAt (afterLiterals + 1) context.words

                    ( extra, next ) =
                        length context (modBy 16 token) (afterLiterals + 2)

                    from : Int
                    from =
                        Array.length withLiterals - distance
                in
                if distance == 0 || from < 0 || Array.length withLiterals + extra + 4 > context.size then
                    Nothing

                else
                    sequences context (max (position + 1) next) (copyEarlier from (extra + 4) withLiterals)


{-| A length that starts with these 4 bits: 15 means that bytes to add to it follow, up to the
first that isn't 255. With it, where what follows starts.
-}
length : Context -> Int -> Int -> ( Int, Int )
length context bits position =
    if bits == 15 then
        longLength context 15 position

    else
        ( bits, position )


longLength : Context -> Int -> Int -> ( Int, Int )
longLength context sofar position =
    let
        byte : Int
        byte =
            ByteWords.byteAt position context.words
    in
    if byte == 255 && position < context.end then
        longLength context (sofar + 255) (position + 1)

    else
        ( sofar + byte, position + 1 )


copyLiterals : Context -> Int -> Int -> Array Int -> Array Int
copyLiterals context position end out =
    if position >= end then
        out

    else
        copyLiterals context (position + 1) end (Array.push (ByteWords.byteAt position context.words) out)


{-| One byte at a time, as the copy can run into what it has just written.
-}
copyEarlier : Int -> Int -> Array Int -> Array Int
copyEarlier from count out =
    if count <= 0 then
        out

    else
        copyEarlier (from + 1) (count - 1) (Array.push (Array.get from out |> Maybe.withDefault 0) out)
