module Evergreen.V71.SystemInfo exposing (..)

{-| The System info app: the build, the displays, the mouse, frame times and the boot's timings,
and the screen's brightness and the sound's volume. Its other tab is how long the user has been
active in each app (ActiveTime.elm).
-}

import Date
import Duration exposing (Duration)
import Evergreen.V46.HostMessage
import Evergreen.V54.Units
import Evergreen.V57.BootInfo
import Evergreen.V57.Brightness
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V57.SoundVolume
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Git.CommitHash
import Evergreen.V63.Weather
import Evergreen.V64.About.Types
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Display exposing (Display)
import Evergreen.V66.Sprite
import Evergreen.V69.Code
import Evergreen.V69.Git.Types
import Evergreen.V71.ActiveTime exposing (ActiveTime)
import Evergreen.V71.SystemInfo.Types
import Evergreen.V71.Ui
import Evergreen.V71.UiId exposing (UiId)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Time


{-| Which tab is shown, and what of the time in apps.
-}
type alias Model =
    { tab : Evergreen.V71.SystemInfo.Types.Tab
    , period : Evergreen.V71.SystemInfo.Types.Period
    , -- The last day shown. Nothing: today, whichever that is.
      lastDay : Maybe Evergreen.V71.ActiveTime.Day
    }


init : Model
init =
    { tab = Evergreen.V71.SystemInfo.Types.ComputerTab
    , period = Evergreen.V71.SystemInfo.Types.OneDay
    , lastDay = Nothing
    }



-- TIME IN APPS
