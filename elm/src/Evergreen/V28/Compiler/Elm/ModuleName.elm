module Evergreen.V28.Compiler.Elm.ModuleName exposing (..)

{-| A module is known by two names, and this module defines both.

A _raw_ module name is the name as Elm source writes it: upper-case
identifiers joined by dots, such as `Dict` or `Html.Attributes`, with
identifiers as `Compiler.Parse.Variable` defines them. A raw name does not say
which package the module comes from, and two packages may each have a module
with the same raw name. A _canonical_ module name pairs the raw name with the
package the module belongs to, such as `List` in `elm/core`, and so tells
those modules apart.

The rest of the file serves the two types: turning a raw name into a path,
reading and writing raw names as JSON and either kind as binary, ordering
canonical names, and constants naming particular modules of `elm/core`,
`elm/virtual-dom`, `elm/json`, `elm/bytes`, `elm-explorations/webgl` and
`elm-explorations/linear-algebra`.


# Types

@docs Raw


# Path Conversion

@docs toFilePath, toHyphenPath


# JSON Encoding/Decoding

@docs encode, decoder


# Canonical Module Names

@docs compareCanonical, toComparableCanonical


# Core Modules

@docs basics, char, string, maybe, result, list, array, dict, tuple, platform, cmd, sub, debug


# HTML Modules

@docs virtualDom


# JSON Modules

@docs jsonDecode, jsonEncode


# Bytes Modules

@docs bytes


# WebGL Modules

@docs webgl, texture, vector2, vector3, vector4, matrix4


# Binary Encoding/Decoding

@docs canonicalEncoder, canonicalDecoder, rawEncoder, rawDecoder


# String-Interned Binary Encoding/Decoding

@docs canonicalEncoderS, canonicalDecoderS
@docs collectStringsFromCanonical
@docs Canonical

-}

import Bytes.Decode
import Bytes.Encode
import Evergreen.V28.Compiler.Core.Name as Name exposing (Name)
import Evergreen.V28.Compiler.Elm.Package as Pkg


{-| The full name of a module: the package it belongs to and its raw name
within that package, such as `List` in `elm/core`.

The package is a `Compiler.Elm.Package.Name`, author then project. The
constructor is exposed and checks nothing, so any strings make a `Canonical`.

-}
type Canonical
    = Canonical ( String, String ) String



-- ====== CORE ======
