module Evergreen.V59.Chess.Sounds exposing (..)

{-| The Chess app's sounds: a knock for a move, two for a capture, and notes for a check
and for a game's start and end.

Whatever changes a game (Chess.elm, Chess.Computer) starts its sound with `play`.

There are no recordings: each is worked out here (`source`) from sine waves that die away.

-}

import Duration exposing (Duration)
import Evergreen.V59.Audio
import Evergreen.V59.Chess.Rules
import Quantity
import Time


type Sound
    = Started
    | Moved
    | Captured
    | Checked
    | Ended


{-| Those of a game that haven't ended, the newest first.
-}
type alias Model =
    List { sound : Sound, at : Time.Posix }



-- THE SOUNDS
