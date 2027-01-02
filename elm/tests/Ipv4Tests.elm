module Ipv4Tests exposing (suite)

import Expect
import Fuzz
import Network.Ipv4
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Ipv4"
        [ Test.fuzz
            fuzzIpv4Strings
            "Round trip"
            (\text -> Network.Ipv4.fromString text |> Result.map Network.Ipv4.toString |> Expect.equal (Ok text))
        ]


fuzzIpv4Strings : Fuzz.Fuzzer String
fuzzIpv4Strings =
    Fuzz.map4
        (\a b c d -> String.fromInt a ++ "." ++ String.fromInt b ++ "." ++ String.fromInt c ++ "." ++ String.fromInt d)
        (Fuzz.intRange 0 255)
        (Fuzz.intRange 0 255)
        (Fuzz.intRange 0 255)
        (Fuzz.intRange 0 255)
