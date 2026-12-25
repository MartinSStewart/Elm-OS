module TestEvent exposing (event, sized, soundOf, typed)

{-| What an app's event handlers (App.Handlers) are told, for the tests: no modifier keys
held, no clock, nothing focused or typed.
-}

import App
import Audio exposing (Audio)
import Coord exposing (Coord)
import TextInput
import Ui
import UiId exposing (UiId)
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
    , focus = Nothing
    , uiState = Ui.init.uiState
    }


{-| `event`, with this text in this text box.
-}
typed : UiId -> String -> App.Event id
typed id text =
    { event | uiState = (Ui.insertElement id (Ui.TextInputState (TextInput.withText text)) Ui.init).uiState }


{-| What an app plays (its `audio`).
-}
soundOf : App.AppAudio model -> model -> Audio
soundOf appAudio model =
    case appAudio of
        App.AppAudio soundNow ->
            soundNow model

        App.NoAppAudio ->
            Audio.silence
