module Evergreen.V56.StartupSound exposing (..)

{-| The sound the computer makes when it is turned on: four soft bell notes, one after
the other, that ring together and die away in under three seconds.

It plays once the first frame is on screen. The host sends its boot times (BootInfo) to
each program it starts, so also after a crash or a Build and run: they only mean the
computer was turned on when they aren't the ones the Model already has (`booted`).

There is no recording: it is worked out here (`sound`). Each note is a few sine waves,
the higher ones quieter and dying away sooner.

-}

import Duration exposing (Duration)
import Evergreen.V36.BootInfo
import Evergreen.V56.Audio
import Evergreen.V56.BootInfo
import Quantity
import Time


type Model
    = Silent
      -- The computer was turned on: it starts once the Model has the time of day.
    | WaitingForTime
    | PlayingSince Time.Posix


init : Model
init =
    Silent
