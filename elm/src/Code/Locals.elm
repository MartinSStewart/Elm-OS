module Code.Locals exposing (Local, at, locals, within)

{-| The local names in a module, for the Code app's Ctrl+click: the functions and values
defined in a `let`, and the arguments and pattern variables of functions, lambdas and
`case` branches. Each with where it is defined and every place it is used.

This reads the module as eco's parser gives it (Compiler.Parse.Module), keeping track of
which names are in scope where, so a local is never mixed up with a top level definition
or another local spelled the same in another function.

-}

import Compiler.Core.Annotation
import Compiler.IR.Source
import Dict exposing (Dict)


{-| A local name: where it is defined (its name, in the pattern or the `let`) and where it
is used.
-}
type alias Local =
    { name : String
    , definition : Compiler.Core.Annotation.Region
    , uses : List Compiler.Core.Annotation.Region
    }


{-| A local is known by where its definition starts.
-}
type alias Key =
    ( Int, Int )


type alias Env =
    Dict String Key


{-| Every local of the module, in no particular order.
-}
locals : Compiler.IR.Source.Module -> List Local
locals (Compiler.IR.Source.Module data) =
    List.foldl
        (\(Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value value)) found ->
            let
                ( env, withArgs ) =
                    bindAll (List.concatMap (\arg -> binders (Compiler.IR.Source.c1Value arg)) value.args) Dict.empty found
            in
            expr env (Compiler.IR.Source.c1Value value.body) withArgs
        )
        Dict.empty
        data.values
        |> Dict.values
        |> List.map (\local -> { local | uses = List.reverse local.uses })


{-| The local whose definition or one of whose uses is at a place (a row and a column,
both from 1, as eco's regions count them), and whether it was the definition.
-}
at : ( Int, Int ) -> List Local -> Maybe ( Local, Bool )
at place found =
    case List.filter (\local -> within place local.definition) found of
        local :: _ ->
            Just ( local, True )

        [] ->
            List.filter (\local -> List.any (within place) local.uses) found
                |> List.head
                |> Maybe.map (\local -> ( local, False ))


within : ( Int, Int ) -> Compiler.Core.Annotation.Region -> Bool
within ( row, column ) (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startRow startColumn) (Compiler.Core.Annotation.Position endRow endColumn)) =
    (row > startRow || (row == startRow && column >= startColumn))
        && (row < endRow || (row == endRow && column <= endColumn))


keyOf : Compiler.Core.Annotation.Region -> Key
keyOf (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) =
    ( row, column )


bindAll : List ( String, Compiler.Core.Annotation.Region ) -> Env -> Dict Key Local -> ( Env, Dict Key Local )
bindAll names env found =
    List.foldl
        (\( name, region ) ( envSoFar, foundSoFar ) ->
            ( Dict.insert name (keyOf region) envSoFar
            , Dict.insert (keyOf region) { name = name, definition = region, uses = [] } foundSoFar
            )
        )
        ( env, found )
        names


use : Env -> String -> Compiler.Core.Annotation.Region -> Dict Key Local -> Dict Key Local
use env name region found =
    case Dict.get name env of
        Just key ->
            Dict.update key (Maybe.map (\local -> { local | uses = region :: local.uses })) found

        Nothing ->
            found


{-| The names a pattern defines, with where each is written.
-}
binders : Compiler.IR.Source.Pattern -> List ( String, Compiler.Core.Annotation.Region )
binders (Compiler.Core.Annotation.At region pattern) =
    case pattern of
        Compiler.IR.Source.PVar name ->
            [ ( name, region ) ]

        Compiler.IR.Source.PRecord ( _, fields ) ->
            List.map (\( _, Compiler.Core.Annotation.At fieldRegion name ) -> ( name, fieldRegion )) fields

        Compiler.IR.Source.PAlias ( _, inner ) ( _, Compiler.Core.Annotation.At nameRegion name ) ->
            binders inner ++ [ ( name, nameRegion ) ]

        Compiler.IR.Source.PTuple ( _, a ) ( _, b ) rest ->
            List.concatMap binders (a :: b :: List.map Tuple.second rest)

        Compiler.IR.Source.PCtor _ _ args ->
            List.concatMap (\arg -> binders (Compiler.IR.Source.c1Value arg)) args

        Compiler.IR.Source.PCtorQual _ _ _ args ->
            List.concatMap (\arg -> binders (Compiler.IR.Source.c1Value arg)) args

        Compiler.IR.Source.PList ( _, items ) ->
            List.concatMap (\( _, item ) -> binders item) items

        Compiler.IR.Source.PCons ( _, head ) ( _, tail ) ->
            binders head ++ binders tail

        Compiler.IR.Source.PParens ( _, inner ) ->
            binders inner

        Compiler.IR.Source.PAnything _ ->
            []

        Compiler.IR.Source.PBadSyntax _ ->
            []

        Compiler.IR.Source.PUnit _ ->
            []

        Compiler.IR.Source.PChr _ ->
            []

        Compiler.IR.Source.PStr _ _ ->
            []

        Compiler.IR.Source.PInt _ _ ->
            []


expr : Env -> Compiler.IR.Source.Expr -> Dict Key Local -> Dict Key Local
expr env (Compiler.Core.Annotation.At region node) found =
    let
        exprs : List Compiler.IR.Source.Expr -> Dict Key Local -> Dict Key Local
        exprs list soFar =
            List.foldl (expr env) soFar list
    in
    case node of
        Compiler.IR.Source.Var Compiler.IR.Source.LowVar name ->
            use env name region found

        Compiler.IR.Source.Var Compiler.IR.Source.CapVar _ ->
            found

        Compiler.IR.Source.VarQual _ _ _ ->
            found

        Compiler.IR.Source.List items _ ->
            exprs (List.map Tuple.second items) found

        Compiler.IR.Source.Op _ ->
            found

        Compiler.IR.Source.Negate inner ->
            expr env inner found

        Compiler.IR.Source.Binops ( first, _ ) rest final ->
            exprs (first :: List.map Tuple.first rest ++ [ final ]) found

        Compiler.IR.Source.Lambda ( _, patterns ) ( _, body ) ->
            let
                ( inner, withArgs ) =
                    bindAll (List.concatMap (\arg -> binders (Compiler.IR.Source.c1Value arg)) patterns) env found
            in
            expr inner body withArgs

        Compiler.IR.Source.Call function ( _, argument ) arguments ->
            exprs (function :: argument :: List.map Compiler.IR.Source.c1Value arguments) found

        Compiler.IR.Source.If ( _, ( ( _, condition ), ( _, then_ ) ) ) elseIfs ( _, else_ ) ->
            exprs
                (condition
                    :: then_
                    :: List.concatMap (\( _, ( ( _, c ), ( _, t ) ) ) -> [ c, t ]) elseIfs
                    ++ [ else_ ]
                )
                found

        Compiler.IR.Source.Let defs _ body ->
            let
                -- Every definition of the `let` can use the others.
                ( letEnv, withDefs ) =
                    bindAll
                        (List.concatMap
                            (\( _, Compiler.Core.Annotation.At _ def ) ->
                                case def of
                                    Compiler.IR.Source.Define (Compiler.Core.Annotation.At nameRegion name) _ _ _ ->
                                        [ ( name, nameRegion ) ]

                                    Compiler.IR.Source.Destruct pattern _ ->
                                        binders pattern

                                    Compiler.IR.Source.BadDefinition _ ->
                                        []
                            )
                            defs
                        )
                        env
                        found
            in
            List.foldl
                (\( _, Compiler.Core.Annotation.At _ def ) soFar ->
                    case def of
                        Compiler.IR.Source.Define _ args ( _, value ) _ ->
                            let
                                ( inner, withArgs ) =
                                    bindAll (List.concatMap (\arg -> binders (Compiler.IR.Source.c1Value arg)) args) letEnv soFar
                            in
                            expr inner value withArgs

                        Compiler.IR.Source.Destruct _ ( _, value ) ->
                            expr letEnv value soFar

                        Compiler.IR.Source.BadDefinition _ ->
                            soFar
                )
                withDefs
                defs
                |> expr letEnv body

        Compiler.IR.Source.Case _ ( _, subject ) branches ->
            List.foldl
                (\( ( _, pattern ), ( _, body ) ) soFar ->
                    let
                        ( inner, withPattern ) =
                            bindAll (binders pattern) env soFar
                    in
                    expr inner body withPattern
                )
                (expr env subject found)
                branches

        Compiler.IR.Source.Accessor _ ->
            found

        Compiler.IR.Source.Access record _ ->
            expr env record found

        Compiler.IR.Source.Update ( _, record ) ( _, ( first, rest ) ) ->
            exprs (record :: List.map (\( _, ( _, ( _, value ) ) ) -> value) (first :: rest)) found

        Compiler.IR.Source.Record ( _, fields ) ->
            exprs (List.map (\( _, ( _, ( _, value ) ) ) -> value) fields) found

        Compiler.IR.Source.Unit ->
            found

        Compiler.IR.Source.Tuple ( _, a ) ( _, b ) rest ->
            exprs (a :: b :: List.map Tuple.second rest) found

        Compiler.IR.Source.Shader _ _ ->
            found

        Compiler.IR.Source.Parens ( _, inner ) ->
            expr env inner found

        Compiler.IR.Source.Chr _ ->
            found

        Compiler.IR.Source.Str _ _ ->
            found

        Compiler.IR.Source.Int _ _ ->
            found

        Compiler.IR.Source.Float _ _ ->
            found

        Compiler.IR.Source.BadSyntax _ ->
            found
