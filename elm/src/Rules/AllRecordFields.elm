module Rules.AllRecordFields exposing (rule)

{-| Reports a function that takes a record apart in its arguments, but not into all of its fields:

    greet : Person -> String
    greet { name } =
        "Hello " ++ name

When a field is added to `Person`, functions that take all of it apart don't compile until
someone has looked at them. One that only needs some fields can take the record (`person.name`).

-}

import Compiler.IR.Canonical
import Dict
import Rules.Ast
import Rules.Local


rule : Rules.Local.LocalRule Rules.Ast.Typed
rule =
    { name = "AllRecordFields", find = \_ declaration -> find declaration, fix = Nothing }


find : Rules.Ast.Declaration Rules.Ast.Region Rules.Ast.Typed -> List Rules.Local.Problem
find declaration =
    case declaration of
        Rules.Ast.ValueDeclaration { definition } ->
            if definition.annotation == Nothing then
                []

            else
                List.filterMap inArgument definition.arguments

        Rules.Ast.CustomTypeDeclaration _ ->
            []

        Rules.Ast.AliasDeclaration _ ->
            []

        Rules.Ast.PortDeclaration _ ->
            []

        Rules.Ast.UnparsedDeclaration _ ->
            []


inArgument : Rules.Ast.Pattern Rules.Ast.Region Rules.Ast.Typed -> Maybe Rules.Local.Problem
inArgument (Rules.Ast.Pattern data) =
    case data.node of
        Rules.Ast.RecordPattern taken _ ->
            let
                names : List String
                names =
                    List.map .name taken
            in
            case List.filter (\field -> not (List.member field names)) (fieldsOf (data.info.tipe ())) of
                [] ->
                    Nothing

                missing ->
                    Just
                        { region = data.region
                        , message = "This leaves out some of the record's fields: " ++ String.join ", " missing
                        , details = [ "Take all of them, or give the record a name and write `record.field`." ]
                        , fixable = False
                        }

        _ ->
            Nothing


fieldsOf : Compiler.IR.Canonical.Type String -> List String
fieldsOf tipe =
    case tipe of
        Compiler.IR.Canonical.TRecord fields _ ->
            Dict.keys fields

        Compiler.IR.Canonical.TAlias _ _ _ (Compiler.IR.Canonical.Filled inner) ->
            fieldsOf inner

        Compiler.IR.Canonical.TAlias _ _ _ (Compiler.IR.Canonical.Holey inner) ->
            fieldsOf inner

        _ ->
            []
