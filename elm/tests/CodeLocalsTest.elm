module CodeLocalsTest exposing (suite)

import Code.Locals
import CodeEditor.Declarations
import CodeEditor.Document
import Compiler.Core.Annotation
import Expect
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Names in the Code app's module, from its syntax tree"
        [ Test.test "top level definitions, with the annotation's name"
            (\_ ->
                Code.Locals.definitions (declarations sample)
                    |> List.map (\name -> ( name.name, start name.region ))
                    |> Expect.equal
                        [ ( "Msg", ( 3, 6 ) )
                        , ( "Click", ( 4, 7 ) )
                        , ( "Key", ( 5, 7 ) )
                        , ( "update", ( 8, 1 ) )
                        , ( "update", ( 9, 1 ) )
                        , ( "count", ( 23, 1 ) )
                        , ( "half", ( 27, 1 ) )
                        , ( "Model", ( 30, 12 ) )
                        , ( "bump", ( 34, 1 ) )
                        , ( "bump", ( 35, 1 ) )
                        ]
            )
        , Test.test "uses of top level names, not of locals spelled the same"
            (\_ ->
                (Code.Locals.find (declarations sample)).free
                    |> List.filter (\name -> List.member name.name [ "count", "Click", "Key", "Msg" ])
                    |> List.map (\name -> ( name.name, start name.region ))
                    |> List.sort
                    |> Expect.equal
                        [ ( "Click", ( 13, 17 ) )
                        , ( "Key", ( 16, 17 ) )
                        , ( "Msg", ( 8, 10 ) )
                        ]
            )
        , Test.test "local names in scope at a place"
            (\_ ->
                Code.Locals.scopeAt ( 17, 23 ) (declarations sample)
                    |> List.sort
                    |> Expect.equal [ "count", "model", "msg", "other" ]
            )
        , Test.test "a local is found in a module that doesn't parse, over a top level name spelled the same"
            (\_ ->
                Code.Locals.find (declarations sample)
                    |> .locals
                    |> Code.Locals.at ( 14, 22 )
                    |> Maybe.map (\( local, isDefinition ) -> ( local.name, start local.definition, isDefinition ))
                    |> Expect.equal (Just ( "count", ( 11, 9 ), False ))
            )
        , Test.test "the other places of a local"
            (\_ ->
                occurrences ( 14, 22 ) |> Expect.equal [ ( 11, 9 ) ]
            )
        , Test.test "the other places of a top level name"
            (\_ ->
                occurrences ( 13, 18 ) |> Expect.equal [ ( 4, 7 ) ]
            )
        , Test.test "the other places of a field"
            (\_ ->
                Expect.equal
                    [ [ ( 36, 15 ), ( 36, 30 ) ], [ ( 31, 7 ), ( 36, 30 ) ] ]
                    [ occurrences ( 31, 8 ), occurrences ( 36, 16 ) ]
            )
        , Test.test "what isn't used"
            (\_ ->
                CodeEditor.Document.fromString unusedSample
                    |> CodeEditor.Document.declarations
                    |> CodeEditor.Declarations.unused
                    |> List.map (\unused -> ( unused.name, ( unused.line, unused.from, unused.to ) ))
                    |> List.sort
                    |> Expect.equal
                        [ ( "A", ( 7, 6, 7 ) )
                        , ( "Unused", ( 4, 6, 12 ) )
                        , ( "a", ( 10, 6, 7 ) )
                        , ( "main", ( 16, 0, 4 ) )
                        , ( "never", ( 13, 18, 23 ) )
                        , ( "unusedFn", ( 28, 0, 8 ) )
                        , ( "y", ( 22, 8, 9 ) )
                        ]
            )
        , Test.test "a function being typed is still defined"
            (\_ ->
                Code.Locals.definitions (declarations sample)
                    |> List.map .name
                    |> List.member "half"
                    |> Expect.equal True
            )
        ]


declarations : String -> List CodeEditor.Declarations.Declaration
declarations text =
    CodeEditor.Document.fromString text
        |> CodeEditor.Document.declarations
        |> CodeEditor.Declarations.list


occurrences : ( Int, Int ) -> List ( Int, Int )
occurrences place =
    Code.Locals.occurrences place (declarations sample) |> List.map start |> List.sort


start : Compiler.Core.Annotation.Region -> ( Int, Int )
start (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) =
    ( row, column )


sample : String
sample =
    """module Main exposing (..)

type Msg
    = Click
    | Key String


update : Msg -> Int -> Int
update msg model =
    let
        count =
            case msg of
                Click ->
                    count + 1

                Key other ->
                    other ++

    in
    model


count =
    1


half x = x /


type alias Model =
    { count : Int }


bump : Model -> Model
bump model =
    { model | count = model.count + 1 }
"""


unusedSample : String
unusedSample =
    """module Main exposing (Model, Shown(..), main)

type Hidden
    = Used
    | Unused

type Shown
    = A

type alias Model =
    { a : Int }

type alias Private =
    { read : Int, never : Int }


main =
    helper Used


helper x =
    let
        y =
            1
    in
    x


unusedFn p =
    p.read
"""
