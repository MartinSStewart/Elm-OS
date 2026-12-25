module OneOrGreaterTest exposing (tests)

import Expect
import OneOrGreater
import Test exposing (Test)


tests : Test
tests =
    Test.describe "OneOrGreater"
        [ Test.test "chunksOf leaves the rest in the last list"
            (\() ->
                OneOrGreater.chunksOf (OneOrGreater.atLeastOne 2) [ 1, 2, 3, 4, 5 ]
                    |> Expect.equal [ [ 1, 2 ], [ 3, 4 ], [ 5 ] ]
            )
        , Test.test "chunksOf ends when asked for a size of 0"
            (\() ->
                OneOrGreater.chunksOf (OneOrGreater.atLeastOne 0) [ 1, 2 ]
                    |> Expect.equal [ [ 1 ], [ 2 ] ]
            )
        ]
