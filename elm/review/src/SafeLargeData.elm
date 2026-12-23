module SafeLargeData exposing (rule)

{-| Lets modules use only the functions of LargeData that keep a value and read it back. The
others are for the OS: `stored` and `asset` read a file by a key that is any String, `store`
writes one, and `afterSnapshot`, `evict` and `migrate` change the values every app has. They look
like pure functions, so nothing in an app's OutMsg would show that it uses them.

`store` and `stored` also take the name of the value's type as any String. Storing a value and
reading its key back with the same name but another type gives the value in memory as that type,
whatever it is: an unsafe cast. The functions of Wire that pass a type name on can do the same, so
they are for the OS too.

-}

import Elm.Syntax.Expression as Expression exposing (Expression)
import Elm.Syntax.Node as Node exposing (Node)
import Review.ModuleNameLookupTable as ModuleNameLookupTable exposing (ModuleNameLookupTable)
import Review.Rule as Rule exposing (Rule)
import Set exposing (Set)


{-| What any module may use. A list of what is allowed, so a function added to LargeData isn't
until it is added here.
-}
allowed : Set String
allowed =
    Set.fromList [ "set", "get", "decodeBytes", "slice", "width" ]


{-| Wire's functions that take a type name.
-}
wireForbidden : Set String
wireForbidden =
    Set.fromList [ "encodeLargeData", "decodeLargeData", "asset" ]


rule : Rule
rule =
    Rule.newModuleRuleSchemaUsingContextCreator "SafeLargeData" initialContext
        |> Rule.withExpressionEnterVisitor (\node context -> ( expressionVisitor context node, context ))
        |> Rule.fromModuleRuleSchema


initialContext : Rule.ContextCreator () ModuleNameLookupTable
initialContext =
    Rule.initContextCreator (\lookupTable () -> lookupTable)
        |> Rule.withModuleNameLookupTable


expressionVisitor : ModuleNameLookupTable -> Node Expression -> List (Rule.Error {})
expressionVisitor lookupTable node =
    case Node.value node of
        Expression.FunctionOrValue _ name ->
            case ModuleNameLookupTable.moduleNameFor lookupTable node of
                Just [ "LargeData" ] ->
                    if Set.member name allowed then
                        []

                    else
                        [ onlyForTheOs ("LargeData." ++ name) node ]

                Just [ "Wire" ] ->
                    if Set.member name wireForbidden then
                        [ onlyForTheOs ("Wire." ++ name) node ]

                    else
                        []

                _ ->
                    []

        _ ->
            []


onlyForTheOs : String -> Node Expression -> Rule.Error {}
onlyForTheOs name node =
    Rule.error
        { message = name ++ " is only for the OS"
        , details =
            [ "An app could use it to read or lose another app's data, or to turn a value into one of another type."
            , "Apps can use LargeData." ++ String.join ", LargeData." (Set.toList allowed) ++ ". A module of the OS that needs this one goes in the list in ReviewConfig.elm."
            ]
        }
        (Node.range node)
