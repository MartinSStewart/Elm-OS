module WireGen.Syntax exposing
    ( Declaration(..)
    , ExposedType
    , Exposing(..)
    , Expression(..)
    , File
    , Function
    , FunctionImplementation
    , Import
    , LetDeclaration(..)
    , Location
    , Module(..)
    , Node(..)
    , ParseError
    , Range
    , RecordField
    , Signature
    , TopLevelExpose(..)
    , Type
    , TypeAlias
    , TypeAnnotation(..)
    , ValueConstructor
    , decoder
    , encode
    , exposingList
    , map
    , moduleName
    , parse
    , range
    , value
    )

{-| What the code generators (WireGen.Generate, WireGen.Lazy, WireGen.Source,
WireGen.Freeze) know about a module: its name and `exposing` list, its imports, its
declarations with their types, and the names its expressions use, each with where it
is in the text.

It comes from eco's own parser (`Compiler.Parse.Module.chompModule`), the one the Code
app's type check and formatter use, turned into the shape the generators work with:
every part a `Node` with its range (rows and columns counted from 1, the end being just
after the last character), the declarations in source order, each declaration's range
starting at its doc comment.

Expressions keep only what the generators look at: the names they mention and calls,
with every other expression just the expressions inside it.

-}

import Array exposing (Array)
import Bytes exposing (Endianness(..))
import Bytes.Decode as D
import Bytes.Encode as E
import Compiler.Core.Annotation as A
import Compiler.Core.Snippet exposing (Snippet(..))
import Compiler.Elm.Package as Pkg
import Compiler.IR.Source as Src
import Compiler.Lexer.Primitives as P
import Compiler.Parse.Declaration as Decl
import Compiler.Parse.Error as E
import Compiler.Parse.Module as M



-- NODES


{-| A part of the module, with where it is.
-}
type Node a
    = Node Range a


type alias Range =
    { start : Location, end : Location }


type alias Location =
    { row : Int, column : Int }


value : Node a -> a
value (Node _ a) =
    a


range : Node a -> Range
range (Node r _) =
    r


map : (a -> b) -> Node a -> Node b
map f (Node r a) =
    Node r (f a)



-- MODULES


type alias File =
    { moduleDefinition : Node Module
    , imports : List (Node Import)
    , declarations : List (Node Declaration)

    -- The module's doc comment, if it has one.
    , comments : List (Node String)
    }


type Module
    = NormalModule DefaultModuleData
    | PortModule DefaultModuleData
    | EffectModule DefaultModuleData


type alias DefaultModuleData =
    { moduleName : Node (List String), exposingList : Node Exposing }


moduleName : Module -> List String
moduleName m =
    (data m).moduleName |> value


exposingList : Module -> Exposing
exposingList m =
    (data m).exposingList |> value


data : Module -> DefaultModuleData
data m =
    case m of
        NormalModule d ->
            d

        PortModule d ->
            d

        EffectModule d ->
            d


type alias Import =
    { moduleName : Node (List String)
    , moduleAlias : Maybe (Node (List String))
    , exposingList : Maybe (Node Exposing)
    }


type Exposing
    = All Range
    | Explicit (List (Node TopLevelExpose))


type TopLevelExpose
    = InfixExpose String
    | FunctionExpose String
    | TypeOrAliasExpose String
    | TypeExpose ExposedType


type alias ExposedType =
    { name : String, open : Maybe Range }



-- DECLARATIONS


type Declaration
    = FunctionDeclaration Function
    | AliasDeclaration TypeAlias
    | CustomTypeDeclaration Type
    | PortDeclaration Signature


type alias Function =
    { documentation : Maybe (Node String)
    , signature : Maybe (Node Signature)
    , declaration : Node FunctionImplementation
    }


type alias FunctionImplementation =
    { name : Node String, expression : Node Expression }


type alias Signature =
    { name : Node String, typeAnnotation : Node TypeAnnotation }


type alias TypeAlias =
    { documentation : Maybe (Node String)
    , name : Node String
    , generics : List (Node String)
    , typeAnnotation : Node TypeAnnotation
    }


type alias Type =
    { documentation : Maybe (Node String)
    , name : Node String
    , generics : List (Node String)
    , constructors : List (Node ValueConstructor)
    }


type alias ValueConstructor =
    { name : Node String, arguments : List (Node TypeAnnotation) }


{-| A type as written. A type in brackets is the type inside them, with a range that
includes the brackets.
-}
type TypeAnnotation
    = GenericType String
    | Typed (Node ( List String, String )) (List (Node TypeAnnotation))
    | Unit
    | Tupled (List (Node TypeAnnotation))
    | Record (List (Node RecordField))
    | GenericRecord (Node String) (Node (List (Node RecordField)))
    | FunctionTypeAnnotation (Node TypeAnnotation) (Node TypeAnnotation)


type alias RecordField =
    ( Node String, Node TypeAnnotation )


{-| An expression, as far as the generators care: a name (a value, a function or a
constructor, with how it is qualified), a call (the function, then its arguments),
an expression in brackets, a `let`, or anything else, which is just the expressions
in it in source order.
-}
type Expression
    = FunctionOrValue (List String) String
    | Application (List (Node Expression))
    | ParenthesizedExpression (Node Expression)
    | LetExpression { declarations : List (Node LetDeclaration), expression : Node Expression }
    | Other (List (Node Expression))


type LetDeclaration
    = LetFunction { declaration : Node FunctionImplementation }
    | LetDestructuring (Node Expression)



-- PARSING


{-| Where the text stopped making sense, and the parser's name for what it expected.
-}
type alias ParseError =
    { row : Int, column : Int }


{-| The module in `text`.
-}
parse : String -> Result ParseError File
parse text =
    -- As elm/core, so the default imports (which a module doesn't write) aren't added.
    case P.fromByteStringWithRows (M.chompModule (M.Package Pkg.core)) E.ModuleBadEnd text of
        Ok modu ->
            Ok (fromModule (toText text) modu)

        Err error ->
            Err (errorAt error)


errorAt : E.Module -> ParseError
errorAt error =
    let
        at row col =
            { row = row, column = col }
    in
    case error of
        E.ModuleSpace _ row col ->
            at row col

        E.ModuleBadEnd row col ->
            at row col

        E.ModuleProblem row col ->
            at row col

        E.ModuleName row col ->
            at row col

        E.ModuleExposing _ row col ->
            at row col

        E.PortModuleProblem row col ->
            at row col

        E.PortModuleName row col ->
            at row col

        E.PortModuleExposing _ row col ->
            at row col

        E.Effect row col ->
            at row col

        E.FreshLine row col ->
            at row col

        E.ImportStart row col ->
            at row col

        E.ImportName row col ->
            at row col

        E.ImportAs row col ->
            at row col

        E.ImportAlias row col ->
            at row col

        E.ImportExposing row col ->
            at row col

        E.ImportExposingList _ row col ->
            at row col

        E.ImportEnd row col ->
            at row col

        E.ImportIndentName row col ->
            at row col

        E.ImportIndentAlias row col ->
            at row col

        E.ImportIndentExposingList row col ->
            at row col

        E.Infix row col ->
            at row col

        E.Declarations _ row col ->
            at row col


fromModule : Text -> M.Module -> File
fromModule text modu =
    let
        ( _, imports ) =
            modu.imports
    in
    { moduleDefinition = moduleDefinition text modu.header
    , imports = List.map (\( _, i ) -> fromImport text i) imports
    , declarations = List.filterMap (\( _, d ) -> fromDecl text d) modu.decls
    , comments =
        case modu.header of
            Just header ->
                case header.docs of
                    Ok comment ->
                        [ docNode comment ]

                    Err _ ->
                        []

            Nothing ->
                []
    }


moduleDefinition : Text -> Maybe M.Header -> Node Module
moduleDefinition text maybeHeader =
    case maybeHeader of
        Just header ->
            let
                ( _, A.At nameRegion name ) =
                    header.name

                ( _, A.At exportsRegion exports ) =
                    header.exports

                d =
                    { moduleName = Node (fromRegion nameRegion) (String.split "." name)
                    , exposingList =
                        Node
                            (exposingRange text (fromRegion nameRegion).end exportsRegion)
                            (fromExposing text exportsRegion exports)
                    }

                ( start, kind ) =
                    case header.effects of
                        M.NoEffects region ->
                            ( region, NormalModule d )

                        M.Ports region _ ->
                            ( region, PortModule d )

                        M.Manager region _ _ ->
                            ( region, EffectModule d )
            in
            Node { start = (fromRegion start).start, end = (fromRegion exportsRegion).end } kind

        Nothing ->
            Node { start = { row = 1, column = 1 }, end = { row = 1, column = 1 } }
                (NormalModule
                    { moduleName = Node { start = { row = 1, column = 1 }, end = { row = 1, column = 1 } } [ "Main" ]
                    , exposingList =
                        Node
                            { start = { row = 1, column = 1 }, end = { row = 1, column = 1 } }
                            (All { start = { row = 1, column = 1 }, end = { row = 1, column = 1 } })
                    }
                )


fromExposing : Text -> A.Region -> Src.Exposing -> Exposing
fromExposing text region exposing_ =
    case exposing_ of
        Src.Open _ _ ->
            -- `..`, inside the brackets.
            let
                r =
                    fromRegion region
            in
            All
                { start = { row = r.start.row, column = r.start.column + 1 }
                , end = { row = r.end.row, column = r.end.column - 1 }
                }

        Src.Explicit (A.At _ items) ->
            List.map (\( _, item ) -> fromExposed text item) items |> Explicit


fromExposed : Text -> Src.Exposed -> Node TopLevelExpose
fromExposed text exposed =
    case exposed of
        Src.Lower (A.At region name) ->
            Node (fromRegion region) (FunctionExpose name)

        Src.Upper (A.At region name) ( _, privacy ) ->
            case privacy of
                Src.Public _ ->
                    let
                        nameRange =
                            fromRegion region

                        open =
                            findAfter text nameRange.end "("
                                |> Maybe.withDefault nameRange.end

                        close =
                            findAfter text open ")"
                                |> Maybe.map (\l -> { l | column = l.column + 1 })
                                |> Maybe.withDefault open
                    in
                    Node { start = nameRange.start, end = close }
                        (TypeExpose { name = name, open = Just { start = open, end = close } })

                Src.Private ->
                    Node (fromRegion region) (TypeOrAliasExpose name)

        Src.Operator region name ->
            Node (fromRegion region) (InfixExpose name)


{-| An import runs from `import`, at the start of its line, to the end of its last
part: the `exposing` list, else the alias, else the module's name.
-}
fromImport : Text -> Src.Import -> Node Import
fromImport text (Src.Import ( _, A.At nameRegion name ) maybeAlias ( _, exposing_ )) =
    let
        nameRange =
            fromRegion nameRegion

        alias_ =
            Maybe.map (\( _, a ) -> a) maybeAlias

        -- The alias has no region of its own: it is the word `as` is followed by.
        aliasNode =
            Maybe.map
                (\a ->
                    let
                        at =
                            findAfter text nameRange.end (" " ++ a)
                                |> Maybe.map (\l -> { l | column = l.column + 1 })
                                |> Maybe.withDefault nameRange.end
                    in
                    Node { start = at, end = { at | column = at.column + String.length a } } (String.split "." a)
                )
                alias_

        afterName =
            aliasNode |> Maybe.map (range >> .end) |> Maybe.withDefault nameRange.end

        exposingNode =
            case exposing_ of
                Src.Explicit (A.At region []) ->
                    if region == A.zero then
                        Nothing

                    else
                        Just (Node (exposingRange text afterName region) (Explicit []))

                Src.Explicit (A.At region _) ->
                    Just (Node (exposingRange text afterName region) (fromExposing text region exposing_))

                Src.Open _ _ ->
                    let
                        open =
                            findAfter text afterName "("
                                |> Maybe.withDefault afterName

                        close =
                            findAfter text open ")"
                                |> Maybe.map (\l -> { l | column = l.column + 1 })
                                |> Maybe.withDefault open

                        r =
                            exposingRange text afterName (A.Region (toPosition open) (toPosition close))
                    in
                    Just
                        (Node
                            r
                            (All
                                { start = { open | column = open.column + 1 }
                                , end = { close | column = close.column - 1 }
                                }
                            )
                        )

        end =
            exposingNode |> Maybe.map (range >> .end) |> Maybe.withDefault afterName
    in
    Node { start = { row = nameRange.start.row, column = 1 }, end = end }
        { moduleName = Node nameRange (String.split "." name)
        , moduleAlias = aliasNode
        , exposingList = exposingNode
        }


{-| An import's `exposing` list runs from the word `exposing` to its `)`.
-}
exposingRange : Text -> Location -> A.Region -> Range
exposingRange text after region =
    let
        r =
            fromRegion region
    in
    { start = findAfter text after "exposing" |> Maybe.withDefault r.start
    , end = r.end
    }


fromDecl : Text -> Decl.Decl -> Maybe (Node Declaration)
fromDecl text decl =
    case decl of
        Decl.Value docs (A.At region (Src.Value v)) ->
            let
                ( _, A.At nameRegion name ) =
                    v.name

                ( _, body ) =
                    v.body

                implementation =
                    Node { start = (fromRegion nameRegion).start, end = (fromRegion region).end }
                        { name = Node (fromRegion nameRegion) name, expression = fromExpr text body }

                signature =
                    Maybe.map
                        (\( _, ( _, tipe ) ) ->
                            let
                                t =
                                    fromType text tipe

                                nameStart =
                                    signatureStart text name (range t).start
                            in
                            Node { start = nameStart, end = (range t).end }
                                { name =
                                    Node
                                        { start = nameStart
                                        , end = { nameStart | column = nameStart.column + String.length name }
                                        }
                                        name
                                , typeAnnotation = t
                                }
                        )
                        v.tipe

                documentation =
                    Maybe.map docNode docs

                start =
                    case ( documentation, signature ) of
                        ( Just d, _ ) ->
                            (range d).start

                        ( Nothing, Just s ) ->
                            (range s).start

                        ( Nothing, Nothing ) ->
                            (range implementation).start
            in
            Just <|
                Node { start = start, end = (fromRegion region).end }
                    (FunctionDeclaration
                        { documentation = documentation, signature = signature, declaration = implementation }
                    )

        Decl.Union docs (A.At region (Src.Union ( _, A.At nameRegion name ) generics ( _, first ) rest)) ->
            let
                constructors =
                    List.map
                        (\( A.At ctorRegion ctor, args ) ->
                            let
                                arguments =
                                    List.map (\( _, t ) -> fromType text t) args

                                ctorRange =
                                    fromRegion ctorRegion
                            in
                            Node
                                { start = ctorRange.start
                                , end =
                                    List.reverse arguments
                                        |> List.head
                                        |> Maybe.map (range >> .end)
                                        |> Maybe.withDefault ctorRange.end
                                }
                                { name = Node ctorRange ctor, arguments = arguments }
                        )
                        (first :: List.map (\( _, c ) -> c) rest)

                documentation =
                    Maybe.map docNode docs
            in
            Just <|
                Node (withDocs documentation region)
                    (CustomTypeDeclaration
                        { documentation = documentation
                        , name = Node (fromRegion nameRegion) name
                        , generics = List.map (\( _, A.At r g ) -> Node (fromRegion r) g) generics
                        , constructors = constructors
                        }
                    )

        Decl.Alias docs (A.At region (Src.Alias a)) ->
            let
                ( _, A.At nameRegion name ) =
                    a.name

                ( _, tipe ) =
                    a.tipe

                documentation =
                    Maybe.map docNode docs
            in
            Just <|
                Node (withDocs documentation region)
                    (AliasDeclaration
                        { documentation = documentation
                        , name = Node (fromRegion nameRegion) name
                        , generics = List.map (\( _, A.At r g ) -> Node (fromRegion r) g) a.args
                        , typeAnnotation = fromType text tipe
                        }
                    )

        Decl.Port _ (Src.Port _ ( _, A.At nameRegion name ) tipe) ->
            let
                t =
                    fromType text tipe

                nameRange =
                    fromRegion nameRegion
            in
            Just <|
                Node { start = { row = nameRange.start.row, column = 1 }, end = (range t).end }
                    (PortDeclaration { name = Node nameRange name, typeAnnotation = t })

        Decl.BadSyntax _ ->
            -- Only a recovering parse makes these, and this one doesn't recover.
            Nothing


withDocs : Maybe (Node String) -> A.Region -> Range
withDocs documentation region =
    let
        r =
            fromRegion region
    in
    case documentation of
        Just d ->
            { r | start = (range d).start }

        Nothing ->
            r


{-| Where a type annotation `name : ...` starts, given where its type starts: the
start of the last line before it that starts with the name.
-}
signatureStart : Text -> String -> Location -> Location
signatureStart text name typeStart =
    let
        isStart line =
            String.startsWith name line
                && (case String.uncons (String.dropLeft (String.length name) line) of
                        Just ( c, _ ) ->
                            c == ' ' || c == ':' || c == '\n' || c == '\r'

                        Nothing ->
                            True
                   )

        go row =
            if row < 1 then
                typeStart

            else if isStart (lineAt text row) then
                { row = row, column = 1 }

            else
                go (row - 1)
    in
    go typeStart.row


{-| A doc comment, `{-|` to `-}`.
-}
docNode : Src.Comment -> Node String
docNode (Src.Comment (Snippet s)) =
    let
        inside =
            String.slice s.offset (s.offset + s.length) s.fptr

        lines =
            String.lines inside

        end =
            case List.reverse lines of
                [ only ] ->
                    { row = s.offRow, column = s.offCol + String.length only + 2 }

                last :: _ ->
                    { row = s.offRow + List.length lines - 1, column = String.length last + 3 }

                [] ->
                    { row = s.offRow, column = s.offCol + 2 }
    in
    Node { start = { row = s.offRow, column = s.offCol - 3 }, end = end } ("{-|" ++ inside ++ "-}")



-- TYPES


fromType : Text -> Src.Type -> Node TypeAnnotation
fromType text (A.At region tipe) =
    let
        r =
            withParens text (fromRegion region)

        fromType_ =
            fromType text
    in
    case tipe of
        Src.TLambda ( _, arg ) ( _, result ) ->
            Node r (FunctionTypeAnnotation (fromType_ arg) (fromType_ result))

        Src.TVar name ->
            Node r (GenericType name)

        Src.TType nameRegion name args ->
            Node r (Typed (Node (fromRegion nameRegion) ( [], name )) (List.map (\( _, t ) -> fromType_ t) args))

        Src.TTypeQual nameRegion home name args ->
            Node
                r
                (Typed
                    (Node (fromRegion nameRegion) ( String.split "." home, name ))
                    (List.map (\( _, t ) -> fromType_ t) args)
                )

        Src.TRecord fields _ ->
            Node r (Record (List.map (\( _, field ) -> fromField text field) fields))

        Src.TRecordExt ( _, A.At extRegion ext ) ( _, first ) rest _ ->
            let
                fields =
                    List.map (fromField text) (first :: List.map (\( _, f ) -> f) rest)
            in
            Node r
                (GenericRecord (Node (fromRegion extRegion) ext)
                    (Node
                        { start = List.head fields |> Maybe.map (range >> .start) |> Maybe.withDefault r.start
                        , end = List.reverse fields |> List.head |> Maybe.map (range >> .end) |> Maybe.withDefault r.end
                        }
                        fields
                    )
                )

        Src.TUnit ->
            Node r Unit

        Src.TTuple ( _, a ) ( _, b ) rest ->
            Node r (Tupled (List.map fromType_ (a :: b :: List.map (\( _, t ) -> t) rest)))

        Src.TParens ( _, inner ) ->
            Node r (value (fromType_ inner))


fromField : Text -> ( Src.C1 (A.Located String), Src.C1 Src.Type ) -> Node RecordField
fromField text ( ( _, A.At nameRegion name ), ( _, tipe ) ) =
    let
        t =
            fromType text tipe

        nameRange =
            fromRegion nameRegion
    in
    Node { start = nameRange.start, end = (range t).end } ( Node nameRange name, t )



-- EXPRESSIONS


fromExpr : Text -> Src.Expr -> Node Expression
fromExpr text (A.At region expr) =
    let
        r =
            fromRegion region

        fromExpr_ =
            fromExpr text

        other =
            Node r << Other

        many =
            List.map fromExpr_

        -- A negative number's region leaves out its `-`.
        negative isNegative =
            if isNegative then
                Node { r | start = { row = r.start.row, column = r.start.column - 1 } } (Other [ Node r (Other []) ])

            else
                other []
    in
    case expr of
        Src.Chr _ ->
            other []

        Src.Str _ _ ->
            other []

        Src.Int n _ ->
            negative (n < 0)

        Src.Float n _ ->
            negative (n < 0)

        Src.Var _ name ->
            Node r (FunctionOrValue [] name)

        Src.VarQual _ home name ->
            Node r (FunctionOrValue (String.split "." home) name)

        Src.List items _ ->
            other (many (List.map (\( _, e ) -> e) items))

        Src.Op _ ->
            other []

        Src.Negate e ->
            -- Some of eco's regions for `-x` leave out the `-`.
            if String.slice (offsetOf text r.start) (offsetOf text r.start + 1) text.text == "-" then
                other [ fromExpr_ e ]

            else
                Node { r | start = { row = r.start.row, column = r.start.column - 1 } } (Other [ fromExpr_ e ])

        Src.Binops ( first, _ ) rest last ->
            let
                operands =
                    many (first :: List.map (\( e, _ ) -> e) rest ++ [ last ])

                start =
                    case operands of
                        (Node firstRange _) :: _ ->
                            firstRange.start

                        [] ->
                            r.start
            in
            -- eco's region can start after a `-` the first operand starts with.
            Node { r | start = start } (Other operands)

        Src.Lambda _ ( _, body ) ->
            other [ fromExpr_ body ]

        Src.Call f ( _, arg ) args ->
            Node r (Application (many (f :: arg :: List.map (\( _, a ) -> a) args)))

        Src.If ( _, ( ( _, c ), ( _, t ) ) ) elseIfs ( _, e ) ->
            other
                (many
                    (c
                        :: t
                        :: List.concatMap (\( _, ( ( _, c2 ), ( _, t2 ) ) ) -> [ c2, t2 ]) elseIfs
                        ++ [ e ]
                    )
                )

        Src.Let defs _ body ->
            Node r
                (LetExpression
                    { declarations =
                        List.map
                            (\( _, A.At defRegion def ) ->
                                case def of
                                    Src.Define (A.At nameRegion name) _ ( _, defBody ) _ ->
                                        Node (fromRegion defRegion)
                                            (LetFunction
                                                { declaration =
                                                    Node
                                                        { start = (fromRegion nameRegion).start
                                                        , end = (fromRegion defRegion).end
                                                        }
                                                        { name = Node (fromRegion nameRegion) name
                                                        , expression = fromExpr_ defBody
                                                        }
                                                }
                                            )

                                    Src.Destruct _ ( _, defBody ) ->
                                        Node (fromRegion defRegion) (LetDestructuring (fromExpr_ defBody))

                                    Src.BadDefinition _ ->
                                        Node
                                            (fromRegion defRegion)
                                            (LetDestructuring (Node (fromRegion defRegion) (Other [])))
                            )
                            defs
                    , expression = fromExpr_ body
                    }
                )

        Src.Case _ ( _, subject ) branches ->
            other (many (subject :: List.map (\( _, ( _, e ) ) -> e) branches))

        Src.Accessor _ ->
            other []

        Src.Access e _ ->
            other [ fromExpr_ e ]

        Src.Update _ ( _, ( ( _, ( _, ( _, first ) ) ), rest ) ) ->
            -- The record's name isn't looked at, as with `{ record | ... }` it can only
            -- be a local name.
            other (many (first :: List.map (\( _, ( _, ( _, e ) ) ) -> e) rest))

        Src.Record ( _, fields ) ->
            other (many (List.map (\( _, ( _, ( _, e ) ) ) -> e) fields))

        Src.Unit ->
            other []

        Src.Tuple ( _, a ) ( _, b ) rest ->
            other (many (a :: b :: List.map (\( _, e ) -> e) rest))

        Src.Shader _ _ ->
            other []

        Src.Parens ( _, e ) ->
            Node r (ParenthesizedExpression (fromExpr_ e))

        Src.BadSyntax _ ->
            other []



-- POSITIONS


fromRegion : A.Region -> Range
fromRegion (A.Region (A.Position startRow startCol) (A.Position endRow endCol)) =
    { start = { row = startRow, column = startCol }, end = { row = endRow, column = endCol } }


toPosition : Location -> A.Position
toPosition l =
    A.Position l.row l.column


{-| Where `needle` next starts in `text`, at or after `from`. It is looked for in the
next few lines only.
-}
findAfter : Text -> Location -> String -> Maybe Location
findAfter text from needle =
    let
        start =
            offsetOf text from
    in
    case String.indexes needle (String.slice start (start + 4000) text.text) of
        i :: _ ->
            Just (locationOf text (start + i))

        [] ->
            Nothing



-- TEXT


{-| The module's text, with where each line starts in it.
-}
type alias Text =
    { text : String, starts : Array Int }


toText : String -> Text
toText text =
    { text = text
    , starts =
        String.lines text
            |> List.foldl (\line ( start, acc ) -> ( start + String.length line + 1, start :: acc )) ( 0, [] )
            |> Tuple.second
            |> List.reverse
            |> Array.fromList
    }


{-| The text of a line (counted from 1), with its line break.
-}
lineAt : Text -> Int -> String
lineAt text row =
    case ( Array.get (row - 1) text.starts, Array.get row text.starts ) of
        ( Just from, Just to ) ->
            String.slice from to text.text

        ( Just from, Nothing ) ->
            String.dropLeft from text.text

        ( Nothing, _ ) ->
            ""


offsetOf : Text -> Location -> Int
offsetOf text l =
    (Array.get (l.row - 1) text.starts |> Maybe.withDefault 0) + l.column - 1


{-| Where the character at `offset` is.
-}
locationOf : Text -> Int -> Location
locationOf text offset =
    let
        -- The last line that starts at or before `offset`, between `low` and `high`.
        search low high =
            if low >= high then
                low

            else
                let
                    mid =
                        (low + high + 1) // 2
                in
                if (Array.get mid text.starts |> Maybe.withDefault 0) <= offset then
                    search mid high

                else
                    search low (mid - 1)

        row =
            search 0 (Array.length text.starts - 1)
    in
    { row = row + 1, column = offset - (Array.get row text.starts |> Maybe.withDefault 0) + 1 }


{-| A type's range with the brackets around it, if it is in brackets: eco's parser
leaves them out.
-}
withParens : Text -> Range -> Range
withParens text r =
    let
        isSpace c =
            c == " " || c == "\n" || c == "\r"

        charAt i =
            String.slice i (i + 1) text.text

        back i =
            if i > 0 && isSpace (charAt (i - 1)) then
                back (i - 1)

            else
                i

        forward i =
            if isSpace (charAt i) then
                forward (i + 1)

            else
                i

        before =
            back (offsetOf text r.start) - 1

        after =
            forward (offsetOf text r.end)
    in
    if before >= 0 && charAt before == "(" && charAt after == ")" then
        withParens text { start = locationOf text before, end = locationOf text (after + 1) }

    else
        r



-- BYTES


{-| The module as bytes, for keeping it (tools/wire between runs, the Code app between
checks) rather than parsing it again.
-}
encode : File -> E.Encoder
encode file =
    E.sequence
        [ encodeNode encodeModule file.moduleDefinition
        , encodeList (encodeNode encodeImport) file.imports
        , encodeList (encodeNode encodeDeclaration) file.declarations
        , encodeList (encodeNode encodeString) file.comments
        ]


decoder : D.Decoder File
decoder =
    D.map4 File
        (nodeDecoder moduleDecoder)
        (listDecoder (nodeDecoder importDecoder))
        (listDecoder (nodeDecoder declarationDecoder))
        (listDecoder (nodeDecoder stringDecoder))


encodeInt : Int -> E.Encoder
encodeInt n =
    E.unsignedInt32 BE n


intDecoder : D.Decoder Int
intDecoder =
    D.unsignedInt32 BE


encodeString : String -> E.Encoder
encodeString s =
    E.sequence [ encodeInt (E.getStringWidth s), E.string s ]


stringDecoder : D.Decoder String
stringDecoder =
    intDecoder |> D.andThen D.string


encodeList : (a -> E.Encoder) -> List a -> E.Encoder
encodeList f items =
    E.sequence (encodeInt (List.length items) :: List.map f items)


listDecoder : D.Decoder a -> D.Decoder (List a)
listDecoder item =
    intDecoder
        |> D.andThen
            (\count ->
                D.loop ( count, [] )
                    (\( left, acc ) ->
                        if left <= 0 then
                            D.succeed (D.Done (List.reverse acc))

                        else
                            D.map (\a -> D.Loop ( left - 1, a :: acc )) item
                    )
            )


encodeMaybe : (a -> E.Encoder) -> Maybe a -> E.Encoder
encodeMaybe f maybe =
    case maybe of
        Just a ->
            E.sequence [ E.unsignedInt8 1, f a ]

        Nothing ->
            E.unsignedInt8 0


maybeDecoder : D.Decoder a -> D.Decoder (Maybe a)
maybeDecoder item =
    D.unsignedInt8
        |> D.andThen
            (\tag ->
                if tag == 1 then
                    D.map Just item

                else
                    D.succeed Nothing
            )


encodeRange : Range -> E.Encoder
encodeRange r =
    E.sequence [ encodeInt r.start.row, encodeInt r.start.column, encodeInt r.end.row, encodeInt r.end.column ]


rangeDecoder : D.Decoder Range
rangeDecoder =
    D.map4
        (\a b c d -> { start = { row = a, column = b }, end = { row = c, column = d } })
        intDecoder
        intDecoder
        intDecoder
        intDecoder


encodeNode : (a -> E.Encoder) -> Node a -> E.Encoder
encodeNode f (Node r a) =
    E.sequence [ encodeRange r, f a ]


nodeDecoder : D.Decoder a -> D.Decoder (Node a)
nodeDecoder item =
    D.map2 Node rangeDecoder item


encodeName : List String -> E.Encoder
encodeName =
    encodeList encodeString


nameDecoder : D.Decoder (List String)
nameDecoder =
    listDecoder stringDecoder


encodeModule : Module -> E.Encoder
encodeModule m =
    let
        ( tag, d ) =
            case m of
                NormalModule x ->
                    ( 0, x )

                PortModule x ->
                    ( 1, x )

                EffectModule x ->
                    ( 2, x )
    in
    E.sequence [ E.unsignedInt8 tag, encodeNode encodeName d.moduleName, encodeNode encodeExposing d.exposingList ]


moduleDecoder : D.Decoder Module
moduleDecoder =
    D.map3
        (\tag name exposing_ ->
            let
                d =
                    { moduleName = name, exposingList = exposing_ }
            in
            case tag of
                1 ->
                    PortModule d

                2 ->
                    EffectModule d

                _ ->
                    NormalModule d
        )
        D.unsignedInt8
        (nodeDecoder nameDecoder)
        (nodeDecoder exposingDecoder)


encodeExposing : Exposing -> E.Encoder
encodeExposing e =
    case e of
        All r ->
            E.sequence [ E.unsignedInt8 0, encodeRange r ]

        Explicit items ->
            E.sequence [ E.unsignedInt8 1, encodeList (encodeNode encodeExpose) items ]


exposingDecoder : D.Decoder Exposing
exposingDecoder =
    D.unsignedInt8
        |> D.andThen
            (\tag ->
                if tag == 0 then
                    D.map All rangeDecoder

                else
                    D.map Explicit (listDecoder (nodeDecoder exposeDecoder))
            )


encodeExpose : TopLevelExpose -> E.Encoder
encodeExpose e =
    case e of
        InfixExpose n ->
            E.sequence [ E.unsignedInt8 0, encodeString n ]

        FunctionExpose n ->
            E.sequence [ E.unsignedInt8 1, encodeString n ]

        TypeOrAliasExpose n ->
            E.sequence [ E.unsignedInt8 2, encodeString n ]

        TypeExpose t ->
            E.sequence [ E.unsignedInt8 3, encodeString t.name, encodeMaybe encodeRange t.open ]


exposeDecoder : D.Decoder TopLevelExpose
exposeDecoder =
    D.unsignedInt8
        |> D.andThen
            (\tag ->
                case tag of
                    0 ->
                        D.map InfixExpose stringDecoder

                    1 ->
                        D.map FunctionExpose stringDecoder

                    2 ->
                        D.map TypeOrAliasExpose stringDecoder

                    _ ->
                        D.map2
                            (\name open -> TypeExpose { name = name, open = open })
                            stringDecoder
                            (maybeDecoder rangeDecoder)
            )


encodeImport : Import -> E.Encoder
encodeImport i =
    E.sequence
        [ encodeNode encodeName i.moduleName
        , encodeMaybe (encodeNode encodeName) i.moduleAlias
        , encodeMaybe (encodeNode encodeExposing) i.exposingList
        ]


importDecoder : D.Decoder Import
importDecoder =
    D.map3 Import
        (nodeDecoder nameDecoder)
        (maybeDecoder (nodeDecoder nameDecoder))
        (maybeDecoder (nodeDecoder exposingDecoder))


encodeDeclaration : Declaration -> E.Encoder
encodeDeclaration d =
    case d of
        FunctionDeclaration f ->
            E.sequence
                [ E.unsignedInt8 0
                , encodeMaybe (encodeNode encodeString) f.documentation
                , encodeMaybe (encodeNode encodeSignature) f.signature
                , encodeNode encodeImplementation f.declaration
                ]

        AliasDeclaration a ->
            E.sequence
                [ E.unsignedInt8 1
                , encodeMaybe (encodeNode encodeString) a.documentation
                , encodeNode encodeString a.name
                , encodeList (encodeNode encodeString) a.generics
                , encodeNode encodeType a.typeAnnotation
                ]

        CustomTypeDeclaration t ->
            E.sequence
                [ E.unsignedInt8 2
                , encodeMaybe (encodeNode encodeString) t.documentation
                , encodeNode encodeString t.name
                , encodeList (encodeNode encodeString) t.generics
                , encodeList
                    (encodeNode
                        (\c ->
                            E.sequence
                                [ encodeNode encodeString c.name, encodeList (encodeNode encodeType) c.arguments ]
                        )
                    )
                    t.constructors
                ]

        PortDeclaration s ->
            E.sequence [ E.unsignedInt8 3, encodeSignature s ]


declarationDecoder : D.Decoder Declaration
declarationDecoder =
    D.unsignedInt8
        |> D.andThen
            (\tag ->
                case tag of
                    0 ->
                        D.map3 Function
                            (maybeDecoder (nodeDecoder stringDecoder))
                            (maybeDecoder (nodeDecoder signatureDecoder))
                            (nodeDecoder implementationDecoder)
                            |> D.map FunctionDeclaration

                    1 ->
                        D.map4 TypeAlias
                            (maybeDecoder (nodeDecoder stringDecoder))
                            (nodeDecoder stringDecoder)
                            (listDecoder (nodeDecoder stringDecoder))
                            (nodeDecoder typeDecoder)
                            |> D.map AliasDeclaration

                    2 ->
                        D.map4 Type
                            (maybeDecoder (nodeDecoder stringDecoder))
                            (nodeDecoder stringDecoder)
                            (listDecoder (nodeDecoder stringDecoder))
                            (listDecoder
                                (nodeDecoder
                                    (D.map2
                                        ValueConstructor
                                        (nodeDecoder stringDecoder)
                                        (listDecoder (nodeDecoder typeDecoder))
                                    )
                                )
                            )
                            |> D.map CustomTypeDeclaration

                    _ ->
                        D.map PortDeclaration signatureDecoder
            )


encodeSignature : Signature -> E.Encoder
encodeSignature s =
    E.sequence [ encodeNode encodeString s.name, encodeNode encodeType s.typeAnnotation ]


signatureDecoder : D.Decoder Signature
signatureDecoder =
    D.map2 Signature (nodeDecoder stringDecoder) (nodeDecoder typeDecoder)


encodeImplementation : FunctionImplementation -> E.Encoder
encodeImplementation f =
    E.sequence [ encodeNode encodeString f.name, encodeNode encodeExpression f.expression ]


implementationDecoder : D.Decoder FunctionImplementation
implementationDecoder =
    D.map2
        FunctionImplementation
        (nodeDecoder stringDecoder)
        (nodeDecoder (D.andThen (\() -> expressionDecoder) (D.succeed ())))


encodeType : TypeAnnotation -> E.Encoder
encodeType t =
    case t of
        GenericType n ->
            E.sequence [ E.unsignedInt8 0, encodeString n ]

        Typed name args ->
            E.sequence
                [ E.unsignedInt8 1
                , encodeNode (\( q, n ) -> E.sequence [ encodeName q, encodeString n ]) name
                , encodeList (encodeNode encodeType) args
                ]

        Unit ->
            E.unsignedInt8 2

        Tupled items ->
            E.sequence [ E.unsignedInt8 3, encodeList (encodeNode encodeType) items ]

        Record fields ->
            E.sequence [ E.unsignedInt8 4, encodeList (encodeNode encodeField) fields ]

        GenericRecord ext fields ->
            E.sequence
                [ E.unsignedInt8 5
                , encodeNode encodeString ext
                , encodeNode (encodeList (encodeNode encodeField)) fields
                ]

        FunctionTypeAnnotation a b ->
            E.sequence [ E.unsignedInt8 6, encodeNode encodeType a, encodeNode encodeType b ]


encodeField : RecordField -> E.Encoder
encodeField ( name, t ) =
    E.sequence [ encodeNode encodeString name, encodeNode encodeType t ]


typeDecoder : D.Decoder TypeAnnotation
typeDecoder =
    let
        typeNode =
            nodeDecoder (D.andThen (\() -> typeDecoder) (D.succeed ()))

        field =
            D.map2 Tuple.pair (nodeDecoder stringDecoder) typeNode
    in
    D.unsignedInt8
        |> D.andThen
            (\tag ->
                case tag of
                    0 ->
                        D.map GenericType stringDecoder

                    1 ->
                        D.map2 Typed (nodeDecoder (D.map2 Tuple.pair nameDecoder stringDecoder)) (listDecoder typeNode)

                    2 ->
                        D.succeed Unit

                    3 ->
                        D.map Tupled (listDecoder typeNode)

                    4 ->
                        D.map Record (listDecoder (nodeDecoder field))

                    5 ->
                        D.map2 GenericRecord (nodeDecoder stringDecoder) (nodeDecoder (listDecoder (nodeDecoder field)))

                    _ ->
                        D.map2 FunctionTypeAnnotation typeNode typeNode
            )


encodeExpression : Expression -> E.Encoder
encodeExpression e =
    case e of
        FunctionOrValue q n ->
            E.sequence [ E.unsignedInt8 0, encodeName q, encodeString n ]

        Application items ->
            E.sequence [ E.unsignedInt8 1, encodeList (encodeNode encodeExpression) items ]

        ParenthesizedExpression a ->
            E.sequence [ E.unsignedInt8 2, encodeNode encodeExpression a ]

        LetExpression block ->
            E.sequence
                [ E.unsignedInt8 3
                , encodeList
                    (encodeNode
                        (\d ->
                            case d of
                                LetFunction f ->
                                    E.sequence [ E.unsignedInt8 0, encodeNode encodeImplementation f.declaration ]

                                LetDestructuring x ->
                                    E.sequence [ E.unsignedInt8 1, encodeNode encodeExpression x ]
                        )
                    )
                    block.declarations
                , encodeNode encodeExpression block.expression
                ]

        Other items ->
            E.sequence [ E.unsignedInt8 4, encodeList (encodeNode encodeExpression) items ]


expressionDecoder : D.Decoder Expression
expressionDecoder =
    let
        expressionNode =
            nodeDecoder (D.andThen (\() -> expressionDecoder) (D.succeed ()))

        letDeclaration =
            D.unsignedInt8
                |> D.andThen
                    (\tag ->
                        if tag == 0 then
                            D.map (\f -> LetFunction { declaration = f }) (nodeDecoder implementationDecoder)

                        else
                            D.map LetDestructuring expressionNode
                    )
    in
    D.unsignedInt8
        |> D.andThen
            (\tag ->
                case tag of
                    0 ->
                        D.map2 FunctionOrValue nameDecoder stringDecoder

                    1 ->
                        D.map Application (listDecoder expressionNode)

                    2 ->
                        D.map ParenthesizedExpression expressionNode

                    3 ->
                        D.map2
                            (\ds x -> LetExpression { declarations = ds, expression = x })
                            (listDecoder (nodeDecoder letDeclaration))
                            expressionNode

                    _ ->
                        D.map Other (listDecoder expressionNode)
            )
