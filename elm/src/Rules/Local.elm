module Rules.Local exposing (LocalRule, Problem, inExpressions, rule, testsCollector)

{-| Rules that only need one declaration at a time to find what is wrong in it (StaleReferences,
Simplify...). What they collect is the problems themselves, so they all collect the same type.
-}

import Rules.Ast
import Rules.Rule


{-| `find` is given the module's name too.
-}
type alias LocalRule info =
    { name : String
    , find : String -> Rules.Ast.Declaration Rules.Ast.Region info -> List Problem
    , fix : Maybe (Rules.Ast.Declaration Rules.Ast.Region info -> Rules.Ast.NewDeclaration)
    }


type alias Problem =
    { region : Rules.Ast.Region, message : String, details : List String, fixable : Bool }


{-| The fix is for the whole declaration, with everything in it that can be fixed.
-}
rule : LocalRule info -> Rules.Rule.Rule () (List Problem) Rules.Ast.Region info
rule local =
    { name = local.name
    , collectHeader = \_ -> ()
    , collectDeclaration = local.find
    , check =
        List.concatMap
            (\( moduleName, { declarations } ) ->
                List.concatMap
                    (\( declaration, problems ) ->
                        List.map
                            (\{ region, message, details, fixable } ->
                                { moduleName = moduleName
                                , declaration = Just declaration
                                , error = { region = region, message = message, details = details }
                                , fix =
                                    if fixable then
                                        Maybe.map (Rules.Rule.FixDeclaration declaration) local.fix

                                    else
                                        Nothing
                                }
                            )
                            problems
                    )
                    declarations
            )
    }


{-| For a rule that needs types: how it looks at the tests, which have none.
-}
testsCollector :
    (Rules.Ast.Declaration Rules.Ast.Region () -> List Problem)
    -> Rules.Rule.TestsCollector () (List Problem)
testsCollector find =
    { collectHeader = \_ -> (), collectDeclaration = \_ declaration -> find declaration }


{-| A rule that finds single expressions to write in another way: `change` gives what is wrong
with one, and what to write in its place.
-}
inExpressions :
    String
    ->
        (Rules.Ast.Expr Rules.Ast.Region ()
         -> Maybe { region : Rules.Ast.Region, message : String, details : List String, new : Maybe Rules.Ast.NewExpr }
        )
    -> LocalRule ()
inExpressions name change =
    { name = name
    , find =
        \_ declaration ->
            Rules.Ast.expressions declaration
                |> List.filterMap change
                |> List.map
                    (\{ region, message, details, new } ->
                        { region = region, message = message, details = details, fixable = new /= Nothing }
                    )
    , fix = Just (Rules.Ast.replace (\expr -> change expr |> Maybe.andThen .new))
    }
