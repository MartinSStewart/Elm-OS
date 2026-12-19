module CodeSuggestTest exposing (suite)

import Code.Suggest
import Expect
import Test exposing (Test)


header : String
header =
    "module Main exposing (main)\n\nimport Code.Index\nimport Dict as D exposing (Dict)\nimport Ui"


source : String -> Maybe String
source name =
    case name of
        "Ui" ->
            Just "module Ui exposing (text)\n\ntype alias Element =\n    Int\n\n\ntype Msg\n    = Click\n    | Hover\n\n\ntext : String -> Element\ntext s =\n    1\n\n\ntextInput : Int\ntextInput =\n    2\n"

        "Main" ->
            Just "module Main exposing (main)\n\nmain : Int\nmain =\n    1\n\n\nmapAll : Int\nmapAll =\n    2\n"

        _ ->
            Nothing


suggest : String -> List ( String, Int )
suggest before =
    Code.Suggest.suggest
        { before = before
        , header = header
        , thisModule = "Main"
        , moduleNames = [ "Code", "Code.Index", "Dict", "Ui" ]
        , textOf = source
        }
        |> List.map (\item -> ( item.text, item.replace ))


suite : Test
suite =
    Test.describe "Code.Suggest"
        [ Test.test "names of a module"
            (\_ ->
                Code.Suggest.namesOf (Maybe.withDefault "" (source "Ui"))
                    |> Expect.equal [ "Element", "Msg", "Click", "Hover", "text", "textInput" ]
            )
        , Test.test "after the dot of an imported module"
            (\_ ->
                suggest "    Ui.te" |> Expect.equal [ ( "text", 2 ), ( "textInput", 2 ) ]
            )
        , Test.test "right after the dot"
            (\_ ->
                suggest "x = Ui." |> Expect.equal [ ( "Click", 0 ), ( "Element", 0 ), ( "Hover", 0 ), ( "Msg", 0 ), ( "text", 0 ), ( "textInput", 0 ) ]
            )
        , Test.test "a module's alias"
            (\_ ->
                suggest "x = D.fo" |> Expect.equal []
            )
        , Test.test "imported module names"
            (\_ ->
                suggest "x = Co" |> Expect.equal [ ( "Code.Index", 2 ) ]
            )
        , Test.test "import line"
            (\_ ->
                suggest "import Co" |> Expect.equal [ ( "Code", 2 ), ( "Code.Index", 2 ) ]
            )
        , Test.test "the module's own functions"
            (\_ ->
                suggest "    ma" |> Expect.equal [ ( "main", 2 ), ( "mapAll", 2 ) ]
            )
        , Test.test "not in a comment, a string or for one letter"
            (\_ ->
                Expect.equal [ [], [], [] ] [ suggest "-- Ui.te", suggest "\"Ui.te", suggest "m" ]
            )
        , Test.test "not after a record"
            (\_ ->
                suggest "model.te" |> Expect.equal []
            )
        ]
