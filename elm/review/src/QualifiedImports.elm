module QualifiedImports exposing (rule)

{-| Reports imports with an alias or an exposing list. Everything another module
gives is written with that module's full name (`Json.Encode.string`,
`Maybe.Extra.withDefault`), but for a type named like its module, which is written
unqualified and exposed: `import Dict exposing (Dict)`, `Dict Int String`. Only a module
whose whole name is the type's counts (`Dict`, not `CodeEditor.Document`).

    -- reported
    import Json.Encode as E
    import Dict exposing (empty)
    import Dict -- when the code writes `Dict.Dict`
    import Parser exposing ((|.))

    -- fine
    import Json.Encode
    import Dict exposing (Dict)

The Code app hides a module's imports and adds them from the names the code uses, so a
name has to say which module it comes from.

The fix rewrites the import and the module's uses: `E.string` becomes
`Json.Encode.string`, `Dict.Dict` becomes `Dict`, `T` (from `import B exposing (T)`)
becomes `B.T`. What Elm imports by default (`Maybe`, `Just`, `String`, `Cmd`, `(::)`...)
stays as it is. An exposed operator can't be qualified, so an import exposing one is
reported without a fix.

-}

import Dict exposing (Dict)
import Elm.Syntax.Declaration as Declaration exposing (Declaration)
import Elm.Syntax.Exposing as Exposing
import Elm.Syntax.Expression as Expression exposing (Expression)
import Elm.Syntax.Import exposing (Import)
import Elm.Syntax.ModuleName exposing (ModuleName)
import Elm.Syntax.Node as Node exposing (Node(..))
import Elm.Syntax.Pattern as Pattern exposing (Pattern)
import Elm.Syntax.Range exposing (Location, Range)
import Elm.Syntax.Signature exposing (Signature)
import Elm.Syntax.Type
import Elm.Syntax.TypeAnnotation as TypeAnnotation exposing (TypeAnnotation)
import Elm.Type
import Review.Fix as Fix exposing (Fix)
import Review.ModuleNameLookupTable as ModuleNameLookupTable exposing (ModuleNameLookupTable)
import Review.Project.Dependency
import Review.Rule as Rule exposing (Rule)


rule : Rule
rule =
    Rule.newProjectRuleSchema "QualifiedImports" { ownTypes = Dict.empty }
        |> Rule.withDependenciesProjectVisitor dependenciesVisitor
        |> Rule.withModuleVisitor
            (\schema ->
                schema
                    |> Rule.withImportVisitor importVisitor
                    |> Rule.withDeclarationEnterVisitor declarationVisitor
                    |> Rule.withExpressionEnterVisitor expressionVisitor
                    |> Rule.withFinalModuleEvaluation finalEvaluation
            )
        |> Rule.withModuleContextUsingContextCreator
            { fromProjectToModule = fromProjectToModule
            , fromModuleToProject = fromModuleToProject
            , foldProjectContexts = \a b -> { ownTypes = Dict.union a.ownTypes b.ownTypes }
            }
        |> Rule.withContextFromImportedModules
        |> Rule.fromProjectRuleSchema


{-| The types named like their module (`Quantity` of `Quantity`), by module.
-}
type alias ProjectContext =
    { ownTypes : Dict ModuleName OwnType
    }


{-| A type named like its module: a custom type (with its constructors' names), or a type
alias (a record's, which makes a constructor too, or not).
-}
type OwnType
    = CustomType (List String)
    | Alias Bool


type alias Context =
    { lookupTable : ModuleNameLookupTable
    , ownTypes : Dict ModuleName OwnType
    , moduleName : ModuleName
    , imports : List Reported

    -- Where a name from another module is used: the module, where the name starts, and
    -- the qualifier written there (`[]` when there is none).
    , uses : List Use
    }


{-| An import: its module, where it is, whether it is written `import M`,
`import M exposing (M)` or `import M exposing (M(..))` (`exposesOwnType`: `Just` whether with
`(..)`) with nothing else, and whether it exposes an operator (which can't be fixed).
-}
type alias Reported =
    { moduleName : ModuleName
    , range : Range
    , plain : Bool
    , exposesOwnType : Maybe Bool
    , fixable : Bool
    }


type alias Use =
    { moduleName : ModuleName
    , name : String
    , start : Location
    , written : ModuleName
    , isType : Bool
    }


fromProjectToModule : Rule.ContextCreator ProjectContext Context
fromProjectToModule =
    Rule.initContextCreator
        (\lookupTable moduleName project ->
            { lookupTable = lookupTable
            , ownTypes = project.ownTypes
            , moduleName = moduleName
            , imports = []
            , uses = []
            }
        )
        |> Rule.withModuleNameLookupTable
        |> Rule.withModuleName


fromModuleToProject : Rule.ContextCreator Context ProjectContext
fromModuleToProject =
    Rule.initContextCreator (\context -> { ownTypes = context.ownTypes })


dependenciesVisitor : Dict String Review.Project.Dependency.Dependency -> ProjectContext -> ( List (Rule.Error { useErrorForModule : () }), ProjectContext )
dependenciesVisitor dependencies project =
    ( []
    , { ownTypes =
            Dict.values dependencies
                |> List.concatMap Review.Project.Dependency.modules
                |> List.foldl
                    (\docs acc ->
                        let
                            unions : List OwnType
                            unions =
                                docs.unions
                                    |> List.filter (\union -> union.name == docs.name)
                                    |> List.map (\union -> CustomType (List.map Tuple.first union.tags))

                            aliases : List OwnType
                            aliases =
                                docs.aliases
                                    |> List.filter (\alias -> alias.name == docs.name)
                                    |> List.map
                                        (\alias ->
                                            case alias.tipe of
                                                Elm.Type.Record _ Nothing ->
                                                    Alias True

                                                _ ->
                                                    Alias False
                                        )
                        in
                        case unions ++ aliases of
                            own :: _ ->
                                Dict.insert [ docs.name ] own acc

                            [] ->
                                acc
                    )
                    project.ownTypes
      }
    )


importVisitor : Node Import -> Context -> ( List (Rule.Error {}), Context )
importVisitor (Node range import_) context =
    let
        moduleName : ModuleName
        moduleName =
            Node.value import_.moduleName

        -- `import M exposing (M)` (False) or `import M exposing (M(..))` (True).
        exposesOwnType : Maybe Bool
        exposesOwnType =
            case ( moduleName, import_.exposingList ) of
                ( [ name ], Just (Node _ (Exposing.Explicit [ Node _ (Exposing.TypeOrAliasExpose exposed) ])) ) ->
                    if exposed == name then
                        Just False

                    else
                        Nothing

                ( [ name ], Just (Node _ (Exposing.Explicit [ Node _ (Exposing.TypeExpose exposed) ])) ) ->
                    if exposed.name == name && exposed.open /= Nothing then
                        Just True

                    else
                        Nothing

                _ ->
                    Nothing
    in
    ( []
    , { context
        | imports =
            { moduleName = moduleName
            , range = range
            , plain = import_.moduleAlias == Nothing && (import_.exposingList == Nothing || exposesOwnType /= Nothing)
            , exposesOwnType =
                if import_.moduleAlias == Nothing then
                    exposesOwnType

                else
                    Nothing
            , fixable = not (exposesOperator import_.exposingList)
            }
                :: context.imports
      }
    )


exposesOperator : Maybe (Node Exposing.Exposing) -> Bool
exposesOperator exposingList =
    case exposingList of
        Nothing ->
            False

        Just (Node _ (Exposing.All _)) ->
            False

        Just (Node _ (Exposing.Explicit exposes)) ->
            List.any
                (\(Node _ expose) ->
                    case expose of
                        Exposing.InfixExpose _ ->
                            True

                        Exposing.FunctionExpose _ ->
                            False

                        Exposing.TypeOrAliasExpose _ ->
                            False

                        Exposing.TypeExpose _ ->
                            False
                )
                exposes



-- FINDING USES


declarationVisitor : Node Declaration -> Context -> ( List (Rule.Error {}), Context )
declarationVisitor (Node _ declaration) context =
    ( []
    , case declaration of
        Declaration.FunctionDeclaration function ->
            let
                implementation : Expression.FunctionImplementation
                implementation =
                    Node.value function.declaration
            in
            context
                |> signatureUses function.signature
                |> patternsUses implementation.arguments

        Declaration.AliasDeclaration alias ->
            typeUses alias.typeAnnotation context
                |> addOwnType (Node.value alias.name)
                    (case Node.value alias.typeAnnotation of
                        TypeAnnotation.Record _ ->
                            Alias True

                        _ ->
                            Alias False
                    )

        Declaration.CustomTypeDeclaration customType ->
            List.foldl
                (\(Node _ constructor) soFar -> List.foldl typeUses soFar constructor.arguments)
                context
                customType.constructors
                |> addOwnType (Node.value customType.name)
                    (CustomType (List.map (\(Node _ constructor) -> Node.value constructor.name) customType.constructors))

        Declaration.PortDeclaration signature ->
            typeUses signature.typeAnnotation context

        Declaration.InfixDeclaration _ ->
            context

        Declaration.Destructuring pattern _ ->
            patternUses pattern context
    )


{-| Notes a type the module declares, if it is named like the module.
-}
addOwnType : String -> OwnType -> Context -> Context
addOwnType name own context =
    if context.moduleName == [ name ] then
        { context | ownTypes = Dict.insert context.moduleName own context.ownTypes }

    else
        context


signatureUses : Maybe (Node Signature) -> Context -> Context
signatureUses signature context =
    case signature of
        Just (Node _ { typeAnnotation }) ->
            typeUses typeAnnotation context

        Nothing ->
            context


expressionVisitor : Node Expression -> Context -> ( List (Rule.Error {}), Context )
expressionVisitor (Node range expression) context =
    ( []
    , case expression of
        Expression.FunctionOrValue written name ->
            addUse False range name written context

        Expression.LambdaExpression lambda ->
            patternsUses lambda.args context

        Expression.CaseExpression caseBlock ->
            List.foldl (\( pattern, _ ) soFar -> patternUses pattern soFar) context caseBlock.cases

        Expression.LetExpression letBlock ->
            List.foldl
                (\(Node _ letDeclaration) soFar ->
                    case letDeclaration of
                        Expression.LetFunction function ->
                            soFar
                                |> signatureUses function.signature
                                |> patternsUses (Node.value function.declaration).arguments

                        Expression.LetDestructuring pattern _ ->
                            patternUses pattern soFar
                )
                context
                letBlock.declarations

        _ ->
            context
    )


patternsUses : List (Node Pattern) -> Context -> Context
patternsUses patterns context =
    List.foldl patternUses context patterns


patternUses : Node Pattern -> Context -> Context
patternUses (Node range pattern) context =
    case pattern of
        Pattern.NamedPattern { moduleName, name } arguments ->
            addUse False range name moduleName context
                |> patternsUses arguments

        Pattern.TuplePattern patterns ->
            patternsUses patterns context

        Pattern.UnConsPattern left right ->
            patternsUses [ left, right ] context

        Pattern.ListPattern patterns ->
            patternsUses patterns context

        Pattern.AsPattern inner _ ->
            patternUses inner context

        Pattern.ParenthesizedPattern inner ->
            patternUses inner context

        _ ->
            context


typeUses : Node TypeAnnotation -> Context -> Context
typeUses (Node _ annotation) context =
    case annotation of
        TypeAnnotation.Typed (Node range ( written, name )) arguments ->
            List.foldl typeUses (addUse True range name written context) arguments

        TypeAnnotation.Tupled types ->
            List.foldl typeUses context types

        TypeAnnotation.Record fields ->
            List.foldl (\(Node _ ( _, field )) soFar -> typeUses field soFar) context fields

        TypeAnnotation.GenericRecord _ (Node _ fields) ->
            List.foldl (\(Node _ ( _, field )) soFar -> typeUses field soFar) context fields

        TypeAnnotation.FunctionTypeAnnotation from to ->
            typeUses to (typeUses from context)

        TypeAnnotation.GenericType _ ->
            context

        TypeAnnotation.Unit ->
            context


addUse : Bool -> Range -> String -> ModuleName -> Context -> Context
addUse isType range name written context =
    case ModuleNameLookupTable.moduleNameAt context.lookupTable range of
        Just [] ->
            context

        Just moduleName ->
            if isDefault moduleName name written then
                context

            else
                { context
                    | uses =
                        { moduleName = moduleName, name = name, start = range.start, written = written, isType = isType }
                            :: context.uses
                }

        Nothing ->
            context


{-| Whether a name is one Elm imports by default, written the way the default imports
allow (`Just`, `Cmd.none`), which needs no import.
-}
isDefault : ModuleName -> String -> ModuleName -> Bool
isDefault moduleName name written =
    case written of
        [] ->
            case moduleName of
                [ "Basics" ] ->
                    True

                [ "List" ] ->
                    name == "List"

                [ "Maybe" ] ->
                    List.member name [ "Maybe", "Just", "Nothing" ]

                [ "Result" ] ->
                    List.member name [ "Result", "Ok", "Err" ]

                [ "String" ] ->
                    name == "String"

                [ "Char" ] ->
                    name == "Char"

                [ "Platform" ] ->
                    name == "Program"

                [ "Platform", "Cmd" ] ->
                    name == "Cmd"

                [ "Platform", "Sub" ] ->
                    name == "Sub"

                _ ->
                    False

        [ "Cmd" ] ->
            moduleName == [ "Platform", "Cmd" ]

        [ "Sub" ] ->
            moduleName == [ "Platform", "Sub" ]

        _ ->
            False



-- REPORTING


finalEvaluation : Context -> List (Rule.Error {})
finalEvaluation context =
    List.filterMap (importError context.ownTypes context.uses) context.imports


{-| Whether a use is of the type named like its module (`Dict` of `Dict`), or of its
constructor (`Quantity` of `Quantity`, a record alias's), which are written unqualified
with `import Dict exposing (Dict)` or `import Quantity exposing (Quantity(..))`.
-}
isOwn : Dict ModuleName OwnType -> Use -> Bool
isOwn ownTypes use =
    use.moduleName
        == [ use.name ]
        && (use.isType
                || (case Dict.get use.moduleName ownTypes of
                        Just (CustomType constructors) ->
                            List.member use.name constructors

                        Just (Alias isRecord) ->
                            isRecord

                        Nothing ->
                            False
                   )
           )


{-| Whether a use is of the constructor of the custom type named like its module, which
needs `(..)`.
-}
isOwnConstructor : Dict ModuleName OwnType -> Use -> Bool
isOwnConstructor ownTypes use =
    not use.isType
        && isOwn ownTypes use
        && (case Dict.get use.moduleName ownTypes of
                Just (CustomType _) ->
                    True

                _ ->
                    False
           )


{-| How a use should be written: its module's full name in front, but for the type named
like its module and its constructor.
-}
wantedQualifier : Dict ModuleName OwnType -> Use -> ModuleName
wantedQualifier ownTypes use =
    if isOwn ownTypes use then
        []

    else
        use.moduleName


importError : Dict ModuleName OwnType -> List Use -> Reported -> Maybe (Rule.Error {})
importError ownTypes allUses reported =
    let
        name : String
        name =
            String.join "." reported.moduleName

        uses : List Use
        uses =
            List.filter (\use -> use.moduleName == reported.moduleName) allUses

        exposesOwnType : Maybe Bool
        exposesOwnType =
            if List.any (isOwnConstructor ownTypes) uses then
                Just True

            else if List.any (isOwn ownTypes) uses then
                Just False

            else
                Nothing

        wanted : String
        wanted =
            case exposesOwnType of
                Just True ->
                    "import " ++ name ++ " exposing (" ++ name ++ "(..))"

                Just False ->
                    "import " ++ name ++ " exposing (" ++ name ++ ")"

                Nothing ->
                    "import " ++ name

        fixes : List Fix
        fixes =
            List.filterMap (useFix ownTypes) uses

        info : { message : String, details : List String }
        info =
            { message = "Write `" ++ wanted ++ "`, and what it gives qualified"
            , details =
                [ "Imports have no alias and expose nothing, but for a type named like its module (`import Dict exposing (Dict)`), which is written unqualified, and so is its constructor (`import Quantity exposing (Quantity(..))`). Everything else this module gives is written with its full name (`" ++ name ++ ".x`). The Code app hides imports and adds them from the names the code uses."
                , if reported.fixable then
                    "The fix rewrites the import and the uses of the alias and of the exposed names."

                  else
                    "An exposed operator can't be written qualified, so this needs rewriting by hand."
                ]
            }
    in
    if reported.plain && reported.exposesOwnType == exposesOwnType && List.isEmpty fixes then
        Nothing

    else if reported.fixable then
        Just (Rule.errorWithFix info reported.range (Fix.replaceRangeBy reported.range wanted :: fixes))

    else
        Just (Rule.error info reported.range)


useFix : Dict ModuleName OwnType -> Use -> Maybe Fix
useFix ownTypes use =
    let
        wanted : ModuleName
        wanted =
            wantedQualifier ownTypes use

        prefix : ModuleName -> String
        prefix qualifier =
            case qualifier of
                [] ->
                    ""

                _ ->
                    String.join "." qualifier ++ "."
    in
    if use.written == wanted then
        Nothing

    else
        Just
            (Fix.replaceRangeBy
                { start = use.start
                , end = { row = use.start.row, column = use.start.column + String.length (prefix use.written) }
                }
                (prefix wanted)
            )
