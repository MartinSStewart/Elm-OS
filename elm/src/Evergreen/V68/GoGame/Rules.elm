module Evergreen.V68.GoGame.Rules exposing (..)

{-| Go on a 13x13 board. Suicide isn't allowed, and a stone that was just taken alone can't be
retaken at once (simple ko). A game is scored one of two ways (`Ruleset`).
-}

import Array exposing (Array)
import Set exposing (Set)


{-| A point of the board, by row from the top left.
-}
type Point
    = Point Int


type Side
    = Black
    | White


{-| How a game is scored. Chinese rules count a side's stones and the empty points that only
its stones border. Japanese rules count those empty points and the other side's stones it
has taken, so a stone put inside its own ground costs a point.
-}
type Ruleset
    = Chinese
    | Japanese


type Move
    = Play Point
    | Pass


type alias Position =
    { stones : Array (Maybe Side)
    , turn : Side
    , -- The point that can't be played this move, as it would undo the last capture.
      ko : Maybe Point
    , -- How many of the other side's stones each side has taken.
      blackTook : Int
    , whiteTook : Int
    , -- How many of the last moves were passes. Two end the game.
      passes : Int
    }


type Refusal
    = Occupied
    | Suicide
    | Ko
