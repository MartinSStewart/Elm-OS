module Code.Move exposing (Declaration, Uses, declarationAt, move, movesWith, rename, usesOf)

{-| Moving a top level declaration (a function, a custom type or a type alias) from one
module to another, for the Code app's Alt+Enter menu: what has to go with it, and the new
text of every module that changes.

The declaration takes along every declaration of its module that it uses, and those take
theirs: the module it came from will import the new one (it still uses what moved, mostly),
so the new one can't import it back. What stays behind imports the new module and writes
what it uses of the moved code qualified (`New.name`): imports have no `exposing` or alias
(elm/review/src/QualifiedImports.elm).

The moved code is copied line for line, with its doc comments and the `--` comments just
above it. The new module gets the imports the moved code needs, under the names the old
module used for them (or the names the new module already uses: the moved code's
qualifiers are changed to match). The old module loses the imports only the moved code used.

Every other module that imports the old one and uses something that moved imports the new
one too: `Old.name` becomes `New.name`, and `exposing` lists lose the moved names to an
import of the new module. An import of the old module that is then unused goes.

Every changed module is formatted (Formatter), and a move that would make modules import
each other in a circle is refused.

It reads modules with eco's parser (Compiler.Parse.Module), so the module the declaration
is in, the one it goes to and the ones that use it must parse. Names are told apart by how
they're spelled: Elm doesn't allow a local name to hide a top level one, so a name that is
one of the module's declarations is that declaration.

-}

import Array exposing (Array)
import Code.Index
import Compiler.Core.Annotation
import Compiler.Core.Snippet
import Compiler.IR.Source
import Compiler.Parse.Module
import Dict exposing (Dict)
import Formatter
import Set exposing (Set)



-- READING A MODULE


{-| Whether a name is a value's (a function, a constructor, an operator) or a type's.
-}
type Namespace
    = ValueName
    | TypeName


{-| A name used in a declaration, as written (`qualifier` is `Ui` in `Ui.text`), and the
line and column (from 0) it starts at.
-}
type alias Ref =
    { namespace : Namespace
    , qualifier : Maybe String
    , name : String
    , line : Int
    , column : Int
    }


type Kind
    = -- Whether it has a type annotation.
      ValueItem Bool
      -- Its constructors.
    | UnionItem (List String)
      -- Whether it's a record, which makes it a constructor too.
    | AliasItem Bool
    | PortItem


{-| A top level declaration: its name, what it is, its lines (from 0, its doc comment
included), the names it uses and the names its patterns and `let`s bind.
-}
type alias Item =
    { name : String
    , kind : Kind
    , first : Int
    , last : Int
    , refs : List Ref
    , bound : Set String

    -- Where its own name is written (line and column, from 0): in its annotation and
    -- definition, or after `type` or `type alias`.
    , names : List ( Int, Int )
    }


type Exposed
    = ExposedValue String
    | ExposedOperator String
      -- With `(..)` or not.
    | ExposedType String Bool


type Exposing
    = Open
    | Items (List Exposed)


{-| An `import` written in the module, and its lines (from 0).
-}
type alias ImportLine =
    { module_ : String
    , alias_ : Maybe String
    , exposing_ : Exposing
    , first : Int
    , last : Int
    }


type alias Parsed =
    { name : String
    , lines : Array String
    , exposing_ : Exposing
    , imports : List ImportLine
    , items : List Item

    -- Which item each top level name belongs to.
    , values : Dict String String
    , types : Dict String String
    }


parse : String -> String -> Maybe Parsed
parse name text =
    let
        flatText : String
        flatText =
            Formatter.flat text
    in
    case Compiler.Parse.Module.fromByteString Compiler.Parse.Module.Application flatText of
        Ok (Compiler.IR.Source.Module data) ->
            let
                lines : Array String
                lines =
                    Array.fromList (String.lines flatText)

                docs : List ( String, Compiler.IR.Source.Comment )
                docs =
                    case data.docs of
                        Compiler.IR.Source.NoDocs _ list ->
                            list

                        Compiler.IR.Source.YesDocs _ list ->
                            list

                docLine : String -> Maybe Int
                docLine itemName =
                    docs
                        |> List.filter (\( documented, _ ) -> documented == itemName)
                        |> List.head
                        |> Maybe.map (\( _, Compiler.IR.Source.Comment (Compiler.Core.Snippet.Snippet snippet) ) -> snippet.offRow - 1)

                item : String -> Kind -> List Compiler.Core.Annotation.Region -> Compiler.Core.Annotation.Region -> Found -> Item
                item itemName kind nameRegions (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startRow _) (Compiler.Core.Annotation.Position endRow _)) found =
                    let
                        start : Int
                        start =
                            min (startRow - 1) (Maybe.withDefault (startRow - 1) (docLine itemName))
                    in
                    { name = itemName
                    , kind = kind
                    , first = withCommentsAbove lines start
                    , last = endRow - 1
                    , refs = found.refs
                    , bound = found.bound
                    , names = List.map (\(Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row col) _) -> ( row - 1, col - 1 )) nameRegions |> dedupe
                    }

                valueItems : List Item
                valueItems =
                    List.map
                        (\(Compiler.Core.Annotation.At ((Compiler.Core.Annotation.Region start _) as region) (Compiler.IR.Source.Value v)) ->
                            item (Compiler.Core.Annotation.toValue (Tuple.second v.name))
                                (ValueItem (v.tipe /= Nothing))
                                -- With an annotation, the declaration starts with its name.
                                [ Compiler.Core.Annotation.Region start start, Compiler.Core.Annotation.toRegion (Tuple.second v.name) ]
                                region
                                (none
                                    |> maybeType (Maybe.map (\( _, ( _, t ) ) -> t) v.tipe)
                                    |> patterns (List.map Tuple.second v.args)
                                    |> expr (Tuple.second v.body)
                                )
                        )
                        data.values

                unionItems : List Item
                unionItems =
                    List.map
                        (\(Compiler.Core.Annotation.At region (Compiler.IR.Source.Union ( _, Compiler.Core.Annotation.At nameRegion unionName ) _ firstCtor ctors)) ->
                            let
                                all : List ( Compiler.Core.Annotation.Located String, List (Compiler.IR.Source.C1 Compiler.IR.Source.Type) )
                                all =
                                    List.map Tuple.second (firstCtor :: ctors)
                            in
                            item unionName
                                (UnionItem (List.map (\( Compiler.Core.Annotation.At _ ctor, _ ) -> ctor) all))
                                [ nameRegion ]
                                region
                                (List.foldl (\( _, args ) found -> types (List.map Tuple.second args) found) none all)
                        )
                        data.unions

                aliasItems : List Item
                aliasItems =
                    List.map
                        (\(Compiler.Core.Annotation.At region (Compiler.IR.Source.Alias a)) ->
                            let
                                aliased : Compiler.IR.Source.Type
                                aliased =
                                    Tuple.second a.tipe
                            in
                            item (Compiler.Core.Annotation.toValue (Compiler.IR.Source.c2Value a.name))
                                (AliasItem (isRecord aliased))
                                [ Compiler.Core.Annotation.toRegion (Compiler.IR.Source.c2Value a.name) ]
                                region
                                (tipe aliased none)
                        )
                        data.aliases

                portItems : List Item
                portItems =
                    case data.effects of
                        Compiler.IR.Source.Ports ports ->
                            List.map
                                (\(Compiler.IR.Source.Port _ ( _, Compiler.Core.Annotation.At ((Compiler.Core.Annotation.Region start _) as nameRegion) portName ) ((Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region _ end) _) as t)) ->
                                    item portName PortItem [ nameRegion ] (Compiler.Core.Annotation.Region start end) (tipe t none)
                                )
                                ports

                        Compiler.IR.Source.NoEffects ->
                            []

                        Compiler.IR.Source.Manager _ _ ->
                            []

                items : List Item
                items =
                    (valueItems ++ unionItems ++ aliasItems ++ portItems)
                        |> List.sortBy .first
            in
            Just
                { name = name
                , lines = lines
                , exposing_ = toExposing (Compiler.Core.Annotation.toValue data.exports)
                , imports = List.filterMap (importLine lines) data.imports
                , items = items
                , values = List.foldl addValueNames Dict.empty items
                , types = List.foldl addTypeNames Dict.empty items
                }

        Err _ ->
            Nothing


isRecord : Compiler.IR.Source.Type -> Bool
isRecord (Compiler.Core.Annotation.At _ t) =
    case t of
        Compiler.IR.Source.TRecord _ _ ->
            True

        Compiler.IR.Source.TParens ( _, inner ) ->
            isRecord inner

        _ ->
            False


addValueNames : Item -> Dict String String -> Dict String String
addValueNames item dict =
    case item.kind of
        ValueItem _ ->
            Dict.insert item.name item.name dict

        PortItem ->
            Dict.insert item.name item.name dict

        UnionItem ctors ->
            List.foldl (\ctor -> Dict.insert ctor item.name) dict ctors

        AliasItem True ->
            Dict.insert item.name item.name dict

        AliasItem False ->
            dict


addTypeNames : Item -> Dict String String -> Dict String String
addTypeNames item dict =
    case item.kind of
        UnionItem _ ->
            Dict.insert item.name item.name dict

        AliasItem _ ->
            Dict.insert item.name item.name dict

        ValueItem _ ->
            dict

        PortItem ->
            dict


{-| What a module's code uses and gives, for writing its imports and exposing list
(Code.Imports): its lines (as `Formatter.flat` makes them), the qualifiers its declarations
write, the types and constructors they use unqualified that it doesn't declare, its declarations (with
whether each is a custom type), its imports and its exposing list (`Nothing` for
`exposing (..)`, else each name with whether it is `Type(..)`).
-}
type alias Uses =
    { lines : List String
    , qualifiers : List String
    , unqualifiedTypes : List String
    , unqualifiedConstructors : List String
    , declarations : List ( String, Bool )
    , imports : List { module_ : String, alias_ : Maybe String, exposing_ : Maybe (List ( String, Bool )), first : Int, last : Int }
    , exposing_ : Maybe (List ( String, Bool ))
    }


usesOf : String -> String -> Maybe Uses
usesOf name text =
    parse name text
        |> Maybe.map
            (\parsed ->
                let
                    refs : List Ref
                    refs =
                        List.concatMap .refs parsed.items

                    exposingList : Exposing -> Maybe (List ( String, Bool ))
                    exposingList exposing_ =
                        case exposing_ of
                            Open ->
                                Nothing

                            Items items ->
                                Just
                                    (List.map
                                        (\x ->
                                            case x of
                                                ExposedType n withVariants ->
                                                    ( n, withVariants )

                                                _ ->
                                                    ( exposedName x, False )
                                        )
                                        items
                                    )
                in
                { lines = Array.toList parsed.lines
                , qualifiers = List.filterMap .qualifier refs |> dedupe
                , unqualifiedTypes =
                    refs
                        |> List.filter (\ref -> ref.namespace == TypeName && ref.qualifier == Nothing && not (Dict.member ref.name parsed.types))
                        |> List.map .name
                        |> dedupe
                , unqualifiedConstructors =
                    refs
                        |> List.filter
                            (\ref ->
                                ref.namespace
                                    == ValueName
                                    && ref.qualifier
                                    == Nothing
                                    && (String.left 1 ref.name |> String.any Char.isUpper)
                                    && not (Dict.member ref.name parsed.values)
                            )
                        |> List.map .name
                        |> dedupe
                , declarations = List.map (\item -> ( item.name, isUnion item )) parsed.items
                , imports =
                    List.map
                        (\i -> { module_ = i.module_, alias_ = i.alias_, exposing_ = exposingList i.exposing_, first = i.first, last = i.last })
                        parsed.imports
                , exposing_ = exposingList parsed.exposing_
                }
            )


{-| The line a declaration starts on, moved up over the `--` comments written just above it.
-}
withCommentsAbove : Array String -> Int -> Int
withCommentsAbove lines start =
    case Array.get (start - 1) lines of
        Just above ->
            if String.startsWith "--" above then
                withCommentsAbove lines (start - 1)

            else
                start

        Nothing ->
            start


toExposing : Compiler.IR.Source.Exposing -> Exposing
toExposing exposing_ =
    case exposing_ of
        Compiler.IR.Source.Open _ _ ->
            Open

        Compiler.IR.Source.Explicit (Compiler.Core.Annotation.At _ items) ->
            Items
                (List.map
                    (\( _, exposed ) ->
                        case exposed of
                            Compiler.IR.Source.Lower (Compiler.Core.Annotation.At _ name) ->
                                ExposedValue name

                            Compiler.IR.Source.Upper (Compiler.Core.Annotation.At _ name) ( _, privacy ) ->
                                ExposedType name
                                    (case privacy of
                                        Compiler.IR.Source.Public _ ->
                                            True

                                        Compiler.IR.Source.Private ->
                                            False
                                    )

                            Compiler.IR.Source.Operator _ name ->
                                ExposedOperator name
                    )
                    items
                )


{-| An import written in the module (not one of the default ones, which have no place): it
runs from its `import` line over the indented lines after it.
-}
importLine : Array String -> Compiler.IR.Source.Import -> Maybe ImportLine
importLine lines (Compiler.IR.Source.Import ( _, Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row _) _) name ) maybeAlias ( _, exposing_ )) =
    if row <= 0 then
        Nothing

    else
        Just
            { module_ = name
            , alias_ = Maybe.map Compiler.IR.Source.c2Value maybeAlias
            , exposing_ = toExposing exposing_
            , first = row - 1
            , last = continuedTo lines (row - 1)
            }


continuedTo : Array String -> Int -> Int
continuedTo lines line =
    case Array.get (line + 1) lines of
        Just next ->
            if String.startsWith " " next then
                continuedTo lines (line + 1)

            else
                line

        Nothing ->
            line



-- THE NAMES A DECLARATION USES


type alias Found =
    { refs : List Ref
    , bound : Set String
    }


none : Found
none =
    { refs = [], bound = Set.empty }


addRef : Namespace -> Maybe String -> String -> Compiler.Core.Annotation.Region -> Found -> Found
addRef namespace qualifier name (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row col) _) found =
    { found | refs = { namespace = namespace, qualifier = qualifier, name = name, line = row - 1, column = col - 1 } :: found.refs }


bind : String -> Found -> Found
bind name found =
    { found | bound = Set.insert name found.bound }


exprs : List Compiler.IR.Source.Expr -> Found -> Found
exprs list found =
    List.foldl expr found list


expr : Compiler.IR.Source.Expr -> Found -> Found
expr (Compiler.Core.Annotation.At region e) found =
    case e of
        Compiler.IR.Source.Var _ name ->
            addRef ValueName Nothing name region found

        Compiler.IR.Source.VarQual _ qualifier name ->
            addRef ValueName (Just qualifier) name region found

        Compiler.IR.Source.List entries _ ->
            exprs (List.map Tuple.second entries) found

        Compiler.IR.Source.Op name ->
            addRef ValueName Nothing name region found

        Compiler.IR.Source.Negate inner ->
            expr inner found

        Compiler.IR.Source.Binops first rest last ->
            List.foldl
                (\( operand, ( _, Compiler.Core.Annotation.At opRegion op ) ) acc -> expr operand acc |> addRef ValueName Nothing op opRegion)
                (expr last found)
                (first :: rest)

        Compiler.IR.Source.Lambda ( _, args ) ( _, body ) ->
            found |> patterns (List.map Tuple.second args) |> expr body

        Compiler.IR.Source.Call function ( _, arg ) args ->
            exprs (function :: arg :: List.map Tuple.second args) found

        Compiler.IR.Source.If ( _, ( ( _, condition ), ( _, branch ) ) ) elseIfs ( _, final ) ->
            exprs
                (condition
                    :: branch
                    :: final
                    :: List.concatMap (\( _, ( ( _, c ), ( _, b ) ) ) -> [ c, b ]) elseIfs
                )
                found

        Compiler.IR.Source.Let defs _ body ->
            List.foldl (\( _, d ) acc -> def d acc) (expr body found) defs

        Compiler.IR.Source.Case _ ( _, subject ) branches ->
            List.foldl
                (\( ( _, p ), ( _, branch ) ) acc -> acc |> pattern p |> expr branch)
                (expr subject found)
                branches

        Compiler.IR.Source.Accessor _ ->
            found

        Compiler.IR.Source.Access record _ ->
            expr record found

        Compiler.IR.Source.Update ( _, record ) ( _, ( firstField, fields ) ) ->
            exprs (record :: List.map (\( _, ( _, ( _, value ) ) ) -> value) (firstField :: fields)) found

        Compiler.IR.Source.Record ( _, fields ) ->
            exprs (List.map (\( _, ( _, ( _, value ) ) ) -> value) fields) found

        Compiler.IR.Source.Tuple ( _, a ) ( _, b ) rest ->
            exprs (a :: b :: List.map Tuple.second rest) found

        Compiler.IR.Source.Parens ( _, inner ) ->
            expr inner found

        Compiler.IR.Source.Shader _ _ ->
            found

        Compiler.IR.Source.Chr _ ->
            found

        Compiler.IR.Source.Str _ _ ->
            found

        Compiler.IR.Source.Int _ _ ->
            found

        Compiler.IR.Source.Float _ _ ->
            found

        Compiler.IR.Source.Unit ->
            found

        Compiler.IR.Source.BadSyntax _ ->
            found


def : Compiler.Core.Annotation.Located Compiler.IR.Source.Def -> Found -> Found
def (Compiler.Core.Annotation.At _ d) found =
    case d of
        Compiler.IR.Source.Define (Compiler.Core.Annotation.At _ name) args ( _, body ) annotation ->
            found
                |> bind name
                |> patterns (List.map Tuple.second args)
                |> expr body
                |> maybeType (Maybe.map (\( _, ( _, t ) ) -> t) annotation)

        Compiler.IR.Source.Destruct p ( _, body ) ->
            found |> pattern p |> expr body

        Compiler.IR.Source.BadDefinition _ ->
            found


maybeType : Maybe Compiler.IR.Source.Type -> Found -> Found
maybeType maybe found =
    case maybe of
        Just t ->
            tipe t found

        Nothing ->
            found


patterns : List Compiler.IR.Source.Pattern -> Found -> Found
patterns list found =
    List.foldl pattern found list


pattern : Compiler.IR.Source.Pattern -> Found -> Found
pattern (Compiler.Core.Annotation.At _ p) found =
    case p of
        Compiler.IR.Source.PAnything _ ->
            found

        Compiler.IR.Source.PVar name ->
            bind name found

        Compiler.IR.Source.PRecord ( _, fields ) ->
            List.foldl (\( _, Compiler.Core.Annotation.At _ name ) acc -> bind name acc) found fields

        Compiler.IR.Source.PAlias ( _, inner ) ( _, Compiler.Core.Annotation.At _ name ) ->
            found |> bind name |> pattern inner

        Compiler.IR.Source.PUnit _ ->
            found

        Compiler.IR.Source.PTuple ( _, a ) ( _, b ) rest ->
            patterns (a :: b :: List.map Tuple.second rest) found

        Compiler.IR.Source.PCtor region name args ->
            found |> addRef ValueName Nothing name region |> patterns (List.map Tuple.second args)

        Compiler.IR.Source.PCtorQual region qualifier name args ->
            found |> addRef ValueName (Just qualifier) name region |> patterns (List.map Tuple.second args)

        Compiler.IR.Source.PList ( _, items ) ->
            patterns (List.map Tuple.second items) found

        Compiler.IR.Source.PCons ( _, a ) ( _, b ) ->
            patterns [ a, b ] found

        Compiler.IR.Source.PChr _ ->
            found

        Compiler.IR.Source.PStr _ _ ->
            found

        Compiler.IR.Source.PInt _ _ ->
            found

        Compiler.IR.Source.PParens ( _, inner ) ->
            pattern inner found

        Compiler.IR.Source.PBadSyntax _ ->
            found


types : List Compiler.IR.Source.Type -> Found -> Found
types list found =
    List.foldl tipe found list


tipe : Compiler.IR.Source.Type -> Found -> Found
tipe (Compiler.Core.Annotation.At _ t) found =
    case t of
        Compiler.IR.Source.TLambda ( _, a ) ( _, b ) ->
            types [ a, b ] found

        Compiler.IR.Source.TVar _ ->
            found

        Compiler.IR.Source.TType region name args ->
            found |> addRef TypeName Nothing name region |> types (List.map Tuple.second args)

        Compiler.IR.Source.TTypeQual region qualifier name args ->
            found |> addRef TypeName (Just qualifier) name region |> types (List.map Tuple.second args)

        Compiler.IR.Source.TRecord fields _ ->
            types (List.map (\( _, ( _, ( _, fieldType ) ) ) -> fieldType) fields) found

        Compiler.IR.Source.TRecordExt _ firstField fields _ ->
            types (List.map (\( _, ( _, ( _, fieldType ) ) ) -> fieldType) (firstField :: fields)) found

        Compiler.IR.Source.TUnit ->
            found

        Compiler.IR.Source.TTuple ( _, a ) ( _, b ) rest ->
            types (a :: b :: List.map Tuple.second rest) found

        Compiler.IR.Source.TParens ( _, inner ) ->
            tipe inner found



-- WHAT MOVES


{-| A top level declaration's name, and whether it is a function or value written without
a type annotation.
-}
type alias Declaration =
    { name : String
    , unannotated : Bool
    }


{-| The top level declaration on `line` (from 0) of the module's text, if the text parses
and the line is one of a function's, a type's or a type alias's.
-}
declarationAt : Int -> String -> Maybe Declaration
declarationAt line text =
    parse "" text
        |> Maybe.andThen
            (\parsed ->
                parsed.items
                    |> List.filter (\item -> item.first <= line && line <= item.last && item.kind /= PortItem)
                    |> List.head
                    |> Maybe.map (\item -> { name = item.name, unannotated = item.kind == ValueItem False })
            )


{-| The other declarations of the module that have to move with `name`: those it uses,
those they use, and so on. In the module's order.
-}
movesWith : String -> String -> Result String (List String)
movesWith name text =
    case parse "" text of
        Just parsed ->
            moving name parsed
                |> Result.map (\items -> items |> List.filter (\item -> item.name /= name) |> List.map .name)

        Nothing ->
            Err "The module doesn't parse, so nothing can move out of it."


{-| `name` and everything it takes along, in the module's order.
-}
moving : String -> Parsed -> Result String (List Item)
moving name parsed =
    let
        byName : Dict String Item
        byName =
            Dict.fromList (List.map (\item -> ( item.name, item )) parsed.items)

        grow : List String -> Set String -> Result String (Set String)
        grow todo done =
            case todo of
                [] ->
                    Ok done

                next :: rest ->
                    case Dict.get next byName of
                        Just item ->
                            case item.kind of
                                PortItem ->
                                    Err ("It uses the port " ++ item.name ++ ", and ports can't move.")

                                _ ->
                                    let
                                        uses : List String
                                        uses =
                                            item.refs
                                                |> List.filterMap (ownerIn parsed item.bound)
                                                |> List.filter (\owner -> not (Set.member owner done))
                                                |> dedupe
                                    in
                                    grow (rest ++ uses) (Set.union done (Set.fromList uses))

                        Nothing ->
                            grow rest done
    in
    case Dict.get name byName of
        Just _ ->
            grow [ name ] (Set.singleton name)
                |> Result.map (\names -> List.filter (\item -> Set.member item.name names) parsed.items)

        Nothing ->
            Err ("There's no top level " ++ name ++ " here.")


{-| The declaration of the module that an unqualified name used by a declaration (that binds
`bound`) is.
-}
ownerIn : Parsed -> Set String -> Ref -> Maybe String
ownerIn parsed bound ref =
    if ref.qualifier /= Nothing then
        Nothing

    else
        case ref.namespace of
            ValueName ->
                if Set.member ref.name bound then
                    Nothing

                else
                    Dict.get ref.name parsed.values

            TypeName ->
                Dict.get ref.name parsed.types


dedupe : List comparable -> List comparable
dedupe list =
    Set.toList (Set.fromList list)



-- THE MOVE


{-| Moves `name` from module `from` to module `to` (a new module if there's none of that
name). `modules` is every module of the project with its text. Gives the modules that
change (and the new one), with their new texts, formatted.
-}
move : { from : String, name : String, to : String } -> List ( String, String ) -> Result String (List ( String, String ))
move { from, name, to } modules =
    let
        texts : Dict String String
        texts =
            Dict.fromList modules
    in
    if from == to then
        Err (name ++ " is in " ++ to ++ " already.")

    else if not (isModuleName to) then
        Err ("\"" ++ to ++ "\" isn't a module name: capitalised words joined by dots, like History.Types.")

    else
        case Dict.get from texts |> Maybe.andThen (parse from) of
            Nothing ->
                Err (from ++ " doesn't parse, so nothing can move out of it.")

            Just source ->
                case ( moving name source, Dict.get to texts |> Maybe.map (parse to) ) of
                    ( Err problem, _ ) ->
                        Err problem

                    ( _, Just Nothing ) ->
                        Err (to ++ " doesn't parse, so nothing can move into it.")

                    ( Ok moved, Just (Just target) ) ->
                        moveTo source moved target False texts

                    ( Ok moved, Nothing ) ->
                        moveTo source moved (newModule to) True texts


isModuleName : String -> Bool
isModuleName name =
    String.split "." name
        |> List.all
            (\part ->
                case String.uncons part of
                    Just ( c, rest ) ->
                        Char.isUpper c && String.all (\x -> Char.isAlphaNum x || x == '_') rest

                    Nothing ->
                        False
            )


{-| A module being changed: its parsed text, and the changes so far.
-}
type alias Work =
    { parsed : Parsed

    -- In-line changes: on a line, from a column, so many characters, by a text.
    , inline : List { line : Int, column : Int, length : Int, text : String }
    , imports : List { line : ImportLine, state : ImportState }
    , added : List ImportLine

    -- Lines taken out (from, to).
    , removed : List ( Int, Int )
    , appended : List String
    , exposing_ : Exposing
    , exposingChanged : Bool
    }


type ImportState
    = Unchanged
    | Changed
    | Removed


startWork : Parsed -> Work
startWork parsed =
    { parsed = parsed
    , inline = []
    , imports = List.map (\line -> { line = line, state = Unchanged }) parsed.imports
    , added = []
    , removed = []
    , appended = []
    , exposing_ = parsed.exposing_
    , exposingChanged = False
    }


newModule : String -> Parsed
newModule name =
    { name = name
    , lines = Array.empty
    , exposing_ = Items []
    , imports = []
    , items = []
    , values = Dict.empty
    , types = Dict.empty
    }


{-| The names the moved declarations give, by namespace.
-}
type alias Moved =
    { items : List Item
    , values : Dict String String
    , types : Dict String String
    }


moveTo : Parsed -> List Item -> Parsed -> Bool -> Dict String String -> Result String (List ( String, String ))
moveTo source movedItems target isNew texts =
    let
        moved : Moved
        moved =
            { items = movedItems
            , values = List.foldl addValueNames Dict.empty movedItems
            , types = List.foldl addTypeNames Dict.empty movedItems
            }

        movedNames : Set String
        movedNames =
            Set.fromList (List.map .name movedItems)

        staying : List Item
        staying =
            List.filter (\item -> not (Set.member item.name movedNames)) source.items

        clashes : List String
        clashes =
            List.filter (\item -> Dict.member item.name target.values || Dict.member item.name target.types) movedItems
                |> List.map .name
    in
    if List.isEmpty staying then
        Err ("Nothing would be left in " ++ source.name ++ ": rename the module instead.")

    else if not (List.isEmpty clashes) then
        Err (target.name ++ " has a " ++ String.join ", " clashes ++ " already.")

    else
        moveWith source moved staying target isNew texts


moveWith : Parsed -> Moved -> List Item -> Parsed -> Bool -> Dict String String -> Result String (List ( String, String ))
moveWith source moved staying target isNew texts =
    let
        targetName : String
        targetName =
            target.name

        -- Projects modules that the source imports with `exposing (..)` or `Type(..)`,
        -- parsed, to tell which names they give.
        imported : Dict String Parsed
        imported =
            source.imports
                |> List.filter
                    (\i ->
                        case i.exposing_ of
                            Open ->
                                True

                            Items items ->
                                List.any
                                    (\x ->
                                        case x of
                                            ExposedType _ True ->
                                                True

                                            _ ->
                                                False
                                    )
                                    items
                    )
                |> List.filterMap (\i -> Dict.get i.module_ texts |> Maybe.andThen (parse i.module_))
                |> List.map (\p -> ( p.name, p ))
                |> Dict.fromList

        -- What the moved code uses from the source's imports: by module, the qualifier it
        -- writes and the names it uses unqualified.
        needs : List Need
        needs =
            List.concatMap (\item -> List.filterMap (needOf source imported item.bound) item.refs) moved.items

        sourceWork : Work
        sourceWork =
            startWork source

        -- The moved code, with its qualifiers as the target writes them.
        ( targetWork, rewrite ) =
            addNeeds needs targetName (startWork target)

        sourceWithRewrites : Work
        sourceWithRewrites =
            { sourceWork
                | inline =
                    List.concatMap
                        (\item -> List.filterMap (rewriteRef rewrite) item.refs)
                        moved.items
            }

        chunks : List String
        chunks =
            let
                edited : Array String
                edited =
                    applyInline sourceWithRewrites.inline source.lines
            in
            List.map
                (\item ->
                    Array.slice item.first (item.last + 1) edited
                        |> Array.toList
                        |> String.join "\n"
                )
                moved.items

        -- What stays in the source uses of what moved.
        stayingUses : List Ref
        stayingUses =
            List.concatMap
                (\item -> List.filter (\ref -> ownerIn source item.bound ref |> Maybe.map (\owner -> Dict.member owner moved.values || Dict.member owner moved.types) |> Maybe.withDefault False) item.refs)
                staying

        sourceExposed : Item -> Maybe Exposed
        sourceExposed item =
            case source.exposing_ of
                Open ->
                    Just (exposedFor True item)

                Items items ->
                    if List.any (\x -> exposedName x == item.name) items then
                        Just (exposedFor (List.member (ExposedType item.name True) items) item)

                    else
                        Nothing

        usedBySource : Item -> Maybe Exposed
        usedBySource item =
            let
                refs : List Ref
                refs =
                    List.filter (\ref -> ownerIn source Set.empty ref == Just item.name) stayingUses
            in
            if List.isEmpty refs then
                Nothing

            else
                Just (exposedFor (List.any (\ref -> ref.namespace == ValueName && ref.name /= item.name) refs || (List.any (\ref -> ref.namespace == ValueName) refs && isUnion item)) item)

        -- What the target exposes of what moved, and what the source imports of it.
        targetExposes : List Exposed
        targetExposes =
            List.filterMap
                (\item ->
                    case ( sourceExposed item, usedBySource item ) of
                        ( Just a, Just b ) ->
                            Just (widest a b)

                        ( Just a, Nothing ) ->
                            Just a

                        ( Nothing, b ) ->
                            b
                )
                moved.items

        -- The source: without what moved, exposing it no more, importing the target and
        -- writing what it uses of the moved code qualified, and without the imports only the
        -- moved code used.
        sourceDone : Work
        sourceDone =
            { sourceWork
                | removed = List.map (\item -> ( item.first, item.last )) moved.items
                , exposing_ =
                    case source.exposing_ of
                        Open ->
                            Open

                        Items items ->
                            Items (List.filter (\x -> not (List.any (\item -> item.name == exposedName x) moved.items)) items)
                , exposingChanged = source.exposing_ /= Open
            }
                |> (\w ->
                        if List.isEmpty stayingUses then
                            w

                        else
                            addImport targetName Nothing [] { w | inline = List.map (qualifyRef targetName) stayingUses }
                                |> Tuple.first
                   )
                |> pruneImports needs (List.concatMap .refs staying)

        -- The target: with the moved code, exposing what's used of it.
        targetWithCode : Work
        targetWithCode =
            { targetWork
                | appended = chunks
                , exposing_ =
                    case targetWork.exposing_ of
                        Open ->
                            Open

                        Items items ->
                            Items (items ++ List.filter (\x -> not (List.member x items)) targetExposes)
                , exposingChanged = True
            }

        importers : List String
        importers =
            Dict.toList texts
                |> List.filter
                    (\( name, text ) ->
                        name
                            /= source.name
                            && name
                            /= target.name
                            && List.any (usesMoved text) (List.filter (\i -> i.module_ == source.name) (Code.Index.imports text))
                    )
                |> List.map Tuple.first

        -- Whether a module that imports the source this way may use what moved: it writes
        -- `Qualifier.name`, or its `exposing` could give one. Only those modules are parsed.
        usesMoved : String -> Code.Index.Import -> Bool
        usesMoved text i =
            case i.exposing_ of
                Code.Index.ExposesAll ->
                    True

                Code.Index.ExposesSome names _ ->
                    List.any (\item -> List.member item.name names) moved.items || mentions text i

                Code.Index.ExposesNone ->
                    mentions text i

        mentions : String -> Code.Index.Import -> Bool
        mentions text i =
            List.any (\n -> String.contains (Maybe.withDefault i.module_ i.alias_ ++ "." ++ n) text)
                (Dict.keys moved.values ++ Dict.keys moved.types)

        targetImportsSource : Bool
        targetImportsSource =
            List.any (\i -> i.module_ == source.name) target.imports

        targetFinal : Work
        targetFinal =
            if targetImportsSource then
                updateImporter source.name moved targetName targetWithCode

            else
                targetWithCode

        importerResults : List (Result String Work)
        importerResults =
            List.map
                (\name ->
                    case Dict.get name texts |> Maybe.andThen (parse name) of
                        Just parsed ->
                            Ok (updateImporter source.name moved targetName (startWork parsed))

                        Nothing ->
                            Err (name ++ " uses " ++ source.name ++ " but doesn't parse, so it can't be changed to match.")
                )
                importers
    in
    case combine importerResults of
        Err problem ->
            Err problem

        Ok importerWorks ->
            let
                changed : List Work
                changed =
                    sourceDone :: targetFinal :: List.filter isChanged importerWorks

                rendered : List ( String, String )
                rendered =
                    List.map (\w -> ( w.parsed.name, render isNew targetName w )) changed
            in
            rendered
                |> List.map
                    (\( name, text ) ->
                        case Formatter.format text of
                            Just formatted ->
                                Ok ( name, formatted )

                            Nothing ->
                                Err ("Moving it would leave " ++ name ++ " not parsing, so nothing was changed. That's a bug in the move.")
                    )
                |> combine
                |> Result.andThen (checkCycles texts)


isUnion : Item -> Bool
isUnion item =
    case item.kind of
        UnionItem _ ->
            True

        _ ->
            False


exposedFor : Bool -> Item -> Exposed
exposedFor withCtors item =
    case item.kind of
        UnionItem _ ->
            ExposedType item.name withCtors

        AliasItem _ ->
            ExposedType item.name False

        ValueItem _ ->
            ExposedValue item.name

        PortItem ->
            ExposedValue item.name


widest : Exposed -> Exposed -> Exposed
widest a b =
    case ( a, b ) of
        ( ExposedType name x, ExposedType _ y ) ->
            ExposedType name (x || y)

        _ ->
            a


exposedName : Exposed -> String
exposedName exposed =
    case exposed of
        ExposedValue name ->
            name

        ExposedOperator name ->
            name

        ExposedType name _ ->
            name


isChanged : Work -> Bool
isChanged w =
    not (List.isEmpty w.inline)
        || List.any (\i -> i.state /= Unchanged) w.imports
        || not (List.isEmpty w.added)


combine : List (Result e a) -> Result e (List a)
combine results =
    List.foldr (\r acc -> Result.map2 (::) r acc) (Ok []) results



-- IMPORTS THE MOVED CODE NEEDS


{-| Something the moved code uses from one of the source's imports: the module, the
qualifier it is written with (when it is) and the name it uses unqualified (when it does).
-}
type alias Need =
    { module_ : String
    , qualifier : Maybe String
    , exposed : Maybe Exposed

    -- The whole `exposing (..)` (a package's, whose names aren't known here).
    , all : Bool
    }


needOf : Parsed -> Dict String Parsed -> Set String -> Ref -> Maybe Need
needOf source imported bound ref =
    case ref.qualifier of
        Just qualifier ->
            source.imports
                |> List.filter (\i -> qualifierOf i == qualifier)
                |> List.head
                |> Maybe.map (\i -> { module_ = i.module_, qualifier = Just qualifier, exposed = Nothing, all = False })

        Nothing ->
            if ownerIn source bound ref /= Nothing || (ref.namespace == ValueName && Set.member ref.name bound) then
                Nothing

            else
                let
                    explicit : Maybe Need
                    explicit =
                        source.imports
                            |> List.filterMap
                                (\i ->
                                    case i.exposing_ of
                                        Items items ->
                                            List.filter (gives imported i.module_ ref) items
                                                |> List.head
                                                |> Maybe.map (\x -> { module_ = i.module_, qualifier = Nothing, exposed = Just (forRef ref x), all = False })

                                        Open ->
                                            Nothing
                                )
                            |> List.head

                    open : Maybe Need
                    open =
                        source.imports
                            |> List.filterMap
                                (\i ->
                                    case i.exposing_ of
                                        Open ->
                                            case Dict.get i.module_ imported of
                                                Just p ->
                                                    case ref.namespace of
                                                        ValueName ->
                                                            Dict.get ref.name p.values
                                                                |> Maybe.andThen (\owner -> List.filter (\item -> item.name == owner) p.items |> List.head)
                                                                |> Maybe.map (\item -> { module_ = i.module_, qualifier = Nothing, exposed = Just (exposedFor (item.name /= ref.name || isUnion item) item), all = False })

                                                        TypeName ->
                                                            Dict.get ref.name p.types
                                                                |> Maybe.map (\_ -> { module_ = i.module_, qualifier = Nothing, exposed = Just (ExposedType ref.name False), all = False })

                                                Nothing ->
                                                    Just { module_ = i.module_, qualifier = Nothing, exposed = Nothing, all = True }

                                        Items _ ->
                                            Nothing
                                )
                            |> List.head
                in
                case explicit of
                    Just need ->
                        Just need

                    Nothing ->
                        open


{-| Writes `module_.` in front of a name the code uses unqualified (imports have no
`exposing` and no alias, see elm/review/src/QualifiedImports.elm).
-}
qualifyRef : String -> Ref -> { line : Int, column : Int, length : Int, text : String }
qualifyRef module_ ref =
    { line = ref.line, column = ref.column, length = 0, text = module_ ++ "." }


qualifierOf : ImportLine -> String
qualifierOf i =
    Maybe.withDefault i.module_ i.alias_


{-| Whether an exposed name of module `module_` gives the unqualified name `ref`.
-}
gives : Dict String Parsed -> String -> Ref -> Exposed -> Bool
gives imported module_ ref exposed =
    case ( ref.namespace, exposed ) of
        ( ValueName, ExposedValue name ) ->
            name == ref.name

        ( ValueName, ExposedOperator name ) ->
            name == ref.name

        ( ValueName, ExposedType name withCtors ) ->
            -- A record alias's constructor, or one of a type's (when they're exposed: a
            -- package's are taken to be).
            name
                == ref.name
                || (withCtors
                        && (case Dict.get module_ imported of
                                Just p ->
                                    Dict.get ref.name p.values == Just name

                                Nothing ->
                                    True
                           )
                   )

        ( TypeName, ExposedType name _ ) ->
            name == ref.name

        ( TypeName, _ ) ->
            False


{-| What to import for `ref`, which `exposed` gives: a type for its name, with its
constructors for one of them.
-}
forRef : Ref -> Exposed -> Exposed
forRef ref exposed =
    case exposed of
        ExposedType name True ->
            ExposedType name (ref.namespace == ValueName && ref.name /= name)

        _ ->
            exposed


{-| Imports what the moved code needs into the target, and says how to rewrite each
qualifier the code writes (`Nothing`: drop it, for the target's own names).
-}
addNeeds : List Need -> String -> Work -> ( Work, Dict String (Maybe String) )
addNeeds needs targetName work =
    let
        byModule : List ( String, List Need )
        byModule =
            needs
                |> List.map .module_
                |> dedupe
                |> List.map (\m -> ( m, List.filter (\n -> n.module_ == m) needs ))
    in
    List.foldl
        (\( module_, moduleNeeds ) ( w, rewrites ) ->
            let
                qualifiers : List String
                qualifiers =
                    List.filterMap .qualifier moduleNeeds |> dedupe

                exposed : List Exposed
                exposed =
                    List.filterMap .exposed moduleNeeds |> mergeExposed
            in
            if module_ == targetName then
                ( w, List.foldl (\q -> Dict.insert q Nothing) rewrites qualifiers )

            else if List.any .all moduleNeeds then
                ( addOpenImport module_ (List.head qualifiers |> Maybe.andThen (aliasFor module_)) w, rewrites )

            else
                let
                    ( w2, qualifier ) =
                        addImport module_ (List.head qualifiers |> Maybe.andThen (aliasFor module_)) exposed w
                in
                ( w2
                , List.foldl
                    (\q acc ->
                        if q == qualifier then
                            acc

                        else
                            Dict.insert q (Just qualifier) acc
                    )
                    rewrites
                    qualifiers
                )
        )
        ( work, Dict.empty )
        byModule


aliasFor : String -> String -> Maybe String
aliasFor module_ qualifier =
    if qualifier == module_ then
        Nothing

    else
        Just qualifier


mergeExposed : List Exposed -> List Exposed
mergeExposed list =
    List.foldl
        (\x acc ->
            case x of
                ExposedType name withCtors ->
                    if List.any (\y -> exposedName y == name) acc then
                        List.map
                            (\y ->
                                if exposedName y == name then
                                    widest y (ExposedType name withCtors)

                                else
                                    y
                            )
                            acc

                    else
                        acc ++ [ x ]

                _ ->
                    if List.member x acc then
                        acc

                    else
                        acc ++ [ x ]
        )
        []
        list


{-| Makes the module import `module_` (with the alias, when it has to be imported anew)
exposing `exposed` too. Gives the qualifier the module writes it with.
-}
addImport : String -> Maybe String -> List Exposed -> Work -> ( Work, String )
addImport module_ alias_ exposed w =
    case List.filter (\i -> i.line.module_ == module_ && i.state /= Removed) w.imports |> List.head of
        Just existing ->
            let
                line : ImportLine
                line =
                    existing.line

                newExposing : Exposing
                newExposing =
                    withExposed exposed line.exposing_
            in
            ( if newExposing == line.exposing_ then
                w

              else
                { w
                    | imports =
                        List.map
                            (\i ->
                                if i.line.first == line.first then
                                    { line = { line | exposing_ = newExposing }, state = Changed }

                                else
                                    i
                            )
                            w.imports
                }
            , qualifierOf line
            )

        Nothing ->
            case List.filter (\i -> i.module_ == module_) w.added |> List.head of
                Just existing ->
                    ( { w
                        | added =
                            List.map
                                (\i ->
                                    if i.module_ == module_ then
                                        { i | exposing_ = withExposed exposed i.exposing_, alias_ = oneOf i.alias_ alias_ }

                                    else
                                        i
                                )
                                w.added
                      }
                    , qualifierOf { existing | alias_ = oneOf existing.alias_ alias_ }
                    )

                Nothing ->
                    let
                        line : ImportLine
                        line =
                            { module_ = module_, alias_ = alias_, exposing_ = Items exposed, first = -1, last = -1 }
                    in
                    ( { w | added = w.added ++ [ line ] }, qualifierOf line )


oneOf : Maybe a -> Maybe a -> Maybe a
oneOf a b =
    case a of
        Just _ ->
            a

        Nothing ->
            b


addOpenImport : String -> Maybe String -> Work -> Work
addOpenImport module_ alias_ w =
    if List.any (\i -> i.line.module_ == module_ && i.state /= Removed) w.imports then
        w
            |> (\w2 ->
                    { w2
                        | imports =
                            List.map
                                (\i ->
                                    if i.line.module_ == module_ && i.line.exposing_ /= Open then
                                        { line = (\l -> { l | exposing_ = Open }) i.line, state = Changed }

                                    else
                                        i
                                )
                                w2.imports
                    }
               )

    else
        { w | added = w.added ++ [ { module_ = module_, alias_ = alias_, exposing_ = Open, first = -1, last = -1 } ] }


withExposed : List Exposed -> Exposing -> Exposing
withExposed exposed exposing_ =
    case exposing_ of
        Open ->
            Open

        Items items ->
            Items (mergeExposed (items ++ exposed))


rewriteRef : Dict String (Maybe String) -> Ref -> Maybe { line : Int, column : Int, length : Int, text : String }
rewriteRef rewrites ref =
    case ref.qualifier of
        Just qualifier ->
            case Dict.get qualifier rewrites of
                Just (Just newQualifier) ->
                    Just { line = ref.line, column = ref.column, length = String.length qualifier, text = newQualifier }

                Just Nothing ->
                    Just { line = ref.line, column = ref.column, length = String.length qualifier + 1, text = "" }

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


{-| Takes away the imports (and the exposed names) that the moved code used and nothing
left uses.
-}
pruneImports : List Need -> List Ref -> Work -> Work
pruneImports needs refs w =
    let
        qualifiersUsed : Set String
        qualifiersUsed =
            List.filterMap .qualifier refs |> Set.fromList

        unqualified : List Ref
        unqualified =
            List.filter (\ref -> ref.qualifier == Nothing) refs

        stillGives : ImportLine -> Exposed -> Bool
        stillGives line x =
            List.any (\ref -> gives Dict.empty line.module_ ref x) unqualified
                -- A type's constructors may be used without its name: keep those.
                || (case x of
                        ExposedType _ True ->
                            True

                        _ ->
                            False
                   )
    in
    { w
        | imports =
            List.map
                (\i ->
                    let
                        line : ImportLine
                        line =
                            i.line

                        used : List Need
                        used =
                            List.filter (\n -> n.module_ == line.module_) needs
                    in
                    if List.isEmpty used || i.state == Removed then
                        i

                    else
                        case line.exposing_ of
                            Open ->
                                i

                            Items items ->
                                let
                                    usedNames : List Exposed
                                    usedNames =
                                        List.filterMap .exposed used

                                    kept : List Exposed
                                    kept =
                                        List.filter (\x -> not (List.any (\u -> exposedName u == exposedName x) usedNames) || stillGives line x) items
                                in
                                if List.isEmpty kept && not (Set.member (qualifierOf line) qualifiersUsed) then
                                    { i | state = Removed }

                                else if kept /= items then
                                    { line = { line | exposing_ = Items kept }, state = Changed }

                                else
                                    i
                )
                w.imports
    }



-- MODULES THAT USE WHAT MOVED


{-| Changes a module that imports the source to use what moved from the target
(`targetName`) instead. In the target itself, what moved is its own: qualifiers go.
-}
updateImporter : String -> Moved -> String -> Work -> Work
updateImporter sourceName moved targetName w =
    let
        parsed : Parsed
        parsed =
            w.parsed

        isTarget : Bool
        isTarget =
            parsed.name == targetName

        sourceImports : List ImportLine
        sourceImports =
            List.filter (\i -> i.module_ == sourceName) parsed.imports

        sourceQualifiers : Set String
        sourceQualifiers =
            Set.fromList (List.map qualifierOf sourceImports)

        isMoved : Ref -> Bool
        isMoved ref =
            case ref.namespace of
                ValueName ->
                    Dict.member ref.name moved.values

                TypeName ->
                    Dict.member ref.name moved.types

        refs : List ( Item, Ref )
        refs =
            List.concatMap (\item -> List.map (Tuple.pair item) item.refs) parsed.items

        qualified : List Ref
        qualified =
            refs
                |> List.filterMap
                    (\( _, ref ) ->
                        case ref.qualifier of
                            Just q ->
                                if Set.member q sourceQualifiers && isMoved ref then
                                    Just ref

                                else
                                    Nothing

                            Nothing ->
                                Nothing
                    )

        -- What it uses unqualified, through the source's `exposing`.
        exposedUses : List Exposed
        exposedUses =
            refs
                |> List.filterMap
                    (\( item, ref ) ->
                        if ref.qualifier == Nothing && ownerIn parsed item.bound ref == Nothing && not (ref.namespace == ValueName && Set.member ref.name item.bound) && isMoved ref then
                            if List.any (\i -> exposesMoved moved ref i.exposing_) sourceImports then
                                movedOwner moved ref |> Maybe.map (\owner -> exposedFor (owner.name /= ref.name || (ref.namespace == ValueName && isUnion owner)) owner)

                            else
                                Nothing

                        else
                            Nothing
                    )
                |> mergeExposed

        movedNames : Set String
        movedNames =
            Set.fromList (List.map .name moved.items)

        ( withTarget, targetQualifier ) =
            if isTarget then
                ( w, "" )

            else if List.isEmpty qualified && List.isEmpty exposedUses then
                ( w, targetName )

            else
                addImport targetName Nothing exposedUses w

        rewritten : Work
        rewritten =
            { withTarget
                | inline =
                    withTarget.inline
                        ++ List.map
                            (\ref ->
                                let
                                    q : String
                                    q =
                                        Maybe.withDefault "" ref.qualifier
                                in
                                if isTarget then
                                    { line = ref.line, column = ref.column, length = String.length q + 1, text = "" }

                                else
                                    { line = ref.line, column = ref.column, length = String.length q, text = targetQualifier }
                            )
                            qualified
            }

        remainingQualifiers : Set String
        remainingQualifiers =
            refs
                |> List.filterMap
                    (\( _, ref ) ->
                        case ref.qualifier of
                            Just q ->
                                if isMoved ref && Set.member q sourceQualifiers then
                                    Nothing

                                else
                                    Just q

                            Nothing ->
                                Nothing
                    )
                |> Set.fromList

        touched : Bool
        touched =
            not (List.isEmpty qualified) || not (List.isEmpty exposedUses)
    in
    if not touched && not (List.any (\i -> exposesAnyMoved movedNames i.exposing_) sourceImports) then
        w

    else
        { rewritten
            | imports =
                List.map
                    (\i ->
                        if i.line.module_ /= sourceName || i.state == Removed then
                            i

                        else
                            let
                                line : ImportLine
                                line =
                                    i.line
                            in
                            case line.exposing_ of
                                Open ->
                                    i

                                Items items ->
                                    let
                                        kept : List Exposed
                                        kept =
                                            List.filter (\x -> not (Set.member (exposedName x) movedNames)) items
                                    in
                                    if List.isEmpty kept && not (Set.member (qualifierOf line) remainingQualifiers) then
                                        { i | state = Removed }

                                    else if kept /= items then
                                        { line = { line | exposing_ = Items kept }, state = Changed }

                                    else
                                        i
                    )
                    rewritten.imports
        }


exposesAnyMoved : Set String -> Exposing -> Bool
exposesAnyMoved movedNames exposing_ =
    case exposing_ of
        Open ->
            False

        Items items ->
            List.any (\x -> Set.member (exposedName x) movedNames) items


movedOwner : Moved -> Ref -> Maybe Item
movedOwner moved ref =
    (case ref.namespace of
        ValueName ->
            Dict.get ref.name moved.values

        TypeName ->
            Dict.get ref.name moved.types
    )
        |> Maybe.andThen (\owner -> List.filter (\item -> item.name == owner) moved.items |> List.head)


exposesMoved : Moved -> Ref -> Exposing -> Bool
exposesMoved moved ref exposing_ =
    case exposing_ of
        Open ->
            True

        Items items ->
            case movedOwner moved ref of
                Just owner ->
                    List.any
                        (\x ->
                            case x of
                                ExposedType name withCtors ->
                                    name == owner.name && (ref.namespace == TypeName || ref.name == owner.name || withCtors)

                                ExposedValue name ->
                                    name == ref.name

                                ExposedOperator _ ->
                                    False
                        )
                        items

                Nothing ->
                    False



-- WRITING THE TEXT


applyInline : List { line : Int, column : Int, length : Int, text : String } -> Array String -> Array String
applyInline edits lines =
    edits
        |> List.sortBy (\e -> ( e.line, -e.column ))
        |> List.foldl
            (\e acc ->
                case Array.get e.line acc of
                    Just text ->
                        Array.set e.line (String.left e.column text ++ e.text ++ String.dropLeft (e.column + e.length) text) acc

                    Nothing ->
                        acc
            )
            lines


render : Bool -> String -> Work -> String
render isNew targetName w =
    if isNew && w.parsed.name == targetName then
        renderNew targetName w

    else
        let
            lines : Array String
            lines =
                applyInline w.inline w.parsed.lines

            importAt : Dict Int { line : ImportLine, state : ImportState }
            importAt =
                Dict.fromList (List.map (\i -> ( i.line.first, i )) w.imports)

            insertAt : Int
            insertAt =
                case List.reverse w.parsed.imports of
                    last :: _ ->
                        last.last + 1

                    [] ->
                        List.head w.parsed.items |> Maybe.map .first |> Maybe.withDefault (Array.length lines)

            addedText : List String
            addedText =
                if List.isEmpty w.added then
                    []

                else
                    List.map renderImport w.added
                        ++ (if List.isEmpty w.parsed.imports then
                                [ "", "" ]

                            else
                                []
                           )

            isRemoved : Int -> Bool
            isRemoved n =
                List.any (\( a, b ) -> a <= n && n <= b) w.removed

            go : Int -> List String -> List String
            go n acc =
                if n >= Array.length lines then
                    if n == insertAt then
                        List.reverse acc ++ addedText

                    else
                        List.reverse acc

                else
                    let
                        withAdded : List String
                        withAdded =
                            if n == insertAt then
                                List.reverse addedText ++ acc

                            else
                                acc
                    in
                    case Dict.get n importAt of
                        Just i ->
                            case i.state of
                                Unchanged ->
                                    go (n + 1) (Maybe.withDefault "" (Array.get n lines) :: withAdded)

                                Changed ->
                                    go (i.line.last + 1) (renderImport i.line :: withAdded)

                                Removed ->
                                    go (i.line.last + 1) withAdded

                        Nothing ->
                            if isRemoved n then
                                go (n + 1) withAdded

                            else
                                go (n + 1) (Maybe.withDefault "" (Array.get n lines) :: withAdded)

            body : String
            body =
                String.join "\n" (go 0 [])
                    ++ String.concat (List.map (\chunk -> "\n\n\n" ++ chunk) w.appended)
                    ++ "\n"
        in
        if w.exposingChanged then
            replaceHeaderExposing w.exposing_ body

        else
            body


renderNew : String -> Work -> String
renderNew targetName w =
    String.join "\n"
        ([ "module " ++ targetName ++ " exposing " ++ renderExposing w.exposing_, "" ]
            ++ List.map renderImport w.added
            ++ List.concatMap (\chunk -> [ "", "", chunk ]) w.appended
        )
        ++ "\n"


renderImport : ImportLine -> String
renderImport line =
    "import "
        ++ line.module_
        ++ (case line.alias_ of
                Just a ->
                    " as " ++ a

                Nothing ->
                    ""
           )
        ++ (case line.exposing_ of
                Items [] ->
                    ""

                other ->
                    " exposing " ++ renderExposing other
           )


renderExposing : Exposing -> String
renderExposing exposing_ =
    case exposing_ of
        Open ->
            "(..)"

        Items items ->
            "(" ++ String.join ", " (List.map renderExposed items) ++ ")"


{-| One name a line, as a module line that was written that way keeps them.
-}
renderExposingLines : Exposing -> String
renderExposingLines exposing_ =
    case exposing_ of
        Items (first :: rest) ->
            "( " ++ renderExposed first ++ String.concat (List.map (\x -> "\n    , " ++ renderExposed x) rest) ++ "\n    )"

        _ ->
            renderExposing exposing_


renderExposed : Exposed -> String
renderExposed x =
    case x of
        ExposedValue name ->
            name

        ExposedOperator name ->
            "(" ++ name ++ ")"

        ExposedType name True ->
            name ++ "(..)"

        ExposedType name False ->
            name


{-| The module line's `exposing ( ... )` list replaced: the first `exposing` in the text,
its parentheses found by counting. On many lines if it was.
-}
replaceHeaderExposing : Exposing -> String -> String
replaceHeaderExposing exposing_ text =
    case String.indexes "exposing" text |> List.head of
        Just at ->
            let
                open : Int
                open =
                    String.indexes "(" (String.dropLeft at text) |> List.head |> Maybe.map ((+) at) |> Maybe.withDefault at

                close : Int
                close =
                    matching (String.toList (String.dropLeft open text)) 0 open
            in
            String.left open text
                ++ (if String.contains "\n" (String.slice open close text) then
                        renderExposingLines exposing_

                    else
                        renderExposing exposing_
                   )
                ++ String.dropLeft (close + 1) text

        Nothing ->
            text


matching : List Char -> Int -> Int -> Int
matching chars depth at =
    case chars of
        '(' :: rest ->
            matching rest (depth + 1) (at + 1)

        ')' :: rest ->
            if depth == 1 then
                at

            else
                matching rest (depth - 1) (at + 1)

        _ :: rest ->
            matching rest depth (at + 1)

        [] ->
            at



-- IMPORT CYCLES


{-| Refuses the move if a changed module would end up importing itself, through others.
-}
checkCycles : Dict String String -> List ( String, String ) -> Result String (List ( String, String ))
checkCycles texts changed =
    let
        after : Dict String String
        after =
            List.foldl (\( name, text ) -> Dict.insert name text) texts changed

        importsOf : String -> List String
        importsOf name =
            Dict.get name after
                |> Maybe.map (\text -> Code.Index.imports text |> List.map .module_ |> List.filter (\m -> Dict.member m after))
                |> Maybe.withDefault []

        -- A path from `from` back to `start`, if there is one.
        pathBack : String -> List String -> Set String -> String -> ( Maybe (List String), Set String )
        pathBack start path seen from =
            List.foldl
                (\next ( found, seen2 ) ->
                    case found of
                        Just _ ->
                            ( found, seen2 )

                        Nothing ->
                            if next == start then
                                ( Just (List.reverse (next :: path)), seen2 )

                            else if Set.member next seen2 then
                                ( Nothing, seen2 )

                            else
                                pathBack start (next :: path) (Set.insert next seen2) next
                )
                ( Nothing, seen )
                (importsOf from)

        cycle : Maybe (List String)
        cycle =
            changed
                |> List.filterMap (\( name, _ ) -> pathBack name [ name ] Set.empty name |> Tuple.first)
                |> List.head
    in
    case cycle of
        Just path ->
            Err ("That would make modules import each other in a circle: " ++ String.join " → " path ++ ".")

        Nothing ->
            Ok changed



-- RENAMING


{-| Renames the top level `name` of module `module_` (a function, a type or a type alias)
to `newName`: where it is declared, everywhere it is used, in `exposing` lists, and in
every module that uses it. Gives the modules that change, formatted. A custom type's
constructors keep their names.
-}
rename : { module_ : String, name : String, newName : String } -> List ( String, String ) -> Result String (List ( String, String ))
rename { module_, name, newName } modules =
    let
        texts : Dict String String
        texts =
            Dict.fromList modules
    in
    case Dict.get module_ texts |> Maybe.andThen (parse module_) of
        Nothing ->
            Err (module_ ++ " doesn't parse, so nothing in it can be renamed.")

        Just source ->
            case List.filter (\item -> item.name == name) source.items |> List.head of
                Nothing ->
                    Err ("There's no top level " ++ name ++ " in " ++ module_ ++ ".")

                Just item ->
                    case renameProblem source item newName of
                        Just problem ->
                            Err problem

                        Nothing ->
                            renameIn source item newName texts


isTypeItem : Item -> Bool
isTypeItem item =
    case item.kind of
        UnionItem _ ->
            True

        AliasItem _ ->
            True

        ValueItem _ ->
            False

        PortItem ->
            False


renameProblem : Parsed -> Item -> String -> Maybe String
renameProblem source item newName =
    let
        isType : Bool
        isType =
            isTypeItem item

        wellFormed : Bool
        wellFormed =
            case String.uncons newName of
                Just ( first, rest ) ->
                    (if isType then
                        Char.isUpper first

                     else
                        Char.isLower first
                    )
                        && String.all (\c -> Char.isAlphaNum c || c == '_') rest

                Nothing ->
                    False

        taken : Bool
        taken =
            if isType then
                Dict.member newName source.types || (item.kind == AliasItem True && Dict.member newName source.values)

            else
                Dict.member newName source.values
    in
    if newName == item.name then
        Just "That's its name already."

    else if item.kind == PortItem then
        Just "Ports can't be renamed here: the host knows them by name."

    else if not wellFormed then
        Just
            (if isType then
                "A type's name is a capital letter, then letters, digits or _."

             else
                "A function's name is a small letter, then letters, digits or _."
            )

    else if List.member newName keywords then
        Just (newName ++ " is one of Elm's keywords.")

    else if taken then
        Just (source.name ++ " has a " ++ newName ++ " already.")

    else
        Nothing


keywords : List String
keywords =
    [ "if", "then", "else", "case", "of", "let", "in", "type", "module", "where", "import", "exposing", "as", "port", "alias", "infix" ]


{-| Whether a name used somewhere names the renamed declaration, once it is known to come
from its module: a type's name, or a function's (or a record alias's constructor).
-}
namesItem : Item -> Ref -> Bool
namesItem item ref =
    ref.name
        == item.name
        && (case ( ref.namespace, item.kind ) of
                ( TypeName, UnionItem _ ) ->
                    True

                ( TypeName, AliasItem _ ) ->
                    True

                ( TypeName, ValueItem _ ) ->
                    False

                ( TypeName, PortItem ) ->
                    False

                ( ValueName, UnionItem _ ) ->
                    False

                ( ValueName, AliasItem isRecordAlias ) ->
                    isRecordAlias

                ( ValueName, ValueItem _ ) ->
                    True

                ( ValueName, PortItem ) ->
                    True
           )


renameExposed : Item -> String -> Exposing -> Exposing
renameExposed item newName exposing_ =
    case exposing_ of
        Open ->
            Open

        Items items ->
            Items
                (List.map
                    (\x ->
                        case x of
                            ExposedType n withCtors ->
                                if n == item.name && isTypeItem item then
                                    ExposedType newName withCtors

                                else
                                    x

                            ExposedValue n ->
                                if n == item.name && not (isTypeItem item) then
                                    ExposedValue newName

                                else
                                    x

                            ExposedOperator _ ->
                                x
                    )
                    items
                )


renameIn : Parsed -> Item -> String -> Dict String String -> Result String (List ( String, String ))
renameIn source renamed newName texts =
    let
        nameEdit : ( Int, Int ) -> { line : Int, column : Int, length : Int, text : String }
        nameEdit ( line, column ) =
            { line = line, column = column, length = String.length renamed.name, text = newName }

        sourceEdits : List { line : Int, column : Int, length : Int, text : String }
        sourceEdits =
            List.map nameEdit renamed.names
                ++ List.concatMap
                    (\item ->
                        item.refs
                            |> List.filter (\ref -> ownerIn source item.bound ref == Just renamed.name && namesItem renamed ref)
                            |> List.map (\ref -> nameEdit ( ref.line, ref.column ))
                    )
                    source.items

        sourceExposing : Exposing
        sourceExposing =
            renameExposed renamed newName source.exposing_

        sourceWork : Work
        sourceWork =
            startWork source
                |> (\w -> { w | inline = sourceEdits, exposing_ = sourceExposing, exposingChanged = sourceExposing /= source.exposing_ })

        mayUse : String -> Code.Index.Import -> Bool
        mayUse text i =
            case i.exposing_ of
                Code.Index.ExposesAll ->
                    True

                Code.Index.ExposesSome names _ ->
                    List.member renamed.name names || String.contains (Maybe.withDefault i.module_ i.alias_ ++ "." ++ renamed.name) text

                Code.Index.ExposesNone ->
                    String.contains (Maybe.withDefault i.module_ i.alias_ ++ "." ++ renamed.name) text

        importers : List String
        importers =
            Dict.toList texts
                |> List.filter
                    (\( name, text ) ->
                        name /= source.name && List.any (mayUse text) (List.filter (\i -> i.module_ == source.name) (Code.Index.imports text))
                    )
                |> List.map Tuple.first

        importerResults : List (Result String Work)
        importerResults =
            List.map
                (\name ->
                    case Dict.get name texts |> Maybe.andThen (parse name) of
                        Just parsed ->
                            renameInImporter source.name renamed newName parsed

                        Nothing ->
                            Err (name ++ " uses " ++ source.name ++ " but doesn't parse, so it can't be changed to match.")
                )
                importers
    in
    combine importerResults
        |> Result.andThen
            (\works ->
                (sourceWork :: List.filter isChanged works)
                    |> List.map
                        (\w ->
                            case Formatter.format (render False "" w) of
                                Just formatted ->
                                    Ok ( w.parsed.name, formatted )

                                Nothing ->
                                    Err ("Renaming it would leave " ++ w.parsed.name ++ " not parsing, so nothing was changed. That's a bug in the rename.")
                        )
                    |> combine
            )


renameInImporter : String -> Item -> String -> Parsed -> Result String Work
renameInImporter sourceName renamed newName parsed =
    let
        sourceImports : List ImportLine
        sourceImports =
            List.filter (\i -> i.module_ == sourceName) parsed.imports

        qualifiers : Set String
        qualifiers =
            Set.fromList (List.map qualifierOf sourceImports)

        exposesIt : Exposing -> Bool
        exposesIt exposing_ =
            case exposing_ of
                Open ->
                    True

                Items items ->
                    List.any
                        (\x ->
                            case x of
                                ExposedType n _ ->
                                    n == renamed.name && isTypeItem renamed

                                ExposedValue n ->
                                    n == renamed.name && not (isTypeItem renamed)

                                ExposedOperator _ ->
                                    False
                        )
                        items

        unqualified : Bool
        unqualified =
            List.any (\i -> exposesIt i.exposing_) sourceImports

        edits : List { line : Int, column : Int, length : Int, text : String }
        edits =
            List.concatMap
                (\item ->
                    item.refs
                        |> List.filterMap
                            (\ref ->
                                if not (namesItem renamed ref) then
                                    Nothing

                                else
                                    case ref.qualifier of
                                        Just q ->
                                            if Set.member q qualifiers then
                                                Just { line = ref.line, column = ref.column + String.length q + 1, length = String.length renamed.name, text = newName }

                                            else
                                                Nothing

                                        Nothing ->
                                            if unqualified && ownerIn parsed item.bound ref == Nothing && not (ref.namespace == ValueName && Set.member ref.name item.bound) then
                                                Just { line = ref.line, column = ref.column, length = String.length renamed.name, text = newName }

                                            else
                                                Nothing
                            )
                )
                parsed.items

        clash : Bool
        clash =
            unqualified
                && (if isTypeItem renamed then
                        Dict.member newName parsed.types

                    else
                        Dict.member newName parsed.values
                   )

        work : Work
        work =
            startWork parsed
    in
    if clash then
        Err (parsed.name ++ " has its own " ++ newName ++ " and uses " ++ renamed.name ++ " unqualified, so the new name would clash there.")

    else
        Ok
            { work
                | inline = edits
                , imports =
                    List.map
                        (\i ->
                            if i.line.module_ == sourceName then
                                let
                                    line : ImportLine
                                    line =
                                        i.line

                                    exposing_ : Exposing
                                    exposing_ =
                                        renameExposed renamed newName line.exposing_
                                in
                                if exposing_ /= line.exposing_ then
                                    { line = { line | exposing_ = exposing_ }, state = Changed }

                                else
                                    i

                            else
                                i
                        )
                        work.imports
            }
