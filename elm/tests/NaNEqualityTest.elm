module NaNEqualityTest exposing (suite)

{-| Our eco (tools/eco-patched/0002-nan-equals-nan.patch) makes `==` find NaN equal to NaN, so
`x == x` holds for every value, NaN nested in other values and Dict keys included. elm-test runs
eco's JavaScript output, so this checks the JS side; eco's own test FloatNaNEqualityTest checks
the native side.
-}

import Dict
import Expect
import SeqDict
import Set
import Test exposing (Test)


{-| NaN. The comparisons below go through `same` and `differ`, and NaN through `divide`, so that
elm-review's Simplify can't work them out (it already knows `x == x`).
-}
nan : Float
nan =
    divide 0 0


{-| Another NaN, with the sign bit set.
-}
otherNan : Float
otherNan =
    negate nan


divide : Float -> Float -> Float
divide a b =
    a / b


type Shape
    = Circle Float
    | Point Float Float


same : a -> a -> Bool
same x y =
    x == y


differ : a -> a -> Bool
differ x y =
    x /= y


suite : Test
suite =
    Test.describe "NaN == NaN"
        [ Test.test "Floats"
            (\_ ->
                [ same nan nan, differ nan nan, same nan 1, differ 1 nan, same (negate nan) nan ]
                    |> Expect.equal [ True, False, False, True, True ]
            )
        , Test.test "nested in records, lists, tuples and custom types"
            (\_ ->
                [ same { x = nan, s = Point nan 1 } { x = nan, s = Point nan 1 }
                , same [ Just ( nan, [ Circle nan ] ) ] [ Just ( nan, [ Circle nan ] ) ]
                , same { x = nan, s = Point nan 1 } { x = 1, s = Point nan 1 }
                ]
                    |> Expect.equal [ True, True, False ]
            )
        , Test.test "Dict, Set and SeqDict keys"
            (\_ ->
                [ same (Dict.fromList [ ( nan, "a" ), ( 1, "b" ) ]) (Dict.fromList [ ( 1, "b" ), ( nan, "a" ) ])
                , Dict.get nan (Dict.fromList [ ( nan, "a" ), ( otherNan, "b" ) ]) == Just "b"
                , Set.size (Set.fromList [ nan, otherNan, 1 ]) == 2
                , SeqDict.get nan (SeqDict.fromList [ ( nan, "a" ), ( otherNan, "b" ) ]) == Just "b"
                , same (SeqDict.fromList [ ( nan, "a" ) ]) (SeqDict.fromList [ ( nan, "a" ) ])
                ]
                    |> Expect.equal [ True, True, True, True, True ]
            )
        , Test.test "compare puts NaN equal to NaN and above every number"
            (\_ ->
                [ compare nan otherNan, compare 1 nan, compare nan (divide 1 0) ]
                    |> Expect.equal [ EQ, LT, GT ]
            )
        ]
