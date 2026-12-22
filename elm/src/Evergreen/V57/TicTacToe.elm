module Evergreen.V57.TicTacToe exposing (..)

{-| Noughts and crosses for two people on one computer. X starts. Click a square to
place your mark there, and click New game to clear the board.

The board is a list of nine squares, top row first, each empty or holding a mark.

-}

import Evergreen.V51.TicTacToe.Types
import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V57.Coord exposing (Coord)
import Evergreen.V57.Layout
import Evergreen.V57.Sprite
import Evergreen.V57.Ui
import Evergreen.V57.UiId exposing (UiId)


type Mark
    = X
    | O


type alias Model =
    { squares : List (Maybe Mark)
    , next : Mark
    }


init : Model
init =
    { squares = List.repeat 9 Nothing
    , next = X
    }



-- VIEW
