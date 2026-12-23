module Evergreen.V58.Lichess.Computer exposing (..)

{-| A chess game against the computer, played here: Lichess has no part in it, so it needs
no account or network, and any time control works.

The computer's moves come from Lichess.Bot, in a worker (Workers.WorkOutChessMove). Each is asked
for with an id of its own, so an answer to an older game or position is recognised.

-}

import Evergreen.V54.Units
import Evergreen.V56.Effect
import Evergreen.V56.Lichess.Bot
import Evergreen.V56.Lichess.Chess
import Evergreen.V56.Workers
import Evergreen.V57.Color
import Evergreen.V57.Lichess.Board
import Evergreen.V57.Lichess.History
import Evergreen.V58.Lichess.Sounds
import Evergreen.V58.Lichess.Types
import Evergreen.V58.TextInput
import Evergreen.V58.Ui
import Evergreen.V58.UiId exposing (UiId)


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
    , -- The same moves as the list beside the board has them.
      moveNames : List String
    , position : Evergreen.V56.Lichess.Chess.Position
    , -- The positions before it, the last one first.
      earlier : List Evergreen.V56.Lichess.Chess.Position
    , -- Nothing when playing without a clock.
      clock : Maybe Clock
    , thinking : Maybe Thinking
    , selected : Maybe Int
    , promoting : Maybe { from : Int, to : Int }
    , -- The player's next move, chosen while the computer is thinking.
      premove : Maybe Evergreen.V56.Lichess.Chess.Move
    , result : Maybe Outcome
    , confirmResign : Bool
    , sounds : Evergreen.V58.Lichess.Sounds.Model
    }


{-| The computer's move being looked for, by a worker's job with this id.
-}
type alias Thinking =
    { id : String
    , -- The first tick since it was asked for (ms).
      since : Maybe Int
    , -- Found, and waiting for `thinkingMs` to pass.
      found : Maybe Evergreen.V56.Lichess.Chess.Move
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
