module Evergreen.V54.CodeEditor.Declarations exposing (..)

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
import Evergreen.V54.Compiler.IR.Source
import Evergreen.V54.Compiler.Parse.Declaration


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
    }


{-| One declaration: its lines and how many there are, and its syntax tree.
-}
type alias Parsed =
    { lineCount : Int
    , text : String
    , syntax : List (Evergreen.V54.Compiler.IR.Source.C2 Evergreen.V54.Compiler.Parse.Declaration.Decl)
    }


empty : Declarations
empty =
    NotBuilt



-- SPLITTING
-- PARSING
-- ASKING
