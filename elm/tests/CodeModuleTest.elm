module CodeModuleTest exposing (suite)

{-| The Code app's modules, kept as syntax trees (Code.Module): whatever the text, it comes back
exactly, also after the Model was saved and read back.
-}

import Code.Module
import Expect
import Rules.Ast
import SeqDict
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Code.Module"
        [ Test.test "formatted code is all tree"
            (\() -> parts formatted |> Expect.equal (Just [ "tree", "tree", "tree" ]))
        , Test.test "a declaration that prints otherwise is text, the others trees"
            (\() ->
                parts (String.replace "a + 1" "(a + 1)" formatted)
                    |> Expect.equal (Just [ "tree", "x =\n    (a + 1)", "tree" ])
            )
        , Test.test "a declaration that isn't code yet is text, the others trees"
            (\() ->
                parts (String.replace "a + 1" "a + (" formatted)
                    |> Expect.equal (Just [ "tree", "x =\n    a + (", "tree" ])
            )
        , Test.test "with its type and doc comment"
            (\() ->
                parts (String.replace "x =\n" "{-| X.\n-}\nx : Int\nx =\n" formatted |> String.replace "a + 1" "a + (")
                    |> Expect.equal (Just [ "tree", "{-| X.\n-}\nx : Int\nx =\n    a + (", "tree" ])
            )
        , Test.test "with the comments before it"
            (\() ->
                parts (String.replace "T Int" "T (" formatted)
                    |> Expect.equal (Just [ "tree", "tree", "\n-- LATER\n\n\ntype T\n    = T (" ])
            )
        , Test.test "a text with another start is only text"
            (\() -> parts "modul A" |> Expect.equal Nothing)
        , Test.test "every text comes back exactly"
            (\() ->
                List.map (\text -> Code.Module.text (Code.Module.read (Code.Module.fromText text))) texts
                    |> Expect.equal texts
            )
        , Test.test "the texts the program has are taken from it"
            (\() ->
                Code.Module.fromTexts SeqDict.empty (SeqDict.fromList [ ( "A", formatted ) ])
                    |> SeqDict.map (\_ module_ -> Code.Module.read module_)
                    |> Code.Module.restored (Code.Module.shipped (SeqDict.fromList [ ( "A", "other" ) ]))
                    |> SeqDict.map (\_ module_ -> Code.Module.text module_)
                    |> Expect.equal (SeqDict.fromList [ ( "A", formatted ) ])
            )
        ]


{-| What `text` is kept as: for each declaration "tree", or its text.
-}
parts : String -> Maybe (List String)
parts text =
    Code.Module.toTree text
        |> Maybe.map
            (\tree ->
                List.map
                    (\declaration ->
                        case declaration of
                            Rules.Ast.UnparsedDeclaration data ->
                                data.text

                            _ ->
                                "tree"
                    )
                    tree.declarations
            )


formatted : String
formatted =
    """module A exposing (a, x)

import Dict exposing (Dict)


{-| A.
-}
a : Int
a =
    1


x =
    a + 1



-- LATER


type T
    = T Int
"""


texts : List String
texts =
    [ ""
    , "\n"
    , "module A exposing (..)"
    , formatted
    , formatted ++ "\n\n"
    , "\n" ++ formatted
    , String.dropRight 1 formatted
    , String.replace "a + 1" "a  +  1" formatted
    , String.replace "x =\n" "\nx =\n" formatted
    , String.replace "x =\n" "x = [ \"\"\"\n\n\n  \"\"\"\n" formatted
    , String.replace "-- LATER" "{- LATER\n\n\n-}" formatted
    , String.replace "import Dict" "import" formatted
    , String.replace "\n" "\u{000D}\n" formatted
    , formatted ++ "\n\n\nplaceOf0 =\n    ()\n"
    ]
