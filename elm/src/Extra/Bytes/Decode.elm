module Extra.Bytes.Decode exposing
    ( int, string
    , maybe, list
    , jsonPair, stdDict
    )

{-| Reads back the bytes that `Utils.Bytes.Encode` writes. Each decoder here
reads what the encoder of the same name there writes.

The bytes carry no description of themselves: nothing in them says what type
they hold, so a decoder gives a meaningful result only on bytes written by the
matching encoder. Every fixed-width number is big-endian. A string or a list
starts with its length as an unsigned 32-bit number, counted in bytes for a
string and in elements for a list. A unit, `Maybe`, `Result` or `OneOrMore`
starts with a one-byte tag saying which case follows. Dictionaries and sets are
read as lists of their entries.

The decoders differ in how strictly they check what they read. `unit`,
`result` and `oneOrMore` fail on a tag byte they do not expect, `nonempty`
fails on an empty list, and `uintV` fails on a variable-length number (a
varint, seven bits per byte) longer than five bytes.
`bool` and `maybe` never fail on their tag: `bool` reads any byte other than 1
as `False`, and `maybe` reads any tag other than 0 as `Just`.

Beyond the decoders, the module has `map6` and `map8`, because `Bytes.Decode`
stops at `map5`, and `lazy`, for a decoder defined in terms of itself.

`Compiler.MonoOpt.InlineSimplify` names most of these decoders as strings
in its list of functions inlined regardless of size, so a renamed one silently
loses that exemption.


# Primitive Decoders

@docs unit, bool, int, float, string
@docs uintV, sintV, int64


# Container Decoders

@docs maybe, list, nonempty, result, oneOrMore


# Structured Data Decoders

@docs jsonPair, assocListDict, stdDict, everySet


# Extended Mapping Functions

@docs map6, map8


# Utility Functions

@docs lazy

-}

import Bytes
import Bytes.Decode as BD
import Dict


{-| The byte order of every fixed-width number this module reads, which is
big-endian.
-}
endian : Bytes.Endianness
endian =
    Bytes.BE


{-| A decoder for a UTF-8 string preceded by its length in bytes, as an
unsigned 32-bit number.
-}
string : BD.Decoder String
string =
    BD.unsignedInt32 endian
        |> BD.andThen BD.string


{-| A decoder for an `Int` written as a 64-bit float, which it rounds to the
nearest whole number.
-}
int : BD.Decoder Int
int =
    BD.float64 endian |> BD.map round


{-| Produces a decoder for a list written as its number of elements, an unsigned
32-bit number, followed by each element in turn, read with `decoder`. The list
is in the order the elements were written.
-}
list : BD.Decoder a -> BD.Decoder (List a)
list decoder =
    BD.unsignedInt32 endian
        |> BD.andThen (\len -> BD.loop ( len, [] ) (listStep decoder))


{-| Produces one step of the loop in `list`: while `n` elements remain it reads
one more onto `xs`, which holds those already read, newest first, and when none
remain it finishes with `xs` reversed.
-}
listStep : BD.Decoder a -> ( Int, List a ) -> BD.Decoder (BD.Step ( Int, List a ) (List a))
listStep decoder ( n, xs ) =
    if n <= 0 then
        BD.succeed (BD.Done (List.reverse xs))

    else
        BD.map (\x -> BD.Loop ( n - 1, x :: xs )) decoder


{-| Produces a decoder for a `Maybe` written as a tag byte, followed by the
value, read with `decoder`, when the tag is not 0. A tag of 0 gives `Nothing`
and any other tag is read as `Just`.
-}
maybe : BD.Decoder a -> BD.Decoder (Maybe a)
maybe decoder =
    BD.unsignedInt8
        |> BD.andThen
            (\n ->
                if n == 0 then
                    BD.succeed Nothing

                else
                    BD.map Just decoder
            )


{-| Produces a decoder for a core `Dict`, reading a list of key-value pairs.

The dictionary is built with `Dict.fromList`, so the order the pairs were
written in does not matter, except that of two pairs with the same key, the
later one is kept.

-}
stdDict : BD.Decoder comparable -> BD.Decoder v -> BD.Decoder (Dict.Dict comparable v)
stdDict keyDecoder valueDecoder =
    list (jsonPair keyDecoder valueDecoder)
        |> BD.map Dict.fromList


{-| Produces a decoder for a tuple whose two values are written one after the
other, with no tag or length. Despite the name, nothing here involves JSON.
-}
jsonPair : BD.Decoder a -> BD.Decoder b -> BD.Decoder ( a, b )
jsonPair =
    BD.map2 Tuple.pair
