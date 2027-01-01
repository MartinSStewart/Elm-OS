module OpusEncoderTest exposing (suite)

{-| What the encoder makes, through our decoder (OpusTest compares that one with libopus), and the microphone's sound
before it.
-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Expect
import Microphone
import Opus
import Opus.Encoder
import Test exposing (Test)


{-| Two tones, 20 ms at a time.
-}
sound : Int -> List Float
sound packet =
    List.range (packet * Opus.Encoder.frameSize) ((packet + 1) * Opus.Encoder.frameSize - 1)
        |> List.map
            (\index ->
                0.3 * sin (toFloat index * 2 * pi * 440 / 48000) + 0.1 * sin (toFloat index * 2 * pi * 2500 / 48000)
            )


rms : List Float -> Float
rms samples =
    sqrt (List.sum (List.map (\sample -> sample * sample) samples) / toFloat (max 1 (List.length samples)))


sentAndHeard : { packets : List Bytes, heard : List Float }
sentAndHeard =
    let
        step packet state =
            let
                ( opus, encoder ) =
                    Opus.Encoder.encode (sound packet) state.encoder

                ( samples, decoder ) =
                    Opus.decode opus state.decoder
            in
            { encoder = encoder, decoder = decoder, packets = opus :: state.packets, heard = samples :: state.heard }

        end =
            List.foldl
                step
                { encoder = Opus.Encoder.init, decoder = Opus.init, packets = [], heard = [] }
                (List.range 0 11)
    in
    { packets = List.reverse end.packets, heard = List.concat (List.reverse end.heard) }


{-| 20 ms of a tone this loud, as the host sends it.
-}
piece : Int -> Float -> Bytes
piece sampleRate loudness =
    List.range 0 (sampleRate // 50 - 1)
        |> List.map
            (\index ->
                Bytes.Encode.signedInt16
                    Bytes.LE
                    (round (32767 * loudness * sin (toFloat index * 2 * pi * 500 / toFloat sampleRate)))
            )
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode


{-| The last of this many of the same.
-}
heardAfter : Int -> { sampleRate : Int, samples : Bytes } -> List Float
heardAfter count next =
    List.foldl
        (\_ ( _, microphone ) -> Microphone.louder next microphone)
        ( [], Microphone.init )
        (List.range 1 count)
        |> Tuple.first


loudest : List Float -> Float
loudest samples =
    List.map abs samples |> List.maximum |> Maybe.withDefault 0


suite : Test
suite =
    Test.describe "Opus.Encoder and Microphone"
        [ Test.test "comes out as it went in, 2.5 ms later"
            (\_ ->
                let
                    expected : List Float
                    expected =
                        List.concatMap sound (List.range 0 11)

                    -- Without the first packets, which can't be good yet.
                    difference : Float
                    difference =
                        List.map2 (-) (List.drop (4800 + 120) sentAndHeard.heard) (List.drop 4800 expected) |> rms
                in
                (difference / rms expected) |> Expect.lessThan 0.1
            )
        , Test.test "each packet is 64 kbit/s"
            (\_ -> List.map Bytes.width sentAndHeard.packets |> Expect.equal (List.repeat 12 160))
        , Test.test "silence is silent"
            (\_ ->
                Opus.Encoder.encode (List.repeat Opus.Encoder.frameSize 0) Opus.Encoder.init
                    |> (\( opus, _ ) -> Opus.decode opus Opus.init |> Tuple.first |> rms)
                    |> Expect.lessThan 0.001
            )
        , Test.test "every sample rate gives 960 samples"
            (\_ ->
                List.map
                    (\sampleRate ->
                        heardAfter 3 { sampleRate = sampleRate, samples = piece sampleRate 0.2 } |> List.length
                    )
                    [ 48000, 44100, 32000, 16000 ]
                    |> Expect.equal [ 960, 960, 960, 960 ]
            )
        , Test.test "a sound at another rate keeps its shape"
            (\_ ->
                List.map2 (-)
                    (heardAfter 3 { sampleRate = 16000, samples = piece 16000 0.25 } |> List.drop 2)
                    (heardAfter 3 { sampleRate = 48000, samples = piece 48000 0.25 })
                    |> loudest
                    |> Expect.lessThan 0.03
            )
        , Test.test "soft becomes louder, too loud softer"
            (\_ ->
                [ heardAfter 100 { sampleRate = 48000, samples = piece 48000 0.05 }
                , heardAfter 2 { sampleRate = 48000, samples = piece 48000 0.9 }
                ]
                    |> List.map (\samples -> loudest samples > 0.35 && loudest samples < 0.55)
                    |> Expect.equal [ True, True ]
            )
        , Test.test "a very quiet microphone becomes loud enough"
            (\_ ->
                -- Someone who speaks a second and is quiet a second, a hundredth as loud as could be
                List.foldl
                    (\index ( _, microphone ) ->
                        Microphone.louder
                            { sampleRate = 48000
                            , samples =
                                piece 48000
                                    (if modBy 100 index < 50 then
                                        0.0005

                                     else
                                        0.01
                                    )
                            }
                            microphone
                    )
                    ( [], Microphone.init )
                    (List.range 0 299)
                    |> Tuple.first
                    |> loudest
                    |> Expect.greaterThan 0.2
            )
        , Test.test "silence stays quiet"
            (\_ ->
                heardAfter 100 { sampleRate = 48000, samples = piece 48000 0.005 }
                    |> loudest
                    |> Expect.lessThan 0.03
            )
        ]
