module FreezeTest exposing (suite)

{-| How `make migration` tells whether a module changed since an earlier version's copy of it
(WireGen.Freeze).
-}

import Expect
import Test exposing (Test)
import WireGen.Freeze


suite : Test
suite =
    Test.describe "Comparing code with an earlier version's copy"
        [ Test.test "broken lines are no change"
            (\_ ->
                WireGen.Freeze.normalise
                    "a =\n    f\n        (g\n            [ x\n            , { y = 1\n              }\n            ]\n        )\n"
                    |> Expect.equal (WireGen.Freeze.normalise "a =\n    f (g [ x, { y = 1 } ])\n")
            )
        , Test.test "a field read and a function that reads it aren't the same"
            (\_ ->
                WireGen.Freeze.normalise "a = f (b) .x"
                    |> Expect.notEqual (WireGen.Freeze.normalise "a = f (b).x")
            )
        , Test.test "nor are strings with other spaces"
            (\_ ->
                WireGen.Freeze.normalise "a = \"( b )\""
                    |> Expect.notEqual (WireGen.Freeze.normalise "a = \"(b)\"")
            )
        ]
