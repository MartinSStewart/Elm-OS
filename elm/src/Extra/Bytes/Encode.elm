module Extra.Bytes.Encode exposing
    ( int, string
    , maybe, list
    , jsonPair, stdDict
    )

{-| The compiler saves values as bytes, in its cache files among other places, and
must later read back exactly what it wrote. This module writes that binary
format, and `Utils.Bytes.Decode` reads it.

It holds encoders for primitives and for common containers. An encoding is
the encodings of its parts back to back, with no field names or separators
between them, so bytes can be read only by a decoder that expects the same
parts in the same order. Each encoder here has a decoder of the same name in
`Utils.Bytes.Decode`, and the two must stay byte for byte in step.

Fixed-width numbers of more than one byte are big-endian. A _tag_ is a single
byte that says which case follows, as in `maybe`, `result` and `oneOrMore`. A
string or list starts with a _length prefix_, an unsigned 32-bit count: of UTF-8
bytes for `string`, and of elements for `list` and the containers written as a
list.

An Elm `Int` is a 64-bit integer on the native back end and a JavaScript number
on the JavaScript back end. Integers have three encodings: `int` writes a
64-bit float, `int64` writes two 32-bit words, and `uintV` and `sintV` write a
_varint_, which is shorter for smaller numbers.

`Compiler.MonoOpt.InlineSimplify` names most of these encoders, as strings,
in its list of functions inlined whatever their size, so renaming one loses
that exemption and reports no error.


# Primitive Encoders

@docs unit, bool, int, float, string
@docs uintV, sintV, int64


# Container Encoders

@docs maybe, list, nonempty, result, oneOrMore


# Structured Data Encoders

@docs jsonPair, assocListDict, stdDict, everySet

-}

import Bytes
import Bytes.Encode as BE
import Dict


{-| The byte order of the fixed-width numbers this module writes, most
significant byte first.
-}
endian : Bytes.Endianness
endian =
    Bytes.BE


{-| Encodes an integer as a 64-bit float.

This is exact for integers of magnitude up to 2^53. On the native back end an
`Int` can be larger, and a larger one may not be written exactly; `int64` writes
any 64-bit integer exactly.

-}
int : Int -> BE.Encoder
int =
    toFloat >> BE.float64 endian


{-| Encodes a string as its length in UTF-8 bytes, an unsigned 32-bit number,
followed by those bytes.
-}
string : String -> BE.Encoder
string str =
    BE.sequence
        [ BE.unsignedInt32 endian (BE.getStringWidth str)
        , BE.string str
        ]


{-| Encodes a list as its number of elements, an unsigned 32-bit number,
followed by each element written with `encoder`, in list order.
-}
list : (a -> BE.Encoder) -> List a -> BE.Encoder
list encoder aList =
    BE.sequence
        (BE.unsignedInt32 endian (List.length aList)
            :: List.map encoder aList
        )


{-| Encodes `Just` a value as the tag byte 1 followed by the value, and `Nothing`
as the single byte 0.
-}
maybe : (a -> BE.Encoder) -> Maybe a -> BE.Encoder
maybe encoder maybeValue =
    case maybeValue of
        Just value ->
            BE.sequence
                [ BE.unsignedInt8 1
                , encoder value
                ]

        Nothing ->
            BE.unsignedInt8 0


{-| Encodes a core `Dict` as a `list` of its key-value pairs in ascending key
order, each written as `jsonPair` writes it.
-}
stdDict : (comparable -> BE.Encoder) -> (v -> BE.Encoder) -> Dict.Dict comparable v -> BE.Encoder
stdDict keyEncoder valueEncoder =
    Dict.toList >> list (jsonPair keyEncoder valueEncoder)


{-| Encodes a pair as its first element followed by its second, with nothing
before or between them. Nothing about the encoding is JSON.
-}
jsonPair : (a -> BE.Encoder) -> (b -> BE.Encoder) -> ( a, b ) -> BE.Encoder
jsonPair encoderA encoderB ( a, b ) =
    BE.sequence
        [ encoderA a
        , encoderB b
        ]
