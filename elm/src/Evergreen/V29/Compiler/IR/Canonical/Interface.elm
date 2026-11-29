module Evergreen.V29.Compiler.IR.Canonical.Interface exposing (..)

{-| What a compiled module offers to the modules that import it, recorded so
that they can be compiled against it.

An interface belongs to one module. It records the package the module is in,
the type annotation of each value the module exposes, each infix operator it
exposes, and every custom type and type alias it declares, exposed or not.
Values and operators are cut down to what the module's `exposing` list
exposes, but no type is left out. Each type carries its visibility instead. A
custom type is _open_ (exposed with its constructors, as `Type(..)`),
_closed_ (exposed without them) or _private_ (not exposed), and a type alias
is _public_ or _private_. With `exposing (..)` every custom type is open and
every alias public.

`fromModule` stores every type with its complete declaration, constructors
included, whatever its visibility. The visibility is what decides how much of
a type a module importing this one may see, which `toPublicUnion` and
`toPublicAlias` work out: an open type whole, a closed type with no
constructors, and nothing of a private type or alias.

A `DependencyInterface` is an interface in one of two forms: the whole
interface, or a _private_ one reduced to the types, with no values or
operators.

The rest of the module is the binary encoding of interfaces and dependency
interfaces, in the format `Utils.Bytes.Encode` describes.


# Interface Types

@docs Interface, InterfaceData


# Union Types

@docs Union


# Type Aliases

@docs Alias


# Binary Operators

@docs Binop, BinopData


# Dependency Interfaces

@docs DependencyInterface


# Building Interfaces

@docs fromModule


# Visibility Conversion

@docs public, private, privatize


# Extracting Public Information

@docs toPublicUnion, toPublicAlias, extractUnion, extractAlias


# Binary Encoding/Decoding

@docs encodeInterface, decodeInterface, dependencyInterfaceEncoder, dependencyInterfaceDecoder

-}

import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.Core.Name as Name exposing (Name)
import Evergreen.V29.Compiler.Elm.Package as Pkg
import Evergreen.V29.Compiler.IR.Canonical as Can
import Evergreen.V29.Compiler.IR.Source.Binop as Binop



-- ====== INTERFACE ======


{-| The contents of a module's interface.

`home` is the package of the module, not the module itself; the interface does
not record the module's name. `values` and `binops` hold only what the module
exposes, while `unions` and `aliases` hold every custom type and type alias it
declares, each tagged with its visibility. `binops` is keyed by the operator.

-}
type alias InterfaceData =
    { home : Pkg.Name
    , values : Dict Name.Name (Can.Annotation Name)
    , unions : Dict Name.Name Union
    , aliases : Dict Name.Name Alias
    , binops : Dict Name.Name Binop
    }


{-| One module's interface: what it exposes, and every type it declares.
-}
type Interface
    = Interface InterfaceData


{-| A custom type as an interface records it: a declaration, tagged with how
the module's `exposing` list exposes it.

`OpenUnion` is exposed with its constructors, as `Type(..)`, and `ClosedUnion`
without them. `PrivateUnion` is not exposed. As `fromModule` builds them, all
three hold the declaration with its constructors; a closed type loses them only
in what `toPublicUnion` returns.

-}
type Union
    = OpenUnion Can.Union
    | ClosedUnion Can.Union
    | PrivateUnion Can.Union


{-| A type alias as an interface records it: its complete declaration, tagged
with whether the module's `exposing` list exposes it.

`PublicAlias` is exposed and `PrivateAlias` is not. Both hold the whole
declaration.

-}
type Alias
    = PublicAlias Can.Alias
    | PrivateAlias Can.Alias


{-| An infix operator a module exposes: the function it stands for, that
function's type annotation, and the operator's associativity and precedence.

`name` is the name of the function, not of the operator. The operator is the
key the record is stored under in `binops`.

-}
type alias BinopData =
    { name : Name.Name
    , annotation : Can.Annotation Name
    , associativity : Binop.Associativity
    , precedence : Binop.Precedence
    }


{-| An infix operator a module exposes, as `BinopData` describes it.
-}
type Binop
    = Binop BinopData



-- ====== FROM MODULE ======
-- ====== TO PUBLIC ======
-- ====== ENCODERS and DECODERS ======
