module CryptoTest exposing (suite)

import AesGcm
import AtChat.Encryption
import Bytes exposing (Bytes)
import Bytes.Encode
import Expect
import Hex
import SeqDict
import Sha256
import Test exposing (Test)


fromHex : String -> Bytes
fromHex hex =
    String.toList hex
        |> pairs
        |> List.map
            (\pair -> Hex.fromString (String.fromList pair) |> Result.withDefault 0 |> Bytes.Encode.unsignedInt8)
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode


pairs : List Char -> List (List Char)
pairs chars =
    case chars of
        a :: b :: rest ->
            [ a, b ] :: pairs rest

        _ ->
            []


toHex : Bytes -> String
toHex bytes =
    AesGcm.toHexForTests bytes


suite : Test
suite =
    Test.describe "Crypto"
        [ Test.test "HMAC-SHA256, RFC 4231 case 2"
            (\_ ->
                Sha256.hmacSha256
                    (Bytes.Encode.encode (Bytes.Encode.string "Jefe"))
                    (Bytes.Encode.encode (Bytes.Encode.string "what do ya want for nothing?"))
                    |> toHex
                    |> Expect.equal "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
            )
        , Test.test "HKDF-SHA256, RFC 5869 case 1 (first 32 bytes)"
            (\_ ->
                Sha256.hkdf
                    { salt = fromHex "000102030405060708090a0b0c", info = fromHex "f0f1f2f3f4f5f6f7f8f9" }
                    (fromHex "0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b")
                    |> toHex
                    |> Expect.equal "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf"
            )
        , Test.test "AES-256-GCM, test case 15 (no AAD)"
            (\_ ->
                case AesGcm.key (fromHex "feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308") of
                    Just key ->
                        AesGcm.encrypt key
                            (fromHex "cafebabefacedbaddecaf888")
                            (fromHex
                                "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255"
                            )
                            |> toHex
                            |> Expect.equal
                                "cafebabefacedbaddecaf888522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662898015adb094dac5d93471bdec1a502270e3cc6c"

                    Nothing ->
                        Expect.fail "no key"
            )
        , Test.test "AES-256-GCM round trip, odd length, and a changed byte fails"
            (\_ ->
                case AesGcm.key (fromHex "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f") of
                    Just key ->
                        let
                            data =
                                AesGcm.encrypt
                                    key
                                    (fromHex "000000000000000000000001")
                                    (Bytes.Encode.encode (Bytes.Encode.string "hello, at-chat from Elm OS!"))

                            changed =
                                fromHex (String.left 40 (toHex data) ++ "00" ++ String.dropLeft 42 (toHex data))
                        in
                        Expect.equal
                            ( Maybe.map toHex (AesGcm.decrypt key data), AesGcm.decrypt key changed |> Maybe.map toHex )
                            ( Just (toHex (Bytes.Encode.encode (Bytes.Encode.string "hello, at-chat from Elm OS!")))
                            , Nothing
                            )

                    Nothing ->
                        Expect.fail "no key"
            )
        , Test.test "encrypted messages that only begin the same are different keys (AtChat.Decrypted)"
            (\_ ->
                let
                    message : String -> AtChat.Encryption.EncryptedData ()
                    message hex =
                        AtChat.Encryption.EncryptedData (fromHex hex)
                in
                SeqDict.fromList [ ( message "00010203040506", "hello" ) ]
                    |> (\decrypted ->
                            List.map
                                (\hex -> SeqDict.get (message hex) decrypted)
                                [ "00010203040506", "00010203040507", "000102030405" ]
                       )
                    |> Expect.equal [ Just "hello", Nothing, Nothing ]
            )
        ]
