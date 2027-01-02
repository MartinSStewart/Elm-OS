module Extra.Base64 exposing (fromBytes, toBytes)

{-| Bytes as base 64 text (RFC 4648, with `=` padding), for the package interfaces
Generated/PackageInterfaces.elm holds as String literals.
-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Bytes.Encode as BE


alphabet : String
alphabet =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


digits : Array Char
digits =
    Array.fromList (String.toList alphabet)


digit : Int -> Char
digit n =
    Maybe.withDefault 'A' (Array.get (Bitwise.and n 63) digits)


fromBytes : Bytes -> String
fromBytes bytes =
    BD.decode (BD.loop ( Bytes.width bytes, [] ) encodeStep) bytes
        |> Maybe.withDefault ""


encodeStep : ( Int, List String ) -> BD.Decoder (BD.Step ( Int, List String ) String)
encodeStep ( left, acc ) =
    if left >= 3 then
        BD.map3
            (\a b c ->
                let
                    n : Int
                    n =
                        Bitwise.or (Bitwise.shiftLeftBy 16 a) (Bitwise.or (Bitwise.shiftLeftBy 8 b) c)
                in
                BD.Loop
                    ( left - 3
                    , String.fromList
                        [ digit (Bitwise.shiftRightZfBy 18 n)
                        , digit (Bitwise.shiftRightZfBy 12 n)
                        , digit (Bitwise.shiftRightZfBy 6 n)
                        , digit n
                        ]
                        :: acc
                    )
            )
            BD.unsignedInt8
            BD.unsignedInt8
            BD.unsignedInt8

    else if left == 2 then
        BD.map2
            (\a b ->
                let
                    n : Int
                    n =
                        Bitwise.or (Bitwise.shiftLeftBy 16 a) (Bitwise.shiftLeftBy 8 b)
                in
                BD.Done
                    (String.concat
                        (List.reverse
                            (String.fromList
                                [ digit (Bitwise.shiftRightZfBy 18 n)
                                , digit (Bitwise.shiftRightZfBy 12 n)
                                , digit (Bitwise.shiftRightZfBy 6 n)
                                , '='
                                ]
                                :: acc
                            )
                        )
                    )
            )
            BD.unsignedInt8
            BD.unsignedInt8

    else if left == 1 then
        BD.map
            (\a ->
                let
                    n : Int
                    n =
                        Bitwise.shiftLeftBy 16 a
                in
                BD.Done
                    (String.concat
                        (List.reverse
                            (String.fromList
                                [ digit (Bitwise.shiftRightZfBy 18 n), digit (Bitwise.shiftRightZfBy 12 n), '=', '=' ]
                                :: acc
                            )
                        )
                    )
            )
            BD.unsignedInt8

    else
        BD.succeed (BD.Done (String.concat (List.reverse acc)))


{-| The bytes `text` stands for. Characters outside the alphabet count as `A`; a text
whose length isn't a multiple of 4 loses its last group.
-}
toBytes : String -> Bytes
toBytes text =
    BE.encode (BE.sequence (List.reverse (decodeGroups (String.toList text) [])))


decodeGroups : List Char -> List BE.Encoder -> List BE.Encoder
decodeGroups chars acc =
    case chars of
        a :: b :: c :: d :: rest ->
            let
                n : Int
                n =
                    Bitwise.or
                        (Bitwise.or (Bitwise.shiftLeftBy 18 (value a)) (Bitwise.shiftLeftBy 12 (value b)))
                        (Bitwise.or (Bitwise.shiftLeftBy 6 (value c)) (value d))

                byte : Int -> BE.Encoder
                byte shift =
                    BE.unsignedInt8 (Bitwise.and 255 (Bitwise.shiftRightZfBy shift n))
            in
            if c == '=' then
                byte 16 :: acc

            else if d == '=' then
                byte 8 :: byte 16 :: acc

            else
                decodeGroups rest (byte 0 :: byte 8 :: byte 16 :: acc)

        _ ->
            acc


value : Char -> Int
value c =
    let
        code : Int
        code =
            Char.toCode c
    in
    if code >= 65 && code <= 90 then
        code - 65

    else if code >= 97 && code <= 122 then
        code - 71

    else if code >= 48 && code <= 57 then
        code + 4

    else if code == 43 then
        62

    else if code == 47 then
        63

    else
        0
