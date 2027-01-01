module Interpreter.Syntax exposing (Constructor(..), Module, code, load)

{-| Makes the code the interpreter runs out of a module's source text: names are looked up and
operators put in order. Nothing is type checked, as the source is that of the running program.
-}

import Compiler.Core.Annotation
import Compiler.IR.Source
import Compiler.Parse.Module
import Dict exposing (Dict)
import Hex
import Interpreter.Native
import Interpreter.Types
import Set exposing (Set)


type alias Module =
    { name : String
    , values : Dict String Compiler.IR.Source.ValueData
    , constructors : Dict String Constructor

    -- What the module's `exposing` names.
    , exposed : Set String

    -- The module each name without a module in front comes from, and each of a module that is called as one of
    -- elm/core's here, such as "Maybe.traverse".
    , names : Dict String String

    -- The modules by what they are called here.
    , imports : Dict String String
    }


type Constructor
    = VariantOf Int
    | RecordOf (List String)


at : Compiler.Core.Annotation.Located a -> a
at (Compiler.Core.Annotation.At _ value) =
    value


region : Compiler.Core.Annotation.Region -> Interpreter.Types.Region
region (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) (Compiler.Core.Annotation.Position endRow endColumn)) =
    { row = row, column = column, endRow = endRow, endColumn = endColumn }



-- MODULES


{-| A module from its text, in one piece. `others` gives a module whose names this one uses without
saying which they are (`exposing (..)`), so those are loaded with it.
-}
load : (String -> Maybe Module) -> String -> String -> Result (List String) Module
load others name text =
    case Compiler.Parse.Module.fromByteString (projectType name) text of
        Ok (Compiler.IR.Source.Module data) ->
            let
                imports : List { module_ : String, alias_ : Maybe String, exposing_ : Compiler.IR.Source.Exposing }
                imports =
                    List.map
                        (\(Compiler.IR.Source.Import ( _, imported ) alias_ ( _, exposing_ )) ->
                            { module_ = at imported, alias_ = Maybe.map Tuple.second alias_, exposing_ = exposing_ }
                        )
                        data.imports
                        |> List.filter (\{ module_ } -> module_ /= name && not (isKernel module_))

                missing : List String
                missing =
                    List.filter
                        (\import_ ->
                            (needsModule import_.exposing_ || isBesideCore import_) && others import_.module_ == Nothing
                        )
                        imports
                        |> List.map .module_

                values : Dict String Compiler.IR.Source.ValueData
                values =
                    List.map
                        (\value -> at value |> (\(Compiler.IR.Source.Value v) -> ( at (Tuple.second v.name), v )))
                        data.values
                        |> Dict.fromList

                constructors : Dict String Constructor
                constructors =
                    List.concatMap unionConstructors data.unions
                        ++ List.filterMap aliasConstructor data.aliases
                        |> Dict.fromList

                own : Dict String String
                own =
                    List.map (\key -> ( key, name )) (Dict.keys values ++ Dict.keys constructors) |> Dict.fromList
            in
            if List.isEmpty missing then
                Ok
                    { name = name
                    , values = values
                    , constructors = constructors
                    , exposed = exposedNames (Set.fromList (Dict.keys own)) data.unions (at data.exports)
                    , names =
                        List.concatMap (importedNames others) imports
                            ++ List.concatMap (besideCore others) (List.filter isBesideCore imports)
                            |> Dict.fromList
                            |> Dict.union own
                    , imports =
                        List.map
                            (\import_ ->
                                case import_.alias_ of
                                    Just alias_ ->
                                        ( alias_, import_.module_ )

                                    Nothing ->
                                        ( import_.module_, import_.module_ )
                            )
                            (List.filter (\import_ -> not (isBesideCore import_)) imports)
                            |> Dict.fromList
                    }

            else
                Err missing

        Err _ ->
            Err []


{-| `import Extra.Maybe as Maybe`: both that module's names and those of elm/core's Maybe are `Maybe.` something.
-}
isBesideCore : { a | module_ : String, alias_ : Maybe String } -> Bool
isBesideCore { module_, alias_ } =
    case alias_ of
        Just name ->
            name /= module_ && Interpreter.Native.isCoreModule name && not (Interpreter.Native.isCoreModule module_)

        Nothing ->
            False


besideCore : (String -> Maybe Module) -> { a | module_ : String, alias_ : Maybe String } -> List ( String, String )
besideCore others import_ =
    case others import_.module_ of
        Just module_ ->
            List.map
                (\name -> ( Maybe.withDefault "" import_.alias_ ++ "." ++ name, import_.module_ ))
                (Set.toList module_.exposed)

        Nothing ->
            []


{-| elm/core's own modules may use kernel code and don't import themselves.
-}
projectType : String -> Compiler.Parse.Module.ProjectType
projectType name =
    if Interpreter.Native.isCoreModule name then
        Compiler.Parse.Module.Package ( "elm", "core" )

    else
        Compiler.Parse.Module.Application


isKernel : String -> Bool
isKernel name =
    String.startsWith "Elm.Kernel." name || String.startsWith "Eco.Kernel." name


needsModule : Compiler.IR.Source.Exposing -> Bool
needsModule exposing_ =
    case exposing_ of
        Compiler.IR.Source.Open _ _ ->
            True

        Compiler.IR.Source.Explicit list ->
            List.any
                (\( _, item ) ->
                    case item of
                        Compiler.IR.Source.Upper _ ( _, Compiler.IR.Source.Public _ ) ->
                            True

                        _ ->
                            False
                )
                (at list)


unionConstructors : Compiler.Core.Annotation.Located Compiler.IR.Source.Union -> List ( String, Constructor )
unionConstructors union =
    let
        (Compiler.IR.Source.Union _ _ first rest) =
            at union
    in
    List.map (\( _, ( name, arguments ) ) -> ( at name, VariantOf (List.length arguments) )) (first :: rest)


aliasConstructor : Compiler.Core.Annotation.Located Compiler.IR.Source.Alias -> Maybe ( String, Constructor )
aliasConstructor located =
    let
        (Compiler.IR.Source.Alias alias_) =
            at located
    in
    case at (Tuple.second alias_.tipe) of
        Compiler.IR.Source.TRecord fields _ ->
            Just
                ( at (Tuple.second alias_.name)
                , RecordOf (List.map (\( _, ( ( _, field ), _ ) ) -> at field) fields)
                )

        _ ->
            Nothing


exposedNames :
    Set String
    -> List (Compiler.Core.Annotation.Located Compiler.IR.Source.Union)
    -> Compiler.IR.Source.Exposing
    -> Set String
exposedNames own unions exposing_ =
    case exposing_ of
        Compiler.IR.Source.Open _ _ ->
            own

        Compiler.IR.Source.Explicit list ->
            List.concatMap (\( _, item ) -> exposedItem (variantsIn unions) item) (at list) |> Set.fromList


variantsIn : List (Compiler.Core.Annotation.Located Compiler.IR.Source.Union) -> String -> List String
variantsIn unions typeName =
    List.concatMap
        (\union ->
            case at union of
                Compiler.IR.Source.Union ( _, name ) _ _ _ ->
                    if at name == typeName then
                        List.map Tuple.first (unionConstructors union)

                    else
                        []
        )
        unions


exposedItem : (String -> List String) -> Compiler.IR.Source.Exposed -> List String
exposedItem variants item =
    case item of
        Compiler.IR.Source.Lower name ->
            [ at name ]

        Compiler.IR.Source.Upper name ( _, Compiler.IR.Source.Public _ ) ->
            -- The type's name too, for whoever imports `T(..)` by it.
            (at name ++ "(..)") :: variants (at name)

        Compiler.IR.Source.Upper name ( _, Compiler.IR.Source.Private ) ->
            [ at name ]

        Compiler.IR.Source.Operator _ _ ->
            []


importedNames :
    (String -> Maybe Module)
    -> { a | module_ : String, exposing_ : Compiler.IR.Source.Exposing }
    -> List ( String, String )
importedNames others import_ =
    case import_.exposing_ of
        Compiler.IR.Source.Open _ _ ->
            case others import_.module_ of
                Just module_ ->
                    Set.toList module_.exposed |> List.map (\name -> ( name, import_.module_ ))

                Nothing ->
                    []

        Compiler.IR.Source.Explicit list ->
            List.concatMap
                (\( _, item ) ->
                    exposedItem
                        (\_ ->
                            -- All the variants the module exposes: more than those of the one
                            -- type, but a name the module uses is one of the type's.
                            case others import_.module_ of
                                Just module_ ->
                                    Dict.keys module_.constructors
                                        |> List.filter (\name -> Set.member name module_.exposed)

                                Nothing ->
                                    []
                        )
                        item
                )
                (at list)
                |> List.map (\name -> ( name, import_.module_ ))



-- CODE


{-| A top-level value or function.
-}
code : Module -> Compiler.IR.Source.ValueData -> Interpreter.Types.Code
code module_ value =
    function module_ (rowOf (Tuple.second value.name)) Set.empty value.args (Tuple.second value.body)


rowOf : Compiler.Core.Annotation.Located a -> Int
rowOf (Compiler.Core.Annotation.At place _) =
    (region place).row


function :
    Module
    -> Int
    -> Set String
    -> List (Compiler.IR.Source.C1 Compiler.IR.Source.Pattern)
    -> Compiler.IR.Source.Expr
    -> Interpreter.Types.Code
function module_ row locals arguments body =
    let
        parameters : List Interpreter.Types.Pattern
        parameters =
            List.map (\( _, argument ) -> pattern argument) arguments
    in
    { module_ = module_.name
    , row = row
    , parameters = parameters
    , body = expression module_ (List.foldl addNames locals parameters) body
    }


addNames : Interpreter.Types.Pattern -> Set String -> Set String
addNames pattern_ names =
    case pattern_ of
        Interpreter.Types.Anything ->
            names

        Interpreter.Types.Named name ->
            Set.insert name names

        Interpreter.Types.Fields fields ->
            List.foldl Set.insert names fields

        Interpreter.Types.Alias inner name ->
            addNames inner (Set.insert name names)

        Interpreter.Types.TuplePattern items ->
            List.foldl addNames names items

        Interpreter.Types.ListPattern items ->
            List.foldl addNames names items

        Interpreter.Types.ConsPattern first rest ->
            addNames first (addNames rest names)

        Interpreter.Types.VariantPattern _ arguments ->
            List.foldl addNames names arguments

        Interpreter.Types.LiteralPattern _ ->
            names


pattern : Compiler.IR.Source.Pattern -> Interpreter.Types.Pattern
pattern located =
    case at located of
        Compiler.IR.Source.PAnything _ ->
            Interpreter.Types.Anything

        Compiler.IR.Source.PVar name ->
            Interpreter.Types.Named name

        Compiler.IR.Source.PRecord ( _, fields ) ->
            Interpreter.Types.Fields (List.map (\( _, field ) -> at field) fields)

        Compiler.IR.Source.PAlias ( _, inner ) ( _, name ) ->
            Interpreter.Types.Alias (pattern inner) (at name)

        Compiler.IR.Source.PUnit _ ->
            Interpreter.Types.Anything

        Compiler.IR.Source.PTuple ( _, first ) ( _, second ) rest ->
            Interpreter.Types.TuplePattern
                (pattern first :: pattern second :: List.map (\( _, item ) -> pattern item) rest)

        Compiler.IR.Source.PCtor _ name arguments ->
            variantPattern name arguments

        Compiler.IR.Source.PCtorQual _ _ name arguments ->
            variantPattern name arguments

        Compiler.IR.Source.PList ( _, items ) ->
            Interpreter.Types.ListPattern (List.map (\( _, item ) -> pattern item) items)

        Compiler.IR.Source.PCons ( _, first ) ( _, rest ) ->
            Interpreter.Types.ConsPattern (pattern first) (pattern rest)

        Compiler.IR.Source.PChr text ->
            Interpreter.Types.LiteralPattern (char text)

        Compiler.IR.Source.PStr text _ ->
            Interpreter.Types.LiteralPattern (Interpreter.Types.String (unescape text))

        Compiler.IR.Source.PInt number _ ->
            Interpreter.Types.LiteralPattern (Interpreter.Types.Int number)

        Compiler.IR.Source.PParens ( _, inner ) ->
            pattern inner

        Compiler.IR.Source.PBadSyntax _ ->
            Interpreter.Types.Anything


variantPattern : String -> List (Compiler.IR.Source.C1 Compiler.IR.Source.Pattern) -> Interpreter.Types.Pattern
variantPattern name arguments =
    case name of
        "True" ->
            Interpreter.Types.LiteralPattern (Interpreter.Types.Bool True)

        "False" ->
            Interpreter.Types.LiteralPattern (Interpreter.Types.Bool False)

        _ ->
            Interpreter.Types.VariantPattern name (List.map (\( _, argument ) -> pattern argument) arguments)


char : String -> Interpreter.Types.Value
char text =
    case String.uncons (unescape text) of
        Just ( first, _ ) ->
            Interpreter.Types.Char first

        Nothing ->
            Interpreter.Types.Char ' '


{-| A string or character literal as the parser keeps it, with its escapes, as the text it stands for.
A character past U+FFFF is two `\\uXXXX` in a row.
-}
unescape : String -> String
unescape text =
    case String.split "\\" text of
        first :: rest ->
            unescapeParts rest [ first ]

        [] ->
            ""


unescapeParts : List String -> List String -> String
unescapeParts parts found =
    case parts of
        [] ->
            List.reverse found |> String.concat

        "" :: next :: rest ->
            -- An escaped backslash
            unescapeParts rest (next :: "\\" :: found)

        "" :: [] ->
            unescapeParts [] ("\\" :: found)

        part :: rest ->
            let
                unit : String -> Int
                unit from =
                    String.slice 1 5 from |> String.toLower |> Hex.fromString |> Result.withDefault 0xFFFD
            in
            case String.left 1 part of
                "n" ->
                    unescapeParts rest (String.dropLeft 1 part :: "\n" :: found)

                "t" ->
                    unescapeParts rest (String.dropLeft 1 part :: "\t" :: found)

                "r" ->
                    unescapeParts rest (String.dropLeft 1 part :: "\u{000D}" :: found)

                "u" ->
                    if unit part >= 0xD800 && unit part < 0xDC00 then
                        case rest of
                            low :: afterLow ->
                                unescapeParts afterLow
                                    (String.dropLeft 5 low
                                        :: String.fromChar
                                            (Char.fromCode
                                                (0x00010000 + (unit part - 0xD800) * 0x0400 + (unit low - 0xDC00))
                                            )
                                        :: found
                                    )

                            [] ->
                                unescapeParts [] found

                    else
                        unescapeParts
                            rest
                            (String.dropLeft 5 part :: String.fromChar (Char.fromCode (unit part)) :: found)

                _ ->
                    -- A quote
                    unescapeParts rest (part :: found)


expression : Module -> Set String -> Compiler.IR.Source.Expr -> Interpreter.Types.Expression
expression module_ locals (Compiler.Core.Annotation.At place node) =
    { region = region place, node = expressionNode module_ locals place node }


expressionNode :
    Module
    -> Set String
    -> Compiler.Core.Annotation.Region
    -> Compiler.IR.Source.Expr_
    -> Interpreter.Types.Node
expressionNode module_ locals place node =
    let
        inner : Compiler.IR.Source.Expr -> Interpreter.Types.Expression
        inner =
            expression module_ locals

        field_ :
            Compiler.IR.Source.C2Eol
                ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String)
                , Compiler.IR.Source.C1 Compiler.IR.Source.Expr
                )
            -> ( String, Interpreter.Types.Expression )
        field_ ( _, ( ( _, name ), ( _, value ) ) ) =
            ( at name, inner value )
    in
    case node of
        Compiler.IR.Source.Chr text ->
            Interpreter.Types.Literal (char text)

        Compiler.IR.Source.Str text _ ->
            Interpreter.Types.Literal (Interpreter.Types.String (unescape text))

        Compiler.IR.Source.Int number _ ->
            Interpreter.Types.Literal (Interpreter.Types.Int number)

        Compiler.IR.Source.Float number _ ->
            Interpreter.Types.Literal (Interpreter.Types.Float number)

        Compiler.IR.Source.Var _ name ->
            if Set.member name locals then
                Interpreter.Types.Local name

            else
                global (Dict.get name module_.names |> Maybe.withDefault (coreHome name)) name

        Compiler.IR.Source.VarQual _ home name ->
            case Dict.get (home ++ "." ++ name) module_.names of
                Just besideCoreModule ->
                    global besideCoreModule name

                Nothing ->
                    global (Dict.get home module_.imports |> Maybe.withDefault home) name

        Compiler.IR.Source.List items _ ->
            Interpreter.Types.ListOf (List.map (\( _, item ) -> inner item) items)

        Compiler.IR.Source.Op symbol ->
            operatorFunction symbol

        Compiler.IR.Source.Negate number ->
            Interpreter.Types.Call
                { region = region place, node = global "Basics" "negate" }
                [ inner number ]

        Compiler.IR.Source.Binops first rest last ->
            binops
                (List.map (\( operand, ( _, symbol ) ) -> ( inner operand, at symbol )) (first :: rest))
                (inner last)
                |> .node

        Compiler.IR.Source.Lambda ( _, arguments ) ( _, body ) ->
            Interpreter.Types.Lambda (function module_ (region place).row locals arguments body)

        Compiler.IR.Source.Call called ( _, first ) rest ->
            Interpreter.Types.Call (inner called) (inner first :: List.map (\( _, argument ) -> inner argument) rest)

        Compiler.IR.Source.If first rest ( _, otherwise ) ->
            List.foldr
                (\( _, ( ( _, condition ), ( _, then_ ) ) ) else_ ->
                    { region = region place, node = Interpreter.Types.If (inner condition) (inner then_) else_ }
                )
                (inner otherwise)
                (first :: rest)
                |> .node

        Compiler.IR.Source.Let definitions _ body ->
            let_ module_ locals (List.map (\( _, definition ) -> at definition) definitions) body

        Compiler.IR.Source.Case _ ( _, value ) branches ->
            Interpreter.Types.Case (inner value)
                (List.map
                    (\( ( _, matched ), ( _, body ) ) ->
                        let
                            matches : Interpreter.Types.Pattern
                            matches =
                                pattern matched
                        in
                        ( matches, expression module_ (addNames matches locals) body )
                    )
                    branches
                )

        Compiler.IR.Source.Accessor field ->
            Interpreter.Types.Lambda
                { module_ = module_.name
                , row = (region place).row
                , parameters = [ Interpreter.Types.Named "record" ]
                , body =
                    { region = region place
                    , node =
                        Interpreter.Types.Access
                            { region = region place, node = Interpreter.Types.Local "record" }
                            field
                    }
                }

        Compiler.IR.Source.Access record field ->
            Interpreter.Types.Access (inner record) (at field)

        Compiler.IR.Source.Update ( _, record ) ( _, ( first, rest ) ) ->
            Interpreter.Types.Update (inner record) (List.map field_ (first :: rest))

        Compiler.IR.Source.Record ( _, fields ) ->
            Interpreter.Types.RecordOf (List.map field_ fields)

        Compiler.IR.Source.Unit ->
            Interpreter.Types.Literal Interpreter.Types.Unit

        Compiler.IR.Source.Tuple ( _, first ) ( _, second ) rest ->
            Interpreter.Types.TupleOf (inner first :: inner second :: List.map (\( _, item ) -> inner item) rest)

        Compiler.IR.Source.Shader _ _ ->
            Interpreter.Types.Broken "a shader"

        Compiler.IR.Source.Parens ( _, content ) ->
            (inner content).node

        Compiler.IR.Source.BadSyntax _ ->
            Interpreter.Types.Broken "code that doesn't parse"


{-| The module of a name that every module knows without an import, but elm/core's own do without.
-}
coreHome : String -> String
coreHome name =
    if name == "Just" || name == "Nothing" then
        "Maybe"

    else if name == "Ok" || name == "Err" then
        "Result"

    else if name == "LE" || name == "BE" then
        "Bytes"

    else
        "Basics"


global : String -> String -> Interpreter.Types.Node
global home name =
    case name of
        "True" ->
            Interpreter.Types.Literal (Interpreter.Types.Bool True)

        "False" ->
            Interpreter.Types.Literal (Interpreter.Types.Bool False)

        _ ->
            Interpreter.Types.Global { module_ = home, name = name, fullName = home ++ "." ++ name }



-- LET


{-| The definitions in an order in which each comes after those it uses. Functions that use each
other go together.
-}
let_ : Module -> Set String -> List Compiler.IR.Source.Def -> Compiler.IR.Source.Expr -> Interpreter.Types.Node
let_ module_ outer definitions body =
    let
        locals : Set String
        locals =
            List.foldl
                (\definition names ->
                    case definition of
                        Compiler.IR.Source.Define name _ _ _ ->
                            Set.insert (at name) names

                        Compiler.IR.Source.Destruct destructured _ ->
                            addNames (pattern destructured) names

                        Compiler.IR.Source.BadDefinition _ ->
                            names
                )
                outer
                definitions

        parts : List Part
        parts =
            List.filterMap
                (\definition ->
                    case definition of
                        Compiler.IR.Source.Define name [] ( _, value ) _ ->
                            Just (valuePart (Interpreter.Types.Named (at name)) (expression module_ locals value))

                        Compiler.IR.Source.Define name arguments ( _, value ) _ ->
                            let
                                made : Interpreter.Types.Code
                                made =
                                    function module_ (rowOf name) locals arguments value
                            in
                            Just
                                { names = Set.singleton (at name)
                                , uses = mentions made.body Set.empty
                                , definition = LetFunction (at name) made
                                }

                        Compiler.IR.Source.Destruct destructured ( _, value ) ->
                            Just (valuePart (pattern destructured) (expression module_ locals value))

                        Compiler.IR.Source.BadDefinition _ ->
                            Nothing
                )
                definitions
    in
    Interpreter.Types.Let (inOrder (List.length parts) parts) (expression module_ locals body)


type alias Part =
    { names : Set String, uses : Set String, definition : Definition }


type Definition
    = LetFunction String Interpreter.Types.Code
    | LetOther Interpreter.Types.Pattern Interpreter.Types.Expression


valuePart : Interpreter.Types.Pattern -> Interpreter.Types.Expression -> Part
valuePart named value =
    { names = addNames named Set.empty, uses = mentions value Set.empty, definition = LetOther named value }


inOrder : Int -> List Part -> List Interpreter.Types.LetPart
inOrder stepsLeft parts =
    if stepsLeft <= 0 then
        letParts parts

    else
        case parts of
            [] ->
                []

            _ ->
                let
                    isUsedBy : Part -> Part -> Bool
                    isUsedBy user part =
                        Set.foldl (\name found -> found || Set.member name user.uses) False part.names

                    -- All the parts a part needs, itself only if it is recursive.
                    needs : Int -> List Part -> List Part -> List Part
                    needs needsLeft waiting found =
                        if needsLeft <= 0 then
                            found

                        else
                            case waiting of
                                [] ->
                                    found

                                part :: rest ->
                                    let
                                        new : List Part
                                        new =
                                            List.filter
                                                (\other ->
                                                    isUsedBy part other
                                                        && not (List.any (\known -> known.names == other.names) found)
                                                )
                                                parts
                                    in
                                    needs (needsLeft - 1) (new ++ rest) (new ++ found)

                    -- One that needs no part but those that need it as well: it goes first, with them.
                    first : List Part -> Maybe (List Part)
                    first candidates =
                        case candidates of
                            [] ->
                                Nothing

                            part :: rest ->
                                let
                                    needed : List Part
                                    needed =
                                        needs (List.length parts + 1) [ part ] []
                                            |> List.filter (\other -> other.names /= part.names)
                                in
                                if
                                    List.all
                                        (\other ->
                                            List.any
                                                (\back -> back.names == part.names)
                                                (needs (List.length parts + 1) [ other ] [])
                                        )
                                        needed
                                then
                                    Just (part :: needed)

                                else
                                    first rest
                in
                case first parts of
                    Just group ->
                        letParts group
                            ++ inOrder
                                (stepsLeft - 1)
                                (List.filter (\part -> not (List.any (\done -> done.names == part.names) group)) parts)

                    Nothing ->
                        -- Only in code that doesn't compile.
                        letParts parts


letParts : List Part -> List Interpreter.Types.LetPart
letParts group =
    let
        functions : List ( String, Interpreter.Types.Code )
        functions =
            List.filterMap
                (\part ->
                    case part.definition of
                        LetFunction name made ->
                            Just ( name, made )

                        LetOther _ _ ->
                            Nothing
                )
                group

        values : List Interpreter.Types.LetPart
        values =
            List.filterMap
                (\part ->
                    case part.definition of
                        LetFunction _ _ ->
                            Nothing

                        LetOther named value ->
                            Just (Interpreter.Types.LetValue named value)
                )
                group
    in
    if List.isEmpty functions then
        values

    else
        Interpreter.Types.LetFunctions functions :: values


{-| The locals an expression uses. Elm has no shadowing, so a name is always the same local.
-}
mentions : Interpreter.Types.Expression -> Set String -> Set String
mentions expression_ found =
    case expression_.node of
        Interpreter.Types.Literal _ ->
            found

        Interpreter.Types.Local name ->
            Set.insert name found

        Interpreter.Types.Global _ ->
            found

        Interpreter.Types.Lambda { body } ->
            mentions body found

        Interpreter.Types.Call called arguments ->
            List.foldl mentions (mentions called found) arguments

        Interpreter.Types.Operator _ left right ->
            mentions right (mentions left found)

        Interpreter.Types.And left right ->
            mentions right (mentions left found)

        Interpreter.Types.Or left right ->
            mentions right (mentions left found)

        Interpreter.Types.If condition then_ else_ ->
            mentions else_ (mentions then_ (mentions condition found))

        Interpreter.Types.Let parts body ->
            List.foldl
                (\part soFar ->
                    case part of
                        Interpreter.Types.LetValue _ value ->
                            mentions value soFar

                        Interpreter.Types.LetFunctions functions ->
                            List.foldl (\( _, made ) names -> mentions made.body names) soFar functions
                )
                (mentions body found)
                parts

        Interpreter.Types.Case value branches ->
            List.foldl (\( _, body ) soFar -> mentions body soFar) (mentions value found) branches

        Interpreter.Types.Access record _ ->
            mentions record found

        Interpreter.Types.Update record fields ->
            List.foldl (\( _, value ) soFar -> mentions value soFar) (mentions record found) fields

        Interpreter.Types.RecordOf fields ->
            List.foldl (\( _, value ) soFar -> mentions value soFar) found fields

        Interpreter.Types.TupleOf items ->
            List.foldl mentions found items

        Interpreter.Types.ListOf items ->
            List.foldl mentions found items

        Interpreter.Types.Broken _ ->
            found



-- OPERATORS


type alias Operands =
    { left : Interpreter.Types.Expression, symbol : String }


{-| The operands and the operators between them, as a tree by precedence.
-}
binops : List ( Interpreter.Types.Expression, String ) -> Interpreter.Types.Expression -> Interpreter.Types.Expression
binops operands last =
    let
        finish : List Operands -> Interpreter.Types.Expression -> Interpreter.Types.Expression
        finish waiting right =
            case waiting of
                [] ->
                    right

                { left, symbol } :: rest ->
                    finish rest (join symbol left right)

        -- `waiting` binds less and less tightly from its top, or as tightly and to the right.
        go : List ( Interpreter.Types.Expression, String ) -> List Operands -> Interpreter.Types.Expression
        go rest waiting =
            case rest of
                [] ->
                    finish waiting last

                ( operand, symbol ) :: after ->
                    push after operand symbol waiting

        push :
            List ( Interpreter.Types.Expression, String )
            -> Interpreter.Types.Expression
            -> String
            -> List Operands
            -> Interpreter.Types.Expression
        push after operand symbol waiting =
            case waiting of
                top :: rest ->
                    if
                        precedence top.symbol
                            > precedence symbol
                            || (precedence top.symbol == precedence symbol && not (isToTheRight symbol))
                    then
                        push after (join top.symbol top.left operand) symbol rest

                    else
                        go after ({ left = operand, symbol = symbol } :: waiting)

                [] ->
                    go after [ { left = operand, symbol = symbol } ]
    in
    go operands []


precedence : String -> Int
precedence symbol =
    case symbol of
        "<|" ->
            0

        "|>" ->
            0

        "||" ->
            2

        "&&" ->
            3

        "==" ->
            4

        "/=" ->
            4

        "<" ->
            4

        ">" ->
            4

        "<=" ->
            4

        ">=" ->
            4

        "|=" ->
            5

        "|." ->
            6

        "::" ->
            5

        "++" ->
            5

        "+" ->
            6

        "-" ->
            6

        "*" ->
            7

        "/" ->
            7

        "//" ->
            7

        "^" ->
            8

        _ ->
            -- << and >>
            9


isToTheRight : String -> Bool
isToTheRight symbol =
    List.member symbol [ "<|", "||", "&&", "::", "++", "^", ">>" ]


join : String -> Interpreter.Types.Expression -> Interpreter.Types.Expression -> Interpreter.Types.Expression
join symbol left right =
    { region =
        { row = left.region.row
        , column = left.region.column
        , endRow = right.region.endRow
        , endColumn = right.region.endColumn
        }
    , node =
        case symbol of
            "|>" ->
                call right left

            "<|" ->
                call left right

            "&&" ->
                Interpreter.Types.And left right

            "||" ->
                Interpreter.Types.Or left right

            _ ->
                case Interpreter.Native.operator symbol of
                    Just native ->
                        Interpreter.Types.Operator native left right

                    Nothing ->
                        Interpreter.Types.Call { region = left.region, node = operatorFunction symbol } [ left, right ]
    }


{-| `a |> f b` is `f b a`: one call with both, rather than a call of what `f b` gives.
-}
call : Interpreter.Types.Expression -> Interpreter.Types.Expression -> Interpreter.Types.Node
call function_ argument =
    case function_.node of
        Interpreter.Types.Call called arguments ->
            Interpreter.Types.Call called (arguments ++ [ argument ])

        _ ->
            Interpreter.Types.Call function_ [ argument ]


{-| An operator as a function: `(+)`.
-}
operatorFunction : String -> Interpreter.Types.Node
operatorFunction symbol =
    case Interpreter.Native.operator symbol of
        Just native ->
            Interpreter.Types.Literal (Interpreter.Types.Function (Interpreter.Types.Builtin native) [])

        Nothing ->
            global
                (if symbol == "|." || symbol == "|=" then
                    "Parser.Advanced"

                 else
                    "Basics"
                )
                (case symbol of
                    "|." ->
                        "ignorer"

                    "|=" ->
                        "keeper"

                    "|>" ->
                        "apR"

                    "<|" ->
                        "apL"

                    "&&" ->
                        "and"

                    "||" ->
                        "or"

                    "<<" ->
                        "composeL"

                    ">>" ->
                        "composeR"

                    _ ->
                        symbol
                )
