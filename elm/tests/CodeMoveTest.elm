module CodeMoveTest exposing (suite)

import Code.Move
import Code.Tree
import Expect
import Formatter
import Test exposing (Test)


{-| Martin's case: History's Model (and the types it uses) going to History.Types, with
Main using History.Model.
-}
history : String
history =
    """module History exposing (Model, Msg(..), init, update, view)

import Dict exposing (Dict)
import Html exposing (Html, text)
import Ui exposing (Element)


{-| The history app's state. -}
type alias Model =
    { commits : Dict String Commit
    , open : Maybe Page
    }


-- A commit, as shown.
type alias Commit =
    { message : String }


type Page
    = Overview
    | Diff String


type Msg
    = Opened Page


init : Model
init =
    { commits = Dict.empty, open = Nothing }


update : Msg -> Model -> Model
update msg model =
    case msg of
        Opened page ->
            { model | open = Just page }


view : Model -> Element Msg
view model =
    case model.open of
        Just Overview ->
            Ui.text "overview"

        Just (Diff name) ->
            Ui.text name

        Nothing ->
            Ui.text (Html.text "none" |> always "none")
"""


historyTypes : String
historyTypes =
    """module History.Types exposing (Thing)


type alias Thing =
    Int
"""


main_ : String
main_ =
    """module Main exposing (main)

import History
import Ui


type alias Model =
    { history : History.Model }


main : Model -> Ui.Element History.Msg
main model =
    History.view model.history
"""


other : String
other =
    """module Other exposing (x)

import History exposing (Model, init)


x : Model
x =
    init
"""


ui : String
ui =
    """module Ui exposing (Element, text)


type Element msg
    = Element


text : String -> Element msg
text _ =
    Element
"""


modules : List ( String, String )
modules =
    [ ( "History", history ), ( "History.Types", historyTypes ), ( "Main", main_ ), ( "Other", other ), ( "Ui", ui ) ]


format : String -> String
format text =
    Formatter.format text |> Maybe.withDefault ("DOESN'T PARSE:\n" ++ text)


changed : String -> Result String (List ( String, String )) -> Maybe String
changed name result =
    case result of
        Ok list ->
            List.filter (\( n, _ ) -> n == name) list |> List.head |> Maybe.map Tuple.second

        Err _ ->
            Nothing


suite : Test
suite =
    let
        moved : Result String (List ( String, String ))
        moved =
            Code.Move.move { from = "History", name = "Model", to = "History.Types" } modules
    in
    Test.describe "Code.Move"
        [ Test.test "finds the declaration on a line"
            (\_ ->
                [ 7, 10, 14, 16, 18 ]
                    |> List.map (\line -> Code.Move.declarationAt line history |> Maybe.map .name)
                    |> Expect.equal [ Just "Model", Just "Model", Just "Commit", Just "Commit", Nothing ]
            )
        , Test.test "takes along what the declaration uses"
            (\_ ->
                Code.Move.movesWith "Model" history
                    |> Expect.equal (Ok [ "Commit", "Page" ])
            )
        , Test.test "the changed modules"
            (\_ ->
                Result.map (\list -> list |> List.map Tuple.first |> List.sort) moved
                    |> Expect.equal (Ok [ "History", "History.Types", "Main", "Other" ])
            )
        , Test.test "the source keeps what stays and imports what moved"
            (\_ ->
                changed "History" moved
                    |> Expect.equal
                        (Just
                            (format
                                """module History exposing (Msg(..), init, update, view)

import Dict
import History.Types
import Html exposing (Html, text)
import Ui exposing (Element)


type Msg
    = Opened History.Types.Page


init : History.Types.Model
init =
    { commits = Dict.empty, open = Nothing }


update : Msg -> History.Types.Model -> History.Types.Model
update msg model =
    case msg of
        Opened page ->
            { model | open = Just page }


view : History.Types.Model -> Element Msg
view model =
    case model.open of
        Just History.Types.Overview ->
            Ui.text "overview"

        Just (History.Types.Diff name) ->
            Ui.text name

        Nothing ->
            Ui.text (Html.text "none" |> always "none")
"""
                            )
                        )
            )
        , Test.test "the target gets the code and its imports"
            (\_ ->
                changed "History.Types" moved
                    |> Expect.equal
                        (Just
                            (format
                                """module History.Types exposing (Thing, Model, Page(..))

import Dict exposing (Dict)


type alias Thing =
    Int


{-| The history app's state. -}
type alias Model =
    { commits : Dict String Commit
    , open : Maybe Page
    }


-- A commit, as shown.
type alias Commit =
    { message : String }


type Page
    = Overview
    | Diff String
"""
                            )
                        )
            )
        , Test.test "qualified uses elsewhere name the new module"
            (\_ ->
                changed "Main" moved
                    |> Expect.equal
                        (Just
                            (format
                                """module Main exposing (main)

import History
import Ui
import History.Types


type alias Model =
    { history : History.Types.Model }


main : Model -> Ui.Element History.Msg
main model =
    History.view model.history
"""
                            )
                        )
            )
        , Test.test "exposed uses elsewhere import the new module"
            (\_ ->
                changed "Other" moved
                    |> Expect.equal
                        (Just
                            (format
                                """module Other exposing (x)

import History exposing (init)
import History.Types exposing (Model)


x : Model
x =
    init
"""
                            )
                        )
            )
        , Test.test "to a new module"
            (\_ ->
                Code.Move.move { from = "History", name = "Page", to = "History.Page" } modules
                    |> changed "History.Page"
                    |> Expect.equal
                        (Just
                            (format
                                "module History.Page exposing (Page(..))\n\n\ntype Page\n    = Overview\n    | Diff String\n"
                            )
                        )
            )
        , Test.test "qualifiers follow the target's imports"
            (\_ ->
                Code.Move.move { from = "A", name = "f", to = "B" }
                    [ ( "A"
                      , "module A exposing (f, h)\n\nimport Ui as U\n\n\nf : U.Element msg\nf =\n    U.text \"\"\n\n\nh : Int\nh =\n    1\n"
                      )
                    , ( "B", "module B exposing (g)\n\nimport Ui\n\n\ng : Int\ng =\n    1\n" )
                    , ( "Ui", ui )
                    ]
                    |> Result.map (List.filter (\( n, _ ) -> n == "B"))
                    |> Expect.equal
                        (Ok
                            [ ( "B"
                              , format
                                    "module B exposing (g, f)\n\nimport Ui\n\n\ng : Int\ng =\n    1\n\n\nf : Ui.Element msg\nf =\n    Ui.text \"\"\n"
                              )
                            ]
                        )
            )
        , Test.test "refuses an import cycle"
            (\_ ->
                Code.Move.move { from = "A", name = "f", to = "B" }
                    [ ( "A"
                      , "module A exposing (f, h)\n\nimport C\n\n\nf : Int\nf =\n    C.c\n\n\nh : Int\nh =\n    f\n"
                      )
                    , ( "B", "module B exposing (g)\n\n\ng : Int\ng =\n    1\n" )
                    , ( "C", "module C exposing (c)\n\nimport B\n\n\nc : Int\nc =\n    B.g\n" )
                    ]
                    |> Result.map (always ())
                    |> Expect.err
            )
        , Test.test "the target's own uses lose their qualifier"
            (\_ ->
                Code.Move.move { from = "A", name = "f", to = "B" }
                    [ ( "A", "module A exposing (f, h)\n\n\nf : Int\nf =\n    1\n\n\nh : Int\nh =\n    2\n" )
                    , ( "B", "module B exposing (g)\n\nimport A\n\n\ng : Int\ng =\n    A.f + A.h\n" )
                    ]
                    |> changed "B"
                    |> Expect.equal
                        (Just
                            (format
                                "module B exposing (g, f)\n\nimport A\n\n\ng : Int\ng =\n    f + A.h\n\n\nf : Int\nf =\n    1\n"
                            )
                        )
            )
        , Test.test "renames a type everywhere, keeping its constructors"
            (\_ ->
                Code.Tree.renameTexts { module_ = "History", name = "Page", newName = "Screen" } modules
                    |> Result.map (List.map Tuple.first)
                    |> Expect.equal (Ok [ "History" ])
            )
        , Test.test "renames a type alias in the modules that use it"
            (\_ ->
                Code.Tree.renameTexts { module_ = "History", name = "Model", newName = "State" } modules
                    |> Result.map List.sort
                    |> Result.map
                        (List.map
                            (\( name, text ) ->
                                ( name
                                , List.length (String.indexes "State" text)
                                , List.length (String.indexes "Model" text)
                                )
                            )
                        )
                    |> Expect.equal (Ok [ ( "History", 6, 0 ), ( "Main", 1, 2 ), ( "Other", 2, 0 ) ])
            )
        , Test.test "renames a function, qualified and exposed uses"
            (\_ ->
                Code.Tree.renameTexts { module_ = "A", name = "f", newName = "g" }
                    [ ( "A"
                      , "module A exposing (f, h)\n\n\n{-| f -}\nf : Int\nf =\n    1\n\n\nh : Int\nh =\n    f + 1\n"
                      )
                    , ( "B", "module B exposing (b)\n\nimport A exposing (f)\n\n\nb : Int\nb =\n    f + A.f\n" )
                    , ( "C", "module C exposing (c)\n\nimport A as X\n\n\nc : Int\nc =\n    X.f\n" )
                    ]
                    |> Expect.equal
                        (Ok
                            [ ( "A"
                              , format
                                    "module A exposing (g, h)\n\n\n{-| f -}\ng : Int\ng =\n    1\n\n\nh : Int\nh =\n    g + 1\n"
                              )
                            , ( "B"
                              , format "module B exposing (b)\n\nimport A exposing (g)\n\n\nb : Int\nb =\n    g + A.g\n"
                              )
                            , ( "C", format "module C exposing (c)\n\nimport A as X\n\n\nc : Int\nc =\n    X.g\n" )
                            ]
                        )
            )
        , Test.test "breaks a line the new name makes too long, as saving the module would"
            (\_ ->
                let
                    newName : String
                    newName =
                        "g" ++ String.repeat 60 "o"

                    source : String -> String
                    source name =
                        "module A exposing ("
                            ++ name
                            ++ ", h)\n\n\n"
                            ++ name
                            ++ " : Int\n"
                            ++ name
                            ++ " =\n    1\n\n\nh : List Int\nh =\n    [ "
                            ++ name
                            ++ ", "
                            ++ name
                            ++ " ]\n"
                in
                Code.Tree.renameTexts { module_ = "A", name = "f", newName = newName } [ ( "A", source "f" ) ]
                    |> Expect.equal
                        (Ok
                            [ ( "A"
                              , String.replace
                                    (", " ++ newName ++ " ]")
                                    ("\n    , " ++ newName ++ "\n    ]")
                                    (source newName)
                              )
                            ]
                        )
            )
        , Test.test "refuses a name the module has"
            (\_ ->
                Code.Tree.renameTexts { module_ = "History", name = "init", newName = "update" } modules
                    |> Expect.err
            )
        ]
