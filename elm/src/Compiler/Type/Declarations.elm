module Compiler.Type.Declarations exposing (check, only)

{-| Checks a module's top-level values one at a time, which eco doesn't: it solves a module as
one constraint. A value's annotation says all that the others need to know about it, so each
that has one can be checked alone, and those without are checked with the ones they are
recursive with, after those they use.

This finds the errors in a few values of a big module much sooner, and solving a value again
without sharing type aliases (Solve.run), for all its errors, takes far less than the whole
module would.

@docs check, only

-}

import Compiler.Core.Annotation as A
import Compiler.Core.Name exposing (Name)
import Compiler.IR.Canonical as Can
import Compiler.Type.Constrain.Typed.Expression as Expr
import Compiler.Type.Constrain.Typed.NodeIds as NodeIds
import Compiler.Type.Error as Error
import Compiler.Type.Solve as Solve
import Compiler.Type.State.IO as IO
import Compiler.Type.Type as Type
import Data.NonEmptyList as NE
import Dict exposing (Dict)
import Set exposing (Set)


type alias Annotations =
    Dict Name (Can.Annotation Name)


{-| Checks the values for which `wanted` says so, and all those without an annotation, and
returns their errors, or the type of each value without an annotation. A value with an error and
no annotation is taken to have any type.
-}
check : (Name -> Bool) -> Can.Module -> Result (NE.Nonempty Error.Error) Annotations
check wanted (Can.Module module_) =
    let
        groups : List (List Can.Def)
        groups =
            groupsOf module_.decls []

        annotated : Annotations
        annotated =
            List.foldl addAnnotation (portAnnotations module_.effects) (List.concat groups)

        checkGroup : List Can.Def -> ( List Error.Error, Annotations ) -> ( List Error.Error, Annotations )
        checkGroup defs ( errors, inferred ) =
            if List.any (\def -> not (isAnnotated def) || wanted (nameOf def)) defs then
                case
                    solve
                        (List.foldl (\def acc -> Dict.remove (nameOf def) acc) (Dict.union annotated inferred) defs)
                        defs
                of
                    Ok found ->
                        ( errors
                        , if List.any isAnnotated defs then
                            inferred

                          else
                            Dict.union found inferred
                        )

                    Err ((NE.Nonempty _ _) as newErrors) ->
                        ( NE.toList newErrors ++ errors
                        , List.foldl
                            (\def -> Dict.insert (nameOf def) anything)
                            inferred
                            (List.filter (\def -> not (isAnnotated def)) defs)
                        )

            else
                ( errors, inferred )
    in
    case List.foldl checkGroup ( [], Dict.empty ) groups of
        ( [], inferred ) ->
            Ok inferred

        ( first :: rest, _ ) ->
            Err (NE.Nonempty first rest)


{-| The module with only the values `names`, and what its constraint has to go through (`others`)
for them to use the others by their annotations.
-}
only : Set Name -> Can.Module -> { module_ : Can.Module, others : Type.Constraint -> Type.Constraint }
only names (Can.Module module_) =
    { module_ = Can.Module { module_ | decls = onlyDecls names module_.decls }
    , others =
        groupsOf module_.decls []
            |> List.concat
            |> List.filter (\def -> not (Set.member (nameOf def) names))
            |> List.foldl addAnnotation Dict.empty
            |> foreign
    }


onlyDecls : Set Name -> Can.Decls -> Can.Decls
onlyDecls names decls =
    case decls of
        Can.Declare def rest ->
            if Set.member (nameOf def) names then
                Can.Declare def (onlyDecls names rest)

            else
                onlyDecls names rest

        Can.DeclareRec def defs rest ->
            case List.filter (\one -> Set.member (nameOf one) names) (def :: defs) of
                first :: others ->
                    Can.DeclareRec first others (onlyDecls names rest)

                [] ->
                    onlyDecls names rest

        Can.SaveTheEnvironment ->
            Can.SaveTheEnvironment


anything : Can.Annotation Name
anything =
    Can.Forall (Dict.singleton "a" ()) (Can.TVar "a")


{-| The definitions to check together, each after those without an annotation that it uses.
-}
groupsOf : Can.Decls -> List (List Can.Def) -> List (List Can.Def)
groupsOf decls acc =
    case decls of
        Can.Declare def rest ->
            groupsOf rest ([ def ] :: acc)

        Can.DeclareRec def defs rest ->
            let
                ( annotated, others ) =
                    List.partition isAnnotated (def :: defs)
            in
            groupsOf rest
                (List.map List.singleton annotated
                    ++ (if List.isEmpty others then
                            acc

                        else
                            others :: acc
                       )
                )

        Can.SaveTheEnvironment ->
            List.reverse acc


nameOf : Can.Def -> Name
nameOf def =
    case def of
        Can.Def (A.At _ name) _ _ ->
            name

        Can.TypedDef (A.At _ name) _ _ _ _ ->
            name


isAnnotated : Can.Def -> Bool
isAnnotated def =
    case def of
        Can.Def _ _ _ ->
            False

        Can.TypedDef _ _ _ _ _ ->
            True


addAnnotation : Can.Def -> Annotations -> Annotations
addAnnotation def annotations =
    case def of
        Can.Def _ _ _ ->
            annotations

        Can.TypedDef (A.At _ name) freeVars arguments _ result ->
            Dict.insert
                name
                (Can.Forall freeVars (List.foldr (\( _, tipe ) rest -> Can.tLambda tipe rest) result arguments))
                annotations


portAnnotations : Can.Effects -> Annotations
portAnnotations effects =
    case effects of
        Can.Ports ports ->
            Dict.map
                (\_ port_ ->
                    case port_ of
                        Can.Incoming { freeVars, func } ->
                            Can.Forall freeVars func

                        Can.Outgoing { freeVars, func } ->
                            Can.Forall freeVars func
                )
                ports

        Can.NoEffects ->
            Dict.empty

        Can.Manager _ _ _ _ ->
            Dict.empty


solve : Annotations -> List Can.Def -> Result (NE.Nonempty Error.Error) Annotations
solve others defs =
    IO.withNodeIds
        NodeIds.erasedNodeIdState
        (Expr.constrainRecursiveDefsWithIds Dict.empty defs Type.CSaveTheEnvironment)
        |> IO.andThen (\( constraint, _ ) -> Solve.run (foreign others constraint))
        |> IO.unsafePerformIO


{-| Uses of the module's other values take their type from the annotation, as those of another
module's do.
-}
foreign : Annotations -> Type.Constraint -> Type.Constraint
foreign annotations constraint =
    case constraint of
        Type.CLocal region name expected ->
            case Dict.get name annotations of
                Just annotation ->
                    Type.CForeign region name annotation expected

                Nothing ->
                    constraint

        Type.CAnd list ->
            Type.CAnd (List.map (foreign annotations) list)

        Type.CLet rigids flexes header headerCon body ->
            Type.CLet rigids flexes header (foreign annotations headerCon) (foreign annotations body)

        _ ->
            constraint
