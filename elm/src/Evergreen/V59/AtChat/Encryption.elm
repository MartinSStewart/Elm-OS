module Evergreen.V59.AtChat.Encryption exposing (..)

import Bytes exposing (Bytes)
import Bytes.Decode


{-| OpaqueVariants.
-}
type EncryptedData a
    = EncryptedData Bytes
