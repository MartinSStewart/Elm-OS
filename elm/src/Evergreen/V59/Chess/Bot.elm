module Evergreen.V59.Chess.Bot exposing (..)

{-| The computer opponent: looks a few moves ahead for the move that leaves it best off
if the other side plays well (negamax with alpha-beta pruning). How far ahead depends on the
level, not on how fast the computer is, so it plays the same everywhere.

It takes up to a second or so, so it runs in a worker (Workers.WorkOutChessMove).

-}

import Dict
import Evergreen.V59.Chess.Rules


type Level
    = Beginner
    | Easy
    | Medium
    | Hard


type alias Job =
    { level : Level
    , -- Makes it play differently from one game to the next.
      seed : Int
    , -- The game so far, in UCI.
      moves : List String
    , -- Whether the sides of the board wrap round (Chess.Rules.Position).
      wraps : Bool
    }



-- JUDGING A POSITION
