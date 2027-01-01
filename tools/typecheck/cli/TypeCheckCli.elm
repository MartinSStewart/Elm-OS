port module TypeCheckCli exposing (main)

{-| Runs Elm OS's copy of eco's type checker (Compiler.Checker) in node, for
tools/typecheck/typecheck.js: it checks one module a message, with the interfaces of
the modules checked before it, and answers with its problems and its interface
(encoded, in base 64).
-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Bytes.Encode as BE
import Compiler.Checker as Checker
import Compiler.Core.Annotation as A
import Compiler.IR.Canonical.Interface as I
import Compiler.Parse.Module as Parse
import Dict exposing (Dict)
import Extra.Base64 as Base64
import Json.Decode as D
import Json.Encode as E


port check : (D.Value -> msg) -> Sub msg


port checked : E.Value -> Cmd msg


main : Program () (Dict String I.Interface) D.Value
main =
    Platform.worker
        { init = \() -> ( Dict.empty, Cmd.none )
        , update = update
        , subscriptions = \_ -> check identity
        }


update : D.Value -> Dict String I.Interface -> ( Dict String I.Interface, Cmd msg )
update value ifaces =
    case
        D.decodeValue
            (D.map4
                (\a b c d -> ( ( a, b ), c, d ))
                (D.field "author" D.string)
                (D.field "project" D.string)
                (D.field "source" D.string)
                (D.oneOf [ D.field "fields" D.bool, D.succeed False ])
            )
            value
    of
        Ok ( ( author, project ), source, withFields ) ->
            let
                ( projectType, pkg ) =
                    if author == "" then
                        ( Parse.Application, Checker.packageName "author" "project" )

                    else
                        ( Parse.Package (Checker.packageName author project), Checker.packageName author project )

                result : Checker.Result
                result =
                    Checker.check projectType pkg ifaces source
            in
            ( case result.interface of
                Just iface ->
                    Dict.insert result.name iface ifaces

                Nothing ->
                    ifaces
            , checked
                (E.object
                    [ ( "name", E.string result.name )
                    , ( "problems", E.list encodeProblem result.problems )
                    , ( "fields"
                      , if withFields then
                            E.list encodeFieldSite (Checker.fieldSites projectType pkg ifaces source)

                        else
                            E.null
                      )
                    , ( "interface"
                      , case result.interface of
                            Just iface ->
                                E.string (Base64.fromBytes (BE.encode (Checker.encodeInterface iface)))

                            Nothing ->
                                E.null
                      )
                    ]
                )
            )

        Err err ->
            ( ifaces, checked (E.object [ ( "error", E.string (D.errorToString err) ) ]) )


encodeProblem : Checker.Problem -> E.Value
encodeProblem problem =
    let
        (A.Region (A.Position r1 c1) (A.Position r2 c2)) =
            problem.region
    in
    E.object
        [ ( "title", E.string problem.title )
        , ( "region", E.list E.int [ r1, c1, r2, c2 ] )
        , ( "message", E.string problem.message )
        ]


encodeFieldSite : Checker.FieldSite -> E.Value
encodeFieldSite site =
    let
        (A.Region (A.Position row column) _) =
            site.region
    in
    E.object
        [ ( "field", E.string site.field )
        , ( "at", E.list E.int [ row, column ] )
        , ( "aliases", E.list (\( home, name ) -> E.string (home ++ "." ++ name)) site.record.aliases )
        , ( "fields", E.list E.string site.record.fields )
        , ( "closed", E.bool site.record.closed )
        ]
