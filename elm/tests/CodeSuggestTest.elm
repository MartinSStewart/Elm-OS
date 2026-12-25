module CodeSuggestTest exposing (suite)

import Code.Suggest
import Expect
import Test exposing (Test)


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
        , localNames = [ "main", "mapAll" ]
        , fieldNames = \() -> [ "count", "countdown", "text" ]
        , moduleNames = [ "Code", "Code.Index", "Main", "Ui" ]
        , textOf = source
        , packageModules = [ "List", "Json.Encode" ]
        , packageNames =
            \name ->
                if name == "List" then
                    Just [ "map", "map2", "Foo" ]

                else
                    Nothing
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
        , Test.test "module names, written in full" (\_ -> suggest "x = Code.I" |> Expect.equal [ ( "Code.Index", 6 ) ])
        , Test.test "the start of a module name" (\_ -> suggest "x = Co" |> Expect.equal [ ( "Code", 2 ), ( "Code.Index", 2 ) ])
        , Test.test "package module names" (\_ -> suggest "x = Json.E" |> Expect.equal [ ( "Json.Encode", 6 ) ])
        , Test.test "what a package module exposes" (\_ -> suggest "x = List.ma" |> Expect.equal [ ( "map", 2 ), ( "map2", 2 ) ])
        , Test.test "a name that isn't a module" (\_ -> suggest "x = D.fo" |> Expect.equal [])
        , Test.test "the module's own functions"
            (\_ ->
                suggest "    ma" |> Expect.equal [ ( "main", 2 ), ( "mapAll", 2 ) ]
            )
        , Test.test "not in a comment, a string or for one letter"
            (\_ ->
                Expect.equal [ [], [], [] ] [ suggest "-- Ui.te", suggest "\"Ui.te", suggest "m" ]
            )
        , Test.test "not on a keyword"
            (\_ ->
                let
                    onKeyword : String -> List String
                    onKeyword before =
                        Code.Suggest.suggest
                            { before = before
                            , localNames = [ "init", "iffy", "types" ]
                            , fieldNames = \() -> [ "index", "offset" ]
                            , moduleNames = []
                            , textOf = source
                            , packageModules = []
                            , packageNames = \_ -> Nothing
                            }
                            |> List.map .text
                in
                Expect.equal
                    [ [], [], [], [], [ "init" ] ]
                    [ onKeyword "    in"
                    , onKeyword "    if"
                    , onKeyword "    , of"
                    , onKeyword "type"
                    , onKeyword "    ini"
                    ]
            )
        , Test.test "a record's fields after its dot"
            (\_ ->
                Expect.equal
                    [ [ ( "text", 2 ) ], [ ( "count", 0 ), ( "countdown", 0 ), ( "text", 0 ) ], [ ( "countdown", 5 ) ] ]
                    [ suggest "model.te", suggest "    model.", suggest "List.map .count" ]
            )
        , Test.test "fields in a record or an update"
            (\_ ->
                Expect.equal
                    [ [ ( "count", 1 ), ( "countdown", 1 ) ], [ ( "text", 1 ) ], [ ( "count", 2 ), ( "countdown", 2 ) ] ]
                    [ suggest "{ model | c", suggest "x = { t", suggest "    , co" ]
            )
        , Test.test "not a field after `||`"
            (\_ ->
                suggest "a || ma" |> Expect.equal [ ( "main", 2 ), ( "mapAll", 2 ) ]
            )
        ]
