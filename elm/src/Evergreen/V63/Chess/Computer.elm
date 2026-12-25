module Evergreen.V63.Chess.Computer exposing (..)

{-| A chess game against the computer, played here: Lichess has no part in it, so it needs
no account or network, and any time control works.

The computer's moves come from Chess.Bot, in a worker (Workers.WorkOutChessMove). Each is asked
for with an id of its own, so an answer to an older game or position is recognised.

-}

import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V59.Chess.Board
import Evergreen.V59.Chess.Bot
import Evergreen.V59.Chess.Rules
import Evergreen.V59.Chess.Sounds
import Evergreen.V62.Workers
import Evergreen.V63.Chess.GameId
import Evergreen.V63.Chess.History
import Evergreen.V63.Chess.Types
import Evergreen.V63.Effect
import Evergreen.V63.TextInput
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)


type alias Model =
    { level : Evergreen.V59.Chess.Bot.Level
    , -- Which side the player asks for, Nothing for either.
      side : Maybe Evergreen.V59.Chess.Rules.Side
    , minutesTyped : String
    , incrementTyped : String
    , -- Whether the sides of the board wrap round (Chess.Rules.Position).
      wraps : Bool
    , -- Whether the choices for a new game are shown, when there is no game.
      settingUp : Bool
    , game : Maybe Game
    , -- How many moves the computer has been asked for, for their ids.
      jobCount : Int
    }


type alias Game =
    { level : Evergreen.V59.Chess.Bot.Level
    , -- The player's.
      side : Evergreen.V59.Chess.Rules.Side
    , seed : Int
    , -- In UCI, the last one first.
      moves : List String
    , -- The same moves as the list beside the board has them.
      moveNames : List String
    , position : Evergreen.V59.Chess.Rules.Position
    , -- The positions before it, the last one first.
      earlier : List Evergreen.V59.Chess.Rules.Position
    , -- Nothing when playing without a clock.
      clock : Maybe Clock
    , thinking : Maybe Thinking
    , selected : Maybe Int
    , promoting : Maybe { from : Int, to : Int }
    , -- The player's next move, chosen while the computer is thinking.
      premove : Maybe Evergreen.V59.Chess.Rules.Move
    , result : Maybe Outcome
    , confirmResign : Bool
    , sounds : Evergreen.V59.Chess.Sounds.Model
    }


{-| Which worker's job: it ends the job's Async id.
-}
type JobId
    = JobId String


{-| The computer's move being looked for, by a worker's job with this id.
-}
type alias Thinking =
    { id : JobId
    , -- The first tick since it was asked for (ms).
      since : Maybe Int
    , -- Found, and waiting for `thinkingMs` to pass.
      found : Maybe Evergreen.V59.Chess.Rules.Move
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
    { winner : Maybe Evergreen.V59.Chess.Rules.Side, why : String }


init : Model
init =
    { level = Evergreen.V59.Chess.Bot.Easy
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
