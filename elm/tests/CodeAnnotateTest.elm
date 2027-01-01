module CodeAnnotateTest exposing (suite)

import Code.Annotate
import Dict exposing (Dict)
import Expect
import Test exposing (Test)
import TypeCheck
import TypeCheckWorker


{-| Type annotations for declarations without one, from the type check of a module `B`
that imports `A`.
-}
suite : Test
suite =
    let
        textA : String
        textA =
            String.join "\n"
                [ "module A exposing (Point, Shape(..), empty, origin)"
                , ""
                , "import Set exposing (Set)"
                , ""
                , ""
                , "type alias Point ="
                , "    { x : Int, y : Int }"
                , ""
                , ""
                , "type Shape"
                , "    = Circle Float"
                , ""
                , ""
                , "origin : Point"
                , "origin ="
                , "    { x = 0, y = 0 }"
                , ""
                , ""
                , "empty : Set Int"
                , "empty ="
                , "    Set.empty"
                , ""
                ]

        textB : String
        textB =
            String.join "\n"
                [ "module B exposing (..)"
                , ""
                , "import A exposing (Shape)"
                , "import Dict"
                , ""
                , ""
                , "twice f x ="
                , "    f (f x)"
                , ""
                , ""
                , "area shape ="
                , "    case shape of"
                , "        A.Circle r ->"
                , "            r * r"
                , ""
                , ""
                , "start ="
                , "    A.origin"
                , ""
                , ""
                , "lookup : comparable -> Dict.Dict comparable v -> Maybe v"
                , "lookup k d ="
                , "    Dict.get k d"
                , ""
                , ""
                , "find k ="
                , "    Dict.get k (Dict.fromList [ ( k, [ start ] ) ])"
                , ""
                , ""
                , "nothing ="
                , "    A.empty"
                , ""
                , ""
                , "swap ( a, b ) ="
                , "    ( b, a )"
                , ""
                , ""
                , "pair a b ="
                , "    { first = a, second = b, unit = () }"
                , ""
                , ""
                , "getX r ="
                , "    r.x"
                , ""
                ]

        modules : Dict String String
        modules =
            Dict.fromList [ ( "A", textA ), ( "B", textB ) ]

        inferred : Result String (Dict String Code.Annotate.Inferred)
        inferred =
            case
                TypeCheckWorker.checked
                    (\name -> Dict.get name modules)
                    (TypeCheckWorker.shown 1 textB)
                    TypeCheck.emptyCache
                    |> Tuple.first
                    |> TypeCheck.latest "B"
            of
                Just found ->
                    let
                        -- Type errors. The code rules' problems, which are named like `ModuleHeaders`, are
                        -- expected: `B` has no annotations yet.
                        problems : List TypeCheck.Problem
                        problems =
                            List.filter (\problem -> problem.title == String.toUpper problem.title) found.problems
                    in
                    if List.isEmpty problems then
                        Ok found.inferred

                    else
                        Err (String.join "\n" (List.map .message problems))

                Nothing ->
                    Err "not checked"
    in
    Test.describe "Code.Annotate"
        [ Test.test "the annotations, named as the module names them"
            (\_ ->
                inferred
                    |> Result.map (\found -> found |> Dict.map (\_ one -> one.annotation) |> Dict.toList)
                    |> Expect.equal
                        (Ok
                            [ ( "area", "area : Shape -> Float" )
                            , ( "find", "find : comparable -> Maybe (List A.Point)" )
                            , ( "getX", "getX : { b | x : a } -> a" )
                            , ( "nothing", "nothing : Set.Set Int" )
                            , ( "pair", "pair : a -> b -> { first : a, second : b, unit : () }" )
                            , ( "start", "start : A.Point" )
                            , ( "swap", "swap : ( a, b ) -> ( b, a )" )
                            , ( "twice", "twice : (a -> a) -> a -> a" )
                            ]
                        )
            )
        , Test.test "what is inserted where: an import of a module it names that isn't imported"
            (\_ ->
                inferred
                    |> Result.map (\found -> Dict.get "nothing" found |> Maybe.map Code.Annotate.insertions)
                    |> Expect.equal (Ok (Just [ ( 2, "import Set\n" ), ( 29, "nothing : Set.Set Int\n" ) ]))
            )
        , Test.test "what is inserted where: just the annotation"
            (\_ ->
                inferred
                    |> Result.map (\found -> Dict.get "twice" found |> Maybe.map Code.Annotate.insertions)
                    |> Expect.equal (Ok (Just [ ( 6, "twice : (a -> a) -> a -> a\n" ) ]))
            )
        ]
