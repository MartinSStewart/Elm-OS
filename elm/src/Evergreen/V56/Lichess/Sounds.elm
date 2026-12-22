module Evergreen.V56.Lichess.Sounds exposing (..)

{-| The Lichess app's sounds: a knock for a move, two for a capture, and notes for a check
and for a game's start and end.

`tick` compares the game shown with what it was a frame before, so whatever moves a piece
(a click, the computer, Lichess, a premove) needs to do nothing for its sound.

There are no recordings: each is worked out here (`source`) from sine waves that die away.

-}

import Duration exposing (Duration)
import Evergreen.V56.Audio
import Evergreen.V56.Lichess.Chess
import Quantity
import Time


type Sound
    = Started
    | Moved
    | Captured
    | Checked
    | Ended


type alias Model =
    { -- The game as it was at the last tick.
      game : Maybe Seen
    , -- Those that haven't ended, the newest first.
      playing : List { sound : Sound, at : Time.Posix }
    }


type alias Seen =
    { id : String, moves : Int, pieces : Int, isOver : Bool }


init : Model
init =
    { game = Nothing, playing = [] }



-- THE SOUNDS
