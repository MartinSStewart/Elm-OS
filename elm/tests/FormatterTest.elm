module FormatterTest exposing (suite)

import CodeEditor
import Expect
import Formatter
import Sprite
import Test exposing (Test)
import Units


suite : Test
suite =
    Test.describe "Formatter and formatting in the editor"
        [ Test.test "formats a module as elm-format does"
            (\_ ->
                Formatter.format
                    "module A exposing (b,a)\nimport X\na = [1,2] -- note\nb x = case x of\n  Just y -> y\n  Nothing -> 0"
                    |> Expect.equal
                        (Just
                            (String.join "\n"
                                [ "module A exposing (a, b)"
                                , ""
                                , "import X"
                                , ""
                                , ""
                                , "a ="
                                , "    [ 1, 2 ]"
                                , ""
                                , ""
                                , ""
                                , "-- note"
                                , ""
                                , ""
                                , "b x ="
                                , "    case x of"
                                , "        Just y ->"
                                , "            y"
                                , ""
                                , "        Nothing ->"
                                , "            0"
                                , ""
                                ]
                            )
                        )
            )
        , Test.test "a long multi-line string comes back unchanged, and soon"
            (\_ ->
                let
                    text : String
                    text =
                        "module A exposing (a)\n\n\na : String\na =\n    \"\"\""
                            ++ String.repeat 2000 "one 'two' \"three\" \"\"four\n"
                            ++ "\"\"\"\n"
                in
                Formatter.format text |> Expect.equal (Just text)
            )
        , Test.test "quotes in a multi-line string are escaped where three could end it"
            (\_ ->
                Formatter.format "module A exposing (a)\n\n\na =\n    \"\"\"x\\\"\"\"y\\\"z\\\"\"\"\"\n"
                    |> Expect.equal (Just "module A exposing (a)\n\n\na =\n    \"\"\"x\\\"\\\"\\\"y\"z\\\"\"\"\"\n")
            )
        , Test.test "formatted code comes back unchanged"
            (\_ ->
                let
                    text : String
                    text =
                        "module A exposing (a)\n\n\na : Int\na =\n    f 1\n        2\n"
                in
                Formatter.format text |> Expect.equal (Just text)
            )
        , Test.test "breaks a line longer than 120 characters, outermost part first"
            (\_ ->
                Formatter.format
                    (String.join "\n"
                        [ "module A exposing (a)"
                        , "{-| A doc comment"
                        , "over three lines (rows inside comments count too)"
                        , "-}"
                        , "a = f [ \"one one one one one\", \"two two two two two\" ] (g \"three three three three three\" \"four four four four four four four\")"
                        ]
                    )
                    |> Expect.equal
                        (Just
                            (String.join "\n"
                                [ "module A exposing (a)"
                                , ""
                                , "{-| A doc comment"
                                , "over three lines (rows inside comments count too)"
                                , "-}"
                                , ""
                                , ""
                                , "a ="
                                , "    f"
                                , "        [ \"one one one one one\", \"two two two two two\" ]"
                                , "        (g \"three three three three three\" \"four four four four four four four\")"
                                , ""
                                ]
                            )
                        )
            )
        , Test.test "leaves a long line with nothing to break"
            (\_ ->
                let
                    text : String
                    text =
                        "module A exposing (a)\n\n\na =\n    \"" ++ String.repeat 130 "x" ++ "\"\n"
                in
                Formatter.format text |> Expect.equal (Just text)
            )
        , Test.test "code that doesn't parse gives Nothing"
            (\_ ->
                Formatter.format "module A exposing (a)\n\na =\n    f (x\n" |> Expect.equal Nothing
            )
        , Test.test "replaceAll is one undo step and keeps the cursor's line and column"
            (\_ ->
                let
                    replaced : CodeEditor.Model
                    replaced =
                        CodeEditor.withText "ab\ncdef\ng"
                            |> CodeEditor.select style 6 6
                            |> CodeEditor.replaceAll style "AB\nCD\nG"
                in
                ( CodeEditor.text replaced
                , CodeEditor.cursorLineAndColumn replaced
                , List.map (\step -> List.map .removed step.changes) (List.take 1 replaced.undoHistory)
                )
                    |> Expect.equal ( "AB\nCD\nG", ( 1, 2 ), [ [ "ab\ncdef\ng" ] ] )
            )
        ]


style : CodeEditor.Style
style =
    { fontSize = Sprite.Small, width = Units.ui 400, lines = 10 }
