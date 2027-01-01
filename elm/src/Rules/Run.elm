module Rules.Run exposing (Collected, Found, Job, collect, run)

{-| The code rules, as the Code app's worker processes run them (TypeCheck.Run, Workers.elm).

What the rules collected from each module is kept by the type check (TypeCheck.elm), beside the module's interface. A job is given those of every module the rules need to know
about, so finding the errors takes no module's text but that of one to fix.

-}

import Dict
import Rules.Ast
import Rules.Check
import Rules.Config
import Rules.Project
import Set


{-| What the rules collected from a module. It is saved in the Model, so it can't hold functions,
and a change to its type needs a migration.
-}
type alias Collected =
    Rules.Project.Collected Rules.Config.FromHeader Rules.Config.FromDeclaration


{-| `modules`: what `collect` gave for each module. The errors wanted are those in all of them
that stop a build, or only those in the module `shown`, which is fixed too if it can be: its name, its text (in
one piece) and the interfaces its check needs.
-}
type alias Job =
    { modules : List ( String, Collected )
    , shown : Maybe { module_ : String, text : String, interfaces : Rules.Check.Interfaces }
    }


{-| The errors, each with its module and the rule's name, and the module shown's text with
everything fixed that can be, if anything can.
-}
type alias Found =
    { errors : List { module_ : String, rule : String, region : Rules.Ast.Region, message : String }
    , fixed : Maybe String
    }


type alias Project =
    Rules.Project.Project Rules.Config.FromHeader Rules.Config.FromDeclaration


collect : Rules.Ast.CheckedModule -> Collected
collect tree =
    Rules.Project.collect Rules.Config.inCodeApp tree


run : Job -> Found
run job =
    let
        project : Project
        project =
            List.foldl
                (\( name, collected ) acc -> Rules.Project.addCollected name collected acc)
                (Rules.Project.empty
                    (if job.shown == Nothing then
                        Rules.Config.inBuild

                     else
                        Rules.Config.inCodeApp
                    )
                    (Maybe.map .interfaces job.shown |> Maybe.withDefault Dict.empty)
                )
                job.modules

        reports : List Rules.Project.Report
        reports =
            case job.shown of
                Just { module_ } ->
                    List.filter (\report -> report.moduleName == module_) (Rules.Project.reports project)

                Nothing ->
                    Rules.Project.reports project
    in
    { errors =
        List.map
            (\report ->
                { module_ = report.moduleName
                , rule = report.rule
                , region = report.error.region
                , message = String.join "\n\n" (report.error.message :: report.error.details)
                }
            )
            reports
    , fixed =
        case job.shown of
            Just { module_, text } ->
                if List.any .fixable reports then
                    fixAll maxRounds module_ text (Rules.Project.add text project).project

                else
                    Nothing

            Nothing ->
                Nothing
    }


maxRounds : Int
maxRounds =
    10


{-| Rounds of fixes, until there are no more or they can't be used.
-}
fixAll : Int -> String -> String -> Project -> Maybe String
fixAll rounds module_ text project =
    if rounds <= 0 then
        Nothing

    else
        case Rules.Project.fix (Just (Set.singleton module_)) project of
            [ ( _, Ok fixed ) ] ->
                if fixed == text then
                    Nothing

                else
                    Just
                        (fixAll (rounds - 1) module_ fixed (Rules.Project.add fixed project).project
                            |> Maybe.withDefault fixed
                        )

            _ ->
                Nothing
