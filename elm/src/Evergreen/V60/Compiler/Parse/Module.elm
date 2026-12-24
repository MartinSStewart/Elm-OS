module Evergreen.V60.Compiler.Parse.Module exposing (..)

{-| Turns the text of one `.elm` file into a `Src.Module`, and decides
whether the file may use ports or be an effect module.

Parsing comes first and keeps every comment. `chompModule` reads the file into
a `Module`: the module header if there is one, then the imports, then (for a
kernel project only) `infix` declarations, then one or more top-level
declarations, each starting in column 1. A header is one of `module`,
`port module` or `effect module ... where { command = X, subscription = Y }`,
each with a name and an `exposing` list, and may be followed by the module doc
comment. A file with no header is accepted too.

Checking comes second. `fromByteString` runs the parser and then sorts the
declarations into values, custom types, type aliases and ports, collects the
doc comments, and applies the rules about effects, which depend on the
`ProjectType`:

  - A module with a plain `module` header may not declare ports.
  - A `port module` is refused in a package, and elsewhere must declare at
    least one port.
  - An `effect module` is allowed only in a kernel project, and may not
    declare ports.
  - A file with no header is not checked: its ports, if any, become its
    effects.

A _kernel project_ is a package, or a kernel application, whose name
`Pkg.isKernel` accepts. A _kernel application_ is an application compiled as
though it were that package.

The checked `Src.Module` keeps no comments outside the declarations, imports
and expressions themselves, so a client that needs those (a formatter) uses the
`Module` record from `chompModule` instead.

Every list in the checked module that is built here comes out in reverse source
order: the values, custom types, type aliases, ports, infixes and doc comments.
The imports are the default imports, unless the package is `elm/core`, in
reverse order, followed by the file's own imports in source order.


# Parsing Entry Point

@docs fromByteString, fromByteStringRecovering


# Module Structure

@docs Module, Header, ProjectType, Effects


# Parsers

@docs chompModule, chompImports, chompDecls, checkParsed


# Utilities

@docs isKernel

-}

import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.Core.Name as Name
import Evergreen.V60.Compiler.IR.Source as Src
import Evergreen.V60.Compiler.Parse.Declaration as Decl



-- ====== Project Type ======
-- ====== Module Parsing ======
-- ====== FRESH LINES ======
-- ====== CHOMP DECLARATIONS ======
-- ====== MODULE DOC COMMENT ======
-- ====== Header ======


{-| A module's header: its name, its kind of effects, its `exposing` list and
its module doc comment, with the comments around them.

`docs` is `Err` of the place the doc comment was expected when the header has
none.

-}
type alias Header =
    { name : Src.C2 (A.Located Name.Name)
    , effects : Effects
    , exports : Src.C2 (A.Located Src.Exposing)
    , docs : Result A.Region Src.Comment
    }


{-| Which of the three kinds of header a module has, as written, before the
rules about effects are checked.

Each region runs from the first keyword of the header to the end of its
`module` keyword.

`NoEffects` is a plain `module` header.

`Ports` is a `port module` header, and carries the comments between `port`
and `module`.

`Manager` is an `effect module` header. It carries the comments between
`effect` and `module`, and the `where { ... }` record naming the module's
command type, subscription type, or both, with the comments after `where`.

-}
type Effects
    = NoEffects A.Region
    | Ports A.Region Src.FComments
    | Manager A.Region Src.FComments (Src.C1 Src.Manager)



-- ====== HEADER PARSING HELPERS ======
-- ====== Imports ======
-- ====== LISTING ======
