module Postcard exposing
    ( bytes, float64, int, list, maybe, string, unsigned, variant
    , decodeBool, decodeBytes, decodeFloat32, decodeFloat64, decodeInt, decodeList, decodeMaybe, decodeString, decodeUnsigned, decodeTuple
    )

{-| The binary format of the messages between Elm and the host: postcard, which the
host (Rust, host/protocol) reads and writes with serde. host/protocol/src/lib.rs says
how each kind of value looks; Effect.elm and HostMessage.elm use these to write and
read the messages, field by field in the order of the Rust types.

Elm's Int is exact up to 2^53, which is as far as these go.


# Encoders

@docs bytes, float64, int, list, maybe, string, unsigned, variant


# Decoders

@docs decodeBool, decodeBytes, decodeFloat32, decodeFloat64, decodeInt, decodeList, decodeMaybe, decodeString, decodeUnsigned, decodeTuple

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode


{-| An unsigned integer as a varint: 7 bits a byte, the lowest first, with the top bit
set on every byte but the last.
-}
unsigned : Int -> Bytes.Encode.Encoder
unsigned n =
    Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 (varintBytes (max 0 n)))


varintBytes : Int -> List Int
varintBytes n =
    if n < 128 then
        [ n ]

    else
        -- Not `//`, which compiled to JavaScript cuts to 32 bits.
        (n - 128 * quotient n 128 + 128) :: varintBytes (min (n - 1) (quotient n 128))


{-| n divided by d, rounded down, exactly up to 2^53 (unlike `//` in JavaScript).
-}
quotient : Int -> Int -> Int
quotient n d =
    floor (toFloat n / toFloat d)


{-| A signed integer: zigzagged (0, -1, 1, -2 ... become 0, 1, 2, 3 ...), then a varint.
-}
int : Int -> Bytes.Encode.Encoder
int n =
    if n >= 0 then
        unsigned (2 * n)

    else
        unsigned (-2 * n - 1)


{-| An enum's variant: its number, counting from 0 in the order of the Rust enum.
-}
variant : Int -> List Bytes.Encode.Encoder -> Bytes.Encode.Encoder
variant index fields =
    Bytes.Encode.sequence (unsigned index :: fields)


float64 : Float -> Bytes.Encode.Encoder
float64 =
    Bytes.Encode.float64 Bytes.LE


{-| Its length in bytes, then its UTF-8.
-}
string : String -> Bytes.Encode.Encoder
string s =
    Bytes.Encode.sequence [ unsigned (Bytes.Encode.getStringWidth s), Bytes.Encode.string s ]


{-| A byte string (serde\_bytes): its length, then the bytes.
-}
bytes : Bytes -> Bytes.Encode.Encoder
bytes b =
    Bytes.Encode.sequence [ unsigned (Bytes.width b), Bytes.Encode.bytes b ]


list : (a -> Bytes.Encode.Encoder) -> List a -> Bytes.Encode.Encoder
list encode items =
    Bytes.Encode.sequence (unsigned (List.length items) :: List.map encode items)


{-| A byte, 0 for Nothing and 1 for Just, then the value.
-}
maybe : (a -> Bytes.Encode.Encoder) -> Maybe a -> Bytes.Encode.Encoder
maybe encode value =
    case value of
        Just a ->
            Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 1, encode a ]

        Nothing ->
            Bytes.Encode.unsignedInt8 0


decodeUnsigned : Bytes.Decode.Decoder Int
decodeUnsigned =
    Bytes.Decode.loop ( 0, 1 )
        (\( total, scale ) ->
            if scale > 2 ^ 49 then
                -- A ninth byte: more than Elm's Int holds.
                Bytes.Decode.fail

            else
                Bytes.Decode.unsignedInt8
                    |> Bytes.Decode.map
                        (\byte ->
                            if byte < 128 then
                                Bytes.Decode.Done (total + byte * scale)

                            else
                                Bytes.Decode.Loop ( total + (byte - 128) * scale, scale * 128 )
                        )
        )


decodeInt : Bytes.Decode.Decoder Int
decodeInt =
    decodeUnsigned
        |> Bytes.Decode.map
            (\n ->
                if n - 2 * quotient n 2 == 0 then
                    quotient n 2

                else
                    -(quotient (n + 1) 2)
            )


decodeBool : Bytes.Decode.Decoder Bool
decodeBool =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\byte ->
                case byte of
                    0 ->
                        Bytes.Decode.succeed False

                    1 ->
                        Bytes.Decode.succeed True

                    _ ->
                        Bytes.Decode.fail
            )


decodeFloat64 : Bytes.Decode.Decoder Float
decodeFloat64 =
    Bytes.Decode.float64 Bytes.LE


decodeFloat32 : Bytes.Decode.Decoder Float
decodeFloat32 =
    Bytes.Decode.float32 Bytes.LE


decodeString : Bytes.Decode.Decoder String
decodeString =
    decodeUnsigned |> Bytes.Decode.andThen Bytes.Decode.string


{-| A byte string (serde\_bytes): its length, then the bytes.
-}
decodeBytes : Bytes.Decode.Decoder Bytes
decodeBytes =
    decodeUnsigned |> Bytes.Decode.andThen Bytes.Decode.bytes


decodeList : Bytes.Decode.Decoder a -> Bytes.Decode.Decoder (List a)
decodeList decoder =
    decodeUnsigned
        |> Bytes.Decode.andThen
            (\length ->
                Bytes.Decode.loop ( length, [] )
                    (\( left, items ) ->
                        if left <= 0 then
                            Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse items))

                        else
                            Bytes.Decode.map (\item -> Bytes.Decode.Loop ( left - 1, item :: items )) decoder
                    )
            )


decodeMaybe : Bytes.Decode.Decoder a -> Bytes.Decode.Decoder (Maybe a)
decodeMaybe decoder =
    decodeBool
        |> Bytes.Decode.andThen
            (\present ->
                if present then
                    Bytes.Decode.map Just decoder

                else
                    Bytes.Decode.succeed Nothing
            )


{-| A Rust tuple: its items one after the other.
-}
decodeTuple : Bytes.Decode.Decoder a -> Bytes.Decode.Decoder b -> Bytes.Decode.Decoder ( a, b )
decodeTuple =
    Bytes.Decode.map2 Tuple.pair
