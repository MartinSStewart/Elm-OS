port module RulesCli exposing (main)

{-| Runs the code rules (Rules.Config) in node, for tools/rules/rules.js: it adds each module it
is sent, in the order they import each other, then gives the errors or a round of fixes. What it
found in each module can be saved, to start from the next time and to put in the build
(TypeCheck.Saved).
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Fields
import Code.Index
import Compiler.Checker
import Compiler.Core.Annotation
import Dict exposing (Dict)
import Json.Decode
import Json.Encode
import Rules.Check
import Rules.Config
import Rules.Project
import Set
import TypeCheck.Packages
import TypeCheck.Run
import TypeCheck.Saved
import Wire
import WireCodecs


port toElm : (Json.Decode.Value -> msg) -> Sub msg


port fromElm : Json.Encode.Value -> Cmd msg


{-| What `saveToFile` gave before.
-}
port savedFromFile : (Bytes -> msg) -> Sub msg


port saveToFile : Bytes -> Cmd msg


type alias Model =
    { project : Rules.Project.Project Rules.Config.FromHeader Rules.Config.FromDeclaration

    -- What was found in each module the last time, and in those added now, without the ones that
    -- have type errors, in the order they were added.
    , before : Dict String TypeCheck.Saved.Module
    , checked : List ( String, TypeCheck.Saved.Module )
    }


type Msg
    = GotCommand Json.Decode.Value
    | GotSaved Bytes


type Command
    = -- `importsChanged`: whether what it imports gives it something else than the last time.
      Add { name : String, text : String, importsChanged : Bool }
    | AddTest String
    | Reports
    | Fix (List String)
    | Save


main : Program () Model Msg
main =
    Platform.worker
        { init =
            \() ->
                ( { project = Rules.Project.empty Rules.Config.inMake TypeCheck.Packages.interfaces
                  , before = Dict.empty
                  , checked = []
                  }
                , Cmd.none
                )
        , update = update
        , subscriptions = \_ -> Sub.batch [ toElm GotCommand, savedFromFile GotSaved ]
        }


decodeCommand : Json.Decode.Decoder Command
decodeCommand =
    Json.Decode.field "command" Json.Decode.string
        |> Json.Decode.andThen
            (\command ->
                case command of
                    "add" ->
                        Json.Decode.map3
                            (\name text importsChanged ->
                                Add { name = name, text = text, importsChanged = importsChanged }
                            )
                            (Json.Decode.field "name" Json.Decode.string)
                            (Json.Decode.field "text" Json.Decode.string)
                            (Json.Decode.field "importsChanged" Json.Decode.bool)

                    "addTest" ->
                        Json.Decode.map AddTest (Json.Decode.field "text" Json.Decode.string)

                    "reports" ->
                        Json.Decode.succeed Reports

                    "fix" ->
                        Json.Decode.map Fix (Json.Decode.field "modules" (Json.Decode.list Json.Decode.string))

                    "save" ->
                        Json.Decode.succeed Save

                    _ ->
                        Json.Decode.fail ("No command " ++ command)
            )


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        GotSaved bytes ->
            let
                before : Dict String TypeCheck.Saved.Module
                before =
                    Wire.fromBytes WireCodecs.decodeCheckedModules bytes
                        |> Maybe.map .modules
                        |> Maybe.withDefault Dict.empty
            in
            ( { model | before = before }
            , fromElm (Json.Encode.list Json.Encode.string (Dict.keys before))
            )

        GotCommand json ->
            case Json.Decode.decodeValue decodeCommand json of
                Ok (Add module_) ->
                    let
                        added : { model : Model, problems : List Rules.Check.Problem, interfaceChanged : Bool }
                        added =
                            case unchanged module_ model of
                                Just found ->
                                    found

                                Nothing ->
                                    check module_ model
                    in
                    ( added.model
                    , fromElm
                        (Json.Encode.object
                            [ ( "problems", Json.Encode.list encodeProblem added.problems )
                            , ( "interfaceChanged", Json.Encode.bool added.interfaceChanged )
                            ]
                        )
                    )

                Ok (AddTest text) ->
                    ( { model | project = Rules.Project.addTest text model.project }, fromElm (Json.Encode.object []) )

                Ok Reports ->
                    ( model, fromElm (Json.Encode.list encodeReport (Rules.Project.reports model.project)) )

                Ok (Fix modules) ->
                    ( model
                    , fromElm
                        (Json.Encode.list encodeFixed (Rules.Project.fix (Just (Set.fromList modules)) model.project))
                    )

                Ok Save ->
                    ( model
                    , { version = TypeCheck.Saved.version
                      , stamps = List.length model.checked
                      , modules =
                            List.reverse model.checked
                                |> List.indexedMap (\index ( name, found ) -> ( name, { found | stamp = index + 1 } ))
                                |> Dict.fromList
                      }
                        |> WireCodecs.encodeCheckedModules
                        |> Wire.toBytes
                        |> saveToFile
                    )

                Err error ->
                    ( model
                    , fromElm (Json.Encode.object [ ( "error", Json.Encode.string (Json.Decode.errorToString error) ) ])
                    )


{-| Adds a module by what was found in it the last time, if that still holds.
-}
unchanged :
    { name : String, text : String, importsChanged : Bool }
    -> Model
    -> Maybe { model : Model, problems : List Rules.Check.Problem, interfaceChanged : Bool }
unchanged { name, text, importsChanged } model =
    case Dict.get name model.before of
        Just before ->
            let
                savedText : String
                savedText =
                    textToSave name text
            in
            if
                importsChanged
                    || before.length
                    /= String.length savedText
                    || before.hash
                    /= TypeCheck.Run.textHash savedText
            then
                Nothing

            else
                Maybe.map2
                    (\interface collected ->
                        { model =
                            { model
                                | project =
                                    Rules.Project.addChecked
                                        name
                                        text
                                        { interface = interface, collected = collected }
                                        model.project
                                , checked = ( name, before ) :: model.checked
                            }
                        , problems = []
                        , interfaceChanged = False
                        }
                    )
                    (Bytes.Decode.decode Compiler.Checker.decodeInterface before.interface)
                    before.collected

        Nothing ->
            Nothing


check :
    { name : String, text : String, importsChanged : Bool }
    -> Model
    -> { model : Model, problems : List Rules.Check.Problem, interfaceChanged : Bool }
check { name, text } model =
    let
        added :
            { project : Rules.Project.Project Rules.Config.FromHeader Rules.Config.FromDeclaration
            , problems : List Rules.Check.Problem
            , interfaceChanged : Bool
            }
        added =
            Rules.Project.add text model.project

        -- As the Code app has it.
        savedText : String
        savedText =
            textToSave name text

        found : Maybe TypeCheck.Saved.Module
        found =
            if List.isEmpty added.problems then
                Rules.Project.checked name added.project
                    |> Maybe.map
                        (\{ interface, collected } ->
                            { hash = TypeCheck.Run.textHash savedText
                            , length = String.length savedText
                            , imports = List.map .module_ (Code.Index.imports text)
                            , stamp = 0
                            , interface = Bytes.Encode.encode (Compiler.Checker.encodeInterface interface)
                            , aliases = Code.Fields.aliasesOfInterface name interface
                            , collected = Just collected
                            , problems = []
                            }
                        )

            else
                Nothing

        others : List ( String, TypeCheck.Saved.Module )
        others =
            List.filter (\( other, _ ) -> other /= name) model.checked
    in
    { model =
        { model
            | project = added.project
            , checked =
                case found of
                    Just module_ ->
                        ( name, module_ ) :: others

                    Nothing ->
                        others
        }
    , problems = added.problems
    , interfaceChanged =
        case ( Dict.get name model.before, found ) of
            ( Just before, Just module_ ) ->
                before.interface /= module_.interface

            _ ->
                added.interfaceChanged
    }


{-| The build writes some modules itself: the Code app checks a stand-in for those.
-}
textToSave : String -> String -> String
textToSave name text =
    TypeCheck.Saved.generated name |> Maybe.withDefault text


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
