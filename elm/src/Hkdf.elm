module Hkdf exposing (hmacSha256, sha256)

{-| HMAC-SHA256 (RFC 2104) and HKDF-SHA256 (RFC 5869), which turn an X25519 shared secret into
an AES key the way at-chat's website does (AtChat/Encryption.elm).
-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Sha256


{-| HMAC-SHA256 of the message under the key: 32 bytes.
-}
hmacSha256 : Bytes -> Bytes -> Bytes
hmacSha256 key message =
    let
        -- A key longer than a block is hashed first, then every key is padded to a block.
        blockKey : List Int
        blockKey =
            (if Bytes.width key > 64 then
                toList (Sha256.digest key)

             else
                toList key
            )
                |> (\list -> list ++ List.repeat (64 - List.length list) 0)

        padded : Int -> Bytes.Encode.Encoder
        padded pad =
            List.map (\byte -> Bytes.Encode.unsignedInt8 (Bitwise.xor byte pad)) blockKey |> Bytes.Encode.sequence

        inner : Bytes
        inner =
            Sha256.digest (Bytes.Encode.encode (Bytes.Encode.sequence [ padded 0x36, Bytes.Encode.bytes message ]))
    in
    Sha256.digest (Bytes.Encode.encode (Bytes.Encode.sequence [ padded 0x5C, Bytes.Encode.bytes inner ]))


{-| HKDF-SHA256: 32 bytes of key from the input key material, a salt and an info string.
(One block of output, as much as an AES-256 key needs.)
-}
sha256 : { salt : Bytes, info : Bytes } -> Bytes -> Bytes
sha256 { salt, info } keyMaterial =
    hmacSha256
        (hmacSha256 salt keyMaterial)
        (Bytes.Encode.encode (Bytes.Encode.sequence [ Bytes.Encode.bytes info, Bytes.Encode.unsignedInt8 1 ]))


toList : Bytes -> List Int
toList bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, list ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse list))

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: list )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []
