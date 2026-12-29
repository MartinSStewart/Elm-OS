module Evergreen.V70.TextCursor exposing (..)

{-| A cursor in the texts of the UI that aren't text boxes: Ctrl+click puts it in one, the arrow
keys move it and select what is between where it started and where it is, and Ctrl+C copies that.

It stays in its scope, the viewport it was put in, or else the app (see `Ui.textCursorAt`).
Everything here works on the texts of the scope, which `Ui.placedTexts` finds in the order they
come in the tree. That is the order the text is selected in.

-}

import Array exposing (Array)
import Evergreen.V54.Units
import Evergreen.V56.Emoji
import Evergreen.V57.Color
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Quantity


{-| `start` is where it was put, and `current` where it is now. `column` is how far across the
display Up and Down aim for, so that going past a short line doesn't lose the place.
-}
type alias Cursor id =
    { scope : Maybe id, start : Position, current : Position, column : Maybe Int }


{-| A place in the scope's texts: which text, and how far into it (as String.length counts). The
text itself is kept to find it again when others come or go before it.
-}
type alias Position =
    { index : Int, offset : Int, string : String }



-- WHERE THE SELECTION IS
-- LINES
