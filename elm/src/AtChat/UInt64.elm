module AtChat.UInt64 exposing
    ( UInt16
    , UInt24
    , UInt64(..)
    )

{-| 64-bit unsigned integer.

[`UInt64`](#UInt64) is represented internally as three unsigned integers:

  - `high`: 16-bit unsigned integer for bits 48 - 63
  - `mid`: 24-bit unsigned integer for bits 24 - 47
  - `low`: 24-bit unsigned integer for bits 0 - 23

-}


type UInt64
    = UInt64 ( UInt16, UInt24, UInt24 )


type alias UInt16 =
    Int


type alias UInt24 =
    Int
