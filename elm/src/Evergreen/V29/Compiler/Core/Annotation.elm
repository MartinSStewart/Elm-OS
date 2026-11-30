module Evergreen.V29.Compiler.Core.Annotation exposing (..)

{-| An error found in a late phase of the compiler still has to point at the
source text that caused it, so the syntax trees carry source locations. This
module defines those locations.

A _position_ is a row and a column in a source file. A _region_ is a span of
source from a start position to an end position. A _located_ value is any value
paired with the region of source it is attributed to. The positions the parser
records, as `Compiler.Lexer.Primitives` describes, count rows and columns from 1
and take the end of a region to be the position just after its last character.
The types here do not check any of that: a `Position` holds any two `Int`s.

Besides the types, the module has a few functions that build, take apart and
combine located values and regions, and binary encoders and decoders for them.
A region has two binary encodings. The fixed encoding writes four integers with
`Utils.Bytes.Encode.int`. The compact encoding writes varints, which take fewer
bytes for small numbers. Bytes written with one can be read only with the
decoder of the same encoding.


# Core Types

@docs Located, Position, Region


# Working with Located Values

@docs at, toValue, toRegion
@docs traverse, merge


# Region Utilities

@docs mergeRegions, zero, one, isMultiline


# Serialization

@docs regionEncoder, regionDecoder, regionEncoderV, regionDecoderV
@docs locatedEncoder, locatedDecoder

-}

-- ====== LOCATED ======


{-| A value together with the region of source it is attributed to.
-}
type Located a
    = At Region a



-- ====== POSITION ======


{-| A point in a source file: a row, then a column.

Positions recorded by the parser count both from 1. `zero` uses row 0 and
column 0 for code that has no source.

-}
type Position
    = Position Int Int



-- ====== REGION ======


{-| A span of a source file, from a start position to an end position.
-}
type Region
    = Region Position Position
