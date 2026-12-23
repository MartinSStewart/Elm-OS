module Evergreen.V59.AtChat.X25519 exposing (..)

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode


{-| Opqaue. 32 bytes, as eight 32 bit words, least significant word first. Words are unsigned, so
each one is somewhere in [0, 2^32), which Elm's `Int` holds exactly.
-}
type alias Key =
    { w0 : Int
    , w1 : Int
    , w2 : Int
    , w3 : Int
    , w4 : Int
    , w5 : Int
    , w6 : Int
    , w7 : Int
    }


{-| OpaqueVariants
-}
type PublicKey
    = PublicKey Key
