module Evergreen.V56.TicTacToe exposing (..)

{-| Noughts and crosses for two people on one computer. X starts. Click a square to
place your mark there, and click New game to clear the board.

The board is a list of nine squares, top row first, each empty or holding a mark.

-}

import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.TicTacToe exposing (Mark(..), Model)
import Evergreen.V51.TicTacToe.Types
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Sprite
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)


init : Model
init =
    { squares = List.repeat 9 Nothing
    , next = X
    }



-- VIEW
