module FloatCheck exposing (calculations, checksum, failed, notice)

{-| Checks, as the program starts, that Floats give the answers they gave when `expected` was
written down, to the last bit. Every computer running the same build should: `+`, `*` and
`sqrt` are exactly defined, and `sin` and the like come from the math library that is
built into the program, not from the computer. A computer that doesn't would slowly get
another Model than the others from the same messages.

A new version of eco can change the answers too. `make test` finds that (scripts/test-qemu.py):
see `expected` for what to do then.

The module is on its own so that a small program can run it natively, without the rest of Elm OS.

-}

import Bitwise
import Bytes
import Bytes.Decode
import Bytes.Encode


{-| What the user is told when `failed` finds something. The log says what it found.
-}
notice : String
notice =
    "Math with decimals gives slightly different answers on this computer than it should. The log says which."


type alias Calculation =
    { name : String
    , results : List Float

    -- The checksum of the results' bits: more than one where eco's JVM build (`make dev-jvm`) has another,
    -- as its `sin` and `cos` are Java's.
    , expected : List Int
    }


{-| The calculations with another answer than they should have: each one's name and the checksum it
gives here. None when this is a JavaScript build (the dev runner, or a quick build from the Code app): that uses Node's
`sin` and the like, which aren't the native build's.

It takes an argument so that it is worked out when it is asked for, and not in every process.

-}
failed : () -> List String
failed () =
    if isJavaScript () then
        []

    else
        calculations ()
            |> List.filterMap
                (\calculation ->
                    let
                        answer : Int
                        answer =
                            checksum calculation.results
                    in
                    if List.member answer calculation.expected then
                        Nothing

                    else
                        Just (calculation.name ++ " " ++ String.fromInt answer)
                )


{-| A JavaScript number can't hold this odd Int; a native Int has 64 bits.
-}
isJavaScript : () -> Bool
isJavaScript () =
    case String.toInt "9007199254740992" of
        Just big ->
            big + 1 == big

        Nothing ->
            False


{-| The first of `expected` is what the native build answers. If a new eco changes some of these on purpose,
take the checksums `make test` fails with.
-}
calculations : () -> List Calculation
calculations () =
    let
        -- Read from text, so that the compiler can't work the answers out while it builds.
        number : String -> Float
        number text =
            String.toFloat text |> Maybe.withDefault 0

        spread : String -> String -> List Float
        spread first step =
            List.map (\i -> number first + toFloat i * number step) (List.range 0 199)

        -- From about -10 to 10, 0.01 to 20, and -1 to 1.
        wide : List Float
        wide =
            spread "-10.0123" "0.10071"

        positive : List Float
        positive =
            spread "0.0123" "0.10071"

        small : List Float
        small =
            spread "-0.9987" "0.01003"
    in
    [ { name = "arithmetic"
      , results = List.map2 (\a b -> (a + b) * (a - b) / (b + 0.3)) wide positive
      , expected = [ 2273002971 ]
      }
    , -- Other answers if the multiplication and the subtraction were done in one step.
      { name = "multiply then subtract"
      , results = List.map (\a -> a * (1 / a) - 1) positive
      , expected = [ 3514406675 ]
      }
    , -- Numbers so small that a CPU can be told to take them as 0.
      { name = "tiny numbers", results = List.map (\a -> a * number "1e-310" / 3) wide, expected = [ 2067664095 ] }
    , { name = "sqrt", results = List.map sqrt positive, expected = [ 3277866697 ] }
    , { name = "sin", results = List.map sin wide, expected = [ 2057246033, 393886509 ] }
    , { name = "cos", results = List.map cos wide, expected = [ 2334949807, 742324544 ] }
    , { name = "tan", results = List.map tan wide, expected = [ 3458868818, 3388134557 ] }
    , { name = "asin", results = List.map asin small, expected = [ 893628498 ] }
    , { name = "acos", results = List.map acos small, expected = [ 4223598650 ] }
    , { name = "atan", results = List.map atan wide, expected = [ 616481974 ] }
    , { name = "atan2", results = List.map2 atan2 wide small, expected = [ 1751184755 ] }
    , { name = "logBase", results = List.map (logBase 2) positive, expected = [ 2849630668 ] }
    , { name = "^", results = List.map2 (\a b -> a ^ b) positive wide, expected = [ 2490963882 ] }
    ]


{-| Changes when any bit of any of the numbers does.
-}
checksum : List Float -> Int
checksum floats =
    let
        half : Bytes.Decode.Decoder Int
        half =
            Bytes.Decode.unsignedInt32 Bytes.BE
    in
    List.foldl
        (\float sum ->
            case
                Bytes.Decode.decode
                    (Bytes.Decode.map2 Tuple.pair half half)
                    (Bytes.Encode.encode (Bytes.Encode.float64 Bytes.BE float))
            of
                Just ( high, low ) ->
                    sum |> mix high |> mix low

                Nothing ->
                    sum
        )
        0
        floats


{-| In steps small enough for JavaScript's numbers too, so that the tests can check it.
-}
mix : Int -> Int -> Int
mix word sum =
    modBy 4294967291 (sum * 65599 + Bitwise.shiftRightZfBy 0 word)
