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
import Review.Fix as Fix exposing (Fix)
import Review.ModuleNameLookupTable as ModuleNameLookupTable exposing (ModuleNameLookupTable)
import Review.Rule as Rule exposing (Rule)


rule : Rule
rule =
    Rule.newModuleRuleSchemaUsingContextCreator "QualifiedImports" initialContext
        |> Rule.withImportVisitor importVisitor
        |> Rule.withDeclarationEnterVisitor declarationVisitor
        |> Rule.withExpressionEnterVisitor expressionVisitor
        |> Rule.withFinalModuleEvaluation finalEvaluation
        |> Rule.fromModuleRuleSchema


type alias Context =
    { lookupTable : ModuleNameLookupTable
    , imports : List Reported

    -- Where a name from another module is used: the module, where the name starts, and
    -- the qualifier written there (`[]` when there is none).
    , uses : List Use
    }


{-| An import: its module, where it is, whether it is written `import M` or
`import M exposing (M)` (`exposesOwnType`) with nothing else, and whether it exposes an
operator (which can't be fixed).
-}
type alias Reported =
    { moduleName : ModuleName
    , range : Range
    , plain : Bool
    , exposesOwnType : Bool
    , fixable : Bool
    }


type alias Use =
    { moduleName : ModuleName
    , name : String
    , start : Location
    , written : ModuleName
    , isType : Bool
    }


initialContext : Rule.ContextCreator () Context
initialContext =
    Rule.initContextCreator
        (\lookupTable () ->
            { lookupTable = lookupTable
            , imports = []
            , uses = []
            }
        )
        |> Rule.withModuleNameLookupTable


importVisitor : Node Import -> Context -> ( List (Rule.Error {}), Context )
importVisitor (Node range import_) context =
    let
        moduleName : ModuleName
        moduleName =
            Node.value import_.moduleName

        exposesOwnType : Bool
        exposesOwnType =
            case ( moduleName, import_.exposingList ) of
                ( [ name ], Just (Node _ (Exposing.Explicit [ Node _ (Exposing.TypeOrAliasExpose exposed) ])) ) ->
                    exposed == name

                _ ->
                    False
    in
    ( []
    , { context
        | imports =
            { moduleName = moduleName
            , range = range
            , plain = import_.moduleAlias == Nothing && (import_.exposingList == Nothing || exposesOwnType)
            , exposesOwnType = import_.moduleAlias == Nothing && exposesOwnType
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

        Declaration.CustomTypeDeclaration customType ->
            List.foldl
                (\(Node _ constructor) soFar -> List.foldl typeUses soFar constructor.arguments)
                context
                customType.constructors

        Declaration.PortDeclaration signature ->
            typeUses signature.typeAnnotation context

        Declaration.InfixDeclaration _ ->
            context

        Declaration.Destructuring pattern _ ->
            patternUses pattern context
    )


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
    List.filterMap (importError context.uses) context.imports


{-| Whether a use is of the type named like its module (`Dict` of `Dict`), written
unqualified with `import Dict exposing (Dict)`.
-}
isOwnType : Use -> Bool
isOwnType use =
    use.isType && use.moduleName == [ use.name ]


{-| How a use should be written: its module's full name in front, but for the type named
like its module.
-}
wantedQualifier : Use -> ModuleName
wantedQualifier use =
    if isOwnType use then
        []

    else
        use.moduleName


importError : List Use -> Reported -> Maybe (Rule.Error {})
importError allUses reported =
    let
        name : String
        name =
            String.join "." reported.moduleName

        uses : List Use
        uses =
            List.filter (\use -> use.moduleName == reported.moduleName) allUses

        exposesOwnType : Bool
        exposesOwnType =
            List.any isOwnType uses

        wanted : String
        wanted =
            if exposesOwnType then
                "import " ++ name ++ " exposing (" ++ name ++ ")"

            else
                "import " ++ name

        fixes : List Fix
        fixes =
            List.filterMap useFix uses

        info : { message : String, details : List String }
        info =
            { message = "Write `" ++ wanted ++ "`, and what it gives qualified"
            , details =
                [ "Imports have no alias and expose nothing, but for a type named like its module (`import Dict exposing (Dict)`), which is written unqualified. Everything else this module gives is written with its full name (`" ++ name ++ ".x`). The Code app hides imports and adds them from the names the code uses."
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


useFix : Use -> Maybe Fix
useFix use =
    let
        wanted : ModuleName
        wanted =
            wantedQualifier use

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
