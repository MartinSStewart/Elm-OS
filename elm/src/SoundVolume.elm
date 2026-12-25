module SoundVolume exposing
    ( Model
    , apply
    , controls
    , init
    , initAt
    , percentText
    , setLevel
    , step
    , toggleMute
    , view
    )

{-| The sound's volume: the keyboard's volume keys (or the debug app's buttons) set it,
and it scales everything the program plays (Main.audio) before the audio process mixes
it (AudioMix.elm). The sound card's own mixer stays where host/init/src/alsa.rs puts
it, at its loudest, so this is the only volume there is.

Each app that makes sound (App.AppAudio) has one of these too (Main's `appVolumes`), which
this one scales as well. `controls` sets it: the app list shows them on the app's window.

  - Steps of 5%. The loudness follows the level's cube, as PulseAudio's volume does:
    a straight line in level is closer to a straight line in how loud it sounds than
    scaling the samples by the level itself would be (50% is about -18 dB).
  - The mute key mutes and unmutes, keeping the level. Turning the volume up or down
    unmutes it.
  - It's saved with the Model, so it comes back after a restart or a power cut.
  - Changes fade over a few milliseconds, so a sound that is playing doesn't click.

-}

import Audio exposing (Audio)
import Coord exposing (Coord)
import Duration exposing (Duration)
import LevelPopup
import Quantity exposing (Quantity)
import Time
import Ui
import Units


type alias Model =
    { -- 0 to 1
      level : Float
    , muted : Bool

    -- When a key or button last changed it, for the on-screen slider and the fade.
    , lastAdjusted : Maybe Time.Posix

    -- What samples were scaled by before that change, to fade from.
    , gainBefore : Float
    }


init : Model
init =
    initAt 0.6


{-| A volume that starts at this level (0 to 1).
-}
initAt : Float -> Model
initAt level =
    { level = level, muted = False, lastAdjusted = Nothing, gainBefore = gain { level = level, muted = False } }


{-| A volume key or button: one step up (1) or down (-1), on a grid of 5% steps.
-}
step : Maybe Time.Posix -> Int -> Model -> Model
step now direction model =
    let
        steps : Float
        steps =
            model.level * stepsPerFull

        next : Float
        next =
            if direction > 0 then
                toFloat (floor (steps + 0.001) + 1) / stepsPerFull

            else
                toFloat (ceiling (steps - 0.001) - 1) / stepsPerFull
    in
    setLevel now next model


{-| Sets it to this level (0 to 1, others go to the nearest end), as a slider does.
-}
setLevel : Maybe Time.Posix -> Float -> Model -> Model
setLevel now level model =
    { level = clamp 0 1 level
    , muted = False
    , lastAdjusted = now
    , gainBefore = currentGain now model
    }


{-| The mute key.
-}
toggleMute : Maybe Time.Posix -> Model -> Model
toggleMute now model =
    { model
        | muted = not model.muted
        , lastAdjusted = now
        , gainBefore = currentGain now model
    }


{-| Everything the program plays, at this volume.
-}
apply : Model -> Audio -> Audio
apply model audio =
    case model.lastAdjusted of
        Just at ->
            Audio.scaleVolumeAt
                [ ( at, model.gainBefore )
                , ( Duration.addTo at fadeDuration, gain model )
                ]
                audio

        Nothing ->
            Audio.scaleVolume (gain model) audio


{-| "60%", or "Muted".
-}
percentText : Model -> String
percentText model =
    if model.muted then
        "Muted"

    else
        String.fromInt (round (model.level * 100)) ++ "%"


{-| Where a slider shows it: 0 while muted.
-}
shownLevel : Model -> Float
shownLevel model =
    if model.muted then
        0

    else
        model.level


{-| A Mute button, a slider this wide, and what the volume is, in a row that stays the same size.
-}
controls : { muteId : id, sliderId : id, sliderWidth : Quantity Int Units.UiPixels } -> Model -> Ui.Element id
controls { muteId, sliderId, sliderWidth } model =
    let
        muteButton : Ui.Element id
        muteButton =
            Ui.checkbox { id = muteId, pad = Ui.padXY 6 1, isChecked = model.muted } (Ui.text "Mute")

        inMiddle : Quantity Int Units.UiPixels -> Ui.Element id -> Ui.Element id
        inMiddle width element =
            Ui.center { size = ( width, Coord.y (Ui.size muteButton) ) } element

        -- The widest it gets.
        textWidth : Quantity Int Units.UiPixels
        textWidth =
            Quantity.max (Coord.x (Ui.size (Ui.text "100%"))) (Coord.x (Ui.size (Ui.text "Muted")))
    in
    Ui.row
        6
        [ muteButton
        , inMiddle sliderWidth (Ui.slider { id = sliderId, width = sliderWidth, level = shownLevel model })
        , inMiddle textWidth (Ui.left textWidth (Ui.text (percentText model)))
        ]


{-| The slider at the bottom of the screen, for a few seconds after a change.
-}
view : Coord Units.UiPixels -> Time.Posix -> Model -> ( Coord Units.UiPixels, Ui.Element id )
view windowSize time model =
    case model.lastAdjusted of
        Just lastAdjusted ->
            LevelPopup.view
                windowSize
                time
                { lastAdjusted = lastAdjusted
                , level = shownLevel model
                , text =
                    if model.muted then
                        "Muted"

                    else
                        String.fromInt (round (100 * model.level))
                }

        Nothing ->
            ( Coord.origin, Ui.empty )



-- HELPERS


stepsPerFull : Float
stepsPerFull =
    20


fadeDuration : Duration
fadeDuration =
    Duration.milliseconds 30


{-| What samples are scaled by.
-}
gain : { a | level : Float, muted : Bool } -> Float
gain { level, muted } =
    if muted then
        0

    else
        level * level * level


{-| What samples are scaled by now, part way through a fade if one is going on.
-}
currentGain : Maybe Time.Posix -> Model -> Float
currentGain now model =
    case ( now, model.lastAdjusted ) of
        ( Just time, Just at ) ->
            let
                t : Float
                t =
                    Duration.inSeconds (Duration.from at time) / Duration.inSeconds fadeDuration
            in
            model.gainBefore + (gain model - model.gainBefore) * clamp 0 1 t

        _ ->
            gain model
