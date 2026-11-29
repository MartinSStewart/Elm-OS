module Evergreen.V28.Compiler.Core.Index exposing (..)

{-| The compiler counts positions from zero and error messages count them from
one, and this module keeps the two counts from being mixed up.

A _position_ is the place of one item in a sequence, such as a constructor in
its type's declaration, an entry in a list literal or an argument in a call.
A position held as a `ZeroBased` value cannot be used where an `Int` is
expected. Turning one into a number takes either `toMachine`, the count from
zero, or `toHuman`, the count from one that a reader of a message expects, so
every conversion says which count it means.

The module also numbers the elements of lists as it maps over them.
`indexedZipWith` combines two lists element by element and, when their lengths
differ, reports the length of each instead of dropping the extra elements.

A position has two binary encodings: `zeroBasedEncoder` writes the count from
zero as a 64-bit float, and `zeroBasedEncoderV` writes it as a varint. They are
not interchangeable, so bytes must be read with the decoder that matches the
encoder that wrote them.


# Zero-Based Index

@docs ZeroBased


# Common Indices

@docs first, second, third, next


# Conversion

@docs toMachine, toHuman


# Indexed Operations

@docs indexedMap, indexedZipWith, VerifiedList


# Serialization

@docs zeroBasedEncoder, zeroBasedDecoder, zeroBasedEncoderV, zeroBasedDecoderV

-}

import Bytes.Decode
import Bytes.Encode



-- ====== ZERO BASED ======


{-| A position in a sequence, counted from zero and kept apart from an
ordinary `Int`.

A position is made by starting from `first`, `second` or `third` and stepping
with `next`, by `indexedMap` or `indexedZipWith`, which number list elements
from `first`, or by decoding. A position made by counting is never negative; a
decoded one is whatever was encoded. Reading a position as a number takes
`toMachine` or `toHuman`.

-}
type ZeroBased
    = ZeroBased Int



-- ====== DESTRUCT ======
-- ====== INDEXED MAP ======
-- ====== VERIFIED/INDEXED ZIP ======
-- ====== ENCODERS and DECODERS ======
