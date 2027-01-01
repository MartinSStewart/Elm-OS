module Code.Locals exposing (Declaration, Found, Local, Name, Owner(..), Usage, at, definitions, find, occurrences, scopeAt, usage, within)

{-| The names in the Code app's module, from its syntax tree (CodeEditor.Declarations), which
is there even while code is half typed: what the module defines at its top level, its local
names (the functions and values defined in a `let`, and the arguments and pattern variables
of functions, lambdas and `case` branches) with where each is defined and used, the uses of
names that no local defines (`find`), the local names in scope at a place (`scopeAt`), and
the other places a name written at a place is (`occurrences`).

It keeps track of which names are in scope where, so a local is never mixed up with a top
level definition or another local spelled the same in another function. Regions are as
eco's regions count them (rows and columns from 1), in the whole text: a declaration's own
rows are moved down by its first line.

-}

import Compiler.Core.Annotation
import Compiler.IR.Source
import Compiler.Parse.Declaration
import Dict exposing (Dict)
import Set exposing (Set)


{-| A declaration of the module (CodeEditor.Declarations.Declaration): its syntax tree, whose
rows count from 1 at its first line (from 0), how many lines it has and its text.
-}
type alias Declaration a =
    { a
        | firstLine : Int
        , lineCount : Int
        , text : String
        , syntax : List (Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl)
    }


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


{-| What `find` finds: every local, every use of a name that no local defines (a top
level name, the module's own or an imported one, written without a qualifier: values,
constructors and types), and every record field's name where it is written (in a record,
an update, an access, a pattern or a record type).
-}
type alias Found =
    { locals : List Local
    , free : List Name
    , fields : List Name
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
    , fields : List Name
    , typeFields : List Name
    , scope : Maybe Env
    }


{-| The module's locals, and the uses of other names.
-}
find : List (Declaration a) -> Found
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
                    |> List.map
                        (\local ->
                            { name = local.name
                            , definition = shift local.definition
                            , uses = List.reverse (List.map shift local.uses)
                            }
                        )
                )
                    ++ found.locals
            , free = List.map (\name -> { name | region = shift name.region }) walked.free ++ found.free
            , fields =
                List.map (\name -> { name | region = shift name.region }) (walked.fields ++ walked.typeFields)
                    ++ found.fields
            }
        )
        { locals = [], free = [], fields = [] }
        declarations


{-| The local names in scope at a place (a row and a column, from 1): only the declaration
there is looked at.
-}
scopeAt : ( Int, Int ) -> List (Declaration a) -> List String
scopeAt ( row, column ) declarations =
    case
        List.filter
            (\declaration -> row > declaration.firstLine && row <= declaration.firstLine + declaration.lineCount)
            declarations
    of
        declaration :: _ ->
            (walkDeclaration (Just ( row - declaration.firstLine, column )) declaration).scope
                |> Maybe.map Dict.keys
                |> Maybe.withDefault []

        [] ->
            []


{-| `place` is in the declaration's own rows.
-}
walkDeclaration : Maybe ( Int, Int ) -> Declaration a -> Walk
walkDeclaration place declaration =
    List.foldl
        (\( _, decl ) soFar -> declarationWalk place decl soFar)
        { locals = Dict.empty, free = [], fields = [], typeFields = [], scope = Nothing }
        declaration.syntax


{-| The other places the name at a place (a row and a column, from 1) is written: a local's
definition and uses; a top level name's (the module's own or an imported one) definitions
and uses that no local defines; or a record field's name, wherever a field of that name is
written (in a record, an update, an access, a pattern or a record type: which record a field
belongs to takes a type check, so these are every field spelled the same). Nothing when
the place isn't on a name.

Only the declarations whose text has the name are looked at, as those are all it can be in.

-}
occurrences : ( Int, Int ) -> List (Declaration a) -> List Compiler.Core.Annotation.Region
occurrences ( row, column ) declarations =
    case
        List.filter
            (\declaration -> row > declaration.firstLine && row <= declaration.firstLine + declaration.lineCount)
            declarations
    of
        declaration :: _ ->
            let
                place : ( Int, Int )
                place =
                    ( row - declaration.firstLine, column )

                walked : Walk
                walked =
                    walkDeclaration Nothing declaration

                others : List Compiler.Core.Annotation.Region -> List Compiler.Core.Annotation.Region
                others regions =
                    List.filter (\region -> not (within ( row, column ) region)) regions

                everywhere : (Declaration a -> Walk -> List Name) -> String -> List Compiler.Core.Annotation.Region
                everywhere namesOf name =
                    List.concatMap
                        (\other ->
                            if String.contains name other.text then
                                namesOf other (walkDeclaration Nothing other)
                                    |> List.filter (\found -> found.name == name)
                                    |> List.map (\found -> moveDown other.firstLine found.region)

                            else
                                []
                        )
                        declarations
                        |> others

                topLevel : Declaration a -> Walk -> List Name
                topLevel other otherWalk =
                    List.concatMap (\( _, decl ) -> definitionsOf decl) other.syntax ++ otherWalk.free
            in
            case at place (Dict.values walked.locals) of
                Just ( local, _ ) ->
                    List.map (moveDown declaration.firstLine) (local.definition :: local.uses) |> others

                Nothing ->
                    case List.filter (\name -> within place name.region) (topLevel declaration walked) of
                        name :: _ ->
                            everywhere topLevel name.name

                        [] ->
                            case List.filter (\name -> within place name.region) (walked.fields ++ walked.typeFields) of
                                field :: _ ->
                                    everywhere (\_ otherWalk -> otherWalk.fields ++ otherWalk.typeFields) field.name

                                [] ->
                                    []

        [] ->
            []


{-| What a definition `usage` gives belongs to, which says whether other modules could use
it: a local can't; a top level value can if the module exposes it, a constructor if it
exposes its type with `(..)`, and a field if it exposes its type alias.
-}
type Owner
    = OwnLocal
    | TopLevel
    | ConstructorOf String
    | FieldOf String


{-| What a declaration's syntax tree (as `Declaration`'s, its rows from 1) defines and uses,
for finding what isn't used: its locals that are never used, its definitions (values,
constructors and the fields of a type alias's record) with what each belongs to, and the
names and fields it uses (not counting a field in a record type).
-}
type alias Usage =
    { unusedLocals : List Name
    , defined : List ( Name, Owner )
    , used : Set String
    , usedFields : Set String
    }


usage : List (Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl) -> Usage
usage syntax =
    let
        walked : Walk
        walked =
            List.foldl
                (\( _, decl ) soFar -> declarationWalk Nothing decl soFar)
                { locals = Dict.empty, free = [], fields = [], typeFields = [], scope = Nothing }
                syntax
    in
    { unusedLocals =
        Dict.values walked.locals
            |> List.filter (\local -> List.isEmpty local.uses)
            |> List.map (\local -> { name = local.name, region = local.definition })
    , defined = List.concatMap (\( _, decl ) -> ownedDefinitions decl) syntax
    , used = Set.fromList (List.map .name walked.free)
    , usedFields = Set.fromList (List.map .name walked.fields)
    }


ownedDefinitions : Compiler.Parse.Declaration.Decl -> List ( Name, Owner )
ownedDefinitions decl =
    case decl of
        Compiler.Parse.Declaration.Value _ _ ->
            List.map (\name -> ( name, TopLevel )) (definitionsOf decl)

        Compiler.Parse.Declaration.Union _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union ( _, Compiler.Core.Annotation.At _ typeName ) _ ( _, first ) rest)) ->
            List.map
                (\( Compiler.Core.Annotation.At region ctor, _ ) ->
                    ( { name = ctor, region = region }, ConstructorOf typeName )
                )
                (first :: List.map Tuple.second rest)

        Compiler.Parse.Declaration.Alias _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias alias)) ->
            let
                (Compiler.Core.Annotation.At _ aliasName) =
                    Tuple.second alias.name

                (Compiler.Core.Annotation.At _ tipe) =
                    Compiler.IR.Source.c1Value alias.tipe
            in
            case tipe of
                Compiler.IR.Source.TRecord fields _ ->
                    List.map
                        (\( _, ( ( _, Compiler.Core.Annotation.At region name ), _ ) ) ->
                            ( { name = name, region = region }, FieldOf aliasName )
                        )
                        fields

                Compiler.IR.Source.TRecordExt _ _ _ _ ->
                    []

                Compiler.IR.Source.TLambda _ _ ->
                    []

                Compiler.IR.Source.TVar _ ->
                    []

                Compiler.IR.Source.TType _ _ _ ->
                    []

                Compiler.IR.Source.TTypeQual _ _ _ _ ->
                    []

                Compiler.IR.Source.TUnit ->
                    []

                Compiler.IR.Source.TTuple _ _ _ ->
                    []

                Compiler.IR.Source.TParens _ ->
                    []

        Compiler.Parse.Declaration.Port _ _ ->
            []

        Compiler.Parse.Declaration.BadSyntax _ ->
            []


moveDown : Int -> Compiler.Core.Annotation.Region -> Compiler.Core.Annotation.Region
moveDown rows (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startRow startColumn) (Compiler.Core.Annotation.Position endRow endColumn)) =
    Compiler.Core.Annotation.Region
        (Compiler.Core.Annotation.Position (startRow + rows) startColumn)
        (Compiler.Core.Annotation.Position (endRow + rows) endColumn)


{-| What the module defines at its top level, and where each name is written: values (and
the annotation's name too), ports, types, type aliases and constructors. A declaration that
doesn't parse but starts with a name, as a function being typed does, defines that name.
-}
definitions : List (Declaration a) -> List Name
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
                :: List.map
                    (\( Compiler.Core.Annotation.At ctorRegion ctor, _ ) -> { name = ctor, region = ctorRegion })
                    (first :: List.map Tuple.second rest)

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
    , region =
        Compiler.Core.Annotation.Region
            start
            (Compiler.Core.Annotation.Position row (column + String.length name))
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
            , { soFar
                | locals = Dict.insert (keyOf region) { name = name, definition = region, uses = [] } soFar.locals
              }
            )
        )
        ( env
        , { walk
            | free = List.concatMap patternUses patterns ++ walk.free
            , fields = List.concatMap patternFields patterns ++ walk.fields
          }
        )
        (List.concatMap binders patterns)


use : Env -> String -> Compiler.Core.Annotation.Region -> Walk -> Walk
use env name region walk =
    case Dict.get name env of
        Just key ->
            { walk
                | locals = Dict.update key (Maybe.map (\local -> { local | uses = region :: local.uses })) walk.locals
            }

        Nothing ->
            { walk | free = { name = name, region = region } :: walk.free }


declarationWalk : Maybe ( Int, Int ) -> Compiler.Parse.Declaration.Decl -> Walk -> Walk
declarationWalk place decl walk =
    case decl of
        Compiler.Parse.Declaration.Value _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value value)) ->
            let
                ( env, withArgs ) =
                    bindPatterns (List.map Compiler.IR.Source.c1Value value.args) Dict.empty walk

                annotated : Walk
                annotated =
                    case value.tipe of
                        Just ( _, ( _, tipe ) ) ->
                            withType tipe withArgs

                        Nothing ->
                            withArgs
            in
            expr place env (Compiler.IR.Source.c1Value value.body) annotated

        Compiler.Parse.Declaration.Union _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union _ _ ( _, first ) rest)) ->
            List.foldl
                (\( _, args ) soFar -> List.foldl (\( _, arg ) argsSoFar -> withType arg argsSoFar) soFar args)
                walk
                (first :: List.map Tuple.second rest)

        Compiler.Parse.Declaration.Alias _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias alias)) ->
            withType (Compiler.IR.Source.c1Value alias.tipe) walk

        Compiler.Parse.Declaration.Port _ (Compiler.IR.Source.Port _ _ tipe) ->
            withType tipe walk

        Compiler.Parse.Declaration.BadSyntax _ ->
            walk


{-| Notes the types a type names and the record fields it has.
-}
withType : Compiler.IR.Source.Type -> Walk -> Walk
withType tipe walk =
    { walk | free = typeUses tipe ++ walk.free, typeFields = typeFields tipe ++ walk.typeFields }


{-| The record fields a type has, at any depth.
-}
typeFields : Compiler.IR.Source.Type -> List Name
typeFields (Compiler.Core.Annotation.At _ tipe) =
    let
        fieldsOf :
            List
                (Compiler.IR.Source.C2Eol
                    ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String)
                    , Compiler.IR.Source.C1 Compiler.IR.Source.Type
                    )
                )
            -> List Name
        fieldsOf fields =
            List.concatMap
                (\( _, ( ( _, Compiler.Core.Annotation.At region name ), ( _, field ) ) ) ->
                    { name = name, region = region } :: typeFields field
                )
                fields
    in
    case tipe of
        Compiler.IR.Source.TLambda ( _, from ) ( _, to ) ->
            typeFields from ++ typeFields to

        Compiler.IR.Source.TVar _ ->
            []

        Compiler.IR.Source.TType _ _ args ->
            List.concatMap (\( _, arg ) -> typeFields arg) args

        Compiler.IR.Source.TTypeQual _ _ _ args ->
            List.concatMap (\( _, arg ) -> typeFields arg) args

        Compiler.IR.Source.TRecord fields _ ->
            fieldsOf fields

        Compiler.IR.Source.TRecordExt _ first rest _ ->
            fieldsOf (first :: rest)

        Compiler.IR.Source.TUnit ->
            []

        Compiler.IR.Source.TTuple ( _, a ) ( _, b ) rest ->
            List.concatMap typeFields (a :: b :: List.map Tuple.second rest)

        Compiler.IR.Source.TParens ( _, inner ) ->
            typeFields inner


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


{-| A pattern and all those inside it.
-}
allPatterns : Compiler.IR.Source.Pattern -> List Compiler.IR.Source.Pattern_
allPatterns (Compiler.Core.Annotation.At _ pattern) =
    pattern
        :: (case pattern of
                Compiler.IR.Source.PCtor _ _ args ->
                    List.concatMap (\( _, arg ) -> allPatterns arg) args

                Compiler.IR.Source.PCtorQual _ _ _ args ->
                    List.concatMap (\( _, arg ) -> allPatterns arg) args

                Compiler.IR.Source.PAlias ( _, inner ) _ ->
                    allPatterns inner

                Compiler.IR.Source.PTuple ( _, a ) ( _, b ) rest ->
                    allPatterns a ++ allPatterns b ++ List.concatMap (\( _, one ) -> allPatterns one) rest

                Compiler.IR.Source.PList ( _, items ) ->
                    List.concatMap (\( _, item ) -> allPatterns item) items

                Compiler.IR.Source.PCons ( _, head ) ( _, tail ) ->
                    allPatterns head ++ allPatterns tail

                Compiler.IR.Source.PParens ( _, inner ) ->
                    allPatterns inner

                Compiler.IR.Source.PRecord _ ->
                    []

                Compiler.IR.Source.PAnything _ ->
                    []

                Compiler.IR.Source.PVar _ ->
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
           )


{-| The record fields a pattern takes apart (`{ x, y }`), which are also locals.
-}
patternFields : Compiler.IR.Source.Pattern -> List Name
patternFields whole =
    List.concatMap
        (\pattern ->
            case pattern of
                Compiler.IR.Source.PRecord ( _, fields ) ->
                    List.map
                        (\( _, Compiler.Core.Annotation.At region name ) -> { name = name, region = region })
                        fields

                _ ->
                    []
        )
        (allPatterns whole)


{-| The constructors a pattern names without a qualifier.
-}
patternUses : Compiler.IR.Source.Pattern -> List Name
patternUses whole =
    List.filterMap
        (\pattern ->
            case pattern of
                Compiler.IR.Source.PCtor region name _ ->
                    Just { name = name, region = region }

                _ ->
                    Nothing
        )
        (allPatterns whole)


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


{-| A field's region after a dot, as an access's and an accessor's have it, without the dot.
-}
afterDot : Compiler.Core.Annotation.Region -> Compiler.Core.Annotation.Region
afterDot (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) end) =
    Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row (column + 1)) end


{-| Notes the field names of a record or an update.
-}
withFields :
    List (Compiler.IR.Source.C2Eol ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String), a ))
    -> Walk
    -> Walk
withFields fields walk =
    { walk
        | fields =
            List.map
                (\( _, ( ( _, Compiler.Core.Annotation.At region name ), _ ) ) -> { name = name, region = region })
                fields
                ++ walk.fields
    }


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
                                    , { soFar
                                        | locals =
                                            Dict.insert
                                                (keyOf nameRegion)
                                                { name = name, definition = nameRegion, uses = [] }
                                                soFar.locals
                                      }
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

                                annotated : Walk
                                annotated =
                                    case annotation of
                                        Just ( _, ( _, tipe ) ) ->
                                            withType tipe withArgs

                                        Nothing ->
                                            withArgs
                            in
                            expr place inner value annotated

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

        Compiler.IR.Source.Accessor name ->
            { found | fields = { name = name, region = afterDot region } :: found.fields }

        Compiler.IR.Source.Access record (Compiler.Core.Annotation.At fieldRegion field) ->
            expr place env record { found | fields = { name = field, region = afterDot fieldRegion } :: found.fields }

        Compiler.IR.Source.Update ( _, record ) ( _, ( first, rest ) ) ->
            exprs
                (record :: List.map (\( _, ( _, ( _, value ) ) ) -> value) (first :: rest))
                (withFields (first :: rest) found)

        Compiler.IR.Source.Record ( _, fields ) ->
            exprs (List.map (\( _, ( _, ( _, value ) ) ) -> value) fields) (withFields fields found)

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
