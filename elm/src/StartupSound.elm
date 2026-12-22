module StartupSound exposing (Model(..), at, audio, booted, init)

{-| The sound the computer makes when it is turned on: four soft bell notes, one after
the other, that ring together and die away in under three seconds.

It plays once the first frame is on screen. The host sends its boot times (BootInfo) to
each program it starts, so also after a crash or a Build and run: they only mean the
computer was turned on when they aren't the ones the Model already has (`booted`).

There is no recording: it is worked out here (`sound`). Each note is a few sine waves,
the higher ones quieter and dying away sooner.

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
            -- Before it starts by more than that, the clock was set back meanwhile: without
            -- this it would play again once the clock got there.
            if
                (elapsed |> Quantity.greaterThan soundLength)
                    || (elapsed |> Quantity.lessThan (Quantity.negate headStart))
            then
                Silent

            else
                model


{-| How long the audio process has to start, which this is usually the first to need, so
that the first note isn't cut off.
-}
headStart : Duration
headStart =
    Duration.milliseconds 700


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
                -- E flat, B flat, G and D: an E flat major seventh, spread out.
                bell 155.56 seconds
                    + bell 233.08 (seconds - 0.11)
                    + bell 392 (seconds - 0.22)
                    + bell 587.33 (seconds - 0.33)
            )
            (List.range 0 (3 * sampleRate - 1))
        )


sampleRate : Int
sampleRate =
    22050


{-| A note at this many Hz, this many seconds after it is struck.
-}
bell : Float -> Float -> Float
bell frequency seconds =
    if seconds <= 0 || seconds >= bellLength then
        0

    else
        let
            -- A sine wave that halves every `halfLife` seconds.
            partial : Float -> Float -> Float -> Float
            partial harmonic volume halfLife =
                volume * 0.5 ^ (seconds / halfLife) * sin (2 * pi * harmonic * frequency * seconds)
        in
        -- A quick rise, and down to nothing at the end, so it doesn't click.
        min 1 (seconds / 0.015)
            * (1 - seconds / bellLength)
            * (partial 1 0.16 0.42 + partial 2 0.05 0.22 + partial 3 0.02 0.11)


bellLength : Float
bellLength =
    2.6
