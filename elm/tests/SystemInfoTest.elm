module SystemInfoTest exposing (suite)

import Expect
import SystemInfo
import Test exposing (Test)


{-| The deployed build at acca241, with nothing changed.
-}
running : SystemInfo.Running
running =
    { build = ""
    , commit = "acca241aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    , branch = "main"
    , imageCommit = "acca241"
    , changed = []
    , committedAs = Nothing
    }


about : String -> String
about commit =
    if String.startsWith "acca241" commit then
        ", 3 hours ago: Merge"

    else
        ""


expectLines : List String -> SystemInfo.Running -> Expect.Expectation
expectLines expected given =
    SystemInfo.buildLines about given |> Expect.equal expected


suite : Test
suite =
    Test.describe "The System info app's Build rows"
        [ Test.test "the installed build names its commit and branch"
            (\_ ->
                running
                    |> expectLines [ "commit acca241, 3 hours ago: Merge", "installed with Elm OS, from main" ]
            )
        , Test.test "a downloaded build"
            (\_ ->
                { running | build = "1234567890ab", commit = "1234567890abcdef", branch = "" }
                    |> expectLines [ "commit 1234567", "downloaded update" ]
            )
        , Test.test "a downloaded build that doesn't say its commit is named after it"
            (\_ ->
                { running | build = "1234567890ab", commit = "", branch = "" }
                    |> expectLines [ "commit 1234567", "downloaded update" ]
            )
        , Test.test "an image made with changes that weren't committed"
            (\_ ->
                { running | commit = "", branch = "", imageCommit = "9139ad6-dirty" }
                    |> expectLines [ "commit 9139ad6 plus changes that weren't committed", "installed with Elm OS" ]
            )
        , Test.test "a build made here says its name, commit and changed modules"
            (\_ ->
                { running | build = "local-0123456789ab", changed = [ "Paint", "Ui" ] }
                    |> expectLines
                        [ "local-0123456789ab, built on this computer"
                        , "commit acca241, 3 hours ago: Merge"
                        , "plus changes to Paint, Ui"
                        ]
            )
        , Test.test "with many modules changed, only the first are named"
            (\_ ->
                { running | build = "local-js-0123456789ab", changed = [ "A", "B", "C", "D", "E", "F", "G" ] }
                    |> expectLines
                        [ "local-js-0123456789ab, built on this computer (as JavaScript)"
                        , "commit acca241, 3 hours ago: Merge"
                        , "plus changes to A, B, C, D, E and 2 more modules"
                        ]
            )
        , Test.test "a build made here with nothing changed"
            (\_ ->
                { running | build = "local-0123456789ab" }
                    |> expectLines
                        [ "local-0123456789ab, built on this computer"
                        , "commit acca241, 3 hours ago: Merge"
                        , "with no changes"
                        ]
            )
        , Test.test "a build made here whose changes are committed now"
            (\_ ->
                { running | build = "local-0123456789ab", changed = [ "Paint" ], committedAs = Just "fedcba9876543210" }
                    |> expectLines
                        [ "local-0123456789ab, built on this computer"
                        , "the same code as commit fedcba9"
                        ]
            )
        , Test.test "a build made here from code that wasn't committed"
            (\_ ->
                { running | build = "local-0123456789ab", commit = "", changed = [ "Paint" ] }
                    |> expectLines
                        [ "local-0123456789ab, built on this computer"
                        , "from code that wasn't committed, so there is no commit to name"
                        ]
            )
        ]
