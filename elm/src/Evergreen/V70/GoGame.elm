module Evergreen.V70.GoGame exposing (..)

{-| Go on a 13x13 board against the computer. The computer is KataGo's small neural network
run in Elm (GoGame.Net), in a worker (Workers.WorkOutGoMove): GoGame.Bot asks it about the
position and picks a move, weaker moves at the easier levels.

A game ends when both sides pass. The network then says which stones are lost, and a click
on a group changes that. It is scored by Chinese or Japanese rules, the player's choice
(GoGame.Rules.Ruleset); the network is told which.

The network also answers who is ahead, and which moves it likes (a hint), for whatever
position the board shows, also an earlier one.

-}

import Array
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Chess.Sounds
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V68.GoGame.Bot
import Evergreen.V68.GoGame.Rules
import Evergreen.V69.GoGame.Types
import Evergreen.V70.Audio
import Evergreen.V70.Ui
import Evergreen.V70.UiId exposing (UiId)
import SeqDict exposing (SeqDict)
import Set exposing (Set)
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { level : Evergreen.V68.GoGame.Bot.Level
    , -- Which side the player asks for, Nothing for either.
      side : Maybe Evergreen.V68.GoGame.Rules.Side
    , -- Stones Black has before the first move, 0 or 2 to 9.
      handicap : Int
    , rules : Evergreen.V68.GoGame.Rules.Ruleset
    , game : Maybe Game
    , -- Whether the board and the panel say who is ahead, in the position shown.
      showEstimate : Bool
    , -- How many jobs a worker has been asked to do, for their ids.
      jobCount : Int
    }


type alias Game =
    { level : Evergreen.V68.GoGame.Bot.Level
    , -- The player's.
      side : Evergreen.V68.GoGame.Rules.Side
    , handicap : Int
    , rules : Evergreen.V68.GoGame.Rules.Ruleset
    , seed : Int
    , -- The last one first.
      moves : List Evergreen.V68.GoGame.Rules.Move
    , position : Evergreen.V68.GoGame.Rules.Position
    , -- The computer's move, or the count, being worked out by a worker.
      thinking : Maybe Thinking
    , -- A position being looked at by a worker, for who is ahead or a hint. One at a time.
      looking : Maybe Looking
    , -- What the network said about positions of this game, by the moves made before them.
      looks : SeqDict MoveCount Evergreen.V68.GoGame.Bot.Analysis
    , -- Whether the moves the network likes are shown, until the board shows another position.
      hint : Bool
    , -- Why the last click couldn't be played.
      refused : Maybe Evergreen.V68.GoGame.Rules.Refusal
    , phase : Phase
    , confirmResign : Bool
    , -- How many moves back the board is shown, 0 for the position now.
      browsing : Int
    , sounds : Evergreen.V59.Chess.Sounds.Model
    }


type alias Thinking =
    { id : Evergreen.V69.GoGame.Types.JobId, purpose : Purpose }


type Purpose
    = ForMove
    | ForCount


type alias Looking =
    { id : Evergreen.V69.GoGame.Types.JobId, at : MoveCount }


{-| Which position of a game: the one after this many moves.
-}
type MoveCount
    = MoveCount Int


type Phase
    = Playing
      -- Both passed: waiting for the network to say which stones are lost.
    | Counting
    | Counted Judgement
    | Resigned


{-| What the network said at the end, which a click can change: the lost stones, and the
points that are nobody's (GoGame.Rules.score).
-}
type alias Judgement =
    { dead : Set Int, open : Set Int }


init : Model
init =
    { level = Evergreen.V68.GoGame.Bot.Easy
    , side = Nothing
    , handicap = 0
    , rules = Evergreen.V68.GoGame.Rules.Chinese
    , game = Nothing
    , showEstimate = False
    , jobCount = 0
    }



-- PLAYING
-- EVENTS (see App.Handlers)
-- SOUND
-- VIEW
-- THE PANEL
