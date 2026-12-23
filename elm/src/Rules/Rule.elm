module Rules.Rule exposing
    ( AnyRule(..)
    , Error
    , Fix(..)
    , Found
    , Rule
    , lift
    )

{-| What a code rule is: two plain functions.

`collect` looks at one module, and gives what the rule needs to know about it. That is all
that is kept of the module, so it can be cached until the module, or one it imports, changes.
It should be small, plain data (no functions).

`check` is given what was collected from every module, by the module's name, and gives the
errors. A rule that only looks at one module at a time finds its errors in `collect`, and its
`check` gives them back.

-}

import Rules.Ast


type alias Rule collected region info =
    { name : String
    , collect : Rules.Ast.Module region info -> collected
    , check : List ( String, collected ) -> List (Found region info)
    }


{-| A rule that needs types or where names come from takes checked modules. One that only
looks at how code is written can take parsed ones, so it works in a module with type
errors too.
-}
type AnyRule collected
    = ParsedRule (Rule collected Rules.Ast.Region ())
    | CheckedRule (Rule collected Rules.Ast.Region Rules.Ast.Typed)


type alias Error =
    { region : Rules.Ast.Region, message : String, details : List String }


{-| An error in the module `moduleName`, and how to fix it, if a rule can.
-}
type alias Found region info =
    { moduleName : String, error : Error, fix : Maybe (Fix region info) }


{-| A fix is given the declaration it names, or the whole module, as the rule saw it, and
gives new code. Fixes are functions, so they are made in `check` and not collected.
-}
type Fix region info
    = FixDeclaration String (Rules.Ast.Declaration region info -> Rules.Ast.NewDeclaration)
    | FixModule (Rules.Ast.Module region info -> Rules.Ast.NewModule)


{-| Makes a rule collect `all`, a type with a variant for each rule, so that rules that collect
different types fit in one list.
-}
lift : (collected -> all) -> (all -> Maybe collected) -> Rule collected region info -> Rule all region info
lift wrap unwrap rule =
    { name = rule.name
    , collect = \module_ -> wrap (rule.collect module_)
    , check =
        \all ->
            rule.check (List.filterMap (\( name, one ) -> Maybe.map (Tuple.pair name) (unwrap one)) all)
    }
