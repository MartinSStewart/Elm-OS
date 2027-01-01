module Evergreen.V74.SystemInfo exposing (..)

{-| The System info app: the build, the mouse, frame times and the boot's timings, and the sound's
volume. Its other tabs are the displays (where they are, their UI scale and the brightness), and how
long the user has been active in each app (ActiveTime.elm).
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
import Evergreen.V66.Sprite
import Evergreen.V69.Git.Types
import Evergreen.V71.ActiveTime exposing (ActiveTime)
import Evergreen.V71.Ui
import Evergreen.V73.Code
import Evergreen.V74.Display exposing (Display)
import Evergreen.V74.SystemInfo.Types
import Evergreen.V74.UiId exposing (UiId)
import Quantity exposing (Quantity(..))
import SeqDict exposing (SeqDict)
import Time


{-| Which tab is shown, what of the time in apps, and a display being dragged.
-}
type alias Model =
    { tab : Evergreen.V74.SystemInfo.Types.Tab
    , period : Evergreen.V74.SystemInfo.Types.Period
    , -- The last day shown. Nothing: today, whichever that is.
      lastDay : Maybe Evergreen.V71.ActiveTime.Day
    , -- The display the mouse holds in the picture of them, and how far it moved it there.
      drag : Maybe { display : Evergreen.V74.Display.Connector, by : Coord Evergreen.V54.Units.UiPixels }
    }


init : Model
init =
    { tab = Evergreen.V74.SystemInfo.Types.ComputerTab
    , period = Evergreen.V74.SystemInfo.Types.OneDay
    , lastDay = Nothing
    , drag = Nothing
    }



-- DISPLAYS
-- TIME IN APPS
