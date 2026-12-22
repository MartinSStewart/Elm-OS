module Evergreen.V56.DebugInfo.Types exposing (..)

{-| The debug app's ids, and what the host says about drawing and the machine's load: here
rather than in DebugInfo.elm, as UiId.elm imports them and can't import a module that imports it.
-}

import Evergreen.V51.DebugInfo.Types exposing (FrameTiming, RendererInfo, SleepReport, Sleeps, SystemStats, UiId(..))


noSleeps : Sleeps
noSleeps =
    { reports = [], noDriver = [] }
