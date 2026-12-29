module Microphone exposing (Microphone, at48kHz, decodeSamples, init, louder)

{-| What the microphone hears (Effect.Microphone, HostMessage.MicrophoneSound), made ready to send to others: at 48 kHz,
and about as loud whether someone speaks from near or far.

@docs Microphone, at48kHz, decodeSamples, init, louder

-}

import Bytes exposing (Bytes)
import Bytes.Decode


type alias Microphone =
    { -- How many times as loud the last piece ended up
      gain : Float
    , -- Its last sample, as it came
      last : Float
    , -- How loud the quietest pieces lately are: the noise of the room and the microphone.
      noise : Float
    , -- How loud it is now, made louder: up to 1, and going down slowly enough to see
      loudness : Float
    }


init : Microphone
init =
    { gain = 4, last = 0, noise = 0.01, loudness = 0 }


{-| Speech is at least this much, and this many times the noise. Quieter than that isn't made louder.
-}
quiet : Float
quiet =
    0.002


overNoise : Float
overNoise =
    4


{-| How loud the loudest of a piece should become.
-}
target : Float
target =
    0.5


most : Float
most =
    30


{-| The next 20 ms, 16-bit little-endian at `sampleRate`, as 960 samples from -1 to 1. Too loud becomes softer at once, too
soft louder over a second or two, and in silence it stays as it is.
-}
louder : { sampleRate : Int, samples : Bytes } -> Microphone -> ( List Float, Microphone )
louder { sampleRate, samples } microphone =
    let
        heard : List Float
        heard =
            decodeSamples samples

        -- Not the furthest from 0, as some microphones say something else than 0 in silence.
        loudest : Float
        loudest =
            (Maybe.withDefault 0 (List.maximum heard) - Maybe.withDefault 0 (List.minimum heard)) / 2

        noise : Float
        noise =
            clamp 0.0001 0.05 (min loudest (microphone.noise * 1.003))

        gain : Float
        gain =
            if loudest * microphone.gain > target then
                target / loudest

            else if loudest > max quiet (overNoise * noise) then
                min most (microphone.gain * 1.02)

            else
                microphone.gain

        amplified : List Float
        amplified =
            List.indexedMap
                (\index sample ->
                    -- From the old one to the new, so it doesn't click
                    clamp -1 1 (sample * (microphone.gain + (gain - microphone.gain) * min 1 (toFloat index / 240)))
                )
                (at48kHz sampleRate microphone.last heard)
    in
    ( amplified
    , { gain = gain
      , last = List.foldl (\sample _ -> sample) microphone.last heard
      , noise = noise
      , loudness = max (min 1 (loudest * gain)) (microphone.loudness * 0.9)
      }
    )


decodeSamples : Bytes -> List Float
decodeSamples samples =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width samples // 2, [] )
            (\( left, done ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                else
                    Bytes.Decode.map
                        (\sample -> Bytes.Decode.Loop ( left - 1, toFloat sample / 32768 :: done ))
                        (Bytes.Decode.signedInt16 Bytes.LE)
            )
        )
        samples
        |> Maybe.withDefault []


{-| Straight lines between the samples there are, from the last one of the piece before.
-}
at48kHz : Int -> Float -> List Float -> List Float
at48kHz sampleRate last samples =
    if sampleRate == 48000 then
        samples

    else
        let
            step : Float
            step =
                toFloat sampleRate / 48000

            -- `from` and the first of `rest` are the samples around the place `at`, which is 0 at `from` and 1 at that.
            go : Int -> Float -> Float -> List Float -> List Float -> List Float
            go left at from rest done =
                case rest of
                    to :: after ->
                        if left <= 0 then
                            List.reverse done

                        else if at > 1 then
                            go left (at - 1) to after done

                        else
                            go (left - 1) (at + step) from rest (from + (to - from) * at :: done)

                    [] ->
                        List.reverse (List.repeat (max 0 left) from ++ done)
        in
        go (List.length samples * 48000 // max 1 sampleRate) step last samples []
