module Lichess.Sounds exposing (Model, Sound(..), audio, forgetEnded, init, ofMove, play)

{-| The Lichess app's sounds: a knock for a move, two for a capture, and notes for a check
and for a game's start and end.

Whatever changes a game (Lichess.elm, Lichess.Computer) starts its sound with `play`.

There are no recordings: each is worked out here (`source`) from sine waves that die away.

-}

import Audio exposing (Audio)
import Duration exposing (Duration)
import Lichess.Chess
import Quantity
import Time


type Sound
    = Started
    | Moved
    | Captured
    | Checked
    | Ended


{-| Those of a game that haven't ended, the newest first.
-}
type alias Model =
    List { sound : Sound, at : Time.Posix }


init : Model
init =
    []


{-| The sound of a move that gave the position `after`.
-}
ofMove : { before : Lichess.Chess.Position, after : Lichess.Chess.Position, isOver : Bool } -> Sound
ofMove { before, after, isOver } =
    if isOver then
        Ended

    else if Lichess.Chess.inCheck after.turn after then
        Checked

    else if Lichess.Chess.pieceCount after < Lichess.Chess.pieceCount before then
        Captured

    else
        Moved


{-| Starts a sound: a little ahead, as the sound card plays what it is given some tens of
ms later, and not on top of the one before it.
-}
play : Int -> Sound -> Model -> Model
play now sound model =
    let
        soonest : Int
        soonest =
            now + 80

        playing : Model
        playing =
            forgetEnded now model

        at : Int
        at =
            case playing of
                last :: _ ->
                    max soonest (Time.posixToMillis last.at + 180)

                [] ->
                    soonest
    in
    { sound = sound, at = Time.millisToPosix at } :: playing


forgetEnded : Int -> Model -> Model
forgetEnded now model =
    List.filter (isPlaying (Time.millisToPosix now)) model


{-| Until it has ended. One that is far from starting was left by a clock that was set back.
-}
isPlaying : Time.Posix -> { sound : Sound, at : Time.Posix } -> Bool
isPlaying now { sound, at } =
    let
        elapsed : Duration
        elapsed =
            Duration.from at now
    in
    (elapsed |> Quantity.lessThan (Audio.length (source sound)))
        && (elapsed |> Quantity.greaterThan (Duration.seconds -2))


audio : Model -> Audio
audio model =
    Audio.group (List.map (\{ sound, at } -> Audio.audio (source sound) at) model)



-- THE SOUNDS


source : Sound -> Audio.Source
source sound =
    case sound of
        Started ->
            startedSource

        Moved ->
            movedSource

        Captured ->
            capturedSource

        Checked ->
            checkedSource

        Ended ->
            endedSource


movedSource : Audio.Source
movedSource =
    fromWave 0.15 (knock 1)


capturedSource : Audio.Source
capturedSource =
    fromWave 0.22 (\seconds -> knock 1.25 seconds + knock 0.85 (seconds - 0.06))


checkedSource : Audio.Source
checkedSource =
    fromWave 0.5 (\seconds -> knock 1 seconds + note 880 (seconds - 0.03))


startedSource : Audio.Source
startedSource =
    fromWave 0.8 (\seconds -> note 392 seconds + note 587.33 (seconds - 0.12))


endedSource : Audio.Source
endedSource =
    fromWave 1.1 (\seconds -> note 587.33 seconds + note 493.88 (seconds - 0.16) + note 392 (seconds - 0.32))


sampleRate : Int
sampleRate =
    22050


{-| `length` seconds of a wave, faded out at the end so it doesn't click.
-}
fromWave : Float -> (Float -> Float) -> Audio.Source
fromWave length wave =
    Audio.fromSamples sampleRate
        (List.map
            (\i ->
                let
                    seconds : Float
                    seconds =
                        toFloat i / toFloat sampleRate
                in
                wave seconds * min 1 ((length - seconds) / 0.03)
            )
            (List.range 0 (round (length * toFloat sampleRate) - 1))
        )


{-| A piece put down on a wooden board: a few waves that aren't in tune with each other,
and die away within some hundredths of a second.
-}
knock : Float -> Float -> Float
knock pitch seconds =
    if seconds <= 0 then
        0

    else
        min 1 (seconds / 0.001)
            * (fading (pitch * 230) 0.22 0.018 seconds
                + fading (pitch * 640) 0.18 0.012 seconds
                + fading (pitch * 1370) 0.1 0.006 seconds
                + fading (pitch * 2900) 0.05 0.003 seconds
              )


{-| A soft bell at this many Hz.
-}
note : Float -> Float -> Float
note frequency seconds =
    if seconds <= 0 then
        0

    else
        min 1 (seconds / 0.008)
            * (fading frequency 0.14 0.13 seconds + fading (2 * frequency) 0.04 0.07 seconds)


{-| A sine wave that halves every `halfLife` seconds.
-}
fading : Float -> Float -> Float -> Float -> Float
fading frequency volume halfLife seconds =
    volume * 0.5 ^ (seconds / halfLife) * sin (2 * pi * frequency * seconds)
