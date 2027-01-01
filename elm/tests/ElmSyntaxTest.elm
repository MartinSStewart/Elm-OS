module ElmSyntaxTest exposing (suite)

import ElmSyntax
import Expect
import Test exposing (Test)


{-| Lexes lines one after another, as the Code app does, and gives each line's runs.
-}
runs : List String -> List (List ( ElmSyntax.Kind, String ))
runs lines =
    List.foldl
        (\line ( state, acc ) ->
            let
                ( lineRuns, next ) =
                    ElmSyntax.highlightLine state line
            in
            ( next, lineRuns :: acc )
        )
        ( ElmSyntax.stateAt 0 [], [] )
        lines
        |> Tuple.second
        |> List.reverse


suite : Test
suite =
    Test.describe "ElmSyntax"
        [ Test.test "keywords, names, types and operators"
            (\_ ->
                runs [ "type alias Model = Maybe Int -> a" ]
                    |> Expect.equal
                        [ [ ( ElmSyntax.Keyword, "type" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.Keyword, "alias" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.TypeName, "Model" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.Operator, "=" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.TypeName, "Maybe" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.TypeName, "Int" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.Operator, "->" )
                          , ( ElmSyntax.Plain, " a" )
                          ]
                        ]
            )
        , Test.test "strings, characters, numbers and line comments"
            (\_ ->
                runs [ "f \"a \\\" b\" 'c' 12 -- done" ]
                    |> Expect.equal
                        [ [ ( ElmSyntax.Plain, "f " )
                          , ( ElmSyntax.StringLiteral, "\"a \\\" b\"" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.StringLiteral, "'c'" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.NumberLiteral, "12" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.Comment, "-- done" )
                          ]
                        ]
            )
        , Test.test "a nested block comment over several lines"
            (\_ ->
                runs [ "x {- a {- b -}", "still -} y" ]
                    |> Expect.equal
                        [ [ ( ElmSyntax.Plain, "x " ), ( ElmSyntax.Comment, "{- a {- b -}" ) ]
                        , [ ( ElmSyntax.Comment, "still -}" ), ( ElmSyntax.Plain, " y" ) ]
                        ]
            )
        , Test.test "a triple-quoted string over several lines"
            (\_ ->
                runs [ "s = \"\"\"one", "two\"\"\" ++ t" ]
                    |> Expect.equal
                        [ [ ( ElmSyntax.Plain, "s " )
                          , ( ElmSyntax.Operator, "=" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.StringLiteral, "\"\"\"one" )
                          ]
                        , [ ( ElmSyntax.StringLiteral, "two\"\"\"" )
                          , ( ElmSyntax.Plain, " " )
                          , ( ElmSyntax.Operator, "++" )
                          , ( ElmSyntax.Plain, " t" )
                          ]
                        ]
            )
        , Test.test "stateAt skips to a line inside a comment"
            (\_ ->
                ElmSyntax.highlightLine (ElmSyntax.stateAt 1 [ "{- open", "inside" ]) "inside"
                    |> Tuple.first
                    |> Expect.equal [ ( ElmSyntax.Comment, "inside" ) ]
            )
        ]
