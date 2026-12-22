module Evergreen.V56.Lichess.Computer exposing (..)

{-| A chess game against the computer, played here: Lichess has no part in it, so it needs
no account or network, and any time control works.

The computer's moves come from Lichess.Bot, in a worker (Workers.WorkOutChessMove). Each is asked
for with an id of its own, so an answer to an older game or position is recognised.

-}

import Evergreen.V29.Color
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Effect
import Evergreen.V56.Lichess.Board
import Evergreen.V56.Lichess.Bot
import Evergreen.V56.Lichess.Chess
import Evergreen.V56.Lichess.Sounds
import Evergreen.V56.Lichess.Types
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Evergreen.V56.Workers


type alias Model =
    { level : Evergreen.V56.Lichess.Bot.Level
    , -- Which side the player asks for, Nothing for either.
      side : Maybe Evergreen.V56.Lichess.Chess.Side
    , minutesTyped : String
    , incrementTyped : String
    , -- Whether the sides of the board wrap round (Lichess.Chess.Position).
      wraps : Bool
    , -- Whether the choices for a new game are shown, when there is no game.
      settingUp : Bool
    , game : Maybe Game
    , -- How many moves the computer has been asked for, for their ids.
      jobCount : Int
    }


type alias Game =
    { level : Evergreen.V56.Lichess.Bot.Level
    , -- The player's.
      side : Evergreen.V56.Lichess.Chess.Side
    , seed : Int
    , -- In UCI, the last one first.
      moves : List String
    , position : Evergreen.V56.Lichess.Chess.Position
    , -- The positions before it, the last one first.
      earlier : List Evergreen.V56.Lichess.Chess.Position
    , -- Nothing when playing without a clock.
      clock : Maybe Clock
    , -- The computer's move being looked for, by its id.
      thinking : Maybe String
    , selected : Maybe Int
    , promoting : Maybe { from : Int, to : Int }
    , -- The player's next move, chosen while the computer is thinking.
      premove : Maybe Evergreen.V56.Lichess.Chess.Move
    , result : Maybe Outcome
    , confirmResign : Bool
    }


{-| In milliseconds.
-}
type alias Clock =
    { white : Int
    , black : Int
    , increment : Int
    , -- When it was last counted down.
      at : Int
    }


{-| `winner` is Nothing for a draw.
-}
type alias Outcome =
    { winner : Maybe Evergreen.V56.Lichess.Chess.Side, why : String }


init : Model
init =
    { level = Evergreen.V56.Lichess.Bot.Easy
    , side = Nothing
    , minutesTyped = ""
    , incrementTyped = ""
    , wraps = False
    , settingUp = False
    , game = Nothing
    , jobCount = 0
    }



-- PLAYING
-- THE CLOCK TYPED
-- VIEW
