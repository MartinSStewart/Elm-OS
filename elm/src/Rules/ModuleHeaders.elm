module Rules.ModuleHeaders exposing (FromDeclaration, Header, rule)

{-| What a module gives others has to be clear from its text:

  - it lists what it exposes, not `exposing (..)`;
  - every top level value has a type annotation;
  - a custom type named in the annotation of something it exposes is exposed too, so that others
    can write that type;
  - if its comment lists names after `@docs`, those are the names it exposes.

-}

import Rules.Ast
import Rules.Rule
import Set exposing (Set)


type alias Header =
    { exposesAll : Maybe Rules.Ast.Region
    , exposes : List { region : Rules.Ast.Region, name : String, withConstructors : Bool }
    , documented : List String
    }


{-| `unannotated` is where a value's name is, if it has no annotation. `shown` are the types without a
module that are named where others can see them if the declaration is exposed, and `inConstructors`
those they see if its constructors are too.
-}
type alias FromDeclaration =
    { unannotated : Maybe Rules.Ast.Region
    , isCustomType : Bool
    , shown : List { region : Rules.Ast.Region, name : String }
    , inConstructors : List { region : Rules.Ast.Region, name : String }
    }


rule : Rules.Rule.Rule Header FromDeclaration Rules.Ast.Region info
rule =
    { name = "ModuleHeaders"
    , collectHeader = collectHeader
    , collectDeclaration = \_ declaration -> collectDeclaration declaration
    , check = List.concatMap check
    }


collectHeader : Rules.Ast.Header Rules.Ast.Region -> Header
collectHeader header =
    { exposesAll = header.exposesAll
    , exposes =
        List.map
            (\{ region, exposed } ->
                case exposed of
                    Rules.Ast.ExposedValue name ->
                        { region = region, name = name, withConstructors = False }

                    Rules.Ast.ExposedType name ->
                        { region = region, name = name, withConstructors = False }

                    Rules.Ast.ExposedTypeWithVariants name ->
                        { region = region, name = name, withConstructors = True }

                    Rules.Ast.ExposedOperator name ->
                        { region = region, name = name, withConstructors = False }
            )
            header.exposes
    , documented =
        case header.docs of
            Just docs ->
                String.lines docs.text
                    |> List.filter (String.startsWith "@docs ")
                    |> List.concatMap (\line -> String.split "," (String.dropLeft 6 line))
                    |> List.map String.trim

            Nothing ->
                []
    }


collectDeclaration : Rules.Ast.Declaration Rules.Ast.Region info -> FromDeclaration
collectDeclaration declaration =
    let
        ownTypes : { withConstructors : Bool } -> List { region : Rules.Ast.Region, name : String }
        ownTypes which =
            Rules.Ast.signature which declaration
                |> List.filter (\{ reference } -> reference.qualifier == "")
                |> List.map (\{ region, reference } -> { region = region, name = reference.name })

        type_ : FromDeclaration
        type_ =
            { unannotated = Nothing
            , isCustomType = False
            , shown = ownTypes { withConstructors = False }
            , inConstructors = []
            }
    in
    case declaration of
        Rules.Ast.ValueDeclaration { definition } ->
            { type_
                | unannotated =
                    if definition.annotation == Nothing then
                        Just definition.region

                    else
                        Nothing
            }

        Rules.Ast.CustomTypeDeclaration _ ->
            { type_ | isCustomType = True, inConstructors = ownTypes { withConstructors = True } }

        Rules.Ast.AliasDeclaration _ ->
            type_

        Rules.Ast.PortDeclaration _ ->
            type_

        Rules.Ast.UnparsedDeclaration _ ->
            type_


check : ( String, Rules.Rule.Collected Header FromDeclaration ) -> List (Rules.Rule.Found region info)
check ( moduleName, { header, declarations } ) =
    let
        found : Maybe String -> Rules.Ast.Region -> String -> String -> Rules.Rule.Found region info
        found declaration region message detail =
            { moduleName = moduleName
            , declaration = declaration
            , error = { region = region, message = message, details = [ detail ] }
            , fix = Nothing
            }

        exposed : Set String
        exposed =
            List.map .name header.exposes |> Set.fromList

        withConstructors : Set String
        withConstructors =
            List.filter .withConstructors header.exposes |> List.map .name |> Set.fromList

        hiddenTypes : Set String
        hiddenTypes =
            Set.diff
                (List.filter (\( _, { isCustomType } ) -> isCustomType) declarations
                    |> List.map Tuple.first
                    |> Set.fromList
                )
                exposed
    in
    (case header.exposesAll of
        Just region ->
            [ found
                Nothing
                region
                "List what the module exposes"
                "With `exposing (..)` nothing shows what is for other modules to use."
            ]

        Nothing ->
            []
    )
        ++ List.concatMap
            (\( name, declaration ) ->
                (case declaration.unannotated of
                    Just region ->
                        [ found
                            (Just name)
                            region
                            ("`" ++ name ++ "` has no type annotation")
                            "In the Code app, Alt+Enter on the name adds it."
                        ]

                    Nothing ->
                        []
                )
                    ++ ((if Set.member name exposed then
                            declaration.shown

                         else
                            []
                        )
                            ++ (if Set.member name withConstructors then
                                    declaration.inConstructors

                                else
                                    []
                               )
                            |> List.filter (\tipe -> header.exposesAll == Nothing && Set.member tipe.name hiddenTypes)
                            |> List.map
                                (\tipe ->
                                    found (Just name)
                                        tipe.region
                                        ("`"
                                            ++ name
                                            ++ "` is exposed, but its type names `"
                                            ++ tipe.name
                                            ++ "`, which isn't"
                                        )
                                        ("Expose `" ++ tipe.name ++ "` too, so that other modules can write the type.")
                                )
                       )
            )
            declarations
        ++ (if List.isEmpty header.documented || header.exposesAll /= Nothing then
                []

            else
                List.filter (\{ name } -> not (List.member name header.documented)) header.exposes
                    |> List.map
                        (\{ region, name } ->
                            found
                                Nothing
                                region
                                ("`" ++ name ++ "` isn't after `@docs` in the module's comment")
                                "That comment lists what the module exposes with `@docs`: add it."
                        )
           )
