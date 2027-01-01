module Rules.UnusedExports exposing (FromDeclaration, Header, Uses, rule, testsCollector)

{-| Reports what no other module uses of what a module exposes, constructors that nothing makes, and
modules nothing imports. What only the tests use counts as used. A type's only constructor
isn't reported, as a type such as Units.UiPixels is there for its name.

It needs every module there is, the tests too, so only `make rules` runs it: the Code app
doesn't have the tests, and in it a rule may be given only some of the modules.

-}

import Dict exposing (Dict)
import Rules.Ast
import Rules.Rule
import Set exposing (Set)
import TypeCheck.Packages


type alias Header =
    { exposes : List { region : Rules.Ast.Region, name : String }, imports : List String }


{-| `uses`: what it uses of the project's modules, but from its own only the constructors it makes.
`shown`: the module's types named in what others can see of it. `isTest`: whether it
is a `Test`, which elm-test-rs runs.
-}
type alias FromDeclaration =
    { constructors : List { region : Rules.Ast.Region, name : String }
    , uses : List Uses
    , shown : List String
    , isTest : Bool
    }


{-| The names used from a module: those in expressions, and those only in types and patterns.
-}
type alias Uses =
    { moduleName : String, values : List String, others : List String }


rule : Rules.Rule.Rule Header FromDeclaration Rules.Ast.Region Rules.Ast.Typed
rule =
    { name = "UnusedExports"
    , collectHeader = collectHeader
    , collectDeclaration =
        collectDeclaration
            (\{ info } ->
                case info.origin of
                    Rules.Ast.Local ->
                        []

                    Rules.Ast.DefinedIn moduleName ->
                        [ moduleName ]

                    Rules.Ast.ConstructorOf { moduleName } ->
                        [ moduleName ]
            )
    , check = check
    }


{-| The tests are only parsed, but write names with their module's. One without is the module's own,
or a type's that is named like its module.
-}
testsCollector : Rules.Rule.TestsCollector Header FromDeclaration
testsCollector =
    { collectHeader = collectHeader
    , collectDeclaration =
        \ownName ->
            collectDeclaration
                (\{ reference } ->
                    if reference.qualifier /= "" then
                        [ reference.qualifier ]

                    else if startsUpper reference.name then
                        [ ownName, reference.name ]

                    else
                        []
                )
                ownName
    }


startsUpper : String -> Bool
startsUpper name =
    String.any Char.isUpper (String.left 1 name)


collectHeader : Rules.Ast.Header Rules.Ast.Region -> Header
collectHeader header =
    { exposes =
        List.filterMap
            (\{ region, exposed } ->
                case exposed of
                    Rules.Ast.ExposedValue name ->
                        Just { region = region, name = name }

                    Rules.Ast.ExposedType name ->
                        Just { region = region, name = name }

                    Rules.Ast.ExposedTypeWithVariants name ->
                        Just { region = region, name = name }

                    Rules.Ast.ExposedOperator _ ->
                        Nothing
            )
            header.exposes
    , imports = List.map .moduleName header.imports |> List.filter (\name -> not (isPackages name))
    }


isPackages : String -> Bool
isPackages moduleName =
    Dict.member moduleName TypeCheck.Packages.interfaces


{-| `homes`: the modules a name may be from.
-}
collectDeclaration :
    (Rules.Ast.NameUse Rules.Ast.Region info -> List String)
    -> String
    -> Rules.Ast.Declaration Rules.Ast.Region info
    -> FromDeclaration
collectDeclaration homes ownName declaration =
    let
        addUse :
            Rules.Ast.NameUse Rules.Ast.Region info
            -> Dict String { values : Set String, others : Set String }
            -> Dict String { values : Set String, others : Set String }
        addUse use soFar =
            List.foldl
                (\home ->
                    if isPackages home || (home == ownName && not (makes use)) then
                        identity

                    else
                        Dict.update home
                            (\before ->
                                let
                                    { values, others } =
                                        Maybe.withDefault { values = Set.empty, others = Set.empty } before
                                in
                                if use.kind == Rules.Ast.ValueUse then
                                    Just { values = Set.insert use.reference.name values, others = others }

                                else
                                    Just { values = values, others = Set.insert use.reference.name others }
                            )
                )
                soFar
                (homes use)

        makes : Rules.Ast.NameUse Rules.Ast.Region info -> Bool
        makes { kind, reference } =
            kind == Rules.Ast.ValueUse && startsUpper reference.name
    in
    { constructors =
        case declaration of
            Rules.Ast.CustomTypeDeclaration data ->
                List.map (\{ region, name } -> { region = region, name = name }) data.constructors

            Rules.Ast.ValueDeclaration _ ->
                []

            Rules.Ast.AliasDeclaration _ ->
                []

            Rules.Ast.PortDeclaration _ ->
                []

            Rules.Ast.UnparsedDeclaration _ ->
                []
    , uses =
        List.foldl addUse Dict.empty (Rules.Ast.declarationNames declaration)
            |> Dict.toList
            |> List.map
                (\( moduleName, { values, others } ) ->
                    { moduleName = moduleName
                    , values = Set.toList values
                    , others = Set.toList (Set.diff others values)
                    }
                )
    , shown =
        Rules.Ast.signature { withConstructors = True } declaration
            |> List.filterMap
                (\{ reference } ->
                    if reference.qualifier == "" then
                        Just reference.name

                    else
                        Nothing
                )
    , isTest = isATest declaration
    }


isATest : Rules.Ast.Declaration region info -> Bool
isATest declaration =
    case declaration of
        Rules.Ast.ValueDeclaration { definition } ->
            case definition.annotation of
                Just { tipe } ->
                    let
                        (Rules.Ast.Annotation { node }) =
                            tipe
                    in
                    case node of
                        Rules.Ast.NamedType _ { name } _ ->
                            name == "Test"

                        _ ->
                            False

                Nothing ->
                    False

        Rules.Ast.CustomTypeDeclaration _ ->
            False

        Rules.Ast.AliasDeclaration _ ->
            False

        Rules.Ast.PortDeclaration _ ->
            False

        Rules.Ast.UnparsedDeclaration _ ->
            False



-- CHECKING


check : List ( String, Rules.Rule.Collected Header FromDeclaration ) -> List (Rules.Rule.Found region info)
check all =
    let
        -- From other modules.
        used : Set ( String, String )
        used =
            gather (\user uses -> user /= uses.moduleName) (\uses -> uses.values ++ uses.others)

        made : Set ( String, String )
        made =
            gather (\_ _ -> True) .values

        gather : (String -> Uses -> Bool) -> (Uses -> List String) -> Set ( String, String )
        gather counts names =
            List.concatMap
                (\( user, { declarations } ) ->
                    List.concatMap (\( _, { uses } ) -> List.filter (counts user) uses) declarations
                )
                all
                |> List.foldl
                    (\uses soFar -> List.foldl (\name -> Set.insert ( uses.moduleName, name )) soFar (names uses))
                    Set.empty

        imported : Set String
        imported =
            List.concatMap (\( _, { header } ) -> header.imports) all |> Set.fromList
    in
    List.concatMap
        (\( moduleName, module_ ) -> inModule { used = used, made = made, imported = imported } moduleName module_)
        all


inModule :
    { used : Set ( String, String ), made : Set ( String, String ), imported : Set String }
    -> String
    -> Rules.Rule.Collected Header FromDeclaration
    -> List (Rules.Rule.Found region info)
inModule { used, made, imported } moduleName { header, declarations } =
    let
        found : Maybe String -> Rules.Ast.Region -> String -> List String -> Rules.Rule.Found region info
        found declaration region message details =
            { moduleName = moduleName
            , declaration = declaration
            , error = { region = region, message = message, details = details }
            , fix = Nothing
            }

        byName : Dict String FromDeclaration
        byName =
            Dict.fromList declarations

        exposed : Set String
        exposed =
            List.map .name header.exposes |> Set.fromList

        shown : Set String
        shown =
            List.filter (\( name, _ ) -> Set.member name exposed) declarations
                |> List.concatMap (\( name, declaration ) -> List.filter (\other -> other /= name) declaration.shown)
                |> Set.fromList

        isUsed : String -> Bool
        isUsed name =
            Set.member ( moduleName, name ) used
                || Set.member name shown
                || (case Dict.get name byName of
                        Just declaration ->
                            declaration.isTest
                                || List.any
                                    (\constructor -> Set.member ( moduleName, constructor.name ) used)
                                    declaration.constructors

                        Nothing ->
                            False
                   )

        isProgram : Bool
        isProgram =
            Dict.member "main" byName || List.any (\( _, { isTest } ) -> isTest) declarations

        unusedConstructors : List (Rules.Rule.Found region info)
        unusedConstructors =
            List.concatMap
                (\( name, { constructors } ) ->
                    List.filter
                        (\constructor ->
                            List.length constructors > 1 && not (Set.member ( moduleName, constructor.name ) made)
                        )
                        constructors
                        |> List.map
                            (\constructor ->
                                found
                                    (Just name)
                                    constructor.region
                                    ("Nothing makes a `" ++ constructor.name ++ "`")
                                    [ "Remove it, and the branches for it." ]
                            )
                )
                declarations
    in
    case ( Set.member moduleName imported || isProgram, header.exposes ) of
        ( False, first :: _ ) ->
            [ found Nothing first.region ("Nothing imports the module `" ++ moduleName ++ "`") [ "Remove it." ] ]

        _ ->
            List.filterMap
                (\{ region, name } ->
                    if name == "main" || isUsed name then
                        Nothing

                    else
                        Just
                            (found
                                Nothing
                                region
                                ("No other module uses `" ++ moduleName ++ "." ++ name ++ "`")
                                [ "Don't expose it, and remove it if this module doesn't use it either." ]
                            )
                )
                header.exposes
                ++ unusedConstructors
