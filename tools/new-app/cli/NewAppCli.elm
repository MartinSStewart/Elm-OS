port module NewAppCli exposing (main)

{-| The Elm side of tools/new-app/new-app.js: makes a new app (Code.NewApp, as the Code
app's "New app" button does) from the names of Elm OS's modules and the text of the two it
changes.
-}

import Code.NewApp
import Generated.PackageInterfaces
import Json.Encode


type alias Request =
    { name : String, main : String, uiId : String, moduleNames : List String }


port newAppRequest : (Request -> msg) -> Sub msg


port newAppResult : Json.Encode.Value -> Cmd msg


main : Program () () Request
main =
    Platform.worker
        { init = \_ -> ( (), Cmd.none )
        , update =
            \request () ->
                ( ()
                , newAppResult
                    (case
                        Code.NewApp.create
                            { main = request.main
                            , uiId = request.uiId
                            , moduleNames =
                                request.moduleNames
                                    ++ List.map Tuple.first Generated.PackageInterfaces.interfaces
                            , changedHere = []
                            }
                            request.name
                     of
                        Ok app ->
                            Json.Encode.object
                                [ ( "module", Json.Encode.string app.module_ )
                                , ( "modules"
                                  , Json.Encode.list
                                        (\( name, text ) ->
                                            Json.Encode.object
                                                [ ( "name", Json.Encode.string name )
                                                , ( "text", Json.Encode.string text )
                                                ]
                                        )
                                        app.modules
                                  )
                                ]

                        Err problem ->
                            Json.Encode.object [ ( "problem", Json.Encode.string problem ) ]
                    )
                )
        , subscriptions = \() -> newAppRequest identity
        }
