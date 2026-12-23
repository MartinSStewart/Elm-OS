module AtChat.Encryption exposing
    ( BytesHash(..)
    , EncryptedData(..)
    , hash
    )

import Bytes exposing (Bytes)
import Bytes.Decode


{-| OpaqueVariants.
-}
type EncryptedData a
    = EncryptedData Bytes


{-| OpaqueVariants.
-}
type BytesHash
    = BytesHash Int


{-| A very low effort hash of the encrypted data since the data is already randomly distributed.
-}
hash : EncryptedData a -> BytesHash
hash (EncryptedData bytes) =
    Bytes.Decode.decode
        (Bytes.Decode.map2
            (\high low -> BytesHash (high * 4294967296 + low))
            (Bytes.Decode.unsignedInt16 Bytes.BE)
            (Bytes.Decode.unsignedInt32 Bytes.BE)
        )
        bytes
        |> Maybe.withDefault (BytesHash 0)
