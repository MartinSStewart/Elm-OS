module Code.Locals exposing (Found, Local, Name, at, definitions, find, scopeAt, within)

{-| The names in the Code app's module, from its syntax tree (CodeEditor.Declarations), which
is there even while code is half typed: what the module defines at its top level, its local
names (the functions and values defined in a `let`, and the arguments and pattern variables
of functions, lambdas and `case` branches) with where each is defined and used, the uses of
names that no local defines (`find`), and the local names in scope at a place (`scopeAt`).

It keeps track of which names are in scope where, so a local is never mixed up with a top
level definition or another local spelled the same in another function. Regions are as
eco's regions count them (rows and columns from 1), in the whole text: a declaration's own
rows are moved down by its first line.

-}

import CodeEditor.Declarations
import Compiler.Core.Annotation
import Compiler.IR.Source
import Compiler.Parse.Declaration
import Dict exposing (Dict)


{-| A local name: where it is defined (its name, in the pattern or the `let`) and where it
is used.
-}
type alias Local =
    { name : String
    , definition : Compiler.Core.Annotation.Region
    , uses : List Compiler.Core.Annotation.Region
    }


{-| A name and where it is written.
-}
type alias Name =
    { name : String
    , region : Compiler.Core.Annotation.Region
    }


{-| What `find` finds: every local, and every use of a name that no local defines (a top
level name, the module's own or an imported one, written without a qualifier: values,
constructors and types).
-}
type alias Found =
    { locals : List Local
    , free : List Name
    }


{-| A local is known by where its definition starts.
-}
type alias Key =
    ( Int, Int )


type alias Env =
    Dict String Key


{-| What a declaration's walk has found so far: `scope` is the names in scope at the place,
once an expression around it is reached (the innermost one's, as those are reached last).
-}
type alias Walk =
    { locals : Dict Key Local
    , free : List Name
    , scope : Maybe Env
    }


{-| The module's locals, and the uses of other names.
-}
find : List CodeEditor.Declarations.Declaration -> Found
find declarations =
    List.foldl
        (\declaration found ->
            let
                walked : Walk
                walked =
                    walkDeclaration Nothing declaration

                shift : Compiler.Core.Annotation.Region -> Compiler.Core.Annotation.Region
                shift =
                    moveDown declaration.firstLine
            in
            { locals =
                (Dict.values walked.locals
                    |> List.map (\local -> { name = local.name, definition = shift local.definition, uses = List.reverse (List.map shift local.uses) })
                )
                    ++ found.locals
            , free = List.map (\name -> { name | region = shift name.region }) walked.free ++ found.free
            }
        )
        { locals = [], free = [] }
        declarations


{-| The local names in scope at a place (a row and a column, from 1): only the declaration
there is looked at.
-}
scopeAt : ( Int, Int ) -> List CodeEditor.Declarations.Declaration -> List String
scopeAt ( row, column ) declarations =
    case List.filter (\declaration -> row > declaration.firstLine && row <= declaration.firstLine + declaration.lineCount) declarations of
        declaration :: _ ->
            (walkDeclaration (Just ( row - declaration.firstLine, column )) declaration).scope
                |> Maybe.map Dict.keys
                |> Maybe.withDefault []

        [] ->
            []


{-| `place` is in the declaration's own rows.
-}
walkDeclaration : Maybe ( Int, Int ) -> CodeEditor.Declarations.Declaration -> Walk
walkDeclaration place declaration =
    List.foldl
        (\( _, decl ) soFar -> declarationWalk place decl soFar)
        { locals = Dict.empty, free = [], scope = Nothing }
        declaration.syntax


moveDown : Int -> Compiler.Core.Annotation.Region -> Compiler.Core.Annotation.Region
moveDown rows (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startRow startColumn) (Compiler.Core.Annotation.Position endRow endColumn)) =
    Compiler.Core.Annotation.Region
        (Compiler.Core.Annotation.Position (startRow + rows) startColumn)
        (Compiler.Core.Annotation.Position (endRow + rows) endColumn)


{-| What the module defines at its top level, and where each name is written: values (and
the annotation's name too), ports, types, type aliases and constructors. A declaration that
doesn't parse but starts with a name, as a function being typed does, defines that name.
-}
definitions : List CodeEditor.Declarations.Declaration -> List Name
definitions declarations =
    List.concatMap
        (\declaration ->
            List.concatMap (\( _, decl ) -> definitionsOf decl) declaration.syntax
                |> List.map (\name -> { name | region = moveDown declaration.firstLine name.region })
        )
        declarations


definitionsOf : Compiler.Parse.Declaration.Decl -> List Name
definitionsOf decl =
    case decl of
        Compiler.Parse.Declaration.Value _ (Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region start _) (Compiler.IR.Source.Value value)) ->
            let
                (Compiler.Core.Annotation.At region name) =
                    Compiler.IR.Source.c1Value value.name

                definition : Name
                definition =
                    { name = name, region = region }
            in
            case value.tipe of
                Just _ ->
                    [ nameAt start name, definition ]

                Nothing ->
                    [ definition ]

        Compiler.Parse.Declaration.Union _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union ( _, Compiler.Core.Annotation.At region name ) _ ( _, first ) rest)) ->
            { name = name, region = region }
                :: List.map (\( Compiler.Core.Annotation.At ctorRegion ctor, _ ) -> { name = ctor, region = ctorRegion }) (first :: List.map Tuple.second rest)

        Compiler.Parse.Declaration.Alias _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias alias)) ->
            let
                (Compiler.Core.Annotation.At region name) =
                    Tuple.second alias.name
            in
            [ { name = name, region = region } ]

        Compiler.Parse.Declaration.Port _ (Compiler.IR.Source.Port _ ( _, Compiler.Core.Annotation.At region name ) _) ->
            [ { name = name, region = region } ]

        Compiler.Parse.Declaration.BadSyntax (Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region start _) text) ->
            let
                name : String
                name =
                    String.left 100 text |> String.toList |> takeName |> String.fromList
            in
            if startsLower name && not (List.member name [ "type", "port", "module", "import", "infix", "effect" ]) then
                [ nameAt start name ]

            else
                []


nameAt : Compiler.Core.Annotation.Position -> String -> Name
nameAt ((Compiler.Core.Annotation.Position row column) as start) name =
    { name = name
    , region = Compiler.Core.Annotation.Region start (Compiler.Core.Annotation.Position row (column + String.length name))
    }


takeName : List Char -> List Char
takeName chars =
    case chars of
        c :: rest ->
            if Char.isAlphaNum c || c == '_' then
                c :: takeName rest

            else
                []

        [] ->
            []


startsLower : String -> Bool
startsLower name =
    case String.uncons name of
        Just ( c, _ ) ->
            Char.isLower c

        Nothing ->
            False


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


{-| Binds the names (each a new local) for what comes after, and notes the constructors
the patterns use.
-}
bindPatterns : List Compiler.IR.Source.Pattern -> Env -> Walk -> ( Env, Walk )
bindPatterns patterns env walk =
    List.foldl
        (\( name, region ) ( envSoFar, soFar ) ->
            ( Dict.insert name (keyOf region) envSoFar
            , { soFar | locals = Dict.insert (keyOf region) { name = name, definition = region, uses = [] } soFar.locals }
            )
        )
        ( env, { walk | free = List.concatMap patternUses patterns ++ walk.free } )
        (List.concatMap binders patterns)


use : Env -> String -> Compiler.Core.Annotation.Region -> Walk -> Walk
use env name region walk =
    case Dict.get name env of
        Just key ->
            { walk | locals = Dict.update key (Maybe.map (\local -> { local | uses = region :: local.uses })) walk.locals }

        Nothing ->
            { walk | free = { name = name, region = region } :: walk.free }


declarationWalk : Maybe ( Int, Int ) -> Compiler.Parse.Declaration.Decl -> Walk -> Walk
declarationWalk place decl walk =
    case decl of
        Compiler.Parse.Declaration.Value _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value value)) ->
            let
                ( env, withArgs ) =
                    bindPatterns (List.map Compiler.IR.Source.c1Value value.args) Dict.empty walk

                withType : Walk
                withType =
                    case value.tipe of
                        Just ( _, ( _, tipe ) ) ->
                            { withArgs | free = typeUses tipe ++ withArgs.free }

                        Nothing ->
                            withArgs
            in
            expr place env (Compiler.IR.Source.c1Value value.body) withType

        Compiler.Parse.Declaration.Union _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union _ _ ( _, first ) rest)) ->
            { walk
                | free =
                    List.concatMap (\( _, args ) -> List.concatMap (\( _, arg ) -> typeUses arg) args) (first :: List.map Tuple.second rest)
                        ++ walk.free
            }

        Compiler.Parse.Declaration.Alias _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias alias)) ->
            { walk | free = typeUses (Compiler.IR.Source.c1Value alias.tipe) ++ walk.free }

        Compiler.Parse.Declaration.Port _ (Compiler.IR.Source.Port _ _ tipe) ->
            { walk | free = typeUses tipe ++ walk.free }

        Compiler.Parse.Declaration.BadSyntax _ ->
            walk


{-| The types a type names without a qualifier.
-}
typeUses : Compiler.IR.Source.Type -> List Name
typeUses (Compiler.Core.Annotation.At _ tipe) =
    case tipe of
        Compiler.IR.Source.TLambda ( _, from ) ( _, to ) ->
            typeUses from ++ typeUses to

        Compiler.IR.Source.TVar _ ->
            []

        Compiler.IR.Source.TType region name args ->
            { name = name, region = region } :: List.concatMap (\( _, arg ) -> typeUses arg) args

        Compiler.IR.Source.TTypeQual _ _ _ args ->
            List.concatMap (\( _, arg ) -> typeUses arg) args

        Compiler.IR.Source.TRecord fields _ ->
            List.concatMap (\( _, ( _, ( _, field ) ) ) -> typeUses field) fields

        Compiler.IR.Source.TRecordExt _ ( _, ( _, ( _, first ) ) ) rest _ ->
            typeUses first ++ List.concatMap (\( _, ( _, ( _, field ) ) ) -> typeUses field) rest

        Compiler.IR.Source.TUnit ->
            []

        Compiler.IR.Source.TTuple ( _, a ) ( _, b ) rest ->
            List.concatMap typeUses (a :: b :: List.map Tuple.second rest)

        Compiler.IR.Source.TParens ( _, inner ) ->
            typeUses inner


{-| The constructors a pattern names without a qualifier.
-}
patternUses : Compiler.IR.Source.Pattern -> List Name
patternUses (Compiler.Core.Annotation.At _ pattern) =
    case pattern of
        Compiler.IR.Source.PCtor region name args ->
            { name = name, region = region } :: List.concatMap (\( _, arg ) -> patternUses arg) args

        Compiler.IR.Source.PCtorQual _ _ _ args ->
            List.concatMap (\( _, arg ) -> patternUses arg) args

        Compiler.IR.Source.PAlias ( _, inner ) _ ->
            patternUses inner

        Compiler.IR.Source.PTuple ( _, a ) ( _, b ) rest ->
            List.concatMap patternUses (a :: b :: List.map Tuple.second rest)

        Compiler.IR.Source.PList ( _, items ) ->
            List.concatMap (\( _, item ) -> patternUses item) items

        Compiler.IR.Source.PCons ( _, head ) ( _, tail ) ->
            patternUses head ++ patternUses tail

        Compiler.IR.Source.PParens ( _, inner ) ->
            patternUses inner

        Compiler.IR.Source.PAnything _ ->
            []

        Compiler.IR.Source.PVar _ ->
            []

        Compiler.IR.Source.PRecord _ ->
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


expr : Maybe ( Int, Int ) -> Env -> Compiler.IR.Source.Expr -> Walk -> Walk
expr place env (Compiler.Core.Annotation.At region node) walk =
    let
        found : Walk
        found =
            case place of
                Just inside ->
                    if within inside region then
                        { walk | scope = Just env }

                    else
                        walk

                Nothing ->
                    walk

        exprs : List Compiler.IR.Source.Expr -> Walk -> Walk
        exprs list soFar =
            List.foldl (expr place env) soFar list
    in
    case node of
        Compiler.IR.Source.Var Compiler.IR.Source.LowVar name ->
            use env name region found

        Compiler.IR.Source.Var Compiler.IR.Source.CapVar name ->
            { found | free = { name = name, region = region } :: found.free }

        Compiler.IR.Source.VarQual _ _ _ ->
            found

        Compiler.IR.Source.List items _ ->
            exprs (List.map Tuple.second items) found

        Compiler.IR.Source.Op _ ->
            found

        Compiler.IR.Source.Negate inner ->
            expr place env inner found

        Compiler.IR.Source.Binops ( first, _ ) rest final ->
            exprs (first :: List.map Tuple.first rest ++ [ final ]) found

        Compiler.IR.Source.Lambda ( _, patterns ) ( _, body ) ->
            let
                ( inner, withArgs ) =
                    bindPatterns (List.map Compiler.IR.Source.c1Value patterns) env found
            in
            expr place inner body withArgs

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
                    List.foldl
                        (\( _, Compiler.Core.Annotation.At _ def ) ( envSoFar, soFar ) ->
                            case def of
                                Compiler.IR.Source.Define (Compiler.Core.Annotation.At nameRegion name) _ _ _ ->
                                    ( Dict.insert name (keyOf nameRegion) envSoFar
                                    , { soFar | locals = Dict.insert (keyOf nameRegion) { name = name, definition = nameRegion, uses = [] } soFar.locals }
                                    )

                                Compiler.IR.Source.Destruct pattern _ ->
                                    bindPatterns [ pattern ] envSoFar soFar

                                Compiler.IR.Source.BadDefinition _ ->
                                    ( envSoFar, soFar )
                        )
                        ( env, found )
                        defs
            in
            List.foldl
                (\( _, Compiler.Core.Annotation.At _ def ) soFar ->
                    case def of
                        Compiler.IR.Source.Define _ args ( _, value ) annotation ->
                            let
                                ( inner, withArgs ) =
                                    bindPatterns (List.map Compiler.IR.Source.c1Value args) letEnv soFar

                                withType : Walk
                                withType =
                                    case annotation of
                                        Just ( _, ( _, tipe ) ) ->
                                            { withArgs | free = typeUses tipe ++ withArgs.free }

                                        Nothing ->
                                            withArgs
                            in
                            expr place inner value withType

                        Compiler.IR.Source.Destruct _ ( _, value ) ->
                            expr place letEnv value soFar

                        Compiler.IR.Source.BadDefinition _ ->
                            soFar
                )
                withDefs
                defs
                |> expr place letEnv body

        Compiler.IR.Source.Case _ ( _, subject ) branches ->
            List.foldl
                (\( ( _, pattern ), ( _, body ) ) soFar ->
                    let
                        ( inner, withPattern ) =
                            bindPatterns [ pattern ] env soFar
                    in
                    expr place inner body withPattern
                )
                (expr place env subject found)
                branches

        Compiler.IR.Source.Accessor _ ->
            found

        Compiler.IR.Source.Access record _ ->
            expr place env record found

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
            expr place env inner found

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
