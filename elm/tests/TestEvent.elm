module TestEvent exposing (event, sized)

{-| What an app's event handlers (App.Handlers) are told, for the tests: no modifier keys
held, no clock, nothing focused or typed, an empty clipboard.
-}

import App
import Coord exposing (Coord)
import Ui
import Units


event : App.Event
event =
    sized (Coord.xy 1000 800)


{-| `event`, for a window of this size.
-}
sized : Coord Units.UiPixels -> App.Event
sized size =
    { ctrl = False
    , shift = False
    , alt = False
    , time = Nothing
    , size = size
    , uiState = Ui.init
    , clipboard = ""
    }
