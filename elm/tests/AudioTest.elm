module AudioTest exposing (suite)

import Audio exposing (Audio)
import Audio.SourceId
import AudioMix
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration
import Expect
import SeqDict
import Test exposing (Test)
import Time


{-| Half volume all through, 100 ms at 1,000 Hz (100 samples), so a frame at 1,000 Hz is
a sample of the source.
-}
half : Audio.Source
half =
    Audio.fromSamples 1000 (List.repeat 100 0.5)


{-| 0, 0.01, 0.02 ... 0.99, at 1,000 Hz.
-}
ramp : Audio.Source
ramp =
    Audio.fromSamples 1000 (List.map (\i -> toFloat i / 100) (List.range 0 99))


at : Int -> Time.Posix
at =
    Time.millisToPosix


{-| The left channel of `frames` frames at 1,000 Hz from `startMs`, as samples.
-}
play : Audio -> Float -> Int -> List Int
play audio startMs frames =
    let
        ( voices, sources ) =
            Audio.voices audio
    in
    AudioMix.init
        |> AudioMix.setGraph { voices = voices, files = [] } (List.map sourceData (SeqDict.values sources))
        |> AudioMix.mix { startMs = startMs, frames = frames, sampleRate = 1000 }
        |> Tuple.first
        |> left frames


sourceData : Audio.Source -> Audio.SourceData
sourceData source =
    case Audio.sourceContents source of
        Audio.Samples data ->
            data

        Audio.File _ ->
            { id = Audio.SourceId.fromInt 0
            , sampleRate = 0
            , channels = 0
            , samples = Bytes.Encode.encode (Bytes.Encode.sequence [])
            }


left : Int -> Bytes -> List Int
left frames bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( frames, [] )
            (\( n, acc ) ->
                if n == 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

                else
                    Bytes.Decode.map2
                        (\l _ -> Bytes.Decode.Loop ( n - 1, l :: acc ))
                        (Bytes.Decode.signedInt16 Bytes.LE)
                        (Bytes.Decode.signedInt16 Bytes.LE)
            )
        )
        bytes
        |> Maybe.withDefault []


halfSample : Int
halfSample =
    -- 0.5 stored as round (0.5 * 32767) = 16384, read back as / 32768, written as * 32767.
    16384


suite : Test
suite =
    Test.describe "Audio"
        [ Test.test "a sound plays from its start time, and not before"
            (\() -> play (Audio.audio half (at 1000)) 998 4 |> Expect.equal [ 0, 0, halfSample, halfSample ])
        , Test.test "a sound stops at its end"
            (\() -> play (Audio.audio half (at 1000)) 1098 4 |> Expect.equal [ halfSample, halfSample, 0, 0 ])
        , Test.test "startAt starts it partway in"
            (\() ->
                play
                    (Audio.audioWithConfig { loop = Nothing, startAt = Duration.milliseconds 50 } ramp (at 1000))
                    1000
                    2
                    |> Expect.equal (List.map rampSample [ 50, 51 ])
            )
        , Test.test "a loop goes back to loopStart at loopEnd"
            (\() ->
                play
                    (Audio.audioWithConfig
                        { loop = Just { loopStart = Duration.milliseconds 10, loopEnd = Duration.milliseconds 20 }
                        , startAt = Duration.milliseconds 0
                        }
                        ramp
                        (at 0)
                    )
                    18
                    5
                    |> Expect.equal (List.map rampSample [ 18, 19, 10, 11, 12 ])
            )
        , Test.test "a loop keeps going past the source's end"
            (\() ->
                play
                    (Audio.audioWithConfig
                        { loop = Just { loopStart = Duration.milliseconds 0, loopEnd = Duration.milliseconds 100 }
                        , startAt = Duration.milliseconds 0
                        }
                        ramp
                        (at 0)
                    )
                    1005
                    2
                    |> Expect.equal (List.map rampSample [ 5, 6 ])
            )
        , Test.test "scaleVolume scales it"
            (\() -> play (Audio.scaleVolume 0.5 (Audio.audio half (at 0))) 10 1 |> Expect.equal [ scaled 0.25 ])
        , Test.test "before scaleVolumeAt's first point, its volume is the first's"
            (\() ->
                play (Audio.scaleVolumeAt [ ( at 20, 1 ), ( at 10, 0 ) ] (Audio.audio half (at 0))) 5 4
                    |> List.map (\s -> toFloat s / toFloat halfSample)
                    |> List.map (\v -> round (v * 10))
                    |> Expect.equal [ 0, 0, 0, 0 ]
            )
        , Test.test "scaleVolumeAt halfway"
            (\() ->
                play (Audio.scaleVolumeAt [ ( at 10, 0 ), ( at 20, 1 ) ] (Audio.audio half (at 0))) 15 1
                    |> Expect.equal [ scaled 0.25 ]
            )
        , Test.test "offsetBy delays the sound and its volume points"
            (\() ->
                play
                    (Audio.offsetBy
                        (Duration.milliseconds 100)
                        (Audio.scaleVolumeAt [ ( at 10, 0 ), ( at 20, 1 ) ] (Audio.audio half (at 0)))
                    )
                    98
                    18
                    |> Expect.equal
                        ([ 0, 0 ] ++ List.repeat 10 0 ++ List.map (\i -> scaled (0.05 * toFloat i)) (List.range 0 5))
            )
        , Test.test "two sounds add up"
            (\() ->
                play (Audio.group [ Audio.audio half (at 0), Audio.audio half (at 1) ]) 0 2
                    |> Expect.equal [ halfSample, 32767 ]
            )
        , Test.test "audio is audioWithConfig with the default config"
            (\() ->
                play (Audio.audioWithConfig Audio.audioDefaultConfig half (at 0)) 99 2 |> Expect.equal [ halfSample, 0 ]
            )
        , Test.test "a source's length"
            (\() -> Audio.length half |> Duration.inMilliseconds |> Expect.within (Expect.Absolute 0.001) 100)
        , Test.test "at playback rate 2, 10 ms in is 20 ms into the source"
            (\() ->
                play (rate [ ( 0, 2, 0 ) ] (Audio.audio ramp (at 0))) 10 2
                    |> Expect.equal [ rampSample 20, rampSample 22 ]
            )
        , Test.test "a rate jumping at today's wall-clock time (about 1.8e12 ms) jumps exactly there"
            (\() ->
                -- Doubles step by 0.0002 ms there, so the rate just after the jump can't be
                -- found by stepping a tiny bit past it.
                play (rate [ ( 1765123456789, 2, 0 ) ] (Audio.audio ramp (at 1765123456789))) (1765123456789 + 10) 2
                    |> Expect.equal [ rampSample 20, rampSample 22 ]
            )
        , Test.test "a rate going from 1 to 3 over 20 ms has played 15 ms of the source 10 ms in"
            (\() -> play (rate [ ( 0, 3, 20 ) ] (Audio.audio ramp (at 0))) 10 1 |> Expect.equal [ rampSample 15 ])
        , Test.test "a rate change in the future doesn't move where the sound is now"
            (\() ->
                ( play (rate [ ( 0, 2, 0 ) ] (Audio.audio ramp (at 0))) 10 1
                , play (rate [ ( 0, 2, 0 ), ( 30, 0.5, 10 ) ] (Audio.audio ramp (at 0))) 10 1
                )
                    |> Expect.equal ( [ rampSample 20 ], [ rampSample 20 ] )
            )
        , Test.test "after a rate change, the sound carries on from where it was"
            (\() ->
                -- 2 for 10 ms (20 ms of the source), then 0.5: 10 ms later, 25 ms in.
                play (rate [ ( 0, 2, 0 ), ( 10, 0.5, 0 ) ] (Audio.audio ramp (at 0))) 20 1
                    |> Expect.equal [ rampSample 25 ]
            )
        , Test.test "nested rates multiply, and offsetBy moves them along"
            (\() ->
                ( play (rate [ ( 0, 0.5, 0 ) ] (rate [ ( 0, 2, 0 ) ] (Audio.audio ramp (at 0)))) 10 1
                , play
                    (Audio.offsetBy (Duration.milliseconds 100) (rate [ ( 0, 2, 0 ) ] (Audio.audio ramp (at 0))))
                    110
                    1
                )
                    |> Expect.equal ( [ rampSample 10 ], [ rampSample 20 ] )
            )
        , Test.test "a sound sped up ends sooner"
            (\() -> play (rate [ ( 0, 2, 0 ) ] (Audio.audio half (at 0))) 49 2 |> Expect.equal [ halfSample, 0 ])
        , Test.test "silence is silent"
            (\() -> play Audio.silence 0 3 |> Expect.equal [ 0, 0, 0 ])
        , Test.test "the graph goes through its encoding"
            (\() ->
                let
                    ( voices, _ ) =
                        Audio.voices
                            (Audio.group
                                [ Audio.scaleVolumeAt [ ( at 10, 0 ), ( at 20, 1 ) ] (Audio.audio half (at 1000))
                                , Audio.audioWithConfig
                                    { loop =
                                        Just
                                            { loopStart = Duration.milliseconds 1, loopEnd = Duration.milliseconds 2 }
                                    , startAt = Duration.milliseconds 3
                                    }
                                    ramp
                                    (at 5)
                                , rate [ ( 3, 1.5, 4 ) ] (Audio.audio half (at 2))
                                ]
                            )
                in
                AudioMix.decodeGraph (AudioMix.encodeGraph { onDisk = False } { voices = voices, files = [] })
                    |> Expect.equal (Just { voices = voices, files = [] })
            )
        , Test.test "sources no voice plays are dropped"
            (\() ->
                AudioMix.init
                    |> AudioMix.setGraph { voices = [], files = [] } [ sourceData half ]
                    |> .sources
                    |> SeqDict.size
                    |> Expect.equal 0
            )
        , Test.test "a WAV file's samples"
            (\() ->
                case Audio.fromWav (wav 8000 2 [ 1, -1, 2, -2 ]) of
                    Ok source ->
                        sourceData source
                            |> (\data -> ( data.sampleRate, data.channels, Bytes.width data.samples ))
                            |> Expect.equal ( 8000, 2, 8 )

                    Err error ->
                        Expect.fail error
            )
        , Test.test "not a WAV file"
            (\() -> Audio.fromWav (Bytes.Encode.encode (Bytes.Encode.string "hello")) |> Expect.err)
        , Test.test "the same samples get the same id, and others another"
            (\() ->
                [ sourceData half |> .id
                , sourceData (Audio.fromSamples 1000 (List.repeat 100 0.5)) |> .id
                , sourceData ramp |> .id
                ]
                    |> (\ids ->
                            ( List.head ids == List.head (List.drop 1 ids)
                            , List.head ids == List.head (List.drop 2 ids)
                            )
                       )
                    |> Expect.equal ( True, False )
            )
        ]


{-| Playback rate points: (ms, target rate, ms to get there).
-}
rate : List ( Int, Float, Float ) -> Audio -> Audio
rate points =
    Audio.playbackRateAt
        (List.map
            (\( start, target, ms ) ->
                { startAt = at start, targetPlaybackRate = target, duration = Duration.milliseconds ms }
            )
            points
        )


scaled : Float -> Int
scaled x =
    round (32767 * x)


rampSample : Int -> Int
rampSample i =
    -- Stored as round (i / 100 * 32767), read back as / 32768, written as * 32767.
    round (32767 * toFloat (round (toFloat i / 100 * 32767)) / 32768)


wav : Int -> Int -> List Int -> Bytes
wav sampleRate channels samples =
    let
        data : Int
        data =
            2 * List.length samples
    in
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            ([ Bytes.Encode.string "RIFF"
             , Bytes.Encode.unsignedInt32 Bytes.LE (36 + data)
             , Bytes.Encode.string "WAVE"
             , Bytes.Encode.string "LIST"
             , Bytes.Encode.unsignedInt32 Bytes.LE 3
             , Bytes.Encode.string "abc"
             , Bytes.Encode.unsignedInt8 0
             , Bytes.Encode.string "fmt "
             , Bytes.Encode.unsignedInt32 Bytes.LE 16
             , Bytes.Encode.unsignedInt16 Bytes.LE 1
             , Bytes.Encode.unsignedInt16 Bytes.LE channels
             , Bytes.Encode.unsignedInt32 Bytes.LE sampleRate
             , Bytes.Encode.unsignedInt32 Bytes.LE (sampleRate * channels * 2)
             , Bytes.Encode.unsignedInt16 Bytes.LE (channels * 2)
             , Bytes.Encode.unsignedInt16 Bytes.LE 16
             , Bytes.Encode.string "data"
             , Bytes.Encode.unsignedInt32 Bytes.LE data
             ]
                ++ List.map (Bytes.Encode.signedInt16 Bytes.LE) samples
            )
        )
