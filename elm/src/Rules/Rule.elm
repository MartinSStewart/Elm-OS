module Rules.Rule exposing
    ( AnyRule(..)
    , Collected
    , Error
    , Fix(..)
    , Found
    , Rule
    , TestsCollector
    , lift
    , liftTests
    , quiet
    )

{-| What a code rule is: three plain functions.

`collectHeader` looks at a module's header (what it exposes and imports) and `collectDeclaration` at one of its declarations
(given the module's name), and they give what the rule needs to know about them. That is all that
is kept of the module, so it can be cached, and a change to a declaration needs only that one
looked at again. It should be small, plain data (no functions).

`check` is given what was collected from every module, by the module's name, and gives the
errors.

-}

import Rules.Ast


type alias Rule header declaration region info =
    { name : String
    , collectHeader : Rules.Ast.Header region -> header
    , collectDeclaration : String -> Rules.Ast.Declaration region info -> declaration
    , check : List ( String, Collected header declaration ) -> List (Found region info)
    }


{-| What was collected from a module: from its header, and from each declaration, with its name.
-}
type alias Collected header declaration =
    { header : header, declarations : List ( String, declaration ) }


{-| A rule that needs types or where names come from takes checked modules. One that only
looks at how code is written can take parsed ones, so it works in a module with type
errors too.
-}
type AnyRule header declaration
    = ParsedRule (Rule header declaration Rules.Ast.Region ())
    | CheckedRule (Rule header declaration Rules.Ast.Region Rules.Ast.Typed)
      -- One that looks at the tests too. They are only parsed, so it has another way to collect
      -- from those.
    | CheckedRuleAndTests (Rule header declaration Rules.Ast.Region Rules.Ast.Typed) (TestsCollector header declaration)


type alias TestsCollector header declaration =
    { collectHeader : Rules.Ast.Header Rules.Ast.Region -> header
    , collectDeclaration : String -> Rules.Ast.Declaration Rules.Ast.Region () -> declaration
    }


type alias Error =
    { region : Rules.Ast.Region, message : String, details : List String }


{-| An error in the module `moduleName`, and how to fix it, if a rule can. `declaration` is the
one it is in, or `Nothing` for one in the header: where the error is was collected with it, and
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


{-| Makes a rule collect `allHeaders` and `allDeclarations`, types with a variant for each rule, so
that rules that collect different types fit in one list.
-}
lift :
    { wrapHeader : header -> allHeaders
    , unwrapHeader : allHeaders -> Maybe header
    , wrapDeclaration : declaration -> allDeclarations
    , unwrapDeclaration : allDeclarations -> Maybe declaration
    }
    -> Rule header declaration region info
    -> Rule allHeaders allDeclarations region info
lift { wrapHeader, unwrapHeader, wrapDeclaration, unwrapDeclaration } rule =
    { name = rule.name
    , collectHeader = \header -> wrapHeader (rule.collectHeader header)
    , collectDeclaration = \moduleName declaration -> wrapDeclaration (rule.collectDeclaration moduleName declaration)
    , check =
        \all ->
            List.filterMap
                (\( name, collected ) ->
                    unwrapHeader collected.header
                        |> Maybe.map
                            (\header ->
                                ( name
                                , { header = header
                                  , declarations =
                                        List.filterMap
                                            (\( declaration, found ) ->
                                                Maybe.map (Tuple.pair declaration) (unwrapDeclaration found)
                                            )
                                            collected.declarations
                                  }
                                )
                            )
                )
                all
                |> rule.check
    }


{-| `lift` for how a rule collects from the tests.
-}
liftTests :
    { a | wrapHeader : header -> allHeaders, wrapDeclaration : declaration -> allDeclarations }
    -> TestsCollector header declaration
    -> TestsCollector allHeaders allDeclarations
liftTests { wrapHeader, wrapDeclaration } tests =
    { collectHeader = \header -> wrapHeader (tests.collectHeader header)
    , collectDeclaration = \moduleName declaration -> wrapDeclaration (tests.collectDeclaration moduleName declaration)
    }


{-| The rule, without its errors.
-}
quiet : AnyRule header declaration -> AnyRule header declaration
quiet rule =
    case rule of
        ParsedRule one ->
            ParsedRule { one | check = \_ -> [] }

        CheckedRule one ->
            CheckedRule { one | check = \_ -> [] }

        CheckedRuleAndTests one tests ->
            CheckedRuleAndTests { one | check = \_ -> [] } tests
