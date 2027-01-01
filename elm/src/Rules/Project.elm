module Rules.Project exposing (Checked, Collected, Project, Report, RuleIn, add, addChecked, addCollected, addTest, checked, checkedAgain, collect, empty, fix, reports)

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


type Project header declaration
    = Project
        { rules : List (RuleIn header declaration)

        -- Those of the packages and of the modules added.
        , interfaces : Rules.Check.Interfaces
        , modules : Dict String (Module header declaration)
        }


{-| A rule, and whether it reports errors in a module.
-}
type alias RuleIn header declaration =
    { rule : Rules.Rule.AnyRule header declaration, reportsIn : String -> Bool }


type alias Module header declaration =
    { text : String, collected : Collected header declaration }


{-| What each rule collected from a module's header and from each declaration, in the rules'
order: `Nothing` for a rule that needs types in a module that has errors. `moved` is how many lines
further down a declaration is now than when it was looked at.
-}
type alias Collected header declaration =
    { header : List (Maybe header)
    , declarations : List { name : String, moved : Int, found : List (Maybe declaration) }
    }


type alias Report =
    { rule : String, moduleName : String, declaration : Maybe String, error : Rules.Rule.Error, fixable : Bool }


empty : List (RuleIn header declaration) -> Rules.Check.Interfaces -> Project header declaration
empty rules interfaces =
    Project { rules = rules, interfaces = interfaces, modules = Dict.empty }


{-| Adds a module, or its new text (in one piece: Formatter.flat). It gives the problems the
type checker finds, and whether what the module gives others changed, so that the modules that
import it need adding again.
-}
add :
    String
    -> Project header declaration
    -> { project : Project header declaration, problems : List Rules.Check.Problem, interfaceChanged : Bool }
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
                                        { text = text, collected = collectParsed { isTest = False } project.rules tree }
                                        project.modules
                            }

                    Err _ ->
                        Project project
            , problems = problems
            , interfaceChanged = False
            }


collect : List (RuleIn header declaration) -> Rules.Ast.CheckedModule -> Collected header declaration
collect rules tree =
    let
        header : Rules.Ast.Header Rules.Ast.Region
        header =
            Rules.Ast.header tree
    in
    { header =
        List.map
            (\{ rule } ->
                case rule of
                    Rules.Rule.ParsedRule { collectHeader } ->
                        Just (collectHeader header)

                    Rules.Rule.CheckedRule { collectHeader } ->
                        Just (collectHeader header)

                    Rules.Rule.CheckedRuleAndTests { collectHeader } _ ->
                        Just (collectHeader header)
            )
            rules
    , declarations =
        collectDeclarations rules
            tree
            (\declaration ->
                let
                    parsed : Rules.Ast.Declaration Rules.Ast.Region ()
                    parsed =
                        Rules.Ast.mapDeclaration untype declaration
                in
                \rule ->
                    case rule of
                        Rules.Rule.ParsedRule { collectDeclaration } ->
                            Just (collectDeclaration tree.name parsed)

                        Rules.Rule.CheckedRule { collectDeclaration } ->
                            Just (collectDeclaration tree.name declaration)

                        Rules.Rule.CheckedRuleAndTests { collectDeclaration } _ ->
                            Just (collectDeclaration tree.name declaration)
            )
    }


{-| `collect` for a module that parses but has errors, or that is a test.
-}
collectParsed :
    { isTest : Bool }
    -> List (RuleIn header declaration)
    -> Rules.Ast.ParsedModule
    -> Collected header declaration
collectParsed { isTest } rules tree =
    let
        header : Rules.Ast.Header Rules.Ast.Region
        header =
            Rules.Ast.header tree
    in
    { header =
        List.map
            (\{ rule } ->
                case rule of
                    Rules.Rule.ParsedRule { collectHeader } ->
                        Just (collectHeader header)

                    Rules.Rule.CheckedRule _ ->
                        Nothing

                    Rules.Rule.CheckedRuleAndTests _ { collectHeader } ->
                        if isTest then
                            Just (collectHeader header)

                        else
                            Nothing
            )
            rules
    , declarations =
        collectDeclarations rules
            tree
            (\declaration rule ->
                case rule of
                    Rules.Rule.ParsedRule { collectDeclaration } ->
                        Just (collectDeclaration tree.name declaration)

                    Rules.Rule.CheckedRule _ ->
                        Nothing

                    Rules.Rule.CheckedRuleAndTests _ { collectDeclaration } ->
                        if isTest then
                            Just (collectDeclaration tree.name declaration)

                        else
                            Nothing
            )
    }


collectDeclarations :
    List (RuleIn header declaration)
    -> Rules.Ast.Module region info
    -> (Rules.Ast.Declaration region info -> Rules.Rule.AnyRule header declaration -> Maybe declaration)
    -> List { name : String, moved : Int, found : List (Maybe declaration) }
collectDeclarations rules tree ask =
    List.map
        (\declaration ->
            let
                askRule : Rules.Rule.AnyRule header declaration -> Maybe declaration
                askRule =
                    ask declaration
            in
            { name = Rules.Ast.declarationName declaration
            , moved = 0
            , found = List.map (\{ rule } -> askRule rule) rules
            }
        )
        tree.declarations


{-| Adds a test (a module of elm/tests), or its new text. The tests are only parsed: the test
package's types aren't known here, and nor are the functions the build writes that some of
them call. A test that doesn't parse isn't looked at: compiling the tests says why.
-}
addTest : String -> Project header declaration -> Project header declaration
addTest text (Project project) =
    case Rules.Check.parse text of
        Ok tree ->
            Project
                { project
                    | modules =
                        Dict.insert tree.name
                            { text = text, collected = collectParsed { isTest = True } project.rules tree }
                            project.modules
                }

        Err _ ->
            Project project


{-| What was collected from a module, after some of its declarations changed: `changed` is from its
header and those declarations. `moved` is how many lines down each of the declarations it still has
moved.
-}
checkedAgain :
    Dict String Int
    -> Collected header declaration
    -> Collected header declaration
    -> Collected header declaration
checkedAgain moved changed before =
    let
        changedNames : Set String
        changedNames =
            List.map .name changed.declarations |> Set.fromList
    in
    { header = changed.header
    , declarations =
        List.filterMap
            (\declaration ->
                if Set.member declaration.name changedNames then
                    Nothing

                else
                    Dict.get declaration.name moved
                        |> Maybe.map (\lines -> { declaration | moved = declaration.moved + lines })
            )
            before.declarations
            ++ changed.declarations
    }


{-| Adds a module by what `collect` gave for it before. Its errors are found, but it can't be
fixed until its text is added.
-}
addCollected : String -> Collected header declaration -> Project header declaration -> Project header declaration
addCollected name collected (Project project) =
    Project { project | modules = Dict.insert name { text = "", collected = collected } project.modules }


{-| Adds a module, by its text and what `checked` gave for that text before.
-}
addChecked : String -> String -> Checked header declaration -> Project header declaration -> Project header declaration
addChecked name text found (Project project) =
    Project
        { project
            | interfaces = Dict.insert name found.interface project.interfaces
            , modules = Dict.insert name { text = text, collected = found.collected } project.modules
        }


{-| What was found in a module that was added: enough to add it again without a check.
-}
type alias Checked header declaration =
    { interface : Compiler.IR.Canonical.Interface.Interface, collected : Collected header declaration }


checked : String -> Project header declaration -> Maybe (Checked header declaration)
checked name (Project project) =
    Maybe.map2 (\interface module_ -> { interface = interface, collected = module_.collected })
        (Dict.get name project.interfaces)
        (Dict.get name project.modules)


withoutTypes : Rules.Ast.CheckedModule -> Rules.Ast.ParsedModule
withoutTypes =
    Rules.Ast.mapModule untype


untype : Rules.Ast.Mapper Rules.Ast.Region Rules.Ast.Typed Rules.Ast.Region ()
untype =
    { region = identity, info = \_ _ -> (), reference = \_ _ reference -> reference, expr = \_ -> Nothing }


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


findings : Project header declaration -> List Finding
findings (Project project) =
    List.indexedMap
        (\index { rule, reportsIn } ->
            let
                all : List ( String, Rules.Rule.Collected header declaration )
                all =
                    Dict.toList project.modules
                        |> List.filterMap
                            (\( name, { collected } ) ->
                                foundBy index collected.header
                                    |> Maybe.map
                                        (\header ->
                                            ( name
                                            , { header = header
                                              , declarations =
                                                    List.filterMap
                                                        (\declaration ->
                                                            Maybe.map
                                                                (Tuple.pair declaration.name)
                                                                (foundBy index declaration.found)
                                                        )
                                                        collected.declarations
                                              }
                                            )
                                        )
                            )
            in
            (case rule of
                Rules.Rule.ParsedRule { name, check } ->
                    List.map (toFinding name withoutTypes) (check all)

                Rules.Rule.CheckedRule { name, check } ->
                    List.map (toFinding name identity) (check all)

                Rules.Rule.CheckedRuleAndTests { name, check } _ ->
                    List.map (toFinding name identity) (check all)
            )
                |> List.filter (\{ report } -> reportsIn report.moduleName)
        )
        project.rules
        |> List.concat


{-| What the rule at `index` collected.
-}
foundBy : Int -> List (Maybe found) -> Maybe found
foundBy index found =
    List.drop index found |> List.head |> Maybe.andThen identity


{-| How many lines down a declaration moved since it was looked at.
-}
movedBy : Project header declaration -> String -> String -> Int
movedBy (Project project) moduleName name =
    Dict.get moduleName project.modules
        |> Maybe.andThen
            (\{ collected } ->
                List.filter (\declaration -> declaration.name == name) collected.declarations |> List.head
            )
        |> Maybe.map .moved
        |> Maybe.withDefault 0


toFinding :
    String
    -> (Rules.Ast.CheckedModule -> Rules.Ast.Module region info)
    -> Rules.Rule.Found region info
    -> Finding
toFinding rule treeFor found =
    { report =
        { rule = rule
        , moduleName = found.moduleName
        , declaration = found.declaration
        , error = found.error
        , fixable = found.fix /= Nothing
        }
    , fix =
        Maybe.map
            (\oneFix tree ->
                case oneFix of
                    Rules.Rule.FixModule change ->
                        FixedModule (change (treeFor tree))

                    Rules.Rule.FixDeclaration name change ->
                        case
                            List.filter
                                (\declaration -> Rules.Ast.declarationName declaration == name)
                                (treeFor tree).declarations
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
reports : Project header declaration -> List Report
reports project =
    findings project
        |> List.map (\{ report } -> movedReport project report)
        |> List.sortBy
            (\report ->
                ( report.moduleName, ( report.error.region.start.row, report.error.region.start.column ), report.rule )
            )


{-| Where the error is now, if its declaration moved.
-}
movedReport : Project header declaration -> Report -> Report
movedReport project report =
    case report.declaration of
        Just name ->
            let
                lines : Int
                lines =
                    movedBy project report.moduleName name

                { error } =
                    report

                down : { row : Int, column : Int } -> { row : Int, column : Int }
                down position =
                    { position | row = position.row + lines }
            in
            { report | error = { error | region = { start = down error.region.start, end = down error.region.end } } }

        Nothing ->
            report


{-| A round of fixes: the new text of each module that has any, or why its fixes can't be used,
as when they make code with a type error. Only modules in `only` are fixed, all of them
if it is `Nothing`.
-}
fix : Maybe (Set String) -> Project header declaration -> List ( String, Result (List Rules.Check.Problem) String )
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
                            |> Formatter.shortLines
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
