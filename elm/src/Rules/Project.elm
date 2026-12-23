module Rules.Project exposing (Checked, Project, Report, RuleIn, add, addChecked, addCollected, checked, collect, empty, fix, reports)

{-| Runs the code rules (Rules.Rule) over a project's modules, and applies their fixes.

`add` each module after the ones it imports. What the rules collected from it is kept, but
not its tree, so a project takes little memory, and a module that didn't change isn't looked
at again. `reports` gives every error. `fix` then applies fixes in a round: every fix it takes
is made from the same tree, at most one for each declaration, and the module is printed,
parsed and checked once at the end. `add` the texts it gives, and call it again until there is
nothing left to fix.

-}

import Compiler.IR.Canonical.Interface
import Dict exposing (Dict)
import Formatter
import Rules.Ast
import Rules.Check
import Rules.Rule
import Rules.ToSource
import Set exposing (Set)


type Project collected
    = Project
        { rules : List (RuleIn collected)

        -- Those of the packages and of the modules added.
        , interfaces : Rules.Check.Interfaces
        , modules : Dict String (Module collected)
        }


{-| A rule, and whether it reports errors in a module.
-}
type alias RuleIn collected =
    { rule : Rules.Rule.AnyRule collected, reportsIn : String -> Bool }


type alias Module collected =
    { text : String

    -- What each rule collected, in the rules' order. `Nothing` for a rule that needs types in
    -- a module that has errors.
    , collected : List (Maybe collected)
    }


type alias Report =
    { rule : String, moduleName : String, error : Rules.Rule.Error, fixable : Bool }


empty : List (RuleIn collected) -> Rules.Check.Interfaces -> Project collected
empty rules interfaces =
    Project { rules = rules, interfaces = interfaces, modules = Dict.empty }


{-| Adds a module, or its new text (in one piece: Formatter.flat). It gives the problems the
type checker finds, and whether what the module gives others changed, so that the modules that
import it need adding again.
-}
add : String -> Project collected -> { project : Project collected, problems : List Rules.Check.Problem, interfaceChanged : Bool }
add text (Project project) =
    case Rules.Check.check project.interfaces text of
        Ok ( tree, interface ) ->
            { project =
                Project
                    { project
                        | interfaces = Dict.insert tree.name interface project.interfaces
                        , modules =
                            Dict.insert tree.name
                                { text = text, collected = collect project.rules tree }
                                project.modules
                    }
            , problems = []
            , interfaceChanged = Dict.get tree.name project.interfaces /= Just interface
            }

        Err problems ->
            { project =
                case Rules.Check.parse text of
                    Ok tree ->
                        Project
                            { project
                                | modules =
                                    Dict.insert tree.name
                                        { text = text
                                        , collected =
                                            List.map
                                                (\{ rule } ->
                                                    case rule of
                                                        Rules.Rule.ParsedRule parsedRule ->
                                                            Just (parsedRule.collect tree)

                                                        Rules.Rule.CheckedRule _ ->
                                                            Nothing
                                                )
                                                project.rules
                                        }
                                        project.modules
                            }

                    Err _ ->
                        Project project
            , problems = problems
            , interfaceChanged = False
            }


{-| What each rule collects from a module, in the rules' order.
-}
collect : List (RuleIn collected) -> Rules.Ast.CheckedModule -> List (Maybe collected)
collect rules tree =
    List.map
        (\{ rule } ->
            case rule of
                Rules.Rule.ParsedRule parsedRule ->
                    Just (parsedRule.collect (withoutTypes tree))

                Rules.Rule.CheckedRule checkedRule ->
                    Just (checkedRule.collect tree)
        )
        rules


{-| Adds a module by what `collect` gave for it before. Its errors are found, but it can't be
fixed until its text is added.
-}
addCollected : String -> List (Maybe collected) -> Project collected -> Project collected
addCollected name collected (Project project) =
    Project { project | modules = Dict.insert name { text = "", collected = collected } project.modules }


{-| Adds a module, by its text and what `checked` gave for that text before.
-}
addChecked : String -> String -> Checked collected -> Project collected -> Project collected
addChecked name text found (Project project) =
    Project
        { project
            | interfaces = Dict.insert name found.interface project.interfaces
            , modules = Dict.insert name { text = text, collected = found.collected } project.modules
        }


{-| What was found in a module that was added: enough to add it again without a check.
-}
type alias Checked collected =
    { interface : Compiler.IR.Canonical.Interface.Interface, collected : List (Maybe collected) }


checked : String -> Project collected -> Maybe (Checked collected)
checked name (Project project) =
    Maybe.map2 (\interface module_ -> { interface = interface, collected = module_.collected })
        (Dict.get name project.interfaces)
        (Dict.get name project.modules)


withoutTypes : Rules.Ast.CheckedModule -> Rules.Ast.ParsedModule
withoutTypes =
    Rules.Ast.mapModule
        { region = identity, info = \_ -> (), reference = \_ _ reference -> reference, expr = \_ -> Nothing }


{-| What a rule found, with its fix ready to apply to a module that is checked again.
-}
type alias Finding =
    { report : Report, fix : Maybe (Rules.Ast.CheckedModule -> Fixed) }


type Fixed
    = FixedModule Rules.Ast.NewModule
      -- The declaration's name, and its new code.
    | FixedDeclaration String Rules.Ast.NewDeclaration
      -- There is no declaration with that name.
    | NothingToFix


findings : Project collected -> List Finding
findings (Project project) =
    List.indexedMap
        (\index { rule, reportsIn } ->
            let
                all : List ( String, collected )
                all =
                    Dict.toList project.modules
                        |> List.filterMap
                            (\( name, module_ ) ->
                                List.drop index module_.collected
                                    |> List.head
                                    |> Maybe.andThen identity
                                    |> Maybe.map (Tuple.pair name)
                            )
            in
            (case rule of
                Rules.Rule.ParsedRule { name, check } ->
                    List.map (toFinding name withoutTypes) (check all)

                Rules.Rule.CheckedRule { name, check } ->
                    List.map (toFinding name identity) (check all)
            )
                |> List.filter (\{ report } -> reportsIn report.moduleName)
        )
        project.rules
        |> List.concat


toFinding :
    String
    -> (Rules.Ast.CheckedModule -> Rules.Ast.Module region info)
    -> Rules.Rule.Found region info
    -> Finding
toFinding rule treeFor found =
    { report = { rule = rule, moduleName = found.moduleName, error = found.error, fixable = found.fix /= Nothing }
    , fix =
        Maybe.map
            (\oneFix tree ->
                case oneFix of
                    Rules.Rule.FixModule change ->
                        FixedModule (change (treeFor tree))

                    Rules.Rule.FixDeclaration name change ->
                        case
                            List.filter (\declaration -> Rules.Ast.declarationName declaration == name) (treeFor tree).declarations
                        of
                            declaration :: _ ->
                                FixedDeclaration name (change declaration)

                            [] ->
                                NothingToFix
            )
            found.fix
    }


{-| The errors, by module and then by where they are.
-}
reports : Project collected -> List Report
reports project =
    findings project
        |> List.map .report
        |> List.sortBy
            (\report -> ( report.moduleName, ( report.error.region.start.row, report.error.region.start.column ), report.rule ))


{-| A round of fixes: the new text of each module that has any, or why its fixes can't be used,
as when they make code with a type error. Only modules in `only` are fixed, all of them
if it is `Nothing`.
-}
fix : Maybe (Set String) -> Project collected -> List ( String, Result (List Rules.Check.Problem) String )
fix only ((Project project) as whole) =
    List.foldl
        (\finding soFar ->
            case finding.fix of
                Just oneFix ->
                    if Maybe.withDefault True (Maybe.map (Set.member finding.report.moduleName) only) then
                        Dict.update finding.report.moduleName
                            (\fixes -> Just (oneFix :: Maybe.withDefault [] fixes))
                            soFar

                    else
                        soFar

                Nothing ->
                    soFar
        )
        Dict.empty
        (findings whole)
        |> Dict.toList
        |> List.filterMap
            (\( name, fixes ) ->
                Dict.get name project.modules
                    |> Maybe.map (\module_ -> ( name, fixModule project.interfaces module_.text (List.reverse fixes) ))
            )


fixModule :
    Rules.Check.Interfaces
    -> String
    -> List (Rules.Ast.CheckedModule -> Fixed)
    -> Result (List Rules.Check.Problem) String
fixModule interfaces text fixes =
    Rules.Check.check interfaces text
        |> Result.andThen
            (\( tree, _ ) ->
                let
                    fixed : String
                    fixed =
                        applyFixes tree (List.map (\oneFix -> oneFix tree) fixes)
                            |> Rules.ToSource.print
                            |> Formatter.flat
                in
                Rules.Check.check interfaces fixed |> Result.map (\_ -> fixed)
            )


{-| A fix of the whole module is applied alone, and otherwise the first of each declaration. The
others are for the next round.
-}
applyFixes : Rules.Ast.CheckedModule -> List Fixed -> Rules.Ast.NewModule
applyFixes tree fixes =
    let
        wholeModule : List Rules.Ast.NewModule
        wholeModule =
            List.filterMap
                (\oneFix ->
                    case oneFix of
                        FixedModule module_ ->
                            Just module_

                        FixedDeclaration _ _ ->
                            Nothing

                        NothingToFix ->
                            Nothing
                )
                fixes

        byDeclaration : Dict String Rules.Ast.NewDeclaration
        byDeclaration =
            List.foldr
                (\oneFix soFar ->
                    case oneFix of
                        FixedDeclaration name declaration ->
                            Dict.insert name declaration soFar

                        FixedModule _ ->
                            soFar

                        NothingToFix ->
                            soFar
                )
                Dict.empty
                fixes

        unchanged : Rules.Ast.NewModule
        unchanged =
            Rules.Ast.uncheckModule tree
    in
    case wholeModule of
        first :: _ ->
            first

        [] ->
            { unchanged
                | declarations =
                    List.map
                        (\declaration ->
                            Dict.get (Rules.Ast.declarationName declaration) byDeclaration
                                |> Maybe.withDefault declaration
                        )
                        unchanged.declarations
            }
