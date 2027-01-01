module FloatCheckTest exposing (suite)

import Expect
import FloatCheck
import Test exposing (Test)


suite : Test
suite =
    Test.describe "FloatCheck"
        [ Test.test "what the Float standard defines exactly is the same in JavaScript"
            (\_ ->
                -- `make test` checks all of them in the native build.
                FloatCheck.calculations ()
                    |> List.filter
                        (\calculation ->
                            List.member calculation.name
                                [ "arithmetic", "multiply then subtract", "tiny numbers", "sqrt" ]
                        )
                    |> List.map
                        (\calculation ->
                            List.head calculation.expected == Just (FloatCheck.checksum calculation.results)
                        )
                    |> Expect.equal [ True, True, True, True ]
            )
        , Test.test "the checksum changes with the last bit of a number"
            (\_ ->
                FloatCheck.checksum [ 0.1 + 0.2 ]
                    |> Expect.notEqual (FloatCheck.checksum [ 0.3 ])
            )
        , Test.test "a JavaScript build finds nothing wrong"
            (\_ -> FloatCheck.failed () |> Expect.equal [])
        ]
