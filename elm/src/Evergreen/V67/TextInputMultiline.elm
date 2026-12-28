module Evergreen.V67.TextInputMultiline exposing (..)

{-| A text box with many lines (Ui.richTextInput): TextInput's model (text, cursor,
selection, undo and redo) with keys that move between lines, a scroll position, and a view
that draws only the lines that fit.

The text is a plain String. The app gives it again in segments, each with its own font, colours and
lines across it, worked out from the text each time the box is drawn.

Enter starts a new line, Tab types four spaces, Up and Down keep the cursor near the same
column (in pixels, since Noto Sans is proportional), Home and End go to the ends of the
line (with Ctrl, of the text), Page Up and Page Down move a box at a time, and Ctrl with
Left, Right, Backspace or Delete works a word at a time. Shift with any move selects.
Everything else (typing, Ctrl+A, C, X, Z, Y, Backspace, Delete, Left, Right) is
TextInput's.

Long lines wrap between words. Up, Down, Page Up and Page Down move by rows on screen; Home and
End still go to the ends of the whole line.

-}

import Evergreen.V54.Units
import Evergreen.V56.Emoji
import Evergreen.V56.Scroll
import Evergreen.V57.Color exposing (Color)
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Quantity exposing (Quantity)
import Time


{-| The text and its history, how far it is scrolled (Scroll.elm, as viewports scroll),
and while Up, Down, Page Up and Page Down are moving the cursor, how far along the line (in
UI pixels) it was before the first of them, so passing through a shorter line doesn't lose
the column.
-}
type alias Model =
    { input : Evergreen.V66.TextInput.Model
    , offset : Quantity Float Evergreen.V54.Units.UiPixels
    , target : Quantity Float Evergreen.V54.Units.UiPixels
    , momentum : Float
    , bottom : Quantity Float Evergreen.V54.Units.UiPixels
    , goalX : Maybe Int

    -- The overlay scroll bar (Scrollbar.elm), as viewports have.
    , grab : Maybe Int
    , scrollbarShown : Float
    , scrollbarWidened : Float
    }


{-| How the box looks (made with `rich`): its text in segments, or `placeholder` while there is no
text, and how many lines tall it is at least and at most. `rowCount` is how many rows the segments
take: working it out measures them all, and laying out a window asks for the box's size many times.
-}
type alias Style =
    { segments : List Segment
    , placeholder : String
    , fontSize : Evergreen.V66.Sprite.FontSize
    , width : Quantity Int Evergreen.V54.Units.UiPixels
    , minLines : Int
    , maxLines : Int
    , rowCount : Int
    }


{-| A run of the text in one look. Every character of the text belongs in a segment, markup
too. With `shown`, that is drawn in place of `text`, and the cursor and Backspace go over it
whole, as over a character.
-}
type alias Segment =
    { text : String
    , shown : Maybe String
    , font : Evergreen.V66.Sprite.Font
    , color : Color
    , background : Maybe Color
    , decorations : List Evergreen.V66.Sprite.Decoration
    }


init : Model
init =
    { input = Evergreen.V66.TextInput.init
    , offset = Evergreen.V56.Scroll.init.offset
    , target = Evergreen.V56.Scroll.init.target
    , momentum = Evergreen.V56.Scroll.init.momentum
    , bottom = Evergreen.V56.Scroll.init.bottom
    , goalX = Nothing
    , grab = Nothing
    , scrollbarShown = 0
    , scrollbarWidened = 0
    }



-- LINES
-- ROWS
-- SEGMENTS
-- LINES
-- EDITING
-- MOUSE
-- VIEW
