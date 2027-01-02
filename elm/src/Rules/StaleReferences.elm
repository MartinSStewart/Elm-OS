module Rules.StaleReferences exposing (rule)

{-| Reports the use of an older version of a value with numbered names:

    update model =
        let
            model2 =
                doStuff model

            model3 =
                doMoreStuff model
        in
        model3

`doMoreStuff` is given `model` where `model2` was likely meant. Also reports versions that are
defined out of order.

-}

import Dict exposing (Dict)
import Rules.Ast
import Rules.Local


rule : Rules.Local.LocalRule info
rule =
    { name = "StaleReferences", find = \_ declaration -> find declaration, fix = Nothing }


{-| The latest version in scope of each name, without its number.
-}
type alias Scope =
    Dict String Int


find : Rules.Ast.Declaration Rules.Ast.Region info -> List Rules.Local.Problem
find declaration =
    case declaration of
        Rules.Ast.ValueDeclaration { definition } ->
            inExpr (addPatterns definition.arguments Dict.empty) definition.body

        Rules.Ast.CustomTypeDeclaration _ ->
            []

        Rules.Ast.AliasDeclaration _ ->
            []

        Rules.Ast.PortDeclaration _ ->
            []

        Rules.Ast.UnparsedDeclaration _ ->
            []


{-| SkipHaltCheck: it goes into the parts of an expression (Rules.Ast.children).
-}
inExpr : Scope -> Rules.Ast.Expr Rules.Ast.Region info -> List Rules.Local.Problem
inExpr scope ((Rules.Ast.Expr data) as whole) =
    case data.node of
        Rules.Ast.Name { qualifier, name } ->
            if qualifier == "" then
                staleReference scope data.region name

            else
                []

        Rules.Ast.Lambda _ arguments body ->
            inExpr (addPatterns arguments scope) body

        Rules.Ast.Case _ subject branches ->
            inExpr scope subject
                ++ List.concatMap (\branch -> inExpr (addPatterns [ branch.pattern ] scope) branch.body) branches

        Rules.Ast.Let definitions body ->
            let
                ( inBody, problems ) =
                    List.foldl inLet ( scope, [] ) definitions
            in
            problems ++ inExpr inBody body

        _ ->
            List.concatMap (inExpr scope) (Rules.Ast.children whole)


{-| Each definition is held to the ones above it.
-}
inLet :
    Rules.Ast.LetDefinition Rules.Ast.Region info
    -> ( Scope, List Rules.Local.Problem )
    -> ( Scope, List Rules.Local.Problem )
inLet letDefinition ( scope, problems ) =
    case letDefinition of
        Rules.Ast.LetDefinition { definition } ->
            ( addName definition.name scope
            , problems
                ++ outOfOrder scope definition
                -- Not with its arguments: a small function of `x1` and `x2` is clear enough.
                ++ inExpr scope definition.body
            )

        Rules.Ast.LetDestructuring { pattern, body } ->
            ( addPatterns [ pattern ] scope
            , problems
                ++ List.concatMap (outOfOrder scope) (Rules.Ast.patternBinds pattern)
                ++ inExpr scope body
            )

        Rules.Ast.UnparsedLet _ ->
            ( scope, problems )


addPatterns : List (Rules.Ast.Pattern region info) -> Scope -> Scope
addPatterns patterns scope =
    List.foldl addName scope (List.concatMap Rules.Ast.patternNames patterns)


addName : String -> Scope -> Scope
addName name scope =
    let
        versioned : { name : String, version : Int }
        versioned =
            toVersioned name
    in
    Dict.insert
        versioned.name
        (max versioned.version (Dict.get versioned.name scope |> Maybe.withDefault versioned.version))
        scope


outOfOrder : Scope -> { a | name : String, region : Rules.Ast.Region } -> List Rules.Local.Problem
outOfOrder scope { name, region } =
    case laterVersion scope name of
        Just later ->
            [ { region = region
              , message = "`" ++ name ++ "` is defined after `" ++ later ++ "`"
              , details = [ "Put the versions of a value in order, so that they read from top to bottom." ]
              , fixable = False
              }
            ]

        Nothing ->
            []


staleReference : Scope -> Rules.Ast.Region -> String -> List Rules.Local.Problem
staleReference scope region name =
    case laterVersion scope name of
        Just later ->
            [ { region = region
              , message = "`" ++ name ++ "` is an older version of `" ++ later ++ "`"
              , details =
                    [ "It is easy to use the wrong one by accident. Use the latest version."
                    , "If the older one is meant, give them names that say how they differ (`oldModel`, `newModel`), without numbers."
                    ]
              , fixable = False
              }
            ]

        Nothing ->
            []


{-| The latest version in scope, if it is later than this name's.
-}
laterVersion : Scope -> String -> Maybe String
laterVersion scope name =
    let
        versioned : { name : String, version : Int }
        versioned =
            toVersioned name
    in
    case Dict.get versioned.name scope of
        Just latest ->
            if latest > versioned.version then
                Just (versioned.name ++ String.fromInt latest)

            else
                Nothing

        Nothing ->
            Nothing


{-| `model2` is version 2 of `model`, and `model` version 0.
-}
toVersioned : String -> { name : String, version : Int }
toVersioned name =
    let
        digits : String
        digits =
            String.foldr
                (\char ( soFar, ended ) ->
                    if ended || not (Char.isDigit char) then
                        ( soFar, True )

                    else
                        ( String.cons char soFar, False )
                )
                ( "", False )
                name
                |> Tuple.first
    in
    case String.toInt digits of
        Just version ->
            { name = String.dropRight (String.length digits) name, version = version }

        Nothing ->
            { name = name, version = 0 }
