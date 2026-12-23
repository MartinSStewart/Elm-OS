module Base64 exposing (toBytes)

{-| Standard base64 (RFC 4648, with `+`, `/` and `=` padding), with the function of the
danfishgold/base64-bytes package that at-chat's code (AtChat/X25519.elm) imports.
-}

import Bitwise
import Bytes exposing (Bytes)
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
            |> Maybe.map (\sextets -> Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 (fromSextets sextets))))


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
            Bitwise.shiftRightZfBy 16 n :: Bitwise.and (Bitwise.shiftRightZfBy 8 n) 255 :: Bitwise.and n 255 :: fromSextets rest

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
