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
        ]
