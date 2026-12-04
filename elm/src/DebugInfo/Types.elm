module DebugInfo.Types exposing (RendererInfo, SleepReport, Sleeps, SystemStats, UiId(..), noSleeps)

{-| The debug app's ids, and what the host says about drawing and the machine's load: here
rather than in DebugInfo.elm, as UiId.elm imports them and can't import a module that imports it.
-}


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
    , gpuMs : Maybe Float
    , elmMs : Maybe Float
    , drawMs : Maybe Float
    }


{-| One time the computer slept (host/protocol's SleepReport): when it woke (ms since
1970), seconds asleep, "s2idle" or "deep", seconds of that in S0ix if the firmware
says, what woke it, and why it couldn't sleep ("" if it did).
-}
type alias SleepReport =
    { at : Int
    , asleepS : Float
    , kind : String
    , lowPowerS : Maybe Float
    , wokeBy : String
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


type UiId
    = OpenButton
    | CloseButton
    | RowsViewport
