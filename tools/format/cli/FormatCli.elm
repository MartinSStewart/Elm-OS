port module FormatCli exposing (main)

{-| The Elm side of tools/format/format.js: formats each source it is sent as the
Code app does (Formatter.format), or, when `syntaxTree` is set,
returns its syntax tree (`Debug.toString` of it), which format.js compares before and after
formatting.
-}

import Compiler.Elm.Package as Pkg
import Compiler.Lexer.Primitives as P
import Compiler.Parse.Error as E
import Compiler.Parse.Module as M
import Formatter


type alias Request =
    { source : String, syntaxTree : Bool }


port formatRequest : (Request -> msg) -> Sub msg


port formatResult : { ok : Bool, text : String } -> Cmd msg


main : Program () () Request
main =
    Platform.worker
        { init = \_ -> ( (), Cmd.none )
        , update =
            \request () ->
                ( ()
                , formatResult
                    (if request.syntaxTree then
                        syntaxTree request.source

                     else
                        formatted (Formatter.format request.source) request.source
                    )
                )
        , subscriptions = \() -> formatRequest identity
        }


syntaxTree : String -> { ok : Bool, text : String }
syntaxTree source =
    case P.fromByteString (M.chompModule (M.Package Pkg.core)) E.ModuleBadEnd source of
        Ok modu ->
            { ok = True, text = Debug.toString modu }

        Err error ->
            { ok = False, text = Debug.toString error }


formatted : Maybe String -> String -> { ok : Bool, text : String }
formatted maybeText source =
    case maybeText of
        Just text ->
            { ok = True, text = text }

        Nothing ->
            { ok = False, text = (syntaxTree source).text }
