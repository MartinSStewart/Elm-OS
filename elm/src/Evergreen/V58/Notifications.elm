module Evergreen.V58.Notifications exposing (..)

{-| Short notices from the OS in the top right corner of the main display, over the windows:
a new build starting, or memory running out. Clicking one closes it. Main decides what is
said, and when.
-}

import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V57.Coord exposing (Coord)
import Evergreen.V58.Coord
import Evergreen.V58.Sprite
import Evergreen.V58.Ui
import Evergreen.V58.UiId exposing (UiId)
import Quantity


{-| The newest first. No two have the same text.
-}
type alias Model =
    List Notification


type alias Notification =
    { text : String

    -- How much longer it shows. Nothing: until it is clicked, or `dismiss`ed.
    , timeLeft : Maybe Duration
    }


init : Model
init =
    []
