module Evergreen.V54.Compiler.IR.Canonical exposing (..)

{-| The canonical AST is a module after name resolution. It exists so that
later phases can read the facts below about a name from the node that uses
it, instead of looking them up again.

Canonicalization finds, for most references to a top-level value, type,
constructor or operator, its _home_: the module it resolves to, as a
`ModuleName.Canonical` (a package and a module name). In a module that
imports `List as L`, `L.map` becomes a reference to `map` in `elm/core`'s
`List`. At the same time canonicalization copies onto
the node the facts that later phases would otherwise have to find in other
declarations: the annotation of an imported value or operator and of any
constructor, the function an operator stands for, a constructor's index and,
in a constructor pattern, the whole declaration of its custom type. These
copies are why several constructors of `Expr_` and `Pattern_` carry more than
their syntax needs.

Every expression and pattern is wrapped twice: in `A.Located`, which gives its
source region, and in a record (`ExprInfo`, `PatternInfo`) that adds its _node
id_, an integer that tables of per-node types are indexed by. Canonicalization
gives ids that are distinct within one module, not across modules;
`Compiler.Canonicalize.Ids` describes how they are handed out.

`Type` is parameterised by how a type variable is identified. A `Type Name`
identifies it by its name, as written in source or as the type checker
generates it, and is what canonicalization and type checking produce. A
`Type MVarId` identifies it by a program-wide `Compiler.Core.TypeIds.MVarId`,
and is what monomorphization works on. Every function arrow carries an _arrow
slot_, whose possible values at each phase `Compiler.Core.TypeIds.ArrowSlot`
describes.

Most of the file is binary codecs. Types, annotations, aliases and unions each
have a codec with an `S` suffix, which writes every string through a
`StringTable` as `Compiler.Core.StringTable` describes, and a plain codec, which
is the `S` codec with `StringTable.disabled` and so writes every string inline.
For annotations, types and unions, a `collectStringsFrom*` function gives a
`StringTable.Collector` every string the `S` encoder will write, so that the
table can be built first. Expressions, patterns and definitions have only a
plain codec, reached through `fieldUpdateEncoder`.


# Modules

@docs Module, ModuleData, Exports, Export, Effects, Manager, Port
@docs Payload, payloadType, payloadContainsBytes


# Expressions

@docs Expr, ExprInfo, Expr_, CaseBranch, FieldUpdate


# Definitions

@docs Def, Decls


# Patterns

@docs Pattern, PatternInfo, Pattern_, PatternCtorArg


# Types

@docs Type, Annotation, FreeVars, AliasType, FieldType, fieldsToList


# Type Declarations

@docs Union, UnionData, Alias, Ctor, CtorData, CtorOpts, Binop


# Serialization

@docs annotationEncoder, annotationDecoder
@docs typeEncoder, typeDecoder
@docs aliasEncoder, aliasDecoder
@docs unionEncoder, unionDecoder
@docs ctorOptsEncoder, ctorOptsDecoder
@docs fieldUpdateEncoder, fieldUpdateDecoder


# String-Interned Serialization

@docs arrowSlotToInt, arrowSlotFromInt, freeVarsEncoderS, freeVarsDecoderS
@docs unionEncoderS, unionDecoderS
@docs collectStringsFromType
@docs collectStringsFromUnion
@docs noArrow, tLambda

-}

import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.Core.Index as Index
import Evergreen.V29.Compiler.Core.Name exposing (Name)
import Evergreen.V29.Compiler.Core.TypeIds as TypeIds
import Evergreen.V29.Compiler.Elm.ModuleName as ModuleName
import Evergreen.V29.Compiler.IR.Source.Binop as Binop
import Evergreen.V29.Compiler.IR.Source.Shader as Shader
import Evergreen.V29.Data.Map
import Evergreen.V54.Compiler.IR.Source as Src



-- ====== Expressions ======


{-| An expression with its source region and its node id.
-}
type alias Expr =
    A.Located ExprInfo


{-| An expression's node id together with the expression itself.
-}
type alias ExprInfo =
    { id : Int
    , node : Expr_
    }


{-| One node of a canonical expression: which kind of expression it is, with
its parts.

The variable references differ in where the name was found, and each carries
what later phases need to know about it. `VarLocal` is a name bound inside the
definition being canonicalized, by an argument, a pattern or a `let`.
`VarTopLevel` is a top-level value of the module being canonicalized, with
that module's home. `VarKernel` is a function of a kernel module, given as the
kernel prefix (`Elm` or `Eco`), the rest of the module name (`List` for
`Elm.Kernel.List`) and the function name; the canonicalizer produces it only in
a module of a kernel package. `VarForeign` is a value imported from another
module, other than a `Debug` value, with its annotation. `VarCtor` is a
constructor reference, local or imported, with its custom type's `CtorOpts`,
its home, its name, its zero-based index among its type's constructors, and
its annotation. A record alias's constructor is a `VarCtor` too, with
`Normal` and index 0. `VarDebug` is a reference to a value of `Debug`, with its
annotation; the home it carries is the module the reference appears in, not
`Debug`.

`VarOperator` is an operator used as a value, as in `(+)`, and `Binop` is an
operator applied to a left and a right operand. Both carry the operator as
written, then the home and name of the function it stands for, and its
annotation.

`Chr` and `Str` hold the literal in escaped form, not the value it denotes;
`Compiler.Parse.String` produces that form. `Negate` is a unary
minus.

`If` holds the `if` and `else if` conditions, each paired with its branch, in
order, and then the final `else` branch. `Let` binds one definition, `LetRec`
a group of definitions that may refer to one another, and `LetDestruct` a
pattern to the value of an expression, before the body that follows.

`Accessor` is a field-access function such as `.name`. `Access` reads one
field of a record expression. `Update` holds the record being updated and the
new value of each named field, and `Record` the fields of a record literal;
both are keyed by field name, and each key keeps the region of the name.

`Tuple` holds the first and second elements and the third of a three-element
tuple, if any.
`Shader` holds the source text of a GLSL shader and the types of its
attributes, uniforms and varyings, in the forms `Compiler.IR.Source.Shader`
describes.

`Hole` is text that didn't parse (`Compiler.IR.Source.BadSyntax`): it may have any
type, and the type checker finds no fault with it.

-}
type Expr_
    = VarLocal Name
    | VarTopLevel ModuleName.Canonical Name
    | VarKernel Name Name Name
    | VarForeign ModuleName.Canonical Name (Annotation Name)
    | VarCtor CtorOpts ModuleName.Canonical Name Index.ZeroBased (Annotation Name)
    | VarDebug ModuleName.Canonical Name (Annotation Name)
    | VarOperator Name ModuleName.Canonical Name (Annotation Name)
    | Chr String
    | Str String
    | Int Int
    | Float Float
    | List (List Expr)
    | Negate Expr
    | Binop Name ModuleName.Canonical Name (Annotation Name) Expr Expr
    | Lambda (List Pattern) Expr
    | Call Expr (List Expr)
    | If (List ( Expr, Expr )) Expr
    | Let Def Expr
    | LetRec (List Def) Expr
    | LetDestruct Pattern Expr Expr
    | Case Expr (List CaseBranch)
    | Accessor Name
    | Access Expr (A.Located Name)
    | Update Expr (Evergreen.V29.Data.Map.Dict String (A.Located Name) FieldUpdate)
    | Record (Evergreen.V29.Data.Map.Dict String (A.Located Name) Expr)
    | Unit
    | Tuple Expr Expr (Maybe Expr)
    | Shader Shader.Source Shader.Types
    | Hole


{-| One branch of a `case` expression: its pattern and the expression it
evaluates to.
-}
type CaseBranch
    = CaseBranch Pattern Expr


{-| The new value of one field in a record update, with the region of the
field's name.
-}
type FieldUpdate
    = FieldUpdate A.Region Expr



-- ====== Definitions ======


{-| A definition of a value or function, top-level or in a `let`.

A `Def` has no type annotation, and holds the name, the argument patterns and
the body.

A `TypedDef` has an annotation, and the annotation's type is split across it.
It holds the name, the type variables the annotation quantifies over, each
argument pattern paired with the type the annotation gives that argument, the
body, and the result type: what remains of the annotated type once the
arguments' types are taken off.

-}
type Def
    = Def (A.Located Name) (List Pattern) Expr
    | TypedDef (A.Located Name) FreeVars (List ( Pattern, Type Name )) Expr (Type Name)



-- ====== Patterns ======


{-| A pattern with its source region and its node id.
-}
type alias Pattern =
    A.Located PatternInfo


{-| A pattern's node id together with the pattern itself.
-}
type alias PatternInfo =
    { id : Int
    , node : Pattern_
    }


{-| One node of a canonical pattern: which kind of pattern it is, with its
parts.

`PAnything` is `_`. `PRecord` holds the names of the fields a record pattern
such as `{ x, y }` binds. `PAlias` is a pattern followed by `as` and a name.
`PTuple` holds the first and second elements and the third of a
three-element tuple pattern, if any, and `PCons` the head and tail patterns of `::`.

`PChr` and `PStr` hold the literal in escaped form, as `Chr` and `Str` do.
The `Bool` of `PStr` is `True` for a triple-quoted string.

`PBool` is a `True` or `False` pattern: a constructor pattern for
`Basics.Bool`, with the declaration of `Bool` and which of the two it is.

`PCtor` is a pattern for any other constructor. `home` and `type_` are the
module and name of the custom type, and `union` is that type's whole
declaration, which gives its constructors, how many there are and its
`CtorOpts` without a lookup. `name` is the constructor's name and `index` its
zero-based position among the type's constructors. `args` holds a pattern for
each of the constructor's arguments.

-}
type Pattern_
    = PAnything
    | PVar Name
    | PRecord (List Name)
    | PAlias Pattern Name
    | PUnit
    | PTuple Pattern Pattern (Maybe Pattern)
    | PList (List Pattern)
    | PCons Pattern Pattern
    | PBool Union Bool
    | PChr String
    | PStr String Bool
    | PInt Int
    | PCtor
        { home : ModuleName.Canonical
        , type_ : Name
        , union : Union
        , name : Name
        , index : Index.ZeroBased
        , args : List PatternCtorArg
        }


{-| One argument of a constructor pattern: its zero-based position among the
constructor's arguments, the type the constructor declares for it, in terms of
its custom type's own type variables, and the pattern it is matched against.
-}
type PatternCtorArg
    = PatternCtorArg Index.ZeroBased (Type Name) Pattern



-- ====== Types ======


{-| A type together with the names of the type variables it is polymorphic in.
-}
type Annotation id
    = Forall FreeVars (Type id)


{-| The names of the type variables an annotation quantifies over. Only the
keys mean anything.

This is a name for a `Dict`, not a new type, so the compiler does not check
that its names are the variables of any particular type.

-}
type alias FreeVars =
    Dict Name ()


{-| A canonical type, in which every named type carries its home and a type
variable is identified by an `id`, as the module documentation describes.

`TLambda` is a function type from its first type to its second, so a function
of several arguments is a chain of them. Its first field is the arrow slot,
whose meaning `Compiler.Core.TypeIds.ArrowSlot` describes; `tLambda` builds an
arrow with no identity.

`TType` is a named type other than an alias, by home and name, applied to its
arguments.

`TRecord` holds each field's type by field name, and the extension variable of
an extensible record type such as `{ r | x : Int }`, or `Nothing`.

`TTuple` holds the first and second element types and the third of a
three-element tuple type, if any.

`TAlias` is a use of a type alias: its home and name, each of the alias's
parameter names paired with the type given for it at this use, and the
aliased type as an `AliasType`.

-}
type Type id
    = TLambda TypeIds.ArrowSlot (Type id) (Type id)
    | TVar id
    | TType ModuleName.Canonical Name (List (Type id))
    | TRecord (Dict Name (FieldType id)) (Maybe id)
    | TUnit
    | TTuple (Type id) (Type id) (Maybe (Type id))
    | TAlias ModuleName.Canonical Name (List ( id, Type id )) (AliasType id)


{-| The aliased type at one use of a type alias, in one of two forms.

A `Holey` body is written in terms of the alias's own parameter names, which
the use's argument list in `TAlias` gives types to. Those names are bound by
the alias, not free in the type, and the body mentions only the parameters it
uses, so a phantom parameter does not appear in it. `Compiler.Canonicalize.Type`
builds every alias named in a type this way.

A `Filled` body has the use's argument types already put in place of the
parameters. It is the form of the result type of a record alias's
constructor, and of an alias in a type converted back from the type checker's
solution.

-}
type AliasType id
    = Holey (Type id)
    | Filled (Type id)


{-| One field of a record type: its position and its type.

The position is the field's zero-based index in source order in a record type
written in source. In a type converted from the type checker's solution every
field's position is 0, so there it orders nothing.

-}
type FieldType id
    = FieldType Int (Type id)



-- ====== Modules ======


{-| A type alias declaration: its parameter names, in order, and the aliased
type, written in terms of those names.
-}
type Alias
    = Alias (List Name) (Type Name)


{-| An infix operator declaration: the operator's associativity and
precedence, and the name of the function it stands for.
-}
type Binop
    = Binop_ Binop.Associativity Binop.Precedence Name


{-| The declaration of a custom type: its parameter names, its constructors,
the number of constructors, and the `CtorOpts` chosen for it.

`numAlts` is the length of `alts`, kept so that it need not be counted; the
decoder does not check that the two agree. A type that another module exposes
without its constructors reaches an importing module, through
`Compiler.IR.Canonical.Interface`, with no constructors and `numAlts` 0, but with its
`opts`.

-}
type alias UnionData =
    { vars : List Name
    , alts : List Ctor
    , numAlts : Int
    , opts : CtorOpts
    }


{-| The declaration of a custom type.
-}
type Union
    = Union UnionData


{-| The shape of a custom type's constructors, from which later phases choose
a cheaper representation for its values where one is allowed.

`Enum` is a type whose constructors all take no arguments. `Unbox` is a type
with exactly one constructor taking exactly one argument, whose values can be
represented by that argument alone. `Normal` is every other type, including
one with a single constructor of two or more arguments.
`Compiler.Canonicalize.LocalEnvironment` makes the choice for a custom type.
A reference to a record alias's constructor carries `Normal`, which
`Compiler.Canonicalize.Expression` gives it.

-}
type CtorOpts
    = Normal
    | Enum
    | Unbox


{-| One constructor of a custom type: its name, its zero-based position among
the type's constructors, its number of arguments, and the argument types, in
terms of the type's parameter names. `numArgs` is the length of `args` when
canonicalized; the decoder does not check that the two agree.
-}
type alias CtorData =
    { name : Name
    , index : Index.ZeroBased
    , numArgs : Int
    , args : List (Type Name)
    }


{-| One constructor of a custom type.
-}
type Ctor
    = Ctor CtorData



-- ====== Exports ======
-- ====== Serialization ======
