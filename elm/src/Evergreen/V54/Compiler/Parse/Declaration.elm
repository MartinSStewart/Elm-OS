module Evergreen.V54.Compiler.Parse.Declaration exposing (..)

{-| Parses one top-level declaration of a module at a time, so that the module
parser can collect them into a module.

A declaration is a value definition, a custom type, a type alias or a port,
optionally preceded by a doc comment (a `{-| -}` comment). `declaration` parses
one of these; `infix_` parses the `infix` declaration that only kernel modules
use. Which of the two is tried, and that each declaration starts on a fresh
line, is decided by `Compiler.Parse.Module`.

Two facts shape the file. The first is layout: a declaration starts in column
1, and every later token of it must be indented, which at the top level means
not in column 1 (`Space.chompAndCheckIndent` and `Space.checkIndent`). That is
how a declaration ends where the next begins. The second is comments: the
formatter puts back the comments between the tokens, so most gaps are read with
`Space.chomp` or `Space.chompAndCheckIndent` and their comments are stored in a
`Src.C1` or `Src.C2` group. Two are dropped: the comments after a type alias's
body, and the comments after the doc comment of a custom type, alias or port.
Which gap a group holds is decided here, site by site, and is said at each
function. Most of the file is that bookkeeping.

A value may have a type annotation, `name : type`, on the lines before its
definition. The definition must then start on a fresh line and repeat the same
name.


# Declaration Types

@docs Decl


# Parsing Declarations

@docs declaration, recoveringDeclaration, infix_

-}

import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.Core.Name exposing (Name)
import Evergreen.V29.Compiler.IR.Source.Binop as Binop
import Evergreen.V54.Compiler.IR.Source as Src



-- ====== DECLARATION ======


{-| One top-level declaration, with the doc comment that precedes it, if any.

`Value` is a value definition, with its annotation if it has one; its region
starts at the annotation when there is one. `Union` is a custom type, `Alias` a
type alias and `Port` a port declaration. `BadSyntax` is a declaration that didn't
parse, kept as it was written (`recoveringDeclaration`).

-}
type Decl
    = Value (Maybe Src.Comment) (A.Located Src.Value)
    | Union (Maybe Src.Comment) (A.Located Src.Union)
    | Alias (Maybe Src.Comment) (A.Located Src.Alias)
    | Port (Maybe Src.Comment) Src.Port
    | BadSyntax (A.Located String)



-- ====== DOC COMMENT ======
-- ====== DEFINITION and ANNOTATION ======
-- ====== TYPE DECLARATIONS ======
-- ====== TYPE ALIASES ======
-- ====== CUSTOM TYPES ======
-- ====== PORT ======
-- ====== INFIX ======
