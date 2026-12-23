module NoKvFold exposing (rule)

{-| Reports `Kv.foldUnordered`. It goes in the order of the keys' hashes, which depends on how the
compiler lays out types: renaming a variant or moving one can change it, and so can the native and
JavaScript builds. A result that depends on the order changes with them. Where the order matters, or
might, use a SeqDict.

-}

import Elm.Syntax.Expression as Expression exposing (Expression)
import Elm.Syntax.Node as Node exposing (Node)
import Review.ModuleNameLookupTable as ModuleNameLookupTable exposing (ModuleNameLookupTable)
import Review.Rule as Rule exposing (Rule)


rule : Rule
rule =
    Rule.newModuleRuleSchemaUsingContextCreator "NoKvFold" initialContext
        |> Rule.withExpressionEnterVisitor (\node context -> ( expressionVisitor context node, context ))
        |> Rule.fromModuleRuleSchema


initialContext : Rule.ContextCreator () ModuleNameLookupTable
initialContext =
    Rule.initContextCreator (\lookupTable () -> lookupTable)
        |> Rule.withModuleNameLookupTable


expressionVisitor : ModuleNameLookupTable -> Node Expression -> List (Rule.Error {})
expressionVisitor lookupTable node =
    case Node.value node of
        Expression.FunctionOrValue _ "foldUnordered" ->
            if ModuleNameLookupTable.moduleNameFor lookupTable node == Just [ "Kv" ] then
                [ Rule.error
                    { message = "Kv.foldUnordered gives the entries in an order that can change"
                    , details =
                        [ "The order comes from the keys' hashes, so renaming or reordering a type's variants can change it, and it differs between the native and JavaScript builds."
                        , "Use a SeqDict to go through the entries. A module where the order can't matter goes in the list in ReviewConfig.elm."
                        ]
                    }
                    (Node.range node)
                ]

            else
                []

        _ ->
            []
