module Evergreen.V28.TextInputMultiline exposing (..)

{-| A text box with many lines, for the text editor: TextInput's model (text, cursor,
selection, undo and redo) with keys that move between lines, a scroll position, and a view
that draws only the lines that fit.

Enter starts a new line, Tab types four spaces, Up and Down keep the cursor near the same
column (in pixels, since Noto Sans is proportional), Home and End go to the ends of the
line (with Ctrl, of the text), Page Up and Page Down move a box at a time, and Ctrl with
Left, Right, Backspace or Delete works a word at a time. Shift with any move selects.
Everything else (typing, Ctrl+A, C, X, Z, Y, Backspace, Delete, Left, Right) is
TextInput's.

In the pixel font (`Sprite.Mono`) long lines wrap at the box's edge, wherever a row is
full (not between words, as viewports wrap the pixel font too), and every row a line wraps
onto starts with a faint `Sprite.wrapMarker`. The marker is only drawn: it isn't in the text, and the cursor and
selection go straight past it. Up, Down, Page Up and Page Down move by rows on screen;
Home and End still go to the ends of the whole line. In Noto Sans lines don't wrap: the
box scrolls sideways to keep the cursor in view.

-}

import Evergreen.V21.Bounds exposing (Bounds)
import Evergreen.V21.Color
import Evergreen.V21.Coord exposing (Coord)
import Evergreen.V21.Sprite exposing (Triangle)
import Evergreen.V21.TextInput
import Evergreen.V21.Units exposing (DevicePixels, UiPixels, UiScale)
import Quantity exposing (Quantity)
import Time


{-| The text and its history, how far it is scrolled (Scroll.elm, as viewports scroll),
and while Up, Down, Page Up and Page Down are moving the cursor, how far along the line (in
UI pixels) it was before the first of them, so passing through a shorter line doesn't lose
the column.
-}
type alias Model =
    { input : Evergreen.V21.TextInput.Model
    , offset : Quantity Float UiPixels
    , target : Quantity Float UiPixels
    , momentum : Float
    , bottom : Quantity Float UiPixels
    , goalX : Maybe Int

    -- The overlay scroll bar (Scrollbar.elm), as viewports have.
    , grab : Maybe Int
    , scrollbarShown : Float
    , scrollbarWidened : Float
    }


{-| How the box looks: its font and size, its width, and how many lines tall it is.
-}
type alias Style =
    { font : Evergreen.V21.Sprite.Font
    , fontSize : Evergreen.V21.Sprite.FontSize
    , width : Quantity Int UiPixels
    , lines : Int
    }



-- LINES
-- ROWS
-- WORDS
-- EDITING
-- MOUSE
-- VIEW
