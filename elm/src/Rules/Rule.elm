module Rules.Rule exposing
    ( AnyRule(..)
    , Collected
    , Error
    , Fix(..)
    , Found
    , Rule
    , lift
    )

{-| What a code rule is: three plain functions.

`collectImports` looks at a module's imports and `collectDeclaration` at one of its declarations
(given the module's name), and they give what the rule needs to know about them. That is all that
is kept of the module, so it can be cached, and a change to a declaration needs only that one
looked at again. It should be small, plain data (no functions).

`check` is given what was collected from every module, by the module's name, and gives the
errors.

-}

import Rules.Ast


type alias Rule imports declaration region info =
    { name : String
    , collectImports : List (Rules.Ast.Import region) -> imports
    , collectDeclaration : String -> Rules.Ast.Declaration region info -> declaration
    , check : List ( String, Collected imports declaration ) -> List (Found region info)
    }


{-| What was collected from a module: from its imports, and from each declaration, with its name.
-}
type alias Collected imports declaration =
    { imports : imports, declarations : List ( String, declaration ) }


{-| A rule that needs types or where names come from takes checked modules. One that only
looks at how code is written can take parsed ones, so it works in a module with type
errors too.
-}
type AnyRule imports declaration
    = ParsedRule (Rule imports declaration Rules.Ast.Region ())
    | CheckedRule (Rule imports declaration Rules.Ast.Region Rules.Ast.Typed)


type alias Error =
    { region : Rules.Ast.Region, message : String, details : List String }


{-| An error in the module `moduleName`, and how to fix it, if a rule can. `declaration` is the
one it is in, or `Nothing` for one in the imports: where the error is was collected with it, and
it may have moved since.
-}
type alias Found region info =
    { moduleName : String, declaration : Maybe String, error : Error, fix : Maybe (Fix region info) }


{-| A fix is given the declaration it names, or the whole module, as the rule saw it, and
gives new code. Fixes are functions, so they are made in `check` and not collected.
-}
type Fix region info
    = FixDeclaration String (Rules.Ast.Declaration region info -> Rules.Ast.NewDeclaration)
    | FixModule (Rules.Ast.Module region info -> Rules.Ast.NewModule)


{-| Makes a rule collect `allImports` and `allDeclarations`, types with a variant for each rule, so
that rules that collect different types fit in one list.
-}
lift :
    { wrapImports : imports -> allImports
    , unwrapImports : allImports -> Maybe imports
    , wrapDeclaration : declaration -> allDeclarations
    , unwrapDeclaration : allDeclarations -> Maybe declaration
    }
    -> Rule imports declaration region info
    -> Rule allImports allDeclarations region info
lift { wrapImports, unwrapImports, wrapDeclaration, unwrapDeclaration } rule =
    { name = rule.name
    , collectImports = \imports -> wrapImports (rule.collectImports imports)
    , collectDeclaration = \moduleName declaration -> wrapDeclaration (rule.collectDeclaration moduleName declaration)
    , check =
        \all ->
            List.filterMap
                (\( name, collected ) ->
                    unwrapImports collected.imports
                        |> Maybe.map
                            (\imports ->
                                ( name
                                , { imports = imports
                                  , declarations =
                                        List.filterMap
                                            (\( declaration, found ) -> Maybe.map (Tuple.pair declaration) (unwrapDeclaration found))
                                            collected.declarations
                                  }
                                )
                            )
                )
                all
                |> rule.check
    }
