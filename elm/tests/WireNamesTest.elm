module WireNamesTest exposing (suite)

{-| What tools/wire refuses to build: an app's code that would see into an opaque type
(WireGen.Generate).
-}

import Dict
import Expect
import Test exposing (Test)
import WireGen.Generate


{-| The problems found with this app in a program. (The program has another: no frozen version.)
-}
problems : String -> List String
problems =
    problemsWith True


problemsWith : Bool -> String -> List String
problemsWith debug app =
    WireGen.Generate.generate
        { entry = "ElmOs", config = "Main.config", model = "Main.Model", msg = "Main.Msg", draft = True, debug = debug }
        Dict.empty
        [ { path = "Main.elm"
          , source = """module Main exposing (Model, Msg, config)

import Inspect
import Secret


type alias Model =
    { secret : Secret.Secret }


type Msg
    = Msg


config : ()
config =
    ()


inspectModel : Model -> Inspect.Value
inspectModel =
    Inspect.byWire
"""
          }
        , { path = "Secret.elm", source = "module Secret exposing (Secret)\n\n\ntype Secret\n    = Secret String\n" }
        , { path = "Paint.elm", source = app }
        , { path = "Evergreen/Migrate/V1.elm", source = "module Evergreen.Migrate.V1 exposing (one)\n\n\none w3_x0 =\n    w3_x0\n" }
        ]
        |> Tuple.second
        |> (\result ->
                case result of
                    Ok _ ->
                        []

                    Err found ->
                        List.filter (\problem -> not (String.contains "make migration" problem)) found
           )


suite : Test
suite =
    Test.describe "What tools/wire writes can't be used by an app"
        [ Test.test "an ordinary app, a comment and a string are fine"
            (\_ ->
                problems "module Paint exposing (one)\n\n\n-- w3_encode_Secret, Inspect.byWire\n\n\none : String\none =\n    \"w3_encode_Secret\"\n"
                    |> Expect.equal []
            )
        , Test.test "an encoder, wherever it is in the code"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport Secret\n\n\none =\n    let\n        two =\n            [ \\a -> Secret.w3_encode_Secret a ]\n    in\n    two\n"
                    |> Expect.equal [ "Paint.elm, line 9: w3_encode_Secret is written by tools/wire, for the code it writes: it would see into an opaque type" ]
            )
        , Test.test "a decoder of the app's own type, without a module name"
            (\_ ->
                problems "module Paint exposing (one)\n\n\none =\n    w3_decode_Model\n"
                    |> Expect.equal [ "Paint.elm, line 5: w3_decode_Model is written by tools/wire, for the code it writes: it would see into an opaque type" ]
            )
        , Test.test "a function that shows any value"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport Inspect\nimport Secret\n\n\none : Secret.Secret -> Inspect.Value\none =\n    Inspect.byWire\n"
                    |> Expect.equal [ "Paint.elm, line 9: Inspect.byWire can only be used in Main: it would see into an opaque type" ]
            )
        , Test.test "a module that tools/wire writes"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport ElmOs\n\n\none =\n    ElmOs.codecs\n"
                    |> Expect.equal [ "Paint.elm, line 3: ElmOs is written by tools/wire, and can't be imported" ]
            )
        , Test.test "Debug, only in a build that can have it"
            (\_ ->
                let
                    app =
                        "module Paint exposing (one)\n\nimport Debug exposing (log)\n\n\n-- Debug.todo\n\n\none =\n    Debug.toString (log \"Debug.log\" 1)\n"
                in
                ( problemsWith True app, problemsWith False app )
                    |> Expect.equal
                        ( []
                        , [ "Paint.elm, line 3: import Debug can only be in a build for trying things out (make run, make dev)"
                          , "Paint.elm, line 10: Debug.toString can only be in a build for trying things out (make run, make dev)"
                          ]
                        )
            )
        , Test.test "the functions of LargeData that keep a value and read it"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport LargeData exposing (LargeData)\n\n\none : LargeData Int\none =\n    LargeData.set (LargeData.get (LargeData.set 1))\n\n\nstored =\n    1\n\n\ntwo =\n    stored\n"
                    |> Expect.equal []
            )
        , Test.test "the others, by an alias or exposed"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport LargeData as L exposing (evict)\n\n\none =\n    L.stored\n"
                    |> List.map (String.left 44)
                    |> Expect.equal [ "Paint.elm, line 3: LargeData.evict can only ", "Paint.elm, line 7: LargeData.stored can only" ]
            )
        , Test.test "everything exposed"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport Kv exposing (..)\n\n\none =\n    foldUnordered\n"
                    |> List.map (String.left 32)
                    |> Expect.equal [ "Paint.elm, line 3: Kv.(..) can o" ]
            )
        , Test.test "Wire, which has functions that do such things for the OS's modules"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport Wire\n\n\none =\n    Wire.encodeInt\n"
                    |> List.map (String.left 40)
                    |> Expect.equal [ "Paint.elm, line 3: Wire can only be used" ]
            )
        , Test.test "Wire in a module that can have it, but not what is only for Wire"
            (\_ ->
                problems "module Effect exposing (one)\n\nimport Kv\nimport Wire\n\n\none =\n    ( Wire.encodeInt, Kv.foldUnordered )\n"
                    |> List.map (String.left 44)
                    |> Expect.equal [ "Paint.elm, line 8: Kv.foldUnordered can only" ]
            )
        , Test.test "the order of a Kv in the Model viewer"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport ModelTree\n\n\none =\n    ( ModelTree.int, ModelTree.kv )\n"
                    |> List.map (String.left 46)
                    |> Expect.equal [ "Paint.elm, line 7: ModelTree.kv can't be used:" ]
            )
        , Test.test "going through a Kv in the order of its hashes"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport Kv\n\n\none =\n    ( Kv.get, Kv.foldUnordered )\n"
                    |> List.map (String.left 44)
                    |> Expect.equal [ "Paint.elm, line 7: Kv.foldUnordered can only" ]
            )
        , Test.test "an address of the app's own, outside its Url module, or passed off as typed"
            (\_ ->
                problems "module Paint exposing (one)\n\nimport HttpUrl\nimport Ui\n\n\none =\n    ( HttpUrl.on, HttpUrl.typed \"\", Ui.insertElement )\n"
                    |> List.map (String.left 60)
                    |> Expect.equal
                        [ "Paint.elm, line 8: HttpUrl.on can only be used in *.Url, AtC"
                        , "Paint.elm, line 8: HttpUrl.typed can only be used in Ui: onl"
                        , "Paint.elm, line 8: Ui.insertElement can only be used in Code"
                        ]
            )
        , Test.test "any address at all, even in a Url module"
            (\_ ->
                problems "module Paint.Url exposing (one)\n\nimport HttpUrl\n\n\none =\n    ( HttpUrl.on, HttpUrl.fromTyped, HttpUrl.anywhere )\n"
                    |> List.map (String.left 44)
                    |> Expect.equal [ "Paint.elm, line 7: HttpUrl.anywhere can only" ]
            )
        , Test.test "a type that looks like HttpUrl.Typed is saved as another one"
            (\_ ->
                let
                    -- The Model with the type Typed of this module in it.
                    structure : String -> Maybe String
                    structure module_ =
                        WireGen.Generate.generate
                            { entry = "ElmOs", config = "Main.config", model = "Main.Model", msg = "Main.Msg", draft = True, debug = True }
                            Dict.empty
                            [ { path = "Main.elm", source = "module Main exposing (Model, Msg, config)\n\nimport " ++ module_ ++ "\n\n\ntype alias Model =\n    { link : " ++ module_ ++ ".Typed }\n\n\ntype Msg\n    = Msg\n\n\nconfig : ()\nconfig =\n    ()\n" }
                            , { path = module_ ++ ".elm", source = "module " ++ module_ ++ " exposing (Typed)\n\n\ntype Typed\n    = Typed String\n" }
                            , { path = "Evergreen/V1/Main.elm", source = "module Evergreen.V1.Main exposing (Model)\n\n\ntype alias Model =\n    { count : Int }\n" }
                            ]
                            |> Tuple.second
                            |> Result.toMaybe
                            |> Maybe.andThen (\{ files } -> List.filter (\file -> file.path == "model-structure") files |> List.head)
                            |> Maybe.map .source
                in
                ( structure "HttpUrl" == structure "Paint", structure "Paint" == structure "Music", structure "Paint" == Nothing )
                    |> Expect.equal ( False, True, False )
            )
        ]
