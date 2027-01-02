module CodeMergeTest exposing (suite)

import Code.Merge
import Expect
import Test exposing (Test)


lines : List String -> String
lines list =
    String.join "\n" list


merge : List String -> List String -> List String -> Code.Merge.Merged
merge base ours theirs =
    Code.Merge.merge (\_ _ -> Nothing) { base = lines base, ours = lines ours, theirs = lines theirs }


suite : Test
suite =
    Test.describe "Code.Merge"
        [ Test.test "changes far apart are both kept"
            (\_ ->
                merge [ "a", "b", "c", "d", "e" ] [ "A", "b", "c", "d", "e" ] [ "a", "b", "c", "d", "E" ]
                    |> Expect.equal { text = lines [ "A", "b", "c", "d", "E" ], conflicts = 0 }
            )
        , Test.test "the same change on both sides is no clash"
            (\_ ->
                merge [ "a", "b", "c" ] [ "a", "x", "c" ] [ "a", "x", "c" ]
                    |> Expect.equal { text = lines [ "a", "x", "c" ], conflicts = 0 }
            )
        , Test.test "different changes to the same line clash"
            (\_ ->
                merge [ "a", "b", "c" ] [ "a", "x", "c" ] [ "a", "y", "c" ]
                    |> Expect.equal
                        { text = lines [ "a", Code.Merge.ours, "x", "=======", "y", Code.Merge.theirs, "c" ]
                        , conflicts = 1
                        }
            )
        , Test.test "changes to lines next to each other clash, as in git"
            (\_ ->
                (merge [ "a", "b", "c", "d" ] [ "a", "B", "c", "d" ] [ "a", "b", "C", "d" ]).conflicts
                    |> Expect.equal 1
            )
        , Test.test "lines added at the same place clash"
            (\_ ->
                (merge [ "a", "b" ] [ "a", "x", "b" ] [ "a", "y", "b" ]).conflicts
                    |> Expect.equal 1
            )
        , Test.test "one side only: its change is taken"
            (\_ ->
                merge [ "a", "b" ] [ "a", "b" ] [ "a", "b", "c" ]
                    |> Expect.equal { text = lines [ "a", "b", "c" ], conflicts = 0 }
            )
        , Test.test "a removal on one side and an edit far away on the other"
            (\_ ->
                merge [ "a", "b", "c", "d", "e", "f" ] [ "a", "c", "d", "e", "f" ] [ "a", "b", "c", "d", "e", "F" ]
                    |> Expect.equal { text = lines [ "a", "c", "d", "e", "F" ], conflicts = 0 }
            )
        , Test.test "a resolver can take a clash's place"
            (\_ ->
                Code.Merge.merge
                    (\o t -> Just (o ++ t))
                    { base = lines [ "a", "b", "c" ], ours = lines [ "a", "x", "c" ], theirs = lines [ "a", "y", "c" ] }
                    |> Expect.equal { text = lines [ "a", "x", "y", "c" ], conflicts = 0 }
            )
        , Test.test "markers are found"
            (\_ ->
                (merge [ "a", "b", "c" ] [ "a", "x", "c" ] [ "a", "y", "c" ]).text
                    |> Code.Merge.hasConflictMarkers
                    |> Expect.equal True
            )
        ]
