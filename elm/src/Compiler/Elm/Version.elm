module Compiler.Elm.Version exposing
    ( Version(..)
    , elmCompiler
    , toChars
    )

{-| Packages, the Elm language and the compiler's own caches are all identified
by a version number, and this module is that number.

A version is three whole numbers, written `major.minor.patch`, such as `1.0.5`.
There is nothing else to it: no pre-release tag and no build metadata. Versions
are ordered by major number, then minor, then patch, and every comparison here
uses that order.

The module holds the ordering, the bumps that make the next version, the
written form and its parser, a JSON codec for the written form, a binary codec,
and a few versions with fixed meanings. Of those, `compiler` is the one that
needs care: it is not the version Eco reports to its users but the
_artifact-format version_, which names the directories that cached build
artifacts are kept in. Its docstring says when to change it.


# Types

@docs Version


# Accessors

@docs major


# Comparison

@docs compare, toComparable, min, max


# Version Constants

@docs one, maxVersion, compiler, elmCompiler, isSupportedElm


# Version Bumping

@docs bumpPatch, bumpMinor, bumpMajor


# Conversion

@docs toChars


# JSON Encoding/Decoding

@docs encode, decoder


# Binary Encoding/Decoding

@docs versionEncoder, versionDecoder


# Parsing

@docs parser

-}

-- ====== VERSION ======


{-| A version number: the major, minor and patch numbers, in that order.

Nothing stops a component from being negative.

-}
type Version
    = Version Int Int Int


{-| The version of Elm that this compiler implements.
-}
elmCompiler : Version
elmCompiler =
    Version 0 19 1



-- ====== TO CHARS ======


{-| Returns the written form of a version, its three numbers in decimal joined
by dots, such as `1.0.5`.
-}
toChars : Version -> String
toChars (Version major_ minor patch) =
    String.fromInt major_ ++ "." ++ String.fromInt minor ++ "." ++ String.fromInt patch
