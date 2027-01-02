module CodeSuggestTest exposing (suite)

import Code.Suggest
import ElmSyntax
import Expect
import Test exposing (Test)


source : String -> Maybe String
source name =
    case name of
        "Ui" ->
            Just
                "module Ui exposing (..)\n\ntype alias Element =\n    Int\n\n\ntype Msg\n    = Click\n    | Hover\n\n\ntext : String -> Element\ntext s =\n    1\n\n\ntextInput : Int\ntextInput =\n    2\n"

        "Main" ->
            Just "module Main exposing (main)\n\nmain : Int\nmain =\n    1\n\n\nmapAll : Int\nmapAll =\n    2\n"

        "YouTube" ->
            Just
                "module YouTube exposing (Model, searchInputId, view)\n\ntype alias Model =\n    Int\n\n\nview : Int\nview =\n    1\n\n\nsearchInputId : Int\nsearchInputId =\n    2\n"

        "YouTube.Types" ->
            Just
                "module YouTube.Types exposing (Hidden, Shown, UiId(..))\n\ntype UiId\n    = SearchInput\n    | SearchButton\n\n\ntype Hidden\n    = Secret\n\n\ntype alias Shown =\n    Int\n"

        _ ->
            Nothing


suggest : String -> List ( String, Int )
suggest before =
    Code.Suggest.suggest
        { before = before
        , state = ElmSyntax.Normal
        , localNames = [ "main", "mapAll" ]
        , fieldNames = \() -> [ "count", "countdown", "text" ]
        , moduleNames = [ "Code", "Code.Index", "Main", "Ui", "YouTube", "YouTube.Types" ]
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
                suggest "x = Ui."
                    |> Expect.equal
                        [ ( "Click", 0 )
                        , ( "Element", 0 )
                        , ( "Hover", 0 )
                        , ( "Msg", 0 )
                        , ( "text", 0 )
                        , ( "textInput", 0 )
                        ]
            )
        , Test.test "module names, written in full" (\_ -> suggest "x = Code.I" |> Expect.equal [ ( "Code.Index", 6 ) ])
        , Test.test
            "the start of a module name"
            (\_ -> suggest "x = Co" |> Expect.equal [ ( "Code", 2 ), ( "Code.Index", 2 ) ])
        , Test.test "package module names" (\_ -> suggest "x = Json.E" |> Expect.equal [ ( "Json.Encode", 6 ) ])
        , Test.test
            "what a package module exposes"
            (\_ -> suggest "x = List.ma" |> Expect.equal [ ( "map", 2 ), ( "map2", 2 ) ])
        , Test.test "a name that isn't a module" (\_ -> suggest "x = D.fo" |> Expect.equal [])
        , Test.test "the module's own functions"
            (\_ ->
                suggest "    ma" |> Expect.equal [ ( "main", 2 ), ( "mapAll", 2 ), ( "Main", 2 ) ]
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
                            , state = ElmSyntax.Normal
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
                    [ [ ( "count", 1 ), ( "countdown", 1 ) ]
                    , [ ( "text", 1 ) ]
                    , [ ( "count", 2 ), ( "countdown", 2 ), ( "Code", 2 ), ( "Code.Index", 2 ) ]
                    ]
                    [ suggest "{ model | c", suggest "x = { t", suggest "    , co" ]
            )
        , Test.test "not a field after `||`"
            (\_ ->
                suggest "a || ma" |> Expect.equal [ ( "main", 2 ), ( "mapAll", 2 ), ( "Main", 2 ) ]
            )
        , Test.test "part of a module's name left out, and in the wrong case"
            (\_ ->
                Expect.equal
                    [ Just ( "YouTube.Types.SearchInput", 19 )
                    , Just ( "YouTube.Types.SearchInput", 19 )
                    , Just ( "YouTube.Types.SearchInput", 17 )
                    , Just ( "YouTube.Types", 5 )
                    , Just ( "YouTube.Types.SearchButton", 20 )
                    , Just ( "YouTube.Types.SearchInput", 18 )
                    ]
                    [ List.head (suggest "x = Youtube.SearchInput")
                    , List.head (suggest "x = youtube.SearchInput")
                    , List.head (suggest "x = Types.SearchInput")
                    , List.head (suggest "x = Types")
                    , List.head (suggest "x = youtube.searchButton")
                    , List.head (suggest "x = Yutube.SearchInput")
                    ]
            )
        , Test.test "only what another module exposes"
            (\_ ->
                Expect.equal
                    [ [ ( "Hidden", 0 ), ( "SearchButton", 0 ), ( "SearchInput", 0 ), ( "Shown", 0 ), ( "UiId", 0 ) ]
                    , []
                    ]
                    [ suggest "x = YouTube.Types."
                    , suggest "x = YouTube.Types.Secre"
                    ]
            )
        , Test.test "by the starts of words, by some letters and with one wrong"
            (\_ ->
                Expect.equal
                    [ [ ( "mapAll", 4 ) ], [ ( "countdown", 4 ) ], [ ( "main", 4 ) ], [ ( "searchInputId", 4 ) ] ]
                    [ suggest "    mAll"
                    , suggest "model.cntd"
                    , suggest "    mian" |> List.take 1
                    , suggest "x = YouTube.sInI"
                    ]
            )
        , Test.test "not after a comment's full stop"
            (\_ ->
                let
                    inState : ElmSyntax.State -> String -> List Code.Suggest.Item
                    inState state before =
                        Code.Suggest.suggest
                            { before = before
                            , state = state
                            , localNames = []
                            , fieldNames = \() -> [ "a", "a0" ]
                            , moduleNames = []
                            , textOf = source
                            , packageModules = []
                            , packageNames = \_ -> Nothing
                            }
                in
                Expect.equal
                    [ [], [], [], [], [], [] ]
                    [ inState ElmSyntax.Normal "x = 1 -- The end."
                    , inState ElmSyntax.Normal "{- The end."
                    , inState (ElmSyntax.InComment 1) "The end."
                    , inState ElmSyntax.InMultilineString "The end."
                    , inState ElmSyntax.Normal "exposing (.."
                    , inState ElmSyntax.Normal "x = 3."
                    ]
            )
        ]
