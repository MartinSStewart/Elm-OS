module ParseRecoveryTest exposing (suite)

import CodeEditor.Declarations
import CodeEditor.Document
import Compiler.Core.Annotation
import Compiler.IR.Source
import Compiler.Parse.Declaration
import Compiler.Parse.Module
import Expect
import Fuzz
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Parsing code that is being typed"
        [ recovery
        , splitting
        , incremental
        ]


{-| What a declaration's syntax tree holds, in short: each declaration as its kind and
name, and every piece of text that didn't parse, by where it was found.
-}
type Found
    = Value String
    | Type String
    | BadDeclaration String
    | BadExpression String
    | BadDefinition String
    | BadBranch String


found : String -> List Found
found text =
    CodeEditor.Document.fromString text
        |> CodeEditor.Document.declarations
        |> CodeEditor.Declarations.list
        |> List.concatMap (\d -> List.concatMap (\( _, decl ) -> foundInDecl decl) d.syntax)


foundInDecl : Compiler.Parse.Declaration.Decl -> List Found
foundInDecl decl =
    case decl of
        Compiler.Parse.Declaration.Value _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value value)) ->
            Value (Compiler.Core.Annotation.toValue (Tuple.second value.name)) :: foundInExpr (Tuple.second value.body)

        Compiler.Parse.Declaration.Union _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union ( _, name ) _ _ _)) ->
            [ Type (Compiler.Core.Annotation.toValue name) ]

        Compiler.Parse.Declaration.Alias _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias alias)) ->
            [ Type (Compiler.Core.Annotation.toValue (Tuple.second alias.name)) ]

        Compiler.Parse.Declaration.Port _ _ ->
            []

        Compiler.Parse.Declaration.BadSyntax (Compiler.Core.Annotation.At _ text) ->
            [ BadDeclaration text ]


foundInExpr : Compiler.IR.Source.Expr -> List Found
foundInExpr (Compiler.Core.Annotation.At _ expr) =
    case expr of
        Compiler.IR.Source.BadSyntax text ->
            [ BadExpression text ]

        Compiler.IR.Source.Let defs _ body ->
            List.concatMap
                (\( _, Compiler.Core.Annotation.At _ def ) ->
                    case def of
                        Compiler.IR.Source.Define _ _ ( _, value ) _ ->
                            foundInExpr value

                        Compiler.IR.Source.Destruct _ ( _, value ) ->
                            foundInExpr value

                        Compiler.IR.Source.BadDefinition text ->
                            [ BadDefinition text ]
                )
                defs
                ++ foundInExpr body

        Compiler.IR.Source.Case _ ( _, subject ) branches ->
            foundInExpr subject
                ++ List.concatMap
                    (\( ( _, Compiler.Core.Annotation.At _ pattern ), ( _, body ) ) ->
                        case pattern of
                            Compiler.IR.Source.PBadSyntax text ->
                                [ BadBranch text ]

                            _ ->
                                foundInExpr body
                    )
                    branches

        Compiler.IR.Source.Call function ( _, first ) rest ->
            List.concatMap foundInExpr (function :: first :: List.map Tuple.second rest)

        Compiler.IR.Source.Parens ( _, inner ) ->
            foundInExpr inner

        _ ->
            []


recovery : Test
recovery =
    Test.describe "recovering from syntax errors"
        [ Test.test "a let definition's body that doesn't parse keeps the others"
            (\_ ->
                found "foo =\n    let\n        a =\n            1 +\n\n        b =\n            2\n    in\n    a + b\n"
                    |> Expect.equal [ Value "foo", BadExpression "1 +" ]
            )
        , Test.test "a let definition that is only a name"
            (\_ ->
                found "foo =\n    let\n        a\n\n        b =\n            2\n    in\n    b\n"
                    |> Expect.equal [ Value "foo", BadDefinition "a" ]
            )
        , Test.test "a case branch being typed"
            (\_ ->
                found "foo x =\n    case x of\n        Nothing ->\n            0\n\n        Just\n"
                    |> Expect.equal [ Value "foo", BadBranch "Just" ]
            )
        , Test.test "a case branch's body that doesn't parse"
            (\_ ->
                found
                    "foo x =\n    case x of\n        Nothing ->\n            f (\n\n        Just y ->\n            y\n"
                    |> Expect.equal [ Value "foo", BadExpression "f (" ]
            )
        , Test.test "a declaration whose start doesn't parse"
            (\_ ->
                found "foo x y\n\n\nbar =\n    1\n"
                    |> Expect.equal [ BadDeclaration "foo x y", Value "bar" ]
            )
        , Test.test "a top-level body that doesn't parse keeps its name"
            (\_ ->
                found "foo : Int\nfoo =\n    1 +\n"
                    |> Expect.equal [ Value "foo", BadExpression "1 +" ]
            )
        , Test.test "the strict parse still fails"
            (\_ ->
                Compiler.Parse.Module.fromByteString
                    Compiler.Parse.Module.Application
                    "module A exposing (..)\n\n\nfoo =\n    1 +\n"
                    |> Result.toMaybe
                    |> Expect.equal Nothing
            )
        , Test.test "a module recovers, a declaration that doesn't parse at all becoming a value of its name"
            (\_ ->
                Compiler.Parse.Module.fromByteStringRecovering
                    Compiler.Parse.Module.Application
                    "module A exposing (..)\n\n\nfoo x y\n\n\nbar =\n    foo\n"
                    |> Result.map
                        (\(Compiler.IR.Source.Module m) ->
                            List.map
                                (\(Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value v)) ->
                                    Compiler.Core.Annotation.toValue (Tuple.second v.name)
                                )
                                m.values
                                |> List.sort
                        )
                    |> Expect.equal (Ok [ "bar", "foo" ])
            )
        ]


lineCounts : String -> List ( Int, Int )
lineCounts text =
    CodeEditor.Document.fromString text
        |> CodeEditor.Document.declarations
        |> CodeEditor.Declarations.list
        |> List.map (\d -> ( d.firstLine, d.lineCount ))


splitting : Test
splitting =
    Test.describe "splitting into declarations"
        [ Test.test
            "the header isn't a declaration; a doc comment and an annotation go with the definition; a comment with the one before"
            (\_ ->
                lineCounts
                    "module A exposing (..)\n\nimport B\n\n\n{-| Doc\n-}\nfoo : Int\nfoo =\n    1\n\n\n\n-- SECTION\n\n\nbar =\n    \"\"\"\nnot a declaration\n\"\"\"\n"
                    |> Expect.equal [ ( 5, 11 ), ( 16, 5 ) ]
            )
        , Test.test "comments before the first declaration go with it"
            (\_ ->
                lineCounts "module A exposing (..)\n\nimport B\n\n\n-- MODEL\n\n\ntype alias Model =\n    Int\n"
                    |> Expect.equal [ ( 5, 6 ) ]
            )
        , Test.test "a line in a block comment is not a declaration"
            (\_ ->
                lineCounts "a =\n    1\n{-\nb =\n    2\n-}\n\n\nc =\n    3\n"
                    |> Expect.equal [ ( 0, 8 ), ( 8, 3 ) ]
            )
        ]


{-| Code to type into, and what is typed.
-}
sample : String
sample =
    String.join "\n"
        [ "module A exposing (..)"
        , ""
        , "import B"
        , ""
        , ""
        , "{-| Doc"
        , "-}"
        , "foo : Int -> Int"
        , "foo x ="
        , "    let"
        , "        y ="
        , "            x + 1"
        , "    in"
        , "    case y of"
        , "        0 ->"
        , "            1"
        , ""
        , "        _ ->"
        , "            y"
        , ""
        , ""
        , "-- SECTION"
        , ""
        , ""
        , "type Thing"
        , "    = A"
        , "    | B Int"
        , ""
        , ""
        , "bar ="
        , "    \"\"\""
        , "text"
        , "\"\"\""
        , ""
        ]


typed : List String
typed =
    [ "\n"
    , "x"
    , " "
    , "baz : Int\n"
    , "baz =\n"
    , "{-"
    , "-}"
    , "{-| d -}\n"
    , "\"\"\""
    , "-- c\n"
    , "case x of\n"
    , "let\n"
    , " in "
    , "("
    , ")"
    , "import C\n"
    , "    "
    , "foo"
    , "\nfoo 1 ="
    ]


edit : Fuzz.Fuzzer ( Float, Float, Maybe String )
edit =
    Fuzz.triple (Fuzz.floatRange 0 1) (Fuzz.floatRange 0 1) (Fuzz.maybe (Fuzz.oneOfValues typed))


{-| However the text changes, the declarations kept up to date are those of the new text.
-}
incremental : Test
incremental =
    Test.fuzz (Fuzz.list edit)
        "kept up to date as the text changes"
        (\edits ->
            let
                after : CodeEditor.Document.Document
                after =
                    List.foldl
                        (\( a, b, inserted ) document ->
                            let
                                at : Int
                                at =
                                    round (a * toFloat (CodeEditor.Document.length document))
                            in
                            case inserted of
                                Just text ->
                                    CodeEditor.Document.replace at at text document

                                Nothing ->
                                    CodeEditor.Document.replace at (at + round (b * 30)) "" document
                        )
                        (CodeEditor.Document.fromString sample)
                        (List.take 8 edits)
            in
            CodeEditor.Declarations.list (CodeEditor.Document.declarations after)
                |> Expect.equal
                    (CodeEditor.Declarations.list
                        (CodeEditor.Document.declarations
                            (CodeEditor.Document.fromString (CodeEditor.Document.toString after))
                        )
                    )
        )
