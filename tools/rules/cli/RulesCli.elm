port module RulesCli exposing (main)

{-| Runs the code rules (Rules.Config) in node, for tools/rules/rules.js: it adds each module it
is sent, in the order they import each other, then gives the errors or a round of fixes.
-}

import Compiler.Core.Annotation
import Json.Decode
import Json.Encode
import Rules.Check
import Rules.Config
import Rules.Project
import Set
import TypeCheck.Packages


port toElm : (Json.Decode.Value -> msg) -> Sub msg


port fromElm : Json.Encode.Value -> Cmd msg


type alias Model =
    Rules.Project.Project Rules.Config.Collected


type Command
    = Add String
    | Reports
    | Fix (List String)


main : Program () Model Json.Decode.Value
main =
    Platform.worker
        { init = \() -> ( Rules.Project.empty Rules.Config.rules TypeCheck.Packages.interfaces, Cmd.none )
        , update = update
        , subscriptions = \_ -> toElm identity
        }


decodeCommand : Json.Decode.Decoder Command
decodeCommand =
    Json.Decode.field "command" Json.Decode.string
        |> Json.Decode.andThen
            (\command ->
                case command of
                    "add" ->
                        Json.Decode.map Add (Json.Decode.field "text" Json.Decode.string)

                    "reports" ->
                        Json.Decode.succeed Reports

                    "fix" ->
                        Json.Decode.map Fix (Json.Decode.field "modules" (Json.Decode.list Json.Decode.string))

                    _ ->
                        Json.Decode.fail ("No command " ++ command)
            )


update : Json.Decode.Value -> Model -> ( Model, Cmd msg )
update json model =
    case Json.Decode.decodeValue decodeCommand json of
        Ok (Add text) ->
            let
                added : { project : Model, problems : List Rules.Check.Problem, interfaceChanged : Bool }
                added =
                    Rules.Project.add text model
            in
            ( added.project
            , fromElm
                (Json.Encode.object
                    [ ( "problems", Json.Encode.list encodeProblem added.problems )
                    , ( "interfaceChanged", Json.Encode.bool added.interfaceChanged )
                    ]
                )
            )

        Ok Reports ->
            ( model, fromElm (Json.Encode.list encodeReport (Rules.Project.reports model)) )

        Ok (Fix modules) ->
            ( model, fromElm (Json.Encode.list encodeFixed (Rules.Project.fix (Just (Set.fromList modules)) model)) )

        Err error ->
            ( model, fromElm (Json.Encode.object [ ( "error", Json.Encode.string (Json.Decode.errorToString error) ) ]) )


encodeProblem : Rules.Check.Problem -> Json.Encode.Value
encodeProblem problem =
    let
        (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) =
            problem.region
    in
    Json.Encode.object
        [ ( "title", Json.Encode.string problem.title )
        , ( "row", Json.Encode.int row )
        , ( "column", Json.Encode.int column )
        , ( "message", Json.Encode.string problem.message )
        ]


encodeReport : Rules.Project.Report -> Json.Encode.Value
encodeReport report =
    Json.Encode.object
        [ ( "rule", Json.Encode.string report.rule )
        , ( "module", Json.Encode.string report.moduleName )
        , ( "row", Json.Encode.int report.error.region.start.row )
        , ( "column", Json.Encode.int report.error.region.start.column )
        , ( "message", Json.Encode.string report.error.message )
        , ( "details", Json.Encode.list Json.Encode.string report.error.details )
        , ( "fixable", Json.Encode.bool report.fixable )
        ]


encodeFixed : ( String, Result (List Rules.Check.Problem) String ) -> Json.Encode.Value
encodeFixed ( name, result ) =
    Json.Encode.object
        (( "module", Json.Encode.string name )
            :: (case result of
                    Ok text ->
                        [ ( "text", Json.Encode.string text ) ]

                    Err problems ->
                        [ ( "problems", Json.Encode.list encodeProblem problems ) ]
               )
        )
