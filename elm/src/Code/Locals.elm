module Code.Locals exposing (Local, at, locals, within)

{-| The local names in a module, for the Code app's Ctrl+click: the functions and values
defined in a `let`, and the arguments and pattern variables of functions, lambdas and
`case` branches. Each with where it is defined and every place it is used.

This reads the module as eco's parser gives it (Compiler.Parse.Module), keeping track of
which names are in scope where, so a local is never mixed up with a top level definition
or another local spelled the same in another function.

-}

import Compiler.Core.Annotation as A
import Compiler.IR.Source as Src
import Dict exposing (Dict)


{-| A local name: where it is defined (its name, in the pattern or the `let`) and where it
is used.
-}
type alias Local =
    { name : String
    , definition : A.Region
    , uses : List A.Region
    }


{-| A local is known by where its definition starts.
-}
type alias Key =
    ( Int, Int )


type alias Env =
    Dict String Key


{-| Every local of the module, in no particular order.
-}
locals : Src.Module -> List Local
locals (Src.Module data) =
    List.foldl
        (\(A.At _ (Src.Value value)) found ->
            let
                ( env, withArgs ) =
                    bindAll (List.concatMap (\arg -> binders (Src.c1Value arg)) value.args) Dict.empty found
            in
            expr env (Src.c1Value value.body) withArgs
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


within : ( Int, Int ) -> A.Region -> Bool
within ( row, column ) (A.Region (A.Position startRow startColumn) (A.Position endRow endColumn)) =
    (row > startRow || (row == startRow && column >= startColumn))
        && (row < endRow || (row == endRow && column <= endColumn))


keyOf : A.Region -> Key
keyOf (A.Region (A.Position row column) _) =
    ( row, column )


bindAll : List ( String, A.Region ) -> Env -> Dict Key Local -> ( Env, Dict Key Local )
bindAll names env found =
    List.foldl
        (\( name, region ) ( envSoFar, foundSoFar ) ->
            ( Dict.insert name (keyOf region) envSoFar
            , Dict.insert (keyOf region) { name = name, definition = region, uses = [] } foundSoFar
            )
        )
        ( env, found )
        names


use : Env -> String -> A.Region -> Dict Key Local -> Dict Key Local
use env name region found =
    case Dict.get name env of
        Just key ->
            Dict.update key (Maybe.map (\local -> { local | uses = region :: local.uses })) found

        Nothing ->
            found


{-| The names a pattern defines, with where each is written.
-}
binders : Src.Pattern -> List ( String, A.Region )
binders (A.At region pattern) =
    case pattern of
        Src.PVar name ->
            [ ( name, region ) ]

        Src.PRecord ( _, fields ) ->
            List.map (\( _, A.At fieldRegion name ) -> ( name, fieldRegion )) fields

        Src.PAlias ( _, inner ) ( _, A.At nameRegion name ) ->
            binders inner ++ [ ( name, nameRegion ) ]

        Src.PTuple ( _, a ) ( _, b ) rest ->
            List.concatMap binders (a :: b :: List.map Tuple.second rest)

        Src.PCtor _ _ args ->
            List.concatMap (\arg -> binders (Src.c1Value arg)) args

        Src.PCtorQual _ _ _ args ->
            List.concatMap (\arg -> binders (Src.c1Value arg)) args

        Src.PList ( _, items ) ->
            List.concatMap (\( _, item ) -> binders item) items

        Src.PCons ( _, head ) ( _, tail ) ->
            binders head ++ binders tail

        Src.PParens ( _, inner ) ->
            binders inner

        Src.PAnything _ ->
            []

        Src.PUnit _ ->
            []

        Src.PChr _ ->
            []

        Src.PStr _ _ ->
            []

        Src.PInt _ _ ->
            []


expr : Env -> Src.Expr -> Dict Key Local -> Dict Key Local
expr env (A.At region node) found =
    let
        exprs : List Src.Expr -> Dict Key Local -> Dict Key Local
        exprs list soFar =
            List.foldl (expr env) soFar list
    in
    case node of
        Src.Var Src.LowVar name ->
            use env name region found

        Src.Var Src.CapVar _ ->
            found

        Src.VarQual _ _ _ ->
            found

        Src.List items _ ->
            exprs (List.map Tuple.second items) found

        Src.Op _ ->
            found

        Src.Negate inner ->
            expr env inner found

        Src.Binops ( first, _ ) rest final ->
            exprs (first :: List.map Tuple.first rest ++ [ final ]) found

        Src.Lambda ( _, patterns ) ( _, body ) ->
            let
                ( inner, withArgs ) =
                    bindAll (List.concatMap (\arg -> binders (Src.c1Value arg)) patterns) env found
            in
            expr inner body withArgs

        Src.Call function ( _, argument ) arguments ->
            exprs (function :: argument :: List.map Src.c1Value arguments) found

        Src.If ( _, ( ( _, condition ), ( _, then_ ) ) ) elseIfs ( _, else_ ) ->
            exprs
                (condition
                    :: then_
                    :: List.concatMap (\( _, ( ( _, c ), ( _, t ) ) ) -> [ c, t ]) elseIfs
                    ++ [ else_ ]
                )
                found

        Src.Let defs _ body ->
            let
                -- Every definition of the `let` can use the others.
                ( letEnv, withDefs ) =
                    bindAll
                        (List.concatMap
                            (\( _, A.At _ def ) ->
                                case def of
                                    Src.Define (A.At nameRegion name) _ _ _ ->
                                        [ ( name, nameRegion ) ]

                                    Src.Destruct pattern _ ->
                                        binders pattern
                            )
                            defs
                        )
                        env
                        found
            in
            List.foldl
                (\( _, A.At _ def ) soFar ->
                    case def of
                        Src.Define _ args ( _, value ) _ ->
                            let
                                ( inner, withArgs ) =
                                    bindAll (List.concatMap (\arg -> binders (Src.c1Value arg)) args) letEnv soFar
                            in
                            expr inner value withArgs

                        Src.Destruct _ ( _, value ) ->
                            expr letEnv value soFar
                )
                withDefs
                defs
                |> expr letEnv body

        Src.Case _ ( _, subject ) branches ->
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

        Src.Accessor _ ->
            found

        Src.Access record _ ->
            expr env record found

        Src.Update ( _, record ) ( _, ( first, rest ) ) ->
            exprs (record :: List.map (\( _, ( _, ( _, value ) ) ) -> value) (first :: rest)) found

        Src.Record ( _, fields ) ->
            exprs (List.map (\( _, ( _, ( _, value ) ) ) -> value) fields) found

        Src.Unit ->
            found

        Src.Tuple ( _, a ) ( _, b ) rest ->
            exprs (a :: b :: List.map Tuple.second rest) found

        Src.Shader _ _ ->
            found

        Src.Parens ( _, inner ) ->
            expr env inner found

        Src.Chr _ ->
            found

        Src.Str _ _ ->
            found

        Src.Int _ _ ->
            found

        Src.Float _ _ ->
            found
