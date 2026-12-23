module Evergreen.V59.CodeEditor.Document exposing (..)

{-| The Code app's text, kept in a form that the code editor (CodeEditor.elm) can draw a
frame from, and change a line of, without going over the whole file: its lines, in
chunks of up to `chunkSize`, each line with the lexer state it starts in (for
ElmSyntax.elm's colours) and where the text being searched for is in it, and each chunk
with how many characters, rows (once lines wrap) and matches it holds.

A change (`replace`) builds again only the chunks it touches, and lexes on past them only
as far as the states the lines start in change (opening a block comment at the top changes every
line after it; most changes, none). Looking up a line, a row or a position goes chunk by
chunk and then line by line in one chunk.

Lines wrap as the pixel font does in the editor: wherever a row is full, at `columns`
characters, and the rows after a line's first hold one character less, for the wrap
marker. How many rows each chunk holds is counted for one number of columns, the last
`withColumns` gave; asked for another, it is counted again (from line lengths only, no
text).

-}

import Array exposing (Array)
import Evergreen.V29.ElmSyntax
import Evergreen.V56.CodeEditor.Declarations


type alias Document =
    { chunks : Array Chunk

    -- Characters, counting each line break as one.
    , length : Int
    , lineCount : Int

    -- What is being searched for.
    , search : Search
    , columns : Int

    -- The top-level declarations, parsed (CodeEditor.Declarations).
    , declarations : Evergreen.V56.CodeEditor.Declarations.Declarations
    }


{-| How a search compares: by default it ignores case and finds the text anywhere,
also inside a longer word.
-}
type alias SearchOptions =
    { matchCase : Bool, wholeWord : Bool }


{-| `needle` is what to find, "" for nothing: as key makes it (lower case) unless the case
has to match.
-}
type alias Search =
    { needle : String, options : SearchOptions }


noSearch : Search
noSearch =
    { needle = "", options = { matchCase = False, wholeWord = False } }


type alias Chunk =
    { lines : Array Line

    -- Characters, each line counting one more for its line break.
    , chars : Int

    -- Rows when lines wrap at `rowsColumns` characters.
    , rows : Int
    , rowsColumns : Int
    , matches : Int
    }


{-| A line, without its line break: the lexer state it starts in, and where (from its
start, in order, not overlapping) the needle is in it.
-}
type alias Line =
    { text : String
    , length : Int
    , start : Evergreen.V29.ElmSyntax.State
    , matches : List Int
    }



-- BUILDING
-- ASKING
-- ROWS
-- SEARCHING
-- CHANGING
