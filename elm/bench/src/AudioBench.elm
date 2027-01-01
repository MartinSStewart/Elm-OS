module AudioBench exposing (main)

{-| Times the audio process's work (AudioMix.elm): 10 ms of 48 kHz stereo at a time, as
the host asks for it, natively with eco: `make bench-audio`.

Prints the mean time a chunk takes, and the slowest chunk (which includes any garbage
collection that happened during it), for a few mixes.

-}

import Audio exposing (Audio)
import AudioMix
import Bytes
import Dict
import Duration
import Task exposing (Task)
import Time


frames : Int
frames =
    480


chunks : Int
chunks =
    3000


{-| A sine at `hz`, `seconds` long, at `rate`.
-}
tone : Int -> Float -> Float -> Audio.Source
tone rate hz seconds =
    Audio.fromSamples rate
        (List.map
            (\i -> 0.2 * sin (2 * pi * hz * toFloat i / toFloat rate))
            (List.range 0 (round (seconds * toFloat rate) - 1))
        )


{-| A 3-minute "song" at 44.1 kHz (so it is resampled), looped, played from 2 minutes in:
each chunk reads from far into its samples.
-}
song : Audio.Source
song =
    tone 44100 220 180


beep : Audio.Source
beep =
    tone 48000 880 0.2


mixes : List ( String, Audio )
mixes =
    [ ( "silence", Audio.silence )
    , ( "one 48 kHz tone"
      , Audio.audioWithConfig
            { loop = Just { loopStart = Duration.seconds 0, loopEnd = Duration.seconds 0.2 }
            , startAt = Duration.seconds 0
            }
            beep
            (Time.millisToPosix 0)
      )
    , ( "a 44.1 kHz song, 2 min in", Audio.audio song (Time.millisToPosix -120000) )
    , ( "song + 4 beeps with fades"
      , Audio.group
            (Audio.audio song (Time.millisToPosix -120000)
                :: List.map
                    (\i ->
                        Audio.scaleVolumeAt [ ( Time.millisToPosix 0, 0 ), ( Time.millisToPosix 30000, 1 ) ]
                            (Audio.audioWithConfig
                                { loop = Just { loopStart = Duration.seconds 0, loopEnd = Duration.seconds 0.2 }
                                , startAt = Duration.seconds 0
                                }
                                beep
                                (Time.millisToPosix (i * 37))
                            )
                    )
                    (List.range 1 4)
            )
      )
    , ( "20 beeps"
      , Audio.group
            (List.map
                (\i ->
                    Audio.audioWithConfig
                        { loop = Just { loopStart = Duration.seconds 0, loopEnd = Duration.seconds 0.2 }
                        , startAt = Duration.seconds 0
                        }
                        beep
                        (Time.millisToPosix (i * 37))
                )
                (List.range 1 20)
            )
      )
    , ( "20 beeps, each at its own playback rate (a chord's notes)"
      , Audio.group
            (List.map
                (\i ->
                    Audio.playbackRateAt
                        [ { startAt = Time.millisToPosix 0
                          , targetPlaybackRate = 2 ^ (toFloat i / 12)
                          , duration = Duration.seconds 0
                          }
                        , { startAt = Time.millisToPosix 10000, targetPlaybackRate = 1, duration = Duration.seconds 10 }
                        ]
                        (Audio.audioWithConfig
                            { loop = Just { loopStart = Duration.seconds 0, loopEnd = Duration.seconds 0.2 }
                            , startAt = Duration.seconds 0
                            }
                            beep
                            (Time.millisToPosix (i * 37))
                        )
                )
                (List.range 1 20)
            )
      )
    ]


samples : Audio.Source -> Maybe Audio.SourceData
samples source =
    case Audio.sourceContents source of
        Audio.Samples data ->
            Just data

        Audio.File _ ->
            Nothing


bench : ( String, Audio ) -> Task Never ()
bench ( name, audio ) =
    let
        ( voices, sources ) =
            Audio.voices audio

        mixer : AudioMix.Mixer
        mixer =
            AudioMix.setGraph
                { voices = voices, files = [] }
                (List.filterMap samples (Dict.values sources))
                AudioMix.init

        chunk : Int -> Task Never ( Int, Int )
        chunk i =
            Time.now
                |> Task.andThen
                    (\t0 ->
                        let
                            ( out, _ ) =
                                AudioMix.mix { startMs = toFloat i * 10, frames = frames, sampleRate = 48000 } mixer
                        in
                        Time.now |> Task.map (\t1 -> ( Time.posixToMillis t1 - Time.posixToMillis t0, Bytes.width out ))
                    )

        loop : Int -> { total : Int, worst : Int, bytes : Int } -> Task Never { total : Int, worst : Int, bytes : Int }
        loop i acc =
            if i >= chunks then
                Task.succeed acc

            else
                chunk i
                    |> Task.andThen
                        (\( ms, width ) ->
                            loop (i + 1) { total = acc.total + ms, worst = max acc.worst ms, bytes = acc.bytes + width }
                        )
    in
    Time.now
        |> Task.andThen
            (\t0 ->
                loop 0 { total = 0, worst = 0, bytes = 0 }
                    |> Task.andThen
                        (\result ->
                            Time.now
                                |> Task.map
                                    (\t1 ->
                                        let
                                            _ =
                                                Debug.log name
                                                    (String.fromFloat
                                                        (toFloat (Time.posixToMillis t1 - Time.posixToMillis t0)
                                                            / toFloat chunks
                                                        )
                                                        ++ " ms a 10 ms chunk on average, slowest "
                                                        ++ String.fromInt result.worst
                                                        ++ " ms ("
                                                        ++ String.fromInt result.bytes
                                                        ++ " bytes)"
                                                    )
                                        in
                                        ()
                                    )
                        )
            )


main : Program () () ()
main =
    Platform.worker
        { init =
            \() ->
                ( ()
                , Task.perform
                    identity
                    (List.foldl (\m t -> t |> Task.andThen (\() -> bench m)) (Task.succeed ()) mixes)
                )
        , update = \() () -> ( (), Cmd.none )
        , subscriptions = \() -> Sub.none
        }
