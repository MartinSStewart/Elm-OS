module Evergreen.V64.Chess.Board exposing (..)

{-| The chess board, and the parts that the panel beside it is made of, for games on
Lichess (Chess.elm) and against the computer (Chess.Computer).
-}

import Dict
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V59.Chess.Rules
import Evergreen.V64.Chess.Types
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Sprite
import Evergreen.V64.Ui
import Evergreen.V64.UiId exposing (UiId)


{-| How the board is laid out in the app's window.
-}
type alias Layout =
    { squareSize : Int
    , -- On a board whose sides wrap round, how many files of the copies on its left and
      -- right are shown. 0 without copies.
      copies : Int
    }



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
    , -- Of the board that is dragged on.
      layout : Layout
    }



-- THE PANEL
-- THE BOARD
