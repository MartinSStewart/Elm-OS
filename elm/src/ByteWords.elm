module ByteWords exposing (byteAt, fromBytes)

{-| Bytes read into a `FlatArray` of 32-bit words, for decoders that read them out of order
or bit by bit (Inflate.elm, Png.elm, Jpeg.elm): taking a word out of a `FlatArray` is a
few nanoseconds, where `Bytes.Decode` costs hundreds a step.

Word `i` holds bytes `4 * i` to `4 * i + 3`, the first the lowest (little-endian), and the
last word is filled out with zeros. Every word is below 2^32, and the code that takes bits
out of them keeps every result below 2^31, so JavaScript's 32-bit `Bitwise` agrees with
eco's 64-bit one.

-}

import Bitwise
import Bytes exposing (Bytes, Endianness(..))
import Bytes.Decode as BD
import FlatArray exposing (FlatArray)


{-| How many words a page holds while they are read: the words are gathered a page at a
time, so no list longer than this is ever made.
-}
pageSize : Int
pageSize =
    1024


{-| The bytes as words. -}
fromBytes : Bytes -> FlatArray Int
fromBytes bytes =
    let
        width =
            Bytes.width bytes

        u32 =
            BD.unsignedInt32 LE

        -- 16 bytes a step: a step of `Bytes.Decode.loop` is slow, so each reads 4 words.
        step : { at : Int, page : List Int, inPage : Int, pages : List (FlatArray Int) } -> BD.Decoder (BD.Step { at : Int, page : List Int, inPage : Int, pages : List (FlatArray Int) } (List (FlatArray Int)))
        step state =
            if state.inPage >= pageSize then
                BD.succeed (BD.Loop { state | page = [], inPage = 0, pages = FlatArray.fromList (List.reverse state.page) :: state.pages })

            else if width - state.at >= 16 then
                BD.map4 (\a b c d -> BD.Loop { state | at = state.at + 16, page = d :: c :: b :: a :: state.page, inPage = state.inPage + 4 }) u32 u32 u32 u32

            else if width - state.at >= 4 then
                BD.map (\a -> BD.Loop { state | at = state.at + 4, page = a :: state.page, inPage = state.inPage + 1 }) u32

            else
                BD.map (\last -> BD.Done (List.reverse (FlatArray.fromList (List.reverse (last :: state.page)) :: state.pages)))
                    (lastWord (width - state.at))
    in
    case BD.decode (BD.loop { at = 0, page = [], inPage = 0, pages = [] } step) bytes of
        Just pages ->
            let
                all =
                    FlatArray.fromList pages

                count =
                    (width + 4) // 4
            in
            FlatArray.initialize count
                (\i ->
                    FlatArray.get (i // pageSize) all
                        |> Maybe.andThen (FlatArray.get (modBy pageSize i))
                        |> Maybe.withDefault 0
                )

        Nothing ->
            FlatArray.empty


{-| The last 0 to 3 bytes, as a word. -}
lastWord : Int -> BD.Decoder Int
lastWord n =
    BD.loop ( 0, 0 )
        (\( i, word ) ->
            if i >= n then
                BD.succeed (BD.Done word)

            else
                BD.map (\byte -> BD.Loop ( i + 1, word + Bitwise.shiftLeftBy (8 * i) byte )) BD.unsignedInt8
        )


{-| The byte at this index (0 past the end). -}
byteAt : Int -> FlatArray Int -> Int
byteAt i words =
    case FlatArray.get (Bitwise.shiftRightBy 2 i) words of
        Just word ->
            Bitwise.and 255 (Bitwise.shiftRightZfBy (8 * Bitwise.and i 3) word)

        Nothing ->
            0
