module Evergreen.V68.GoGame.Bot exposing (..)

{-| The computer opponent. `judge` runs in a worker (Workers.WorkOutGoMove): it asks the network
(GoGame.Net) about a position. The rest is quick and runs in the program: `choose` picks a
move from what the network said, weaker moves at the easier levels, and `deadStones` says
which stones are lost when a game ends.
-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V68.GoGame.Rules
import FlatArray
import LargeData exposing (LargeData)
import Set exposing (Set)


{-| A game to look at: the network also wants to know the last moves and how things stood
before them.
-}
type alias Job =
    { rules : Evergreen.V68.GoGame.Rules.Ruleset
    , handicap : Int
    , -- The first one first.
      moves : List Evergreen.V68.GoGame.Rules.Move
    , komi : Float
    }


{-| What the network said about a position. Win chance, lead and ownership are Black's.
-}
type alias Analysis =
    { -- Each point that may be played, and passing, with how likely the network is to play
      -- it, the likeliest first.
      moves : List ( Evergreen.V68.GoGame.Rules.Move, Float )
    , blackWins : Float
    , blackLead : Float
    , -- For each point, from -1 (White's at the end) to 1 (Black's).
      ownership : List Float
    }



-- WHAT THE NETWORK IS GIVEN
-- WHOSE GROUND
-- LADDERS
-- CHOOSING A MOVE


type Level
    = Beginner
    | Easy
    | Medium
    | Hard



-- THE END
