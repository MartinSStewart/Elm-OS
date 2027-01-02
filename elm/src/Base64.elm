module Base64 exposing (fromBytes, toBytes)

{-| Standard base64 (RFC 4648, with `+`, `/` and `=` padding), where `toBytes` is the function of the
danfishgold/base64-bytes package that at-chat's code (AtChat/X25519.elm) imports.
-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)


alphabet : String
alphabet =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


values : Dict Char Int
values =
    String.toList alphabet |> List.indexedMap (\index char -> ( char, index )) |> Dict.fromList


{-| The bytes a base64 string stands for, or Nothing if it isn't base64.
-}
toBytes : String -> Maybe Bytes
toBytes text =
    let
        chars : List Char
        chars =
            String.toList (String.trim text)

        unpadded : List Char
        unpadded =
            List.filter (\char -> char /= '=') chars
    in
    if modBy 4 (List.length chars) /= 0 then
        Nothing

    else
        unpadded
            |> List.map (\char -> Dict.get char values)
            |> combine
            |> Maybe.map
                (\sextets ->
                    Bytes.Encode.encode
                        (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 (fromSextets sextets)))
                )


combine : List (Maybe Int) -> Maybe (List Int)
combine list =
    List.foldr (\item done -> Maybe.map2 (::) item done) (Just []) list


fromSextets : List Int -> List Int
fromSextets sextets =
    case sextets of
        a :: b :: c :: d :: rest ->
            let
                n : Int
                n =
                    a * 262144 + b * 4096 + c * 64 + d
            in
            Bitwise.shiftRightZfBy 16 n
                :: Bitwise.and (Bitwise.shiftRightZfBy 8 n) 255
                :: Bitwise.and n 255
                :: fromSextets rest

        [ a, b, c ] ->
            let
                n : Int
                n =
                    a * 262144 + b * 4096 + c * 64
            in
            [ Bitwise.shiftRightZfBy 16 n, Bitwise.and (Bitwise.shiftRightZfBy 8 n) 255 ]

        [ a, b ] ->
            [ Bitwise.shiftRightZfBy 16 (a * 262144 + b * 4096) ]

        _ ->
            []


fromBytes : Bytes -> String
fromBytes bytes =
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, [] ) decodeGroups) bytes
        |> Maybe.withDefault []
        |> List.reverse
        |> String.concat


{-| Four characters for each three bytes, the last ones first.
-}
decodeGroups : ( Int, List String ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List String ) (List String))
decodeGroups ( left, done ) =
    let
        byte : Bytes.Decode.Decoder Int
        byte =
            Bytes.Decode.unsignedInt8

        none : Bytes.Decode.Decoder Int
        none =
            Bytes.Decode.succeed 0

        characters : Int -> Int -> Int -> Int -> String
        characters count a b c =
            let
                n : Int
                n =
                    a * 65536 + b * 256 + c
            in
            [ 18, 12, 6, 0 ]
                |> List.take count
                |> List.map
                    (\shift ->
                        let
                            sextet : Int
                            sextet =
                                Bitwise.and (Bitwise.shiftRightZfBy shift n) 63
                        in
                        String.slice sextet (sextet + 1) alphabet
                    )
                |> String.concat
                |> String.padRight 4 '='
    in
    if left <= 0 then
        Bytes.Decode.succeed (Bytes.Decode.Done done)

    else
        (if left == 1 then
            Bytes.Decode.map3 (characters 2) byte none none

         else if left == 2 then
            Bytes.Decode.map3 (characters 3) byte byte none

         else
            Bytes.Decode.map3 (characters 4) byte byte byte
        )
            |> Bytes.Decode.map (\text -> Bytes.Decode.Loop ( left - 3, text :: done ))
