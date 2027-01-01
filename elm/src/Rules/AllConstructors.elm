module Rules.AllConstructors exposing (FromDeclaration, rule)

{-| A list named `allThings` has to have every constructor of its type:

    type Color
        = Red
        | Green
        | Blue

    allColors : List Color
    allColors =
        [ Red, Green ]

A `case` doesn't compile without a new constructor, but a list like this does.

-}

import Dict exposing (Dict)
import Rules.Ast
import Rules.Rule


type alias FromDeclaration =
    { constructors : List String, listed : Maybe Listed }


{-| A list of the values of a custom type, by its module and name.
-}
type alias Listed =
    { region : Rules.Ast.Region, moduleName : String, typeName : String, constructors : List String }


rule : Rules.Rule.Rule () FromDeclaration Rules.Ast.Region Rules.Ast.Typed
rule =
    { name = "AllConstructors"
    , collectHeader = \_ -> ()
    , collectDeclaration = \_ declaration -> collect declaration
    , check = check
    }


collect : Rules.Ast.Declaration Rules.Ast.Region Rules.Ast.Typed -> FromDeclaration
collect declaration =
    case declaration of
        Rules.Ast.CustomTypeDeclaration data ->
            { constructors = List.map .name data.constructors, listed = Nothing }

        Rules.Ast.ValueDeclaration { definition } ->
            { constructors = []
            , listed =
                if String.startsWith "all" definition.name && List.isEmpty definition.arguments then
                    definition.annotation
                        |> Maybe.andThen (\{ tipe } -> listOf tipe)
                        |> Maybe.map
                            (\( moduleName, typeName ) ->
                                { region = definition.region
                                , moduleName = moduleName
                                , typeName = typeName
                                , constructors = listed definition.body
                                }
                            )

                else
                    Nothing
            }

        Rules.Ast.AliasDeclaration _ ->
            { constructors = [], listed = Nothing }

        Rules.Ast.PortDeclaration _ ->
            { constructors = [], listed = Nothing }

        Rules.Ast.UnparsedDeclaration _ ->
            { constructors = [], listed = Nothing }


{-| The type a list or a Nonempty is of.
-}
listOf : Rules.Ast.Annotation Rules.Ast.Region Rules.Ast.Typed -> Maybe ( String, String )
listOf (Rules.Ast.Annotation { node }) =
    case node of
        Rules.Ast.NamedType _ { name } [ Rules.Ast.Annotation item ] ->
            if List.member name [ "List", "Nonempty" ] then
                case ( item.node, item.info.origin ) of
                    ( Rules.Ast.NamedType _ itemType [], Rules.Ast.DefinedIn home ) ->
                        Just ( home, itemType.name )

                    _ ->
                        Nothing

            else
                Nothing

        _ ->
            Nothing


listed : Rules.Ast.Expr region info -> List String
listed (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.ListLiteral _ items _ ->
            List.filterMap constructorOf items

        -- Nonempty first [ rest ]
        Rules.Ast.Call _ _ [ first, Rules.Ast.Expr rest ] ->
            case rest.node of
                Rules.Ast.ListLiteral _ items _ ->
                    List.filterMap constructorOf (first :: items)

                _ ->
                    []

        Rules.Ast.Let _ body ->
            listed body

        _ ->
            []


constructorOf : Rules.Ast.Expr region info -> Maybe String
constructorOf (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.Name { name } ->
            Just name

        Rules.Ast.Call _ function _ ->
            constructorOf function

        _ ->
            Nothing


check : List ( String, Rules.Rule.Collected () FromDeclaration ) -> List (Rules.Rule.Found region info)
check all =
    let
        types : Dict ( String, String ) (List String)
        types =
            List.concatMap
                (\( moduleName, { declarations } ) ->
                    List.map (\( name, { constructors } ) -> ( ( moduleName, name ), constructors )) declarations
                )
                all
                |> Dict.fromList
    in
    List.concatMap
        (\( moduleName, { declarations } ) ->
            List.filterMap
                (\( name, declaration ) ->
                    declaration.listed
                        |> Maybe.andThen
                            (\list ->
                                case
                                    Dict.get ( list.moduleName, list.typeName ) types
                                        |> Maybe.withDefault []
                                        |> List.filter (\constructor -> not (List.member constructor list.constructors))
                                of
                                    [] ->
                                        Nothing

                                    missing ->
                                        Just
                                            { moduleName = moduleName
                                            , declaration = Just name
                                            , error =
                                                { region = list.region
                                                , message = "`" ++ name ++ "` leaves out " ++ String.join ", " missing
                                                , details =
                                                    [ "A list named `all...` has every constructor of its type ("
                                                        ++ list.typeName
                                                        ++ "). Add those, or give it another name."
                                                    ]
                                                }
                                            , fix = Nothing
                                            }
                            )
                )
                declarations
        )
        all
