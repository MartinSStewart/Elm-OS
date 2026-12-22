module Evergreen.V56.Lichess.Board exposing (..)

{-| The chess board, and the parts that the panel beside it is made of, for games on
Lichess (Lichess.elm) and against the computer (Lichess.Computer).
-}

import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Lichess.Chess
import Evergreen.V56.Lichess.Types
import Evergreen.V56.Sprite
import Evergreen.V56.Sprites
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)



-- DRAGGING


{-| The mouse button is held down since pressing a piece. Until the mouse has moved a little it
may be a click instead, after which the piece stays picked up.
-}
type alias Drag =
    { from : Int
    , -- The piece was picked up already: a click puts it back.
      again : Bool
    , -- Where on the board the mouse pressed, and where it is.
      start : Coord Evergreen.V54.Units.UiPixels
    , at : Coord Evergreen.V54.Units.UiPixels
    , moved : Bool
    }



-- THE PANEL
-- THE BOARD
