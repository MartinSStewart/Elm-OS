module Evergreen.V56.Spreadsheet exposing (..)

{-| A small spreadsheet, 8 columns by 40 rows. Click a cell or move with the arrows, and type
to replace what it holds (Enter or F2 to change it instead). The bar at the top shows what
the selected cell holds. See Spreadsheet.Formula for formulas.

While a formula waits for a cell (after "=", "+", "(" and so on), clicking a cell adds its
name. Brackets still open when you leave a cell are closed.

Delete empties a cell, Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste one (a pasted formula
names cells as far from it as the original's were), and Ctrl+Z and Ctrl+Y undo and redo.

-}

import Dict exposing (Dict)
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V54.Calculator
import Evergreen.V54.Units
import Evergreen.V56.Calculator
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Spreadsheet.Types
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- What was typed in each cell that isn't empty, by its index.
      cells : Dict Int String
    , selected : Int
    , -- Whether the selected cell is being typed in: what Escape goes back to.
      editing : Maybe (Dict Int String)
    , -- The cells as they were before each change, newest first.
      undo : List (Dict Int String)
    , redo : List (Dict Int String)
    , -- The cell last copied or cut and its text, so pasting it elsewhere moves the cells its
      -- formula names.
      copied : Maybe { cell : Int, text : String }
    }


init : Model
init =
    { cells = Dict.empty, selected = 0, editing = Nothing, undo = [], redo = [], copied = Nothing }



-- EVENTS (see App.Handlers)
-- VIEW
