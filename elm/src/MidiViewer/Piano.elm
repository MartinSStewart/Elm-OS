module MidiViewer.Piano exposing (note)

{-| A piano-like sound for each key, made up here rather than recorded: a few
harmonics, the higher ones quieter and dying away sooner, after a quick attack.

Three notes are worked out (C2, C4 and C6); every other key plays the nearest one
faster or slower (`Audio.playbackRateAt`), an octave or two away at most.

-}

import Audio exposing (Audio)
import Duration
import MidiViewer.Midi
import Time


sampleRate : Int
sampleRate =
    22050


{-| How long a sound lasts at its own pitch (half as long an octave up).
-}
seconds : Float
seconds =
    2


c2 : Audio.Source
c2 =
    tone 36


c4 : Audio.Source
c4 =
    tone 60


c6 : Audio.Source
c6 =
    tone 84


frequency : MidiViewer.Midi.Note -> Float
frequency key =
    440 * 2 ^ (toFloat (key - 69) / 12)


tone : MidiViewer.Midi.Note -> Audio.Source
tone key =
    let
        f =
            frequency key

        -- Low notes ring longer.
        decay =
            0.8 + toFloat (key - 36) / 24

        harmonics =
            [ ( 1, 1 ), ( 2, 0.5 ), ( 3, 0.3 ), ( 4, 0.15 ), ( 5, 0.08 ) ]
                -- Nothing above what 22 kHz samples can hold.
                |> List.filter (\( h, _ ) -> toFloat h * f < toFloat sampleRate / 2.2)

        loudest =
            List.foldl (\( _, amplitude ) sum -> sum + amplitude) 0 harmonics
    in
    Audio.fromSamples sampleRate
        (List.map
            (\i ->
                let
                    t =
                        toFloat i / toFloat sampleRate
                in
                min 1 (t / 0.004)
                    * List.foldl
                        (\( h, amplitude ) sum ->
                            sum
                                + amplitude
                                * e
                                ^ (-t * decay * (1 + 0.5 * toFloat (h - 1)))
                                * sin (2 * pi * f * toFloat h * t)
                        )
                        0
                        harmonics
                    / loudest
            )
            (List.range 0 (round (seconds * toFloat sampleRate) - 1))
        )


{-| A key played from `start` to `end` (wall clock), at a velocity: it fades out in
a fifth of a second after it ends, like a damper coming down.
-}
note : MidiViewer.Midi.Note -> MidiViewer.Midi.Velocity -> Time.Posix -> Time.Posix -> Audio
note key velocity start end =
    let
        ( source, base ) =
            if key < 48 then
                ( c2, 36 )

            else if key < 72 then
                ( c4, 60 )

            else
                ( c6, 84 )

        endMs =
            Time.posixToMillis end
    in
    Audio.audio source start
        |> Audio.playbackRateAt
            [ { startAt = start, targetPlaybackRate = 2 ^ (toFloat (key - base) / 12), duration = Duration.seconds 0 } ]
        |> Audio.scaleVolumeAt [ ( Time.millisToPosix endMs, 1 ), ( Time.millisToPosix (endMs + 200), 0 ) ]
        -- Quiet enough that a few at once don't go past full scale.
        |> Audio.scaleVolume (0.12 + 0.2 * toFloat velocity / 127)
