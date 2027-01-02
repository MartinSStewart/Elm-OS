module Syncthing.Protobuf exposing
    ( Long
    , Value
    , bytesField
    , decode
    , getBytes
    , getFlag
    , getInt
    , getLong
    , getMany
    , getString
    , int
    , long
    , message
    , string
    )

{-| Protocol Buffers' binary format, as much of it as Syncthing's messages use
(Syncthing/Protocol.elm): a message is a list of numbered fields, each a number or bytes (text and
messages within are bytes too). A field left out is 0, or empty.
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode


{-| A 64-bit number, as its upper 36 bits and lower 28: JavaScript can't hold all of one.
-}
type alias Long =
    ( Int, Int )


type Value
    = Number Long
    | Data Bytes



-- READING


{-| The fields of a message, in order.
-}
decode : Bytes -> Maybe (List ( Int, Value ))
decode bytes =
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, [] ) decodeField) bytes


decodeField :
    ( Int, List ( Int, Value ) )
    -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List ( Int, Value ) ) (List ( Int, Value )))
decodeField ( left, fields ) =
    if left == 0 then
        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse fields))

    else if left < 0 then
        Bytes.Decode.fail

    else
        varint
            |> Bytes.Decode.andThen
                (\( tagWidth, tagLong ) ->
                    let
                        tag : Int
                        tag =
                            toInt tagLong

                        field : Int
                        field =
                            tag // 8
                    in
                    case modBy 8 tag of
                        0 ->
                            Bytes.Decode.map
                                (\( width, value ) ->
                                    Bytes.Decode.Loop ( left - tagWidth - width, ( field, Number value ) :: fields )
                                )
                                varint

                        1 ->
                            Bytes.Decode.map
                                (\_ -> Bytes.Decode.Loop ( left - tagWidth - 8, fields ))
                                (Bytes.Decode.bytes 8)

                        2 ->
                            varint
                                |> Bytes.Decode.andThen
                                    (\( width, lengthLong ) ->
                                        let
                                            length : Int
                                            length =
                                                toInt lengthLong
                                        in
                                        if length < 0 || length > left then
                                            Bytes.Decode.fail

                                        else
                                            Bytes.Decode.map
                                                (\data ->
                                                    Bytes.Decode.Loop
                                                        ( left - tagWidth - width - length
                                                        , ( field, Data data ) :: fields
                                                        )
                                                )
                                                (Bytes.Decode.bytes length)
                                    )

                        5 ->
                            Bytes.Decode.map
                                (\_ -> Bytes.Decode.Loop ( left - tagWidth - 4, fields ))
                                (Bytes.Decode.bytes 4)

                        _ ->
                            Bytes.Decode.fail
                )


{-| A number, and how many bytes it took: 7 bits in each, the lowest first, and the top bit set
in all but the last.
-}
varint : Bytes.Decode.Decoder ( Int, Long )
varint =
    Bytes.Decode.loop ( 0, ( 0, 0 ) )
        (\( index, ( high, low ) ) ->
            Bytes.Decode.unsignedInt8
                |> Bytes.Decode.andThen
                    (\byte ->
                        let
                            bits : Int
                            bits =
                                modBy 128 byte

                            value : Long
                            value =
                                if index < 4 then
                                    ( high, low + bits * 128 ^ index )

                                else
                                    ( high + bits * 128 ^ (index - 4), low )
                        in
                        if index > 9 then
                            Bytes.Decode.fail

                        else if byte < 128 then
                            Bytes.Decode.succeed (Bytes.Decode.Done ( index + 1, value ))

                        else
                            Bytes.Decode.succeed (Bytes.Decode.Loop ( index + 1, value ))
                    )
        )


{-| Only right up to 2^53.
-}
toInt : Long -> Int
toInt ( high, low ) =
    high * 268435456 + low


{-| Every value of a field that can be there more than once.
-}
getMany : Int -> List ( Int, Value ) -> List Bytes
getMany field fields =
    List.filterMap
        (\( number, value ) ->
            if number == field then
                case value of
                    Data data ->
                        Just data

                    Number _ ->
                        Nothing

            else
                Nothing
        )
        fields


getBytes : Int -> List ( Int, Value ) -> Bytes
getBytes field fields =
    getMany field fields |> List.head |> Maybe.withDefault (Bytes.Encode.encode (Bytes.Encode.sequence []))


{-| Text that isn't UTF-8 is as good as none.
-}
getString : Int -> List ( Int, Value ) -> String
getString field fields =
    let
        data : Bytes
        data =
            getBytes field fields
    in
    Bytes.Decode.decode (Bytes.Decode.string (Bytes.width data)) data |> Maybe.withDefault ""


getLong : Int -> List ( Int, Value ) -> Long
getLong field fields =
    case fields of
        ( number, value ) :: rest ->
            if number == field then
                case value of
                    Number found ->
                        found

                    Data _ ->
                        getLong field rest

            else
                getLong field rest

        [] ->
            ( 0, 0 )


{-| Only right up to 2^53.
-}
getInt : Int -> List ( Int, Value ) -> Int
getInt field fields =
    toInt (getLong field fields)


getFlag : Int -> List ( Int, Value ) -> Bool
getFlag field fields =
    getLong field fields /= ( 0, 0 )



-- WRITING


encodeVarint : Long -> Bytes.Encode.Encoder
encodeVarint value =
    Bytes.Encode.sequence (varintBytes 10 value)


varintBytes : Int -> Long -> List Bytes.Encode.Encoder
varintBytes stepsLeft ( high, low ) =
    if stepsLeft <= 0 then
        []

    else if high == 0 && low < 128 then
        [ Bytes.Encode.unsignedInt8 low ]

    else
        -- The 7 lowest bits, and the rest moved down.
        Bytes.Encode.unsignedInt8 (128 + modBy 128 low)
            :: varintBytes (stepsLeft - 1) ( high // 128, low // 128 + modBy 128 high * 2097152 )


long : Int -> Long -> Bytes.Encode.Encoder
long field value =
    Bytes.Encode.sequence [ encodeVarint ( 0, field * 8 ), encodeVarint value ]


{-| A number from 0 to 2^53.
-}
int : Int -> Int -> Bytes.Encode.Encoder
int field value =
    long field ( value // 268435456, modBy 268435456 value )


bytesField : Int -> Bytes -> Bytes.Encode.Encoder
bytesField field data =
    Bytes.Encode.sequence
        [ encodeVarint ( 0, field * 8 + 2 ), encodeVarint ( 0, Bytes.width data ), Bytes.Encode.bytes data ]


string : Int -> String -> Bytes.Encode.Encoder
string field text =
    bytesField field (Bytes.Encode.encode (Bytes.Encode.string text))


message : Int -> List Bytes.Encode.Encoder -> Bytes.Encode.Encoder
message field fields =
    bytesField field (Bytes.Encode.encode (Bytes.Encode.sequence fields))
