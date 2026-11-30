module Compiler.Elm.ModuleName exposing
    ( Raw
    , compareCanonical
    , basics, char, string, maybe, result, list, array, tuple, platform, cmd, sub, debug
    , jsonEncode
    , bytes
    , webgl, texture, vector2, vector3, vector4, matrix4
    , canonicalEncoderS, canonicalDecoderS
    , Canonical(..)
    )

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
import Compiler.Core.Name as Name exposing (Name)
import Compiler.Core.StringTable as StringTable exposing (StringTable)
import Compiler.Elm.Package as Pkg


{-| The full name of a module: the package it belongs to and its raw name
within that package, such as `List` in `elm/core`.

The package is a `Compiler.Elm.Package.Name`, author then project. The
constructor is exposed and checks nothing, so any strings make a `Canonical`.

-}
type Canonical
    = Canonical ( String, String ) String



-- ====== CORE ======


{-| The canonical name of `Basics` in `elm/core`.
-}
basics : Canonical
basics =
    Canonical Pkg.core Name.basics


{-| The canonical name of `Char` in `elm/core`.
-}
char : Canonical
char =
    Canonical Pkg.core Name.char


{-| The canonical name of `String` in `elm/core`.
-}
string : Canonical
string =
    Canonical Pkg.core Name.string


{-| The canonical name of `Maybe` in `elm/core`.
-}
maybe : Canonical
maybe =
    Canonical Pkg.core Name.maybe


{-| The canonical name of `Result` in `elm/core`.
-}
result : Canonical
result =
    Canonical Pkg.core Name.result


{-| The canonical name of `List` in `elm/core`.
-}
list : Canonical
list =
    Canonical Pkg.core Name.list


{-| The canonical name of `Tuple` in `elm/core`.
-}
tuple : Canonical
tuple =
    Canonical Pkg.core Name.tuple


{-| The canonical name of `Platform` in `elm/core`.
-}
platform : Canonical
platform =
    Canonical Pkg.core Name.platform


{-| The canonical name of `Platform.Cmd` in `elm/core`.
-}
cmd : Canonical
cmd =
    Canonical Pkg.core "Platform.Cmd"


{-| The canonical name of `Platform.Sub` in `elm/core`.
-}
sub : Canonical
sub =
    Canonical Pkg.core "Platform.Sub"


{-| The canonical name of `Debug` in `elm/core`.
-}
debug : Canonical
debug =
    Canonical Pkg.core Name.debug


{-| A module name as written in Elm source, such as `Html.Attributes`.

This is a name for `Name`, which is a `String`, not a new type. Any string is
accepted where a `Raw` is expected; of this module's exposed values, only
`decoder` checks that it is a valid module name.

-}
type alias Raw =
    Name


{-| Returns the order of two canonical names: by raw module name, and where
those are equal by package, as `Compiler.Elm.Package.compareName` orders
packages.

This is not the order of the strings `toComparableCanonical` makes, which
begin with the package's author.

-}
compareCanonical : Canonical -> Canonical -> Order
compareCanonical (Canonical pkg1 name1) (Canonical pkg2 name2) =
    case compare name1 name2 of
        LT ->
            LT

        EQ ->
            Pkg.compareName pkg1 pkg2

        GT ->
            GT


{-| The canonical name of `Array` in `elm/core`.
-}
array : Canonical
array =
    Canonical Pkg.core Name.array


{-| The canonical name of `Json.Encode` in `elm/json`.
-}
jsonEncode : Canonical
jsonEncode =
    Canonical Pkg.json "Json.Encode"


{-| The canonical name of `Bytes` in `elm/bytes`.
-}
bytes : Canonical
bytes =
    Canonical Pkg.bytes "Bytes"


{-| The canonical name of `WebGL` in `elm-explorations/webgl`.
-}
webgl : Canonical
webgl =
    Canonical Pkg.webgl "WebGL"


{-| The canonical name of `WebGL.Texture` in `elm-explorations/webgl`.
-}
texture : Canonical
texture =
    Canonical Pkg.webgl "WebGL.Texture"


{-| The canonical name of `Math.Vector2` in `elm-explorations/linear-algebra`.
-}
vector2 : Canonical
vector2 =
    Canonical Pkg.linearAlgebra "Math.Vector2"


{-| The canonical name of `Math.Vector3` in `elm-explorations/linear-algebra`.
-}
vector3 : Canonical
vector3 =
    Canonical Pkg.linearAlgebra "Math.Vector3"


{-| The canonical name of `Math.Vector4` in `elm-explorations/linear-algebra`.
-}
vector4 : Canonical
vector4 =
    Canonical Pkg.linearAlgebra "Math.Vector4"


{-| The canonical name of `Math.Matrix4` in `elm-explorations/linear-algebra`.
-}
matrix4 : Canonical
matrix4 =
    Canonical Pkg.linearAlgebra "Math.Matrix4"


{-| Encodes a canonical name as its package, as
`Compiler.Elm.Package.nameEncoderS` writes it, followed by its module name,
each string written through `st` as `StringTable.string` writes it.

Every string must be in `st`, unless its index width is 0, as
`StringTable.disabled`'s is; what happens to a missing one is described in
`Compiler.Core.StringTable`.

`collectStringsFromCanonical` gives a collector the strings this writes.

-}
canonicalEncoderS : StringTable -> Canonical -> Bytes.Encode.Encoder
canonicalEncoderS st (Canonical pkgName name) =
    Bytes.Encode.sequence
        [ Pkg.nameEncoderS st pkgName
        , StringTable.string st name
        ]


{-| Produces a decoder for a canonical name written by `canonicalEncoderS`
with the same table.
-}
canonicalDecoderS : StringTable -> Bytes.Decode.Decoder Canonical
canonicalDecoderS st =
    Bytes.Decode.map2 Canonical
        (Pkg.nameDecoderS st)
        (StringTable.stringDec st)
