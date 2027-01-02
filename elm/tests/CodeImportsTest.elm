module CodeImportsTest exposing (suite)

import Code.Imports
import CodeEditor.Header
import Expect
import Formatter
import Test exposing (Test)


format : String -> String
format text =
    Formatter.format text |> Maybe.withDefault text


organized : String -> Code.Imports.Organized
organized text =
    Code.Imports.organize { importsOf = importsOf, isModule = \m -> m /= "Missing" } "A" text
        |> (\o -> { o | text = format o.text })


importsOf : String -> List String
importsOf name =
    case name of
        "B" ->
            [ "C" ]

        "C" ->
            [ "A" ]

        _ ->
            []


lineOf : String -> Int -> Maybe String
lineOf text n =
    List.head (List.drop n (String.lines text))


suite : Test
suite =
    Test.describe "Code.Imports"
        [ Test.test "imports what the code writes qualified, and a type named like its module"
            (\_ ->
                organized
                    "module A exposing (a)\n\nimport Unused\n\n\na : Dict Int Json.Encode.Value\na =\n    Dict.map (\\_ v -> Json.Encode.int v) Dict.empty\n"
                    |> Expect.equal
                        { text =
                            format
                                "module A exposing (a)\n\nimport Dict exposing (Dict)\nimport Json.Encode\n\n\na : Dict Int Json.Encode.Value\na =\n    Dict.map (\\_ v -> Json.Encode.int v) Dict.empty\n"
                        , circles = []
                        }
            )
        , Test.test "a qualifier that is no module's isn't imported, so the type check says so where it is"
            (\_ ->
                (organized "module A exposing (a)\n\n\na =\n    Missing.empty\n").text
                    |> Expect.equal (format "module A exposing (a)\n\n\na =\n    Missing.empty\n")
            )
        , Test.test "a constructor named like its module comes with (..)"
            (\_ ->
                (organized "module A exposing (a)\n\n\na (Quantity n) =\n    Quantity (n + 1)\n").text
                    |> Expect.equal
                        (format
                            "module A exposing (a)\n\nimport Quantity exposing (Quantity(..))\n\n\na (Quantity n) =\n    Quantity (n + 1)\n"
                        )
            )
        , Test.test "default modules and types need no import"
            (\_ ->
                (organized
                    "module A exposing (a)\n\n\na : Maybe String -> List Int\na x =\n    List.map String.length (Maybe.withDefault [] (Maybe.map List.singleton x))\n"
                ).text
                    |> Expect.equal
                        (format
                            "module A exposing (a)\n\n\na : Maybe String -> List Int\na x =\n    List.map String.length (Maybe.withDefault [] (Maybe.map List.singleton x))\n"
                        )
            )
        , Test.test "an import with an alias stays"
            (\_ ->
                (organized "module A exposing (a)\n\nimport Json.Encode as E\n\n\na =\n    E.int 1\n").text
                    |> Expect.equal (format "module A exposing (a)\n\nimport Json.Encode as E\n\n\na =\n    E.int 1\n")
            )
        , Test.test "an import that would make a circle is left out and said"
            (\_ ->
                organized "module A exposing (a)\n\n\na =\n    B.b\n"
                    |> Expect.equal
                        { text = format "module A exposing (a)\n\n\na =\n    B.b\n"
                        , circles = [ [ "A", "B", "C", "A" ] ]
                        }
            )
        , Test.test "the exposing list loses what is no longer declared"
            (\_ ->
                (organized "module A exposing (a, T(..), gone)\n\n\na =\n    1\n\n\ntype T\n    = T\n").text
                    |> Expect.equal (format "module A exposing (a, T(..))\n\n\na =\n    1\n\n\ntype T\n    = T\n")
            )
        , Test.test "the header is the module line, its doc comment, the imports and the blank lines"
            (\_ ->
                CodeEditor.Header.length
                    (lineOf
                        "module A exposing\n    ( a\n    )\n\n{-| Docs\n\nmore\n-}\n\nimport B\nimport C\n\n\n{-| a's docs\n-}\na =\n    1\n"
                    )
                    |> Expect.equal 13
            )
        , Test.test "blank lines past the two after the imports are the code's"
            (\_ ->
                CodeEditor.Header.length (lineOf "module A exposing (a)\n\nimport B\n\n\n\n\na =\n    1\n")
                    |> Expect.equal 5
            )
        , Test.test "an indented line after the blank lines is the code's"
            (\_ ->
                CodeEditor.Header.length (lineOf "module A exposing (a)\n\nimport B\n\n\n    x\na =\n    1\n")
                    |> Expect.equal 5
            )
        , Test.test "without imports, the first declaration's doc comment is the code's"
            (\_ ->
                CodeEditor.Header.length (lineOf "module A exposing (a)\n\n\n{-| a's docs\n-}\na =\n    1\n")
                    |> Expect.equal 3
            )
        , Test.test "without imports, only the first of two doc comments is the module's"
            (\_ ->
                CodeEditor.Header.length
                    (lineOf "module A exposing (a)\n\n{-| Docs\n-}\n\n\n{-| a's docs\n-}\na =\n    1\n")
                    |> Expect.equal 6
            )
        , Test.test "exposing another list"
            (\_ ->
                CodeEditor.Header.withExposing
                    [ ( "a", False ), ( "T", True ) ]
                    "module A exposing\n    ( a\n    )\n\nimport B\n"
                    |> Expect.equal "module A exposing (a, T(..))\n\nimport B\n"
            )
        , Test.test "what the module line exposes"
            (\_ ->
                CodeEditor.Header.exposing_
                    (lineOf "module A exposing\n    ( a\n    , T(..)\n    , U\n    )\n\na = 1\n")
                    |> Expect.equal (CodeEditor.Header.ExposingNames [ ( "a", False ), ( "T", True ), ( "U", False ) ])
            )
        ]
