module Evergreen.V60.CodeEditor.Declarations exposing (..)

{-| The Code app's text as top-level declarations, each with its syntax tree, kept up to
date as the text changes (CodeEditor.Document keeps one), so that the editor always has a
syntax tree of what it shows, even while code is half typed.

A declaration is the lines from one line that starts in column 1, outside a comment or a
`"""` string, to the next such line. A doc comment goes with the declaration after it,
and so does a type annotation with the definition that repeats its name. A line comment
or a `{- -}` comment that starts in column 1 goes with the declaration before it. The
module's header (its `module` line, doc comment and imports: CodeEditor.Header) is not a
declaration, and isn't parsed here.

Each declaration is parsed on its own, with eco's parser recovering from syntax errors
(Compiler.Lexer.Primitives.fromByteStringRecovering): what doesn't parse is kept in the
tree as `BadSyntax` and the like, and the rest of the declaration is still parsed. A
change parses again only the declarations whose lines it touches (and the one before, which
it may join), so this takes about as long as parsing those, however long the module is.

The rows in a declaration's syntax tree count from 1 at its first line (`firstLine`).

-}

import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V29.ElmSyntax
import Evergreen.V56.Code.Locals
import Evergreen.V60.Compiler.IR.Source
import Evergreen.V60.Compiler.Parse.Declaration
import Evergreen.V60.Compiler.Parse.Module
import Set exposing (Set)


{-| The declarations, or none worked out yet (`empty`): the Model isn't saved with them
(tools/wire saves this as `empty`), so after a restart they are worked out again when the
text first changes (`build`, `update`).
-}
type Declarations
    = Declarations Data
    | NotBuilt


type alias Data =
    { header : Int
    , declarations : List Parsed
    , unused : List Unused
    }


{-| One declaration: its lines and how many there are, its syntax tree, and what it
defines and uses (Code.Locals.usage).
-}
type alias Parsed =
    { lineCount : Int
    , text : String
    , syntax : List (Evergreen.V60.Compiler.IR.Source.C2 Evergreen.V60.Compiler.Parse.Declaration.Decl)
    , usage : Evergreen.V56.Code.Locals.Usage
    }


{-| A name that is defined but not used in the module: the name, on a line (from 0) from a column to
just before another (from 0), and what it belongs to: whether another module could use it
depends on what the module exposes.
-}
type alias Unused =
    { name : String
    , line : Int
    , from : Int
    , to : Int
    , owner : Evergreen.V56.Code.Locals.Owner
    }


{-| A declaration as `list` gives it: where its lines start (from 0), how many there
are, its text (lines joined with line breaks), and its syntax tree: usually one
declaration, but more where the start of one didn't parse and the rest of it does
(`Compiler.Parse.Declaration.BadSyntax`, then a declaration). The rows in the tree count
from 1 at `firstLine`.
-}
type alias Declaration =
    { firstLine : Int
    , lineCount : Int
    , text : String
    , syntax : List (Evergreen.V60.Compiler.IR.Source.C2 Evergreen.V60.Compiler.Parse.Declaration.Decl)
    }


empty : Declarations
empty =
    NotBuilt



-- SPLITTING
-- PARSING
-- ASKING
