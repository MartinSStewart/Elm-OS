module Evergreen.V57.Lichess.History exposing (..)

{-| The moves of a game, listed beside the board, and going back through them to see how the
board was. The game itself goes on meanwhile.
-}

import Array
import Evergreen.V56.Lichess.Chess
import Evergreen.V57.Color
import Evergreen.V57.Coord
import Evergreen.V57.Lichess.Types
import Evergreen.V57.Ui
import Evergreen.V57.UiId exposing (UiId)


{-| A move that was played, in the usual notation (Nf3) and in UCI (g1f3), and the position
after it.
-}
type alias Play =
    { name : String, uci : String, after : Evergreen.V56.Lichess.Chess.Position }


{-| The board is shown as it was after this many moves of the game with this id.
-}
type alias Browsing =
    { id : String, moves : Int }
