module Evergreen.V63.CodeEditor exposing (..)

{-| The Code app's text box: Elm code in the pixel font, coloured by ElmSyntax.elm, with
each line's number in a margin, the matches of a search marked, long lines wrapping at
the box's edge (each row a line wraps onto starts with a faint `Sprite.wrapMarker`), and
smooth scrolling and a scroll bar as TextInputMultiline has.

Its text is a CodeEditor.Document, which keeps what drawing a frame needs per line (the
lexer state each line starts in, where the search's matches are) and counts per chunk of
lines, so a frame, a key or a scroll costs about the same in a file of any length. Undo
keeps the changes made, not copies of the text.

The keys are the text editor's: Enter (which also indents, a step further after a line like
`foo =`), Tab (four spaces, and Backspace takes four off a line's indentation), Up and Down
(by rows, keeping the column), Page Up and Page Down, Home and End (of the line, Home of its
code first; with Ctrl, of the text),
Ctrl with Left, Right, Backspace or Delete (a word at a time), Ctrl+Shift+J (join lines),
Ctrl+A, C, X (the whole line when nothing is selected), Z, Y and Shift+Z. Shift with any move
selects. And IntelliJ's: Ctrl+/ (make
the lines comments, or code again), Ctrl+D (the line or the selection twice), and `moveLines`,
which the Code app gives Alt+Shift+Up and Down.

-}

import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V29.ElmSyntax
import Evergreen.V54.Units
import Evergreen.V56.Code.Locals
import Evergreen.V56.Emoji
import Evergreen.V56.Scroll
import Evergreen.V57.Color exposing (Color)
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V60.CodeEditor.Declarations
import Evergreen.V60.CodeEditor.Document
import Evergreen.V63.Coord
import Evergreen.V63.Sprite
import Evergreen.V63.TextInput
import Evergreen.V63.TextInputMultiline
import Quantity exposing (Quantity)
import Time


{-| The text and its cursor (`cursorPosition`, and the selection running `cursorSize` from
it, as in TextInput), the changes to undo and redo, which version of the text this is (an
edit makes a new one, undo and redo go back to the ones they were), the row in view once
the box stops scrolling and where it is on the way there, and the column Up and Down aim
for.
-}
type alias Model =
    { document : Evergreen.V60.CodeEditor.Document.Document
    , cursorPosition : Int
    , cursorSize : Int
    , undoHistory : List Step
    , redoHistory : List Step
    , lastClick : Maybe Evergreen.V63.TextInput.Click
    , revision : Int
    , nextRevision : Int
    , savedRevision : Int
    , offset : Quantity Float Evergreen.V54.Units.UiPixels
    , target : Quantity Float Evergreen.V54.Units.UiPixels
    , momentum : Float
    , bottom : Quantity Float Evergreen.V54.Units.UiPixels
    , goalX : Maybe Int
    , grab : Maybe Int
    , scrollbarShown : Float
    , scrollbarWidened : Float
    , changes : Changes
    }


{-| The lines that differ from a text to compare with (`syncChanges`), as runs (first line,
last line; from 0), for the text's version `revision`. `key` says what it was compared with.
-}
type alias Changes =
    { revision : Int
    , key : String
    , ranges : List ( Int, Int )
    }


{-| The parts of the text to underline, where a check of the text's version `revision`
found problems: from line and column to line and column (counted from 1, the end just
past the last character). They show only while the text is that version: a change
hides them until the next check.
-}
type alias Underlines =
    { revision : Int
    , regions : List { startLine : Int, startColumn : Int, endLine : Int, endColumn : Int }
    }


{-| Nothing underlined.
-}
noUnderlines : Underlines
noUnderlines =
    { revision = -1, regions = [] }


{-| One thing to undo: its changes (made in order), the cursor before and after, and the
versions of the text before and after. `shared` is the id of the change it is a part of, if
that changed other texts too (`replaceShared`).
-}
type alias Step =
    { changes : List Change
    , before : Selection
    , after : Selection
    , revisionBefore : Int
    , revisionAfter : Int
    , time : Int
    , shared : Maybe Int
    }


{-| `removed` at `at` became `inserted`.
-}
type alias Change =
    { at : Int, removed : String, inserted : String }


type alias Selection =
    { cursorPosition : Int, cursorSize : Int }


{-| The box's font size, width, and how many rows tall it is.
-}
type alias Style =
    { fontSize : Evergreen.V63.Sprite.FontSize
    , width : Quantity Int Evergreen.V54.Units.UiPixels
    , lines : Int
    }



-- CHANGING THE TEXT
-- CHANGES SHARED WITH OTHER TEXTS


{-| What a box needs to go on where it was with a text that is saved: the text, and what there
is to undo and redo.
-}
type alias History =
    { text : String, undoHistory : List Step, redoHistory : List Step, revision : Int, nextRevision : Int }



-- SEARCHING
-- ROWS
-- THE HIDDEN HEADER
-- WORDS
-- KEYS
-- SCROLLING
-- MOUSE
-- VIEW
