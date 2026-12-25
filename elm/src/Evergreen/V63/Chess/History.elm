module Evergreen.V63.Chess.History exposing (..)

{-| The moves of a game, listed beside the board, and going back through them to see how the
board was. The game itself goes on meanwhile.
-}

import Array
import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V59.Chess.Board
import Evergreen.V59.Chess.Rules
import Evergreen.V59.Coord
import Evergreen.V63.Chess.GameId
import Evergreen.V63.Chess.Types
import Evergreen.V63.Coord
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)


{-| A move that was played, in the usual notation (Nf3) and in UCI (g1f3), and the position
after it.
-}
type alias Play =
    { name : String, uci : String, after : Evergreen.V59.Chess.Rules.Position }


{-| The board is shown as it was after this many moves of the game with this id.
-}
type alias Browsing =
    { id : Evergreen.V63.Chess.GameId.GameId, moves : Int }
