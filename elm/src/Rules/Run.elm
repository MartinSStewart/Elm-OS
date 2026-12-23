module Rules.Run exposing (Found, Job, checkedAgain, collect, run)

{-| The code rules, as the Code app's worker processes run them (TypeCheck.Run, Workers.elm).

What the rules collected from each module is kept as Bytes by the type check (TypeCheck.elm),
beside the module's interface. A job is given those of every module the rules need to know
about, so finding the errors takes no module's text but that of one to fix.

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Rules.Ast
import Rules.Check
import Rules.Codecs
import Rules.Config
import Rules.Project
import Set
import Wire


{-| `modules`: what `collect` gave for each module. The errors wanted are those in all of them,
or only those in the module `shown`, which is fixed too if it can be: its name, its text (in
one piece) and the interfaces its check needs.
-}
type alias Job =
    { modules : List ( String, Bytes )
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
    Rules.Project.Project Rules.Config.FromImports Rules.Config.FromDeclaration


collect : Rules.Ast.CheckedModule -> Bytes
collect tree =
    Rules.Project.collect Rules.Config.rules tree |> Rules.Codecs.encodeCollected |> Wire.toBytes


{-| `Rules.Project.checkedAgain`, of what `collect` gave: `Nothing` if either isn't that.
-}
checkedAgain : Dict String Int -> Bytes -> Bytes -> Maybe Bytes
checkedAgain moved changed before =
    Maybe.map2 (\new old -> Rules.Project.checkedAgain moved new old |> Rules.Codecs.encodeCollected |> Wire.toBytes)
        (Wire.fromBytes Rules.Codecs.decodeCollected changed)
        (Wire.fromBytes Rules.Codecs.decodeCollected before)


run : Job -> Found
run job =
    let
        project : Project
        project =
            List.foldl
                (\( name, collected ) acc ->
                    case Wire.fromBytes Rules.Codecs.decodeCollected collected of
                        Just found ->
                            Rules.Project.addCollected name found acc

                        Nothing ->
                            acc
                )
                (Rules.Project.empty Rules.Config.rules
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
    if rounds == 0 then
        Nothing

    else
        case Rules.Project.fix (Just (Set.singleton module_)) project of
            [ ( _, Ok fixed ) ] ->
                if fixed == text then
                    Nothing

                else
                    Just (fixAll (rounds - 1) module_ fixed (Rules.Project.add fixed project).project |> Maybe.withDefault fixed)

            _ ->
                Nothing
