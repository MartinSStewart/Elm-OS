module Syncthing.DeviceId exposing (DeviceId, fromBytes, fromCertificate, short, toBytes, toText)

{-| What Syncthing's devices are called: the SHA-256 of a device's certificate. It is kept as
64 hex digits, and shown the way Syncthing shows it: base32, with a check digit after every
13 and a dash after every 7.
-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Hex
import OneOrGreater
import Sha256


type DeviceId
    = DeviceId String


fromCertificate : Bytes -> DeviceId
fromCertificate certificate =
    DeviceId (Sha256.hex certificate)


fromBytes : Bytes -> DeviceId
fromBytes bytes =
    DeviceId (List.map (\byte -> String.padLeft 2 '0' (Hex.toString byte)) (byteList bytes) |> String.concat)


toBytes : DeviceId -> Bytes
toBytes (DeviceId id) =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 (hexToList id)))


hexToList : String -> List Int
hexToList id =
    if String.length id < 2 then
        []

    else
        (Hex.fromString (String.left 2 id) |> Result.withDefault 0) :: hexToList (String.dropLeft 2 id)


byteList : Bytes -> List Int
byteList bytes =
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


{-| The first 7 characters, by which Syncthing's own pages call a device in short.
-}
short : DeviceId -> String
short id =
    String.left 7 (toText id)


toText : DeviceId -> String
toText (DeviceId id) =
    base32 0 0 (hexToList id) []
        |> OneOrGreater.chunksOf (OneOrGreater.atLeastOne 13)
        |> List.concatMap (\chunk -> chunk ++ [ checkDigit chunk ])
        |> OneOrGreater.chunksOf (OneOrGreater.atLeastOne 7)
        |> List.map (\chunk -> String.fromList (List.map letter chunk))
        |> String.join "-"


{-| The bytes as numbers of 5 bits, the last filled out with zeros. `bits` holds the `count` bits
read that aren't in the result (last first) yet.
-}
base32 : Int -> Int -> List Int -> List Int -> List Int
base32 bits count bytes result =
    if count >= 5 then
        base32
            (Bitwise.and bits (Bitwise.shiftLeftBy (count - 5) 1 - 1))
            (count - 5)
            bytes
            (Bitwise.shiftRightBy (count - 5) bits :: result)

    else
        case bytes of
            byte :: rest ->
                base32 (bits * 256 + byte) (count + 8) rest result

            [] ->
                if count == 0 then
                    List.reverse result

                else
                    List.reverse (Bitwise.shiftLeftBy (5 - count) bits :: result)


{-| The Luhn algorithm in base 32, the way Syncthing does it: from the first digit on.
-}
checkDigit : List Int -> Int
checkDigit digits =
    let
        sum : Int
        sum =
            List.indexedMap
                (\index digit ->
                    let
                        addend : Int
                        addend =
                            digit * (1 + modBy 2 index)
                    in
                    addend // 32 + modBy 32 addend
                )
                digits
                |> List.sum
    in
    modBy 32 (32 - modBy 32 sum)


letter : Int -> Char
letter digit =
    if digit < 26 then
        Char.fromCode (65 + digit)

    else
        Char.fromCode (50 + digit - 26)
