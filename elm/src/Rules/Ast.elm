module Rules.Ast exposing
    ( Annotation(..)
    , AnnotationNode(..)
    , CallLayout(..)
    , CheckedModule
    , Comments
    , ConstructorDeclaration
    , Declaration(..)
    , Definition
    , ElseIf
    , Exposed(..)
    , Exposing(..)
    , Expr(..)
    , ExprNode(..)
    , Field
    , Frame
    , Import
    , Layout(..)
    , LetDefinition(..)
    , Mapper
    , Module
    , NameUse
    , NewDeclaration
    , NewExpr
    , NewModule
    , Origin(..)
    , ParsedModule
    , Pattern(..)
    , PatternField
    , PatternNode(..)
    , Reference
    , Region
    , TypeField
    , Typed
    , UseKind(..)
    , boundNames
    , call
    , declarationName
    , declarationNames
    , expressions
    , expressionsIn
    , infos
    , mapDeclaration
    , mapModule
    , noComments
    , patternNames
    , replace
    , uncheck
    , uncheckDeclaration
    , uncheckModule
    , value
    )

{-| The syntax tree the code rules (Rules.Rule) read, and that their fixes make. It is
eco's source tree (Compiler.IR.Source), which has every comment, without its parentheses:
printing puts them back where they are needed.

Every node has a `region`, where it is in the text, and `info`, what the type checker knows
about it. What those are depends on where the tree comes from:

  - `ParsedModule` has regions, but its `info` is `()`: it is a module that parses.
  - `CheckedModule` has regions and types: it is a module without type errors.
  - `NewModule` has neither: it is code made by a fix, whose types and positions aren't
    known until it is printed and checked again.

So a rule can't read a type that isn't there, or one that a fix made wrong.
`uncheck` turns a part of a checked or parsed tree into new code.

-}

import Compiler.IR.Canonical
import Compiler.IR.Source
import Compiler.IR.Source.Shader
import Compiler.Parse.Module


type alias ParsedModule =
    Module Region ()


type alias CheckedModule =
    Module Region Typed


type alias NewModule =
    Module () ()


type alias NewDeclaration =
    Declaration () ()


type alias NewExpr =
    Expr () ()


{-| From the first character to just past the last, rows and columns counted from 1.
-}
type alias Region =
    { start : { row : Int, column : Int }, end : { row : Int, column : Int } }


{-| A node's type, and where its name comes from, if it is one. The type of a type (in an
annotation) is the type it names, with its aliases filled in. `tipe ()` works it out: that takes a
while for a big record such as Main's Model, so only ask where a rule needs it. `scheme` is the type
its definition has, for a top level value or a constructor: with its type variables, where `tipe` has
what they are here.
-}
type alias Typed =
    { tipe : () -> Compiler.IR.Canonical.Type String, origin : Origin, scheme : Maybe (Compiler.IR.Canonical.Type String) }


type Origin
    = -- Not a name, or one bound by an argument, a pattern or a `let`.
      Local
      -- A top level value, a type, or a record alias's constructor, of this module.
    | DefinedIn String
      -- A constructor of a custom type.
    | ConstructorOf { moduleName : String, typeName : String }


{-| The comments beside a node. Those around a `,`, an operator or `->` before it are both
before the node: `before` has the ones before the `,`, and `after` the ones after it.
`endOfLine` is a `--` comment after a field or an item, on its line.
-}
type alias Comments =
    { before : List Compiler.IR.Source.FComment
    , after : List Compiler.IR.Source.FComment
    , endOfLine : Maybe String
    }


noComments : Comments
noComments =
    { before = [], after = [], endOfLine = Nothing }


{-| Whether to print something on one line, when it fits its parts, or over several.
-}
type Layout
    = OneLine
    | MultiLine


type CallLayout
    = AllOnOneLine
      -- The first argument on the function's line, and the others each on a line below.
    | FirstOnFunctionLine
    | AllBelow


type alias Module region info =
    { name : String
    , frame : Frame
    , imports : List (Import region)
    , declarations : List (Declaration region info)
    }


{-| The parts of a module no rule reads yet, kept to print them again: the `module` line, its
doc comment, and the comments around it.
-}
type alias Frame =
    { initialComments : List Compiler.IR.Source.FComment
    , header : Maybe Compiler.Parse.Module.Header
    , headerComments : List Compiler.IR.Source.FComment
    }


{-| `region` is the module's name.
-}
type alias Import region =
    { region : region
    , comments : List Compiler.IR.Source.FComment
    , moduleName : String
    , alias_ : Maybe String
    , exposing_ : Exposing
    }


type Exposing
    = ExposingAll
      -- Empty when there is no `exposing`.
    | ExposingOnly Layout (List Exposed)


type Exposed
    = ExposedValue String
    | ExposedType String
    | ExposedTypeWithVariants String
    | ExposedOperator String


type Declaration region info
    = ValueDeclaration
        { comments : Comments
        , docs : Maybe String
        , docComments : List Compiler.IR.Source.FComment
        , definition : Definition region info
        }
    | CustomTypeDeclaration
        { region : region
        , comments : Comments
        , docs : Maybe String
        , name : String
        , nameComments : Comments
        , variables : List { comments : List Compiler.IR.Source.FComment, name : String }
        , constructors : List (ConstructorDeclaration region info)
        }
    | AliasDeclaration
        { region : region
        , comments : Comments
        , docs : Maybe String
        , aliasComments : List Compiler.IR.Source.FComment
        , name : String
        , nameComments : Comments
        , variables : List { comments : List Compiler.IR.Source.FComment, name : String }
        , tipe : Annotation region info
        }
    | PortDeclaration
        { region : region
        , comments : Comments
        , docs : Maybe String
        , name : String
        , nameComments : Comments
        , typeComments : List Compiler.IR.Source.FComment
        , tipe : Annotation region info
        }
      -- Text that didn't parse (only from a parser that goes on after an error).
    | UnparsedDeclaration { region : region, comments : Comments, text : String }


type alias ConstructorDeclaration region info =
    { region : region, comments : Comments, name : String, arguments : List (Annotation region info) }


{-| A top level value or function, or one in a `let`. `region` is its name.
-}
type alias Definition region info =
    { region : region
    , name : String
    , nameComments : List Compiler.IR.Source.FComment
    , annotation : Maybe { tipe : Annotation region info, comments : List Compiler.IR.Source.FComment }
    , arguments : List (Pattern region info)
    , body : Expr region info
    }


type LetDefinition region info
    = LetDefinition { comments : Comments, definition : Definition region info }
    | LetDestructuring { comments : Comments, pattern : Pattern region info, body : Expr region info }
    | UnparsedLet { comments : Comments, text : String }


{-| A name as written: `{ qualifier = "Json.Encode", name = "string" }`. The qualifier is ""
when there is none.
-}
type alias Reference =
    { qualifier : String, name : String }


type Expr region info
    = Expr { region : region, info : info, comments : Comments, node : ExprNode region info }


type ExprNode region info
    = -- As written, with its escapes.
      CharLiteral String
    | StringLiteral { text : String, tripleQuoted : Bool }
    | IntLiteral Int String
    | FloatLiteral Float String
      -- A value, or a constructor.
    | Name Reference
      -- `(+)`
    | OperatorFunction String
    | Negate (Expr region info)
      -- `a + b * c`, in the order it is written. An operand's comments are around its operator.
    | Operators Layout (Expr region info) (List { region : region, operator : String, right : Expr region info })
    | Lambda Layout (List (Pattern region info)) (Expr region info)
    | Call CallLayout (Expr region info) (List (Expr region info))
    | If { condition : Expr region info, then_ : Expr region info } (List (ElseIf region info)) (Expr region info)
    | Let (List (LetDefinition region info)) (Expr region info)
      -- The layout is that of `case` to `of`.
    | Case Layout (Expr region info) (List { pattern : Pattern region info, body : Expr region info })
    | Accessor String
    | Access (Expr region info) { region : region, name : String }
    | RecordUpdate Layout (Expr region info) (List (Field region info)) (List Compiler.IR.Source.FComment)
    | RecordLiteral Layout (List (Field region info)) (List Compiler.IR.Source.FComment)
    | ListLiteral Layout (List (Expr region info)) (List Compiler.IR.Source.FComment)
    | Unit
    | Tuple Layout (Expr region info) (Expr region info) (List (Expr region info))
    | Shader Compiler.IR.Source.Shader.Source
    | UnparsedExpr String


type alias ElseIf region info =
    { comments : List Compiler.IR.Source.FComment, condition : Expr region info, then_ : Expr region info }


{-| `region` is its name. The layout is `MultiLine` when the value is below the name.
-}
type alias Field region info =
    { region : region
    , comments : Comments
    , layout : Layout
    , name : String
    , nameComments : List Compiler.IR.Source.FComment
    , value : Expr region info
    }


type Pattern region info
    = Pattern { region : region, info : info, comments : Comments, node : PatternNode region info }


type PatternNode region info
    = AnythingPattern
    | VariablePattern String
      -- The fields last first, as eco's parser keeps them.
    | RecordPattern (List (PatternField region)) (List Compiler.IR.Source.FComment)
    | AsPattern (Pattern region info) (PatternField region)
    | UnitPattern (List Compiler.IR.Source.FComment)
    | TuplePattern (Pattern region info) (Pattern region info) (List (Pattern region info))
    | ConstructorPattern Reference (List (Pattern region info))
    | ListPattern (List (Pattern region info)) (List Compiler.IR.Source.FComment)
    | ConsPattern (Pattern region info) (Pattern region info)
    | CharPattern String
    | StringPattern { text : String, tripleQuoted : Bool }
    | IntPattern Int String
    | UnparsedPattern String


type alias PatternField region =
    { region : region, comments : Comments, name : String }


{-| A type as written in code. Its comments are around the `->` or `,` before it.
-}
type Annotation region info
    = Annotation { region : region, info : info, comments : Comments, node : AnnotationNode region info }


type AnnotationNode region info
    = -- `a -> b -> c`: its first argument, and the rest with the result last.
      FunctionType Layout (Annotation region info) (List (Annotation region info))
    | TypeVariable String
    | NamedType Layout Reference (List (Annotation region info))
    | RecordType Layout (List (TypeField region info)) (List Compiler.IR.Source.FComment)
    | ExtensibleRecordType Layout { comments : Comments, name : String } (List (TypeField region info)) (List Compiler.IR.Source.FComment)
    | UnitType
    | TupleType Layout (Annotation region info) (Annotation region info) (List (Annotation region info))


type alias TypeField region info =
    { region : region
    , comments : Comments
    , layout : Layout
    , name : String
    , nameComments : List Compiler.IR.Source.FComment
    , tipe : Annotation region info
    }



-- NEW CODE


{-| A name, or a constructor: `value "Json.Encode" "string"`, `value "" "x"`.
-}
value : String -> String -> NewExpr
value qualifier name =
    new (Name { qualifier = qualifier, name = name })


{-| A call on one line. Give it at least one argument.
-}
call : NewExpr -> List NewExpr -> NewExpr
call function arguments =
    new (Call AllOnOneLine function arguments)


new : ExprNode () () -> NewExpr
new node =
    Expr { region = (), info = (), comments = noComments, node = node }


{-| An expression as new code, to use in a fix.
-}
uncheck : Expr region info -> NewExpr
uncheck =
    mapExpr toNew


uncheckDeclaration : Declaration region info -> NewDeclaration
uncheckDeclaration =
    mapDeclaration toNew


uncheckModule : Module region info -> NewModule
uncheckModule =
    mapModule toNew


toNew : Mapper region info () ()
toNew =
    { region = \_ -> (), info = \_ _ -> (), reference = \_ _ reference -> reference, expr = \_ -> Nothing }


{-| A declaration as new code, with each expression `change` gives something for replaced by
that, keeping the comments around it. What it gives isn't looked in again.
-}
replace : (Expr region info -> Maybe NewExpr) -> Declaration region info -> NewDeclaration
replace change =
    mapDeclaration { toNew | expr = change }



-- MAPPING


{-| How to change a tree: its regions, its infos and every name in it (the names of values,
constructors and types), and any expression to replace as a whole. `info` also gets the name
its node uses, if it is one that uses a name.
-}
type alias Mapper region info region2 info2 =
    { region : region -> region2
    , info : Maybe ( UseKind, Reference ) -> info -> info2
    , reference : UseKind -> info -> Reference -> Reference
    , expr : Expr region info -> Maybe (Expr region2 info2)
    }


mapModule : Mapper region info region2 info2 -> Module region info -> Module region2 info2
mapModule mapper module_ =
    { name = module_.name
    , frame = module_.frame
    , imports =
        List.map
            (\import_ ->
                { region = mapper.region import_.region
                , comments = import_.comments
                , moduleName = import_.moduleName
                , alias_ = import_.alias_
                , exposing_ = import_.exposing_
                }
            )
            module_.imports
    , declarations = List.map (mapDeclaration mapper) module_.declarations
    }


mapDeclaration : Mapper region info region2 info2 -> Declaration region info -> Declaration region2 info2
mapDeclaration mapper declaration =
    case declaration of
        ValueDeclaration data ->
            ValueDeclaration
                { comments = data.comments
                , docs = data.docs
                , docComments = data.docComments
                , definition = mapDefinition mapper data.definition
                }

        CustomTypeDeclaration data ->
            CustomTypeDeclaration
                { region = mapper.region data.region
                , comments = data.comments
                , docs = data.docs
                , name = data.name
                , nameComments = data.nameComments
                , variables = data.variables
                , constructors =
                    List.map
                        (\constructor ->
                            { region = mapper.region constructor.region
                            , comments = constructor.comments
                            , name = constructor.name
                            , arguments = List.map (mapAnnotation mapper) constructor.arguments
                            }
                        )
                        data.constructors
                }

        AliasDeclaration data ->
            AliasDeclaration
                { region = mapper.region data.region
                , comments = data.comments
                , docs = data.docs
                , aliasComments = data.aliasComments
                , name = data.name
                , nameComments = data.nameComments
                , variables = data.variables
                , tipe = mapAnnotation mapper data.tipe
                }

        PortDeclaration data ->
            PortDeclaration
                { region = mapper.region data.region
                , comments = data.comments
                , docs = data.docs
                , name = data.name
                , nameComments = data.nameComments
                , typeComments = data.typeComments
                , tipe = mapAnnotation mapper data.tipe
                }

        UnparsedDeclaration data ->
            UnparsedDeclaration { region = mapper.region data.region, comments = data.comments, text = data.text }


mapDefinition : Mapper region info region2 info2 -> Definition region info -> Definition region2 info2
mapDefinition mapper definition =
    { region = mapper.region definition.region
    , name = definition.name
    , nameComments = definition.nameComments
    , annotation =
        Maybe.map
            (\annotation -> { tipe = mapAnnotation mapper annotation.tipe, comments = annotation.comments })
            definition.annotation
    , arguments = List.map (mapPattern mapper) definition.arguments
    , body = mapExpr mapper definition.body
    }


{-| The comments around an expression stay when it is replaced, with those that come with its
replacement (often a part of it) inside them.
-}
keepComments : Comments -> Comments -> Comments
keepComments old replacement =
    if old == replacement then
        old

    else
        case ( old.endOfLine, replacement.endOfLine ) of
            ( Just _, Just inner ) ->
                { before = old.before ++ Compiler.IR.Source.LineComment inner :: replacement.before
                , after = replacement.after ++ old.after
                , endOfLine = old.endOfLine
                }

            ( Just _, Nothing ) ->
                { before = old.before ++ replacement.before
                , after = replacement.after ++ old.after
                , endOfLine = old.endOfLine
                }

            ( Nothing, _ ) ->
                { before = old.before ++ replacement.before
                , after = replacement.after ++ old.after
                , endOfLine = replacement.endOfLine
                }


mapExpr : Mapper region info region2 info2 -> Expr region info -> Expr region2 info2
mapExpr mapper ((Expr data) as whole) =
    case mapper.expr whole of
        Just (Expr replacement) ->
            Expr { replacement | comments = keepComments data.comments replacement.comments }

        Nothing ->
            Expr
                { region = mapper.region data.region
                , info =
                    mapper.info
                        (case data.node of
                            Name reference ->
                                Just ( ValueUse, reference )

                            _ ->
                                Nothing
                        )
                        data.info
                , comments = data.comments
                , node = mapExprNode mapper data.info data.node
                }


mapExprNode : Mapper region info region2 info2 -> info -> ExprNode region info -> ExprNode region2 info2
mapExprNode mapper info node =
    let
        expr : Expr region info -> Expr region2 info2
        expr =
            mapExpr mapper

        fields : List (Field region info) -> List (Field region2 info2)
        fields =
            List.map
                (\field ->
                    { region = mapper.region field.region
                    , comments = field.comments
                    , layout = field.layout
                    , name = field.name
                    , nameComments = field.nameComments
                    , value = expr field.value
                    }
                )
    in
    case node of
        CharLiteral text ->
            CharLiteral text

        StringLiteral literal ->
            StringLiteral literal

        IntLiteral number text ->
            IntLiteral number text

        FloatLiteral number text ->
            FloatLiteral number text

        Name reference ->
            Name (mapper.reference ValueUse info reference)

        OperatorFunction operator ->
            OperatorFunction operator

        Negate inner ->
            Negate (expr inner)

        Operators layout first rest ->
            Operators layout
                (expr first)
                (List.map
                    (\part -> { region = mapper.region part.region, operator = part.operator, right = expr part.right })
                    rest
                )

        Lambda layout arguments body ->
            Lambda layout (List.map (mapPattern mapper) arguments) (expr body)

        Call layout function arguments ->
            Call layout (expr function) (List.map expr arguments)

        If first elseIfs else_ ->
            If { condition = expr first.condition, then_ = expr first.then_ }
                (List.map
                    (\elseIf -> { comments = elseIf.comments, condition = expr elseIf.condition, then_ = expr elseIf.then_ })
                    elseIfs
                )
                (expr else_)

        Let definitions body ->
            Let (List.map (mapLetDefinition mapper) definitions) (expr body)

        Case layout subject branches ->
            Case layout
                (expr subject)
                (List.map (\branch -> { pattern = mapPattern mapper branch.pattern, body = expr branch.body }) branches)

        Accessor name ->
            Accessor name

        Access record field ->
            Access (expr record) { region = mapper.region field.region, name = field.name }

        RecordUpdate layout record updated comments ->
            RecordUpdate layout (expr record) (fields updated) comments

        RecordLiteral layout given comments ->
            RecordLiteral layout (fields given) comments

        ListLiteral layout items comments ->
            ListLiteral layout (List.map expr items) comments

        Unit ->
            Unit

        Tuple layout first second rest ->
            Tuple layout (expr first) (expr second) (List.map expr rest)

        Shader source ->
            Shader source

        UnparsedExpr text ->
            UnparsedExpr text


mapLetDefinition : Mapper region info region2 info2 -> LetDefinition region info -> LetDefinition region2 info2
mapLetDefinition mapper letDefinition =
    case letDefinition of
        LetDefinition data ->
            LetDefinition { comments = data.comments, definition = mapDefinition mapper data.definition }

        LetDestructuring data ->
            LetDestructuring
                { comments = data.comments, pattern = mapPattern mapper data.pattern, body = mapExpr mapper data.body }

        UnparsedLet data ->
            UnparsedLet data


mapPattern : Mapper region info region2 info2 -> Pattern region info -> Pattern region2 info2
mapPattern mapper (Pattern data) =
    let
        pattern : Pattern region info -> Pattern region2 info2
        pattern =
            mapPattern mapper

        field : PatternField region -> PatternField region2
        field { region, comments, name } =
            { region = mapper.region region, comments = comments, name = name }
    in
    Pattern
        { region = mapper.region data.region
        , info =
            mapper.info
                (case data.node of
                    ConstructorPattern reference _ ->
                        Just ( PatternUse, reference )

                    _ ->
                        Nothing
                )
                data.info
        , comments = data.comments
        , node =
            case data.node of
                AnythingPattern ->
                    AnythingPattern

                VariablePattern name ->
                    VariablePattern name

                RecordPattern fields comments ->
                    RecordPattern (List.map field fields) comments

                AsPattern inner name ->
                    AsPattern (pattern inner) (field name)

                UnitPattern comments ->
                    UnitPattern comments

                TuplePattern first second rest ->
                    TuplePattern (pattern first) (pattern second) (List.map pattern rest)

                ConstructorPattern reference arguments ->
                    ConstructorPattern (mapper.reference PatternUse data.info reference) (List.map pattern arguments)

                ListPattern items comments ->
                    ListPattern (List.map pattern items) comments

                ConsPattern first rest ->
                    ConsPattern (pattern first) (pattern rest)

                CharPattern text ->
                    CharPattern text

                StringPattern literal ->
                    StringPattern literal

                IntPattern number text ->
                    IntPattern number text

                UnparsedPattern text ->
                    UnparsedPattern text
        }


mapAnnotation : Mapper region info region2 info2 -> Annotation region info -> Annotation region2 info2
mapAnnotation mapper (Annotation data) =
    let
        annotation : Annotation region info -> Annotation region2 info2
        annotation =
            mapAnnotation mapper

        fields : List (TypeField region info) -> List (TypeField region2 info2)
        fields =
            List.map
                (\field ->
                    { region = mapper.region field.region
                    , comments = field.comments
                    , layout = field.layout
                    , name = field.name
                    , nameComments = field.nameComments
                    , tipe = annotation field.tipe
                    }
                )
    in
    Annotation
        { region = mapper.region data.region
        , info =
            mapper.info
                (case data.node of
                    NamedType _ reference _ ->
                        Just ( TypeUse, reference )

                    _ ->
                        Nothing
                )
                data.info
        , comments = data.comments
        , node =
            case data.node of
                FunctionType layout first rest ->
                    FunctionType layout (annotation first) (List.map annotation rest)

                TypeVariable name ->
                    TypeVariable name

                NamedType layout reference arguments ->
                    NamedType layout (mapper.reference TypeUse data.info reference) (List.map annotation arguments)

                RecordType layout given comments ->
                    RecordType layout (fields given) comments

                ExtensibleRecordType layout extended given comments ->
                    ExtensibleRecordType layout extended (fields given) comments

                UnitType ->
                    UnitType

                TupleType layout first second rest ->
                    TupleType layout (annotation first) (annotation second) (List.map annotation rest)
        }



-- READING


{-| What a declaration declares.
-}
declarationName : Declaration region info -> String
declarationName declaration =
    case declaration of
        ValueDeclaration data ->
            data.definition.name

        CustomTypeDeclaration data ->
            data.name

        AliasDeclaration data ->
            data.name

        PortDeclaration data ->
            data.name

        UnparsedDeclaration _ ->
            ""


type UseKind
    = -- In an expression: a value, or a constructor making one.
      ValueUse
      -- A constructor in a pattern.
    | PatternUse
    | TypeUse


{-| `region` is where the node named is, which for a constructor in a pattern and a type
includes its arguments. A name always starts it.
-}
type alias NameUse region info =
    { region : region, info : info, kind : UseKind, reference : Reference }


{-| Every name a declaration uses, in the order they are written.
-}
declarationNames : Declaration region info -> List (NameUse region info)
declarationNames declaration =
    declarationParts declaration [] |> List.filterMap partName


{-| The names a declaration's arguments, patterns and `let`s give, and the fields its patterns take.
-}
boundNames : Declaration region info -> List String
boundNames declaration =
    declarationParts declaration [] |> List.concatMap partNames


{-| The names a pattern gives, and the fields it takes.
-}
patternNames : Pattern region info -> List String
patternNames pattern =
    patternParts pattern [] |> List.concatMap partNames


partNames : Part region info -> List String
partNames part =
    case part of
        ExprPart (Expr data) ->
            case data.node of
                Let definitions _ ->
                    List.filterMap
                        (\definition ->
                            case definition of
                                LetDefinition let_ ->
                                    Just let_.definition.name

                                LetDestructuring _ ->
                                    Nothing

                                UnparsedLet _ ->
                                    Nothing
                        )
                        definitions

                _ ->
                    []

        PatternPart (Pattern data) ->
            case data.node of
                VariablePattern name ->
                    [ name ]

                RecordPattern fields _ ->
                    List.map .name fields

                AsPattern _ name ->
                    [ name.name ]

                _ ->
                    []

        AnnotationPart _ ->
            []


{-| Every expression in a declaration, the ones inside others too.
-}
expressions : Declaration region info -> List (Expr region info)
expressions declaration =
    declarationParts declaration [] |> List.filterMap partExpr


{-| An expression and all those inside it.
-}
expressionsIn : Expr region info -> List (Expr region info)
expressionsIn expr =
    exprParts expr [] |> List.filterMap partExpr


partExpr : Part region info -> Maybe (Expr region info)
partExpr part =
    case part of
        ExprPart expr ->
            Just expr

        PatternPart _ ->
            Nothing

        AnnotationPart _ ->
            Nothing


{-| The info of every node in a declaration.
-}
infos : Declaration region info -> List info
infos declaration =
    declarationParts declaration []
        |> List.map
            (\part ->
                case part of
                    ExprPart (Expr data) ->
                        data.info

                    PatternPart (Pattern data) ->
                        data.info

                    AnnotationPart (Annotation data) ->
                        data.info
            )


type Part region info
    = ExprPart (Expr region info)
    | PatternPart (Pattern region info)
    | AnnotationPart (Annotation region info)


partName : Part region info -> Maybe (NameUse region info)
partName part =
    case part of
        ExprPart (Expr data) ->
            case data.node of
                Name reference ->
                    Just { region = data.region, info = data.info, kind = ValueUse, reference = reference }

                _ ->
                    Nothing

        PatternPart (Pattern data) ->
            case data.node of
                ConstructorPattern reference _ ->
                    Just { region = data.region, info = data.info, kind = PatternUse, reference = reference }

                _ ->
                    Nothing

        AnnotationPart (Annotation data) ->
            case data.node of
                NamedType _ reference _ ->
                    Just { region = data.region, info = data.info, kind = TypeUse, reference = reference }

                _ ->
                    Nothing


{-| These add the parts of what they are given, outermost first, to the front of the parts
after it.
-}
declarationParts : Declaration region info -> List (Part region info) -> List (Part region info)
declarationParts declaration after =
    case declaration of
        ValueDeclaration data ->
            definitionParts data.definition after

        CustomTypeDeclaration data ->
            List.foldr (\constructor parts -> List.foldr annotationParts parts constructor.arguments) after data.constructors

        AliasDeclaration data ->
            annotationParts data.tipe after

        PortDeclaration data ->
            annotationParts data.tipe after

        UnparsedDeclaration _ ->
            after


definitionParts : Definition region info -> List (Part region info) -> List (Part region info)
definitionParts definition after =
    let
        inside : List (Part region info)
        inside =
            List.foldr patternParts (exprParts definition.body after) definition.arguments
    in
    case definition.annotation of
        Just annotation ->
            annotationParts annotation.tipe inside

        Nothing ->
            inside


exprParts : Expr region info -> List (Part region info) -> List (Part region info)
exprParts ((Expr data) as whole) after =
    let
        fields : List (Field region info) -> List (Part region info)
        fields list =
            List.foldr (\field parts -> exprParts field.value parts) after list
    in
    ExprPart whole
        :: (case data.node of
                CharLiteral _ ->
                    after

                StringLiteral _ ->
                    after

                IntLiteral _ _ ->
                    after

                FloatLiteral _ _ ->
                    after

                Name _ ->
                    after

                OperatorFunction _ ->
                    after

                Negate inner ->
                    exprParts inner after

                Operators _ first rest ->
                    exprParts first (List.foldr (\part parts -> exprParts part.right parts) after rest)

                Lambda _ arguments body ->
                    List.foldr patternParts (exprParts body after) arguments

                Call _ function arguments ->
                    exprParts function (List.foldr exprParts after arguments)

                If first elseIfs else_ ->
                    exprParts first.condition
                        (exprParts first.then_
                            (List.foldr
                                (\elseIf parts -> exprParts elseIf.condition (exprParts elseIf.then_ parts))
                                (exprParts else_ after)
                                elseIfs
                            )
                        )

                Let definitions body ->
                    List.foldr letDefinitionParts (exprParts body after) definitions

                Case _ subject branches ->
                    exprParts subject
                        (List.foldr
                            (\branch parts -> patternParts branch.pattern (exprParts branch.body parts))
                            after
                            branches
                        )

                Accessor _ ->
                    after

                Access record _ ->
                    exprParts record after

                RecordUpdate _ record updated _ ->
                    exprParts record (fields updated)

                RecordLiteral _ given _ ->
                    fields given

                ListLiteral _ items _ ->
                    List.foldr exprParts after items

                Unit ->
                    after

                Tuple _ first second rest ->
                    List.foldr exprParts after (first :: second :: rest)

                Shader _ ->
                    after

                UnparsedExpr _ ->
                    after
           )


letDefinitionParts : LetDefinition region info -> List (Part region info) -> List (Part region info)
letDefinitionParts letDefinition after =
    case letDefinition of
        LetDefinition data ->
            definitionParts data.definition after

        LetDestructuring data ->
            patternParts data.pattern (exprParts data.body after)

        UnparsedLet _ ->
            after


patternParts : Pattern region info -> List (Part region info) -> List (Part region info)
patternParts ((Pattern data) as whole) after =
    PatternPart whole
        :: (case data.node of
                AnythingPattern ->
                    after

                VariablePattern _ ->
                    after

                RecordPattern _ _ ->
                    after

                AsPattern inner _ ->
                    patternParts inner after

                UnitPattern _ ->
                    after

                TuplePattern first second rest ->
                    List.foldr patternParts after (first :: second :: rest)

                ConstructorPattern _ arguments ->
                    List.foldr patternParts after arguments

                ListPattern items _ ->
                    List.foldr patternParts after items

                ConsPattern first rest ->
                    patternParts first (patternParts rest after)

                CharPattern _ ->
                    after

                StringPattern _ ->
                    after

                IntPattern _ _ ->
                    after

                UnparsedPattern _ ->
                    after
           )


annotationParts : Annotation region info -> List (Part region info) -> List (Part region info)
annotationParts ((Annotation data) as whole) after =
    let
        fields : List (TypeField region info) -> List (Part region info)
        fields list =
            List.foldr (\field parts -> annotationParts field.tipe parts) after list
    in
    AnnotationPart whole
        :: (case data.node of
                FunctionType _ first rest ->
                    List.foldr annotationParts after (first :: rest)

                TypeVariable _ ->
                    after

                NamedType _ _ arguments ->
                    List.foldr annotationParts after arguments

                RecordType _ given _ ->
                    fields given

                ExtensibleRecordType _ _ given _ ->
                    fields given

                UnitType ->
                    after

                TupleType _ first second rest ->
                    List.foldr annotationParts after (first :: second :: rest)
           )
