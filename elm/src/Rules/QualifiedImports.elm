module Rules.QualifiedImports exposing (ExposesOwnType, FromDeclaration, FromImport, rule, testsCollector)

{-| Reports imports with an alias or an exposing list. Everything another module gives is
written with that module's full name (`Json.Encode.string`, `Maybe.Extra.withDefault`), but
for a type named like its module, which is written unqualified and exposed, and so is its
constructor: `import Dict exposing (Dict)`, `import Quantity exposing (Quantity(..))`. Only a
module whose whole name is the type's counts (`Dict`, not `CodeEditor.Document`).

The Code app hides a module's imports and adds them from the names the code uses, so a name
has to say which module it comes from.

The fix rewrites the module's imports and every name in it. What Elm imports by default
(`Maybe`, `Just`, `String`, `Cmd`...) stays as it is. An exposed operator can't be
qualified, so a module that exposes one has no fix.

-}

import Rules.Ast
import Rules.Rule
import Set exposing (Set)


{-| An import as it is written: whether it has an alias, and what it exposes, if that is nothing or
only the type named like its module.
-}
type alias FromImport =
    { region : Rules.Ast.Region
    , moduleName : String
    , hasAlias : Bool
    , exposes : Maybe ExposesOwnType
    , exposesOperator : Bool
    }


{-| The modules a declaration uses a name of, written another way than it should be, and those it
uses the type of the same name of, or its constructor.
-}
type alias FromDeclaration =
    { wrong : List String, types : List String, constructors : List String }


{-| Whether an import exposes the type named like its module, and its constructor.
-}
type ExposesOwnType
    = ExposesNothing
    | ExposesType
    | ExposesTypeAndConstructor


rule : Rules.Rule.Rule (List FromImport) FromDeclaration Rules.Ast.Region Rules.Ast.Typed
rule =
    { name = "QualifiedImports"
    , collectHeader = \header -> List.map collectImport header.imports
    , collectDeclaration = collectDeclaration
    , check = List.concatMap check
    }


{-| The tests are only parsed, so this goes by how names are written: one without a module in front
that starts with a capital letter may be a type named like its module.
-}
testsCollector : Rules.Rule.TestsCollector (List FromImport) FromDeclaration
testsCollector =
    { collectHeader = rule.collectHeader
    , collectDeclaration =
        \_ declaration ->
            let
                uses : List (Rules.Ast.NameUse Rules.Ast.Region ())
                uses =
                    Rules.Ast.declarationNames declaration

                named : (Rules.Ast.NameUse Rules.Ast.Region () -> Bool) -> List String
                named isWanted =
                    List.filter isWanted uses
                        |> List.map (\{ reference } -> reference.name)
                        |> Set.fromList
                        |> Set.toList

                unqualified : Rules.Ast.Reference -> Bool
                unqualified { qualifier, name } =
                    qualifier == "" && not (List.member name importedByDefault)

                -- `Dict.Dict`
                wrong : Rules.Ast.NameUse Rules.Ast.Region () -> Bool
                wrong { kind, reference } =
                    kind == Rules.Ast.TypeUse && reference.qualifier == reference.name
            in
            { wrong = named wrong
            , types = named (\use -> wrong use || (use.kind == Rules.Ast.TypeUse && unqualified use.reference))
            , constructors = named (\use -> use.kind /= Rules.Ast.TypeUse && unqualified use.reference)
            }
    }


{-| The types Elm imports by default that are named like their modules.
-}
importedByDefault : List String
importedByDefault =
    [ "List", "Maybe", "Result", "String", "Char" ]


type alias Use =
    Rules.Ast.NameUse Rules.Ast.Region Rules.Ast.Typed


collectImport : Rules.Ast.Import Rules.Ast.Region -> FromImport
collectImport import_ =
    { region = import_.region
    , moduleName = import_.moduleName
    , hasAlias = import_.alias_ /= Nothing
    , exposes =
        List.filter (\wanted -> exposesOnly wanted import_) [ ExposesNothing, ExposesType, ExposesTypeAndConstructor ]
            |> List.head
    , exposesOperator = exposesOperator import_
    }


collectDeclaration : String -> Rules.Ast.Declaration Rules.Ast.Region Rules.Ast.Typed -> FromDeclaration
collectDeclaration moduleName declaration =
    let
        uses : List Use
        uses =
            Rules.Ast.declarationNames declaration

        wrong : Set String
        wrong =
            List.filterMap
                (\use ->
                    if qualify moduleName use.kind use.info use.reference == use.reference then
                        Nothing

                    else
                        homeOf use.info.origin
                )
                uses
                |> Set.fromList

        exposed : Exposed
        exposed =
            ownTypesUsed moduleName uses
    in
    { wrong = Set.toList wrong, types = Set.toList exposed.types, constructors = Set.toList exposed.constructors }


{-| The imports to change.
-}
check :
    ( String, Rules.Rule.Collected (List FromImport) FromDeclaration )
    -> List (Rules.Rule.Found Rules.Ast.Region Rules.Ast.Typed)
check ( name, { header, declarations } ) =
    let
        all : (FromDeclaration -> List String) -> Set String
        all get =
            List.concatMap (\( _, declaration ) -> get declaration) declarations |> Set.fromList

        wrong : Set String
        wrong =
            all .wrong

        exposed : Exposed
        exposed =
            { types = all .types, constructors = all .constructors }

        fixable : Bool
        fixable =
            not (List.any .exposesOperator header)
    in
    List.filterMap
        (\import_ ->
            let
                wanted : ExposesOwnType
                wanted =
                    wantedExposing exposed import_.moduleName
            in
            if
                not import_.hasAlias
                    && (import_.exposes == Just wanted)
                    && not (Set.member import_.moduleName wrong)
            then
                Nothing

            else
                Just
                    (found
                        name
                        { region = import_.region, moduleName = import_.moduleName, wanted = wanted, fixable = fixable }
                    )
        )
        header


{-| The modules whose type of the same name is used, and those whose constructor is.
-}
type alias Exposed =
    { types : Set String, constructors : Set String }


ownTypesUsed : String -> List Use -> Exposed
ownTypesUsed ownName uses =
    List.foldl
        (\use soFar ->
            case ownType use.kind use.info.origin use.reference.name of
                ExposesNothing ->
                    soFar

                ExposesType ->
                    { soFar | types = Set.insert use.reference.name soFar.types }

                ExposesTypeAndConstructor ->
                    { soFar | constructors = Set.insert use.reference.name soFar.constructors }
        )
        { types = Set.empty, constructors = Set.empty }
        (List.filter (\use -> not (needsNoImport ownName use.info.origin use.reference)) uses)


wantedExposing : Exposed -> String -> ExposesOwnType
wantedExposing exposed moduleName =
    if Set.member moduleName exposed.constructors then
        ExposesTypeAndConstructor

    else if Set.member moduleName exposed.types then
        ExposesType

    else
        ExposesNothing


exposesOnly : ExposesOwnType -> Rules.Ast.Import region -> Bool
exposesOnly wanted import_ =
    case import_.exposing_ of
        Rules.Ast.ExposingAll ->
            False

        Rules.Ast.ExposingOnly _ exposed ->
            exposed == exposingOf import_.moduleName wanted


exposingOf : String -> ExposesOwnType -> List Rules.Ast.Exposed
exposingOf moduleName wanted =
    case wanted of
        ExposesNothing ->
            []

        ExposesType ->
            [ Rules.Ast.ExposedType moduleName ]

        ExposesTypeAndConstructor ->
            [ Rules.Ast.ExposedTypeWithVariants moduleName ]


exposesOperator : Rules.Ast.Import region -> Bool
exposesOperator import_ =
    case import_.exposing_ of
        Rules.Ast.ExposingAll ->
            False

        Rules.Ast.ExposingOnly _ exposed ->
            List.any
                (\one ->
                    case one of
                        Rules.Ast.ExposedOperator _ ->
                            True

                        Rules.Ast.ExposedValue _ ->
                            False

                        Rules.Ast.ExposedType _ ->
                            False

                        Rules.Ast.ExposedTypeWithVariants _ ->
                            False
                )
                exposed


homeOf : Rules.Ast.Origin -> Maybe String
homeOf origin =
    case origin of
        Rules.Ast.Local ->
            Nothing

        Rules.Ast.DefinedIn home ->
            Just home

        Rules.Ast.ConstructorOf { moduleName } ->
            Just moduleName


{-| Whether a name is the type named like its module, or its constructor: `Dict` of `Dict`,
`Quantity` of `Quantity`, or a record alias's constructor.
-}
ownType : Rules.Ast.UseKind -> Rules.Ast.Origin -> String -> ExposesOwnType
ownType kind origin name =
    case origin of
        Rules.Ast.Local ->
            ExposesNothing

        Rules.Ast.DefinedIn home ->
            -- A value can't be named like a module, so this is a type or a record alias's
            -- constructor.
            if home == name then
                ExposesType

            else
                ExposesNothing

        Rules.Ast.ConstructorOf { moduleName, typeName } ->
            if moduleName == name && typeName == name then
                case kind of
                    Rules.Ast.TypeUse ->
                        ExposesType

                    Rules.Ast.ValueUse ->
                        ExposesTypeAndConstructor

                    Rules.Ast.PatternUse ->
                        ExposesTypeAndConstructor

            else
                ExposesNothing


{-| The name as it should be written.
-}
qualify : String -> Rules.Ast.UseKind -> Rules.Ast.Typed -> Rules.Ast.Reference -> Rules.Ast.Reference
qualify ownName kind info reference =
    if needsNoImport ownName info.origin reference then
        reference

    else
        case homeOf info.origin of
            Nothing ->
                reference

            Just home ->
                if ownType kind info.origin reference.name == ExposesNothing then
                    { reference | qualifier = home }

                else
                    { reference | qualifier = "" }


{-| Whether a name is one of the module's own, or one Elm imports by default, written the way
the default imports allow (`Just`, `Cmd.none`).
-}
needsNoImport : String -> Rules.Ast.Origin -> Rules.Ast.Reference -> Bool
needsNoImport ownName origin { qualifier, name } =
    case homeOf origin of
        Nothing ->
            True

        Just home ->
            (home == ownName)
                || (case qualifier of
                        "" ->
                            case home of
                                "Basics" ->
                                    True

                                "List" ->
                                    name == "List"

                                "Maybe" ->
                                    List.member name [ "Maybe", "Just", "Nothing" ]

                                "Result" ->
                                    List.member name [ "Result", "Ok", "Err" ]

                                "String" ->
                                    name == "String"

                                "Char" ->
                                    name == "Char"

                                "Platform" ->
                                    name == "Program"

                                "Platform.Cmd" ->
                                    name == "Cmd"

                                "Platform.Sub" ->
                                    name == "Sub"

                                _ ->
                                    False

                        "Cmd" ->
                            home == "Platform.Cmd"

                        "Sub" ->
                            home == "Platform.Sub"

                        _ ->
                            False
                   )



-- REPORTING


{-| An import to change.
-}
type alias Reported =
    { region : Rules.Ast.Region, moduleName : String, wanted : ExposesOwnType, fixable : Bool }


found : String -> Reported -> Rules.Rule.Found Rules.Ast.Region Rules.Ast.Typed
found moduleName reported =
    { moduleName = moduleName
    , declaration = Nothing
    , error =
        { region = reported.region
        , message = "Write `" ++ importText reported.moduleName reported.wanted ++ "`, and what it gives qualified"
        , details =
            [ "Imports have no alias and expose nothing, but for a type named like its module (`import Dict exposing (Dict)`), which is written unqualified, and so is its constructor (`import Quantity exposing (Quantity(..))`). Everything else this module gives is written with its full name (`"
                ++ reported.moduleName
                ++ ".x`). The Code app hides imports and adds them from the names the code uses."
            , if reported.fixable then
                "The fix rewrites the module's imports and the uses of their aliases and of the exposed names."

              else
                "An exposed operator can't be written qualified, so this needs rewriting by hand."
            ]
        }
    , fix =
        if reported.fixable then
            Just (Rules.Rule.FixModule fix)

        else
            Nothing
    }


importText : String -> ExposesOwnType -> String
importText moduleName wanted =
    case wanted of
        ExposesNothing ->
            "import " ++ moduleName

        ExposesType ->
            "import " ++ moduleName ++ " exposing (" ++ moduleName ++ ")"

        ExposesTypeAndConstructor ->
            "import " ++ moduleName ++ " exposing (" ++ moduleName ++ "(..))"


fix : Rules.Ast.CheckedModule -> Rules.Ast.NewModule
fix module_ =
    let
        exposed : Exposed
        exposed =
            ownTypesUsed module_.name (List.concatMap Rules.Ast.declarationNames module_.declarations)

        renamed : Rules.Ast.NewModule
        renamed =
            Rules.Ast.mapModule
                { region = \_ -> (), info = \_ _ -> (), reference = qualify module_.name, expr = \_ -> Nothing }
                module_
    in
    { renamed
        | imports =
            List.map
                (\import_ ->
                    { import_
                        | alias_ = Nothing
                        , exposing_ =
                            Rules.Ast.ExposingOnly Rules.Ast.OneLine
                                (exposingOf import_.moduleName (wantedExposing exposed import_.moduleName))
                    }
                )
                renamed.imports
    }
