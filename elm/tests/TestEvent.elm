module TestEvent exposing (event, sized, soundOf)

{-| What an app's event handlers (App.Handlers) are told, for the tests: no modifier keys
held, no clock, nothing focused or typed.
-}

import App
import Audio exposing (Audio)
import Coord exposing (Coord)
import Ui
import Units


event : App.Event id
event =
    sized (Coord.xy 1000 800)


{-| `event`, for a window of this size.
-}
sized : Coord Units.UiPixels -> App.Event id
sized size =
    { ctrl = False
    , shift = False
    , alt = False
    , time = Nothing
    , size = size
    , hasFocus = False
    , focus = Nothing
    , uiState = Ui.init.uiState
    }


{-| What an app plays (its `audio`).
-}
soundOf : App.AppAudio model -> model -> Audio
soundOf appAudio model =
    case appAudio of
        App.AppAudio soundNow ->
            soundNow model

        App.NoAppAudio ->
            Audio.silence
