module Evergreen.V74.SystemInfo.Types exposing (..)

{-| The System info app's ids, and what the host says about drawing and the machine's load: here
rather than in SystemInfo.elm, as UiId.elm imports them and can't import a module that imports it.
-}

import Evergreen.V54.Units
import Evergreen.V71.ActiveTime
import Evergreen.V74.Display


type alias RendererInfo =
    { gpu : Bool, name : String, hardwareCursor : Bool }


type alias SystemStats =
    { cores : Int
    , cpu : Float
    , cpuElm : Float
    , cpuHost : Float
    , cpuGpu : Float
    , memUsed : Int
    , memTotal : Int
    , -- The RAM this program and its workers use, and the most they may.
      elmMemory : Maybe Usage
    , dataDisk : Maybe Usage
    }


{-| In MiB.
-}
type alias Usage =
    { used : Int, total : Int }


{-| One frame, from the host asking Elm for it to it being on the screen
(host/protocol's FrameTiming), in milliseconds. Nothing for a step that didn't happen or
isn't known: the CPU renderer (and the dev runner) has no elmos-gpu steps, and a frame
elmos-gpu skipped for a newer one was never shown.

  - interval: since the host asked for the frame before.
  - elm: from asking to having Elm's answer (the socket both ways, and Elm's update,
    view and encoding).
  - submit: the host passing it on to elmos-gpu, or drawing it on the CPU.
  - received, queued, shown: from asking until elmos-gpu had the whole frame, had queued
    its page flips (its CPU work done), and the vblank it was shown at (or the CPU
    renderer was done).
  - gpu: the GPU drawing a recent frame (its timer results come a frame or two late).

-}
type alias FrameTiming =
    { interval : Maybe Float
    , elm : Float
    , submit : Maybe Float
    , received : Maybe Float
    , queued : Maybe Float
    , gpu : Maybe Float
    , shown : Maybe Float
    }


{-| One time the computer slept (host/protocol's SleepReport): when it woke (ms since
1970), seconds asleep, "s2idle" or "deep", seconds of that in S0ix if the firmware
says, what woke it, how many seconds after falling asleep the alarm was set to wake it (if
it was asked to), why the alarm couldn't be set, and why it couldn't sleep ("" if it did).
-}
type alias SleepReport =
    { at : Int
    , asleepS : Float
    , kind : String
    , lowPowerS : Maybe Float
    , wokeBy : String
    , alarmS : Maybe Float
    , alarmError : String
    , error : String
    }


{-| The last few sleeps since boot, oldest first, and the PCI devices without a driver,
which stay powered on while asleep.
-}
type alias Sleeps =
    { reports : List SleepReport, noDriver : List String }


noSleeps : Sleeps
noSleeps =
    { reports = [], noDriver = [] }


{-| The parts of the app: what the computer is doing, its displays, and how long the user has been active in each app.
-}
type Tab
    = ComputerTab
    | DisplaysTab
    | ActiveTimeTab


{-| How long the Active time tab covers.
-}
type Period
    = OneDay
    | SevenDays
    | ThirtyDays
    | AllTime


type UiId
    = RowsViewport
    | TabButton Tab
    | DisplaysViewport
      -- A display in the picture of where they are, which can be dragged.
    | DisplayBox Evergreen.V74.Display.Connector
    | SideBySideButton
      -- A UI scale to choose for a display. Nothing: the one that suits its size.
    | ScaleButton Evergreen.V74.Display.Connector (Maybe Evergreen.V54.Units.UiScale)
    | ActiveTimeViewport
    | PeriodButton Period
    | EarlierButton
    | LaterButton
      -- A day's bar in the chart: it shows that day.
    | DayBar Evergreen.V71.ActiveTime.Day
