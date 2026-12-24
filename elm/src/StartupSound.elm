module StartupSound exposing (Model(..), at, audio, booted, init, note)

{-| The sound the computer makes when it is turned on: two quiet, soft notes, the second
a little after the first, over in half a second.

It plays once the first frame is on screen, which is when the host sends its boot times
(BootInfo), as long as sound is ready by then (host/init/src/audio.rs). They go to each
program it starts, so also after a crash or a Build and run: they only mean the computer was
turned on when they aren't the ones the Model already has (`booted`).

There is no recording: it is worked out here (`sound`).

-}

import Audio exposing (Audio)
import BootInfo
import Duration exposing (Duration)
import Quantity
import Time


type Model
    = Silent
      -- The computer was turned on: it starts once the Model has the time of day.
    | WaitingForTime
    | PlayingSince Time.Posix


init : Model
init =
    Silent


{-| After a message to BootInfo: the boot times before it and after it.
-}
booted : Maybe BootInfo.BootTimes -> Maybe BootInfo.BootTimes -> Model -> Model
booted before after model =
    if after /= Nothing && after /= before then
        WaitingForTime

    else
        model


{-| Every frame and every second, with the wall clock.
-}
at : Time.Posix -> Model -> Model
at now model =
    case model of
        Silent ->
            Silent

        WaitingForTime ->
            PlayingSince (Duration.addTo now headStart)

        PlayingSince start ->
            let
                elapsed : Duration
                elapsed =
                    Duration.from start now
            in
            -- Long before it starts, the clock was set back meanwhile: without this it
            -- would play again once the clock got there.
            if
                (elapsed |> Quantity.greaterThan soundLength)
                    || (elapsed |> Quantity.lessThan (Duration.seconds -1))
            then
                Silent

            else
                model


{-| The host gets the sound once this frame is drawn, and the card plays what it is given
some tens of milliseconds later: a sound that starts now would lose its start.
-}
headStart : Duration
headStart =
    Duration.milliseconds 100


soundLength : Duration
soundLength =
    Audio.length sound


audio : Model -> Audio
audio model =
    case model of
        Silent ->
            Audio.silence

        WaitingForTime ->
            Audio.silence

        PlayingSince start ->
            Audio.audio sound start


{-| The whole sound mixed into one source, rather than each wave played by itself: at
boot the computer is busy, and the audio process has 10 ms for each 10 ms of sound.
-}
sound : Audio.Source
sound =
    Audio.fromSamples sampleRate
        (List.map
            (\i ->
                let
                    seconds : Float
                    seconds =
                        toFloat i / toFloat sampleRate
                in
                -- E flat and the B flat above it.
                0.09 * note 311.13 seconds + 0.06 * note 466.16 (seconds - 0.1)
            )
            (List.range 0 (sampleRate // 2 - 1))
        )


sampleRate : Int
sampleRate =
    22050


{-| A plain sine wave at this many Hz, this many seconds after it starts. It swells and
fades along curves without corners, as a sudden start or end sounds like a click.
-}
note : Float -> Float -> Float
note frequency seconds =
    if seconds <= 0 || seconds >= noteLength then
        0

    else
        smooth (seconds / riseLength)
            * (smooth ((noteLength - seconds) / (noteLength - riseLength)) ^ 2)
            * sin (2 * pi * frequency * seconds)


{-| From 0 to 1 as x does, level at both ends.
-}
smooth : Float -> Float
smooth x =
    (1 - cos (pi * clamp 0 1 x)) / 2


{-| Short enough that the sound is heard when it starts, long enough not to click.
-}
riseLength : Float
riseLength =
    0.02


noteLength : Float
noteLength =
    0.4
