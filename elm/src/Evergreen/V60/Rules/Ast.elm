module Evergreen.V60.Rules.Ast exposing (..)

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

import Evergreen.V29.Compiler.IR.Source.Shader
import Evergreen.V60.Compiler.IR.Source
import Evergreen.V60.Compiler.Parse.Module


type alias NewModule =
    Module () ()


{-| From the first character to just past the last, rows and columns counted from 1.
-}
type alias Region =
    { start : { row : Int, column : Int }, end : { row : Int, column : Int } }


{-| The comments beside a node. Those around a `,`, an operator or `->` before it are both
before the node: `before` has the ones before the `,`, and `after` the ones after it.
`endOfLine` is a `--` comment after a field or an item, on its line.
-}
type alias Comments =
    { before : List Evergreen.V60.Compiler.IR.Source.FComment
    , after : List Evergreen.V60.Compiler.IR.Source.FComment
    , endOfLine : Maybe String
    }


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
    { initialComments : List Evergreen.V60.Compiler.IR.Source.FComment
    , header : Maybe Evergreen.V60.Compiler.Parse.Module.Header
    , headerComments : List Evergreen.V60.Compiler.IR.Source.FComment
    }


{-| `region` is the module's name.
-}
type alias Import region =
    { region : region
    , comments : List Evergreen.V60.Compiler.IR.Source.FComment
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
        , docComments : List Evergreen.V60.Compiler.IR.Source.FComment
        , definition : Definition region info
        }
    | CustomTypeDeclaration
        { region : region
        , comments : Comments
        , docs : Maybe String
        , name : String
        , nameComments : Comments
        , variables : List { comments : List Evergreen.V60.Compiler.IR.Source.FComment, name : String }
        , constructors : List (ConstructorDeclaration region info)
        }
    | AliasDeclaration
        { region : region
        , comments : Comments
        , docs : Maybe String
        , aliasComments : List Evergreen.V60.Compiler.IR.Source.FComment
        , name : String
        , nameComments : Comments
        , variables : List { comments : List Evergreen.V60.Compiler.IR.Source.FComment, name : String }
        , tipe : Annotation region info
        }
    | PortDeclaration
        { region : region
        , comments : Comments
        , docs : Maybe String
        , name : String
        , nameComments : Comments
        , typeComments : List Evergreen.V60.Compiler.IR.Source.FComment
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
    , nameComments : List Evergreen.V60.Compiler.IR.Source.FComment
    , annotation : Maybe { tipe : Annotation region info, comments : List Evergreen.V60.Compiler.IR.Source.FComment }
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
    | RecordUpdate Layout (Expr region info) (List (Field region info)) (List Evergreen.V60.Compiler.IR.Source.FComment)
    | RecordLiteral Layout (List (Field region info)) (List Evergreen.V60.Compiler.IR.Source.FComment)
    | ListLiteral Layout (List (Expr region info)) (List Evergreen.V60.Compiler.IR.Source.FComment)
    | Unit
    | Tuple Layout (Expr region info) (Expr region info) (List (Expr region info))
    | Shader Evergreen.V29.Compiler.IR.Source.Shader.Source
    | UnparsedExpr String


type alias ElseIf region info =
    { comments : List Evergreen.V60.Compiler.IR.Source.FComment
    , condition : Expr region info
    , then_ : Expr region info
    }


{-| `region` is its name. The layout is `MultiLine` when the value is below the name.
-}
type alias Field region info =
    { region : region
    , comments : Comments
    , layout : Layout
    , name : String
    , nameComments : List Evergreen.V60.Compiler.IR.Source.FComment
    , value : Expr region info
    }


type Pattern region info
    = Pattern { region : region, info : info, comments : Comments, node : PatternNode region info }


type PatternNode region info
    = AnythingPattern
    | VariablePattern String
      -- The fields last first, as eco's parser keeps them.
    | RecordPattern (List (PatternField region)) (List Evergreen.V60.Compiler.IR.Source.FComment)
    | AsPattern (Pattern region info) (PatternField region)
    | UnitPattern (List Evergreen.V60.Compiler.IR.Source.FComment)
    | TuplePattern (Pattern region info) (Pattern region info) (List (Pattern region info))
    | ConstructorPattern Reference (List (Pattern region info))
    | ListPattern (List (Pattern region info)) (List Evergreen.V60.Compiler.IR.Source.FComment)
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
    | RecordType Layout (List (TypeField region info)) (List Evergreen.V60.Compiler.IR.Source.FComment)
    | ExtensibleRecordType
        Layout
        { comments : Comments
        , name : String
        }
        (List (TypeField region info))
        (List Evergreen.V60.Compiler.IR.Source.FComment)
    | UnitType
    | TupleType Layout (Annotation region info) (Annotation region info) (List (Annotation region info))


type alias TypeField region info =
    { region : region
    , comments : Comments
    , layout : Layout
    , name : String
    , nameComments : List Evergreen.V60.Compiler.IR.Source.FComment
    , tipe : Annotation region info
    }



-- NEW CODE
-- MAPPING
-- READING
