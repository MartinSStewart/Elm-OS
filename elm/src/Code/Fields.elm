module Code.Fields exposing
    ( KnownAlias
    , Target
    , aliasOfInterface
    , aliasesOf
    , definitionAt
    , definitionIn
    , matches
    , owners
    )

{-| Record fields for the Code app's Ctrl+click, from what the type check found out about
each field's record (Compiler.Checker.fieldSites).

A field belongs to a type alias, such as `count` in `type alias Model = { count : Int }`.
Elm's records are structural, so a record only sometimes carries the alias's name; when it
doesn't, it is the alias with the same fields. An extensible record, such as the argument of
`getName : { a | name : String } -> String`, could be any record with those fields: its uses
are only "maybe" uses of an alias's field.

-}

import Compiler.Checker as Checker
import Compiler.Core.Annotation as A
import Compiler.IR.Canonical as Can
import Compiler.IR.Canonical.Interface as I
import Compiler.IR.Source as Src
import Dict
import Set


{-| A type alias of a record type: its module and name, its fields, and whether it is closed
(not `{ a | ... }`).
-}
type alias KnownAlias =
    { module_ : String
    , alias : String
    , fields : List String
    , closed : Bool
    }


{-| A field of a type alias, whose uses are looked for.
-}
type alias Target =
    { module_ : String
    , alias : String
    , field : String
    }


{-| The type aliases of records a module defines, from its text as parsed.
-}
aliasesOf : String -> Src.Module -> List KnownAlias
aliasesOf moduleName (Src.Module data) =
    List.filterMap
        (\(A.At _ (Src.Alias alias)) ->
            recordFields (Src.c1Value alias.tipe)
                |> Maybe.map
                    (\( fields, closed ) ->
                        { module_ = moduleName
                        , alias = A.toValue (Tuple.second alias.name)
                        , fields = List.map (\( name, _ ) -> A.toValue name) fields
                        , closed = closed
                        }
                    )
        )
        data.aliases


{-| A type alias of a record from a module's interface (what the type check worked out).
-}
aliasOfInterface : String -> String -> I.Alias -> Maybe KnownAlias
aliasOfInterface moduleName name alias =
    let
        (Can.Alias _ tipe) =
            case alias of
                I.PublicAlias a ->
                    a

                I.PrivateAlias a ->
                    a
    in
    case tipe of
        Can.TRecord fields ext ->
            Just { module_ = moduleName, alias = name, fields = Dict.keys fields, closed = ext == Nothing }

        _ ->
            Nothing


{-| A record type's fields, with where each name is, and whether it is closed.
-}
recordFields : Src.Type -> Maybe ( List ( A.Located String, Src.Type ), Bool )
recordFields (A.At _ tipe) =
    case tipe of
        Src.TRecord fields _ ->
            Just ( List.map (\( _, ( ( _, name ), ( _, fieldType ) ) ) -> ( name, fieldType )) fields, True )

        Src.TRecordExt _ first rest _ ->
            Just ( List.map (\( _, ( ( _, name ), ( _, fieldType ) ) ) -> ( name, fieldType )) (first :: rest), False )

        Src.TParens ( _, inner ) ->
            recordFields inner

        _ ->
            Nothing


{-| The field of a type alias written at a place (a row and a column from 1), if any: in
`type alias Model = { count : Int }`, a click on `count`.
-}
definitionAt : ( Int, Int ) -> String -> Src.Module -> Maybe Target
definitionAt ( row, column ) moduleName (Src.Module data) =
    data.aliases
        |> List.concatMap
            (\(A.At _ (Src.Alias alias)) ->
                case recordFields (Src.c1Value alias.tipe) of
                    Just ( fields, _ ) ->
                        List.filterMap
                            (\( A.At (A.Region (A.Position startRow startColumn) (A.Position _ endColumn)) field, _ ) ->
                                if row == startRow && column >= startColumn && column <= endColumn then
                                    Just
                                        { module_ = moduleName
                                        , alias = A.toValue (Tuple.second alias.name)
                                        , field = field
                                        }

                                else
                                    Nothing
                            )
                            fields

                    Nothing ->
                        []
            )
        |> List.head


{-| Where a type alias's field is written in its module (parsed).
-}
definitionIn : Src.Module -> String -> String -> Maybe A.Region
definitionIn (Src.Module data) aliasName field =
    data.aliases
        |> List.filter (\(A.At _ (Src.Alias alias)) -> A.toValue (Tuple.second alias.name) == aliasName)
        |> List.concatMap
            (\(A.At _ (Src.Alias alias)) ->
                case recordFields (Src.c1Value alias.tipe) of
                    Just ( fields, _ ) ->
                        List.filterMap
                            (\( A.At region name, _ ) ->
                                if name == field then
                                    Just region

                                else
                                    Nothing
                            )
                            fields

                    Nothing ->
                        []
            )
        |> List.head


{-| The type aliases a field used on a record of this type can belong to: the alias the
record is named by, if it has the field; else the aliases with the same fields (for a
closed record), or with these fields and maybe more (an extensible one), of the `known`.
-}
owners : List KnownAlias -> Checker.RecordType -> String -> List KnownAlias
owners known record field =
    let
        named : List KnownAlias
        named =
            List.filterMap
                (\( module_, alias ) ->
                    List.filter (\k -> k.module_ == module_ && k.alias == alias && List.member field k.fields) known
                        |> List.head
                )
                record.aliases

        fields : Set.Set String
        fields =
            Set.fromList record.fields
    in
    case named of
        first :: _ ->
            [ first ]

        [] ->
            if record.closed then
                List.filter (\k -> k.closed && Set.fromList k.fields == fields) known

            else
                List.filter
                    (\k -> List.member field k.fields && List.all (\f -> List.member f k.fields) record.fields)
                    known


{-| Whether a field used in the code is a use of the target's field: `Just True` when it
surely is, `Just False` when its record is an extensible record that could be the alias's,
`Nothing` when it isn't. `fields` are the alias's fields.
-}
matches : Target -> List String -> Checker.FieldSite -> Maybe Bool
matches target fields site =
    if site.field /= target.field then
        Nothing

    else if List.member ( target.module_, target.alias ) site.record.aliases then
        Just True

    else if site.record.closed then
        if Set.fromList site.record.fields == Set.fromList fields then
            Just True

        else
            Nothing

    else if List.all (\f -> List.member f fields) site.record.fields then
        Just False

    else
        Nothing
