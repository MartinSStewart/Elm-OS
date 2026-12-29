module Rules.CodecNames exposing (rule)

{-| Encoders and decoders are named `encodeThing` and `decodeThing`, not `thingEncoder` and
`thingDecoder`.
-}

import Rules.Ast
import Rules.Local


rule : Rules.Local.LocalRule info
rule =
    { name = "CodecNames", find = \_ declaration -> find declaration, fix = Nothing }


find : Rules.Ast.Declaration Rules.Ast.Region info -> List Rules.Local.Problem
find declaration =
    case declaration of
        Rules.Ast.ValueDeclaration { definition } ->
            case List.filterMap (newName definition.name) [ "Encoder", "Decoder", "Encode", "Decode" ] of
                wanted :: _ ->
                    [ { region = definition.region
                      , message = "Name this `" ++ wanted ++ "`"
                      , details = [ "Encoders are named `encodeThing` and decoders `decodeThing`. In the Code app, Alt+Enter on the name renames it everywhere." ]
                      , fixable = False
                      }
                    ]

                [] ->
                    []

        Rules.Ast.CustomTypeDeclaration _ ->
            []

        Rules.Ast.AliasDeclaration _ ->
            []

        Rules.Ast.PortDeclaration _ ->
            []

        Rules.Ast.UnparsedDeclaration _ ->
            []


newName : String -> String -> Maybe String
newName name ending =
    if String.endsWith ending name && name /= ending then
        case String.uncons (String.dropRight (String.length ending) name) of
            Just ( first, rest ) ->
                Just (String.toLower (String.left 6 ending) ++ String.cons (Char.toUpper first) rest)

            Nothing ->
                Nothing

    else
        Nothing
