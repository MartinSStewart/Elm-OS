module EchoCancellerTest exposing (suite)

{-| The echo canceller with made-up sound: noise in bursts (as speech comes) that reaches the microphone twice, the second
time later and quieter.
-}

import Bytes
import Bytes.Encode
import Expect
import FlatArray exposing (FlatArray)
import Fourier
import Microphone
import MicrophoneCleaner
import Test exposing (Test)


{-| What the speakers play at sample `i`, a new number every third of them, so mostly below 8 kHz.
-}
played : Int -> Float
played i =
    if i < 0 || modBy 24000 i > 15000 then
        0

    else
        let
            random : Int -> Float
            random n =
                let
                    x : Float
                    x =
                        sin (toFloat n * 12.9898) * 43758.5453
                in
                x - toFloat (floor x) - 0.5

            part : Float
            part =
                toFloat (modBy 3 i) / 3
        in
        0.4 * (random (i // 3) * (1 - part) + random (i // 3 + 1) * part)


echo : Int -> Float
echo i =
    0.4 * played (i - 400) + 0.15 * played (i - 2100)


{-| Someone speaking here: two tones that swell and fade.
-}
voice : Int -> Float
voice i =
    0.1
        * sin (toFloat i * 2 * pi * 300 / 48000)
        * (1 + sin (toFloat i * 2 * pi * 3 / 48000))
        + 0.03
        * sin (toFloat i * 2 * pi * 2000 / 48000)


samples : (Int -> Float) -> Int -> Int -> List Float
samples sound from count =
    List.map sound (List.range from (from + count - 1))


int16 : Float -> Bytes.Encode.Encoder
int16 sample =
    Bytes.Encode.signedInt16 Bytes.LE (round (32767 * sample))


{-| Wall-clock times are big, and have few digits left after the point.
-}
now : Float
now =
    1798214400000


type alias Situation =
    { -- What the microphone hears at each sample of the speakers
      heard : Int -> Float
    , isPlaying : Bool
    , -- How many samples the microphone takes in the time of 48000 of the speakers'
      microphoneRate : Float
    , -- How far off the host's times can be
      offMs : Float
    }


{-| What comes out, 20 ms at a time.
-}
cleanedPieces : Int -> Situation -> List (List Float)
cleanedPieces count situation =
    let
        off : Int -> Float
        off i =
            situation.offMs * toFloat (modBy 11 (i * 7)) / 10

        speakerPiece : Int -> MicrophoneCleaner.Played
        speakerPiece i =
            { sampleRate = 48000
            , startMs = now + toFloat (10 * i) + off i
            , samples =
                samples played (480 * i) 480
                    |> List.concatMap (\sample -> [ int16 sample, int16 sample ])
                    |> Bytes.Encode.sequence
                    |> Bytes.Encode.encode
            }

        perSample : Float
        perSample =
            48000 / situation.microphoneRate

        -- Between two samples of the speakers
        heardAt : Float -> Float
        heardAt place =
            let
                whole : Int
                whole =
                    floor place

                part : Float
                part =
                    place - toFloat whole
            in
            situation.heard whole * (1 - part) + situation.heard (whole + 1) * part

        microphonePiece : Int -> MicrophoneCleaner.Heard
        microphonePiece i =
            { sampleRate = 48000
            , startMs = now + toFloat (960 * i) * perSample / 48 + off (i + 5)
            , samples =
                samples (\sample -> heardAt (toFloat sample * perSample)) (960 * i) 960
                    |> List.map int16
                    |> Bytes.Encode.sequence
                    |> Bytes.Encode.encode
            , played =
                if situation.isPlaying then
                    -- The sound card gets them a little before they are heard.
                    if i == 0 then
                        List.map speakerPiece (List.range 0 3)

                    else
                        List.map speakerPiece [ 2 * i + 2, 2 * i + 3 ]

                else
                    []
            }
    in
    List.foldl
        (\i ( done, cleaner ) ->
            MicrophoneCleaner.clean (microphonePiece i) cleaner
                |> Tuple.mapFirst (\out -> Microphone.decodeSamples out :: done)
        )
        ( [], MicrophoneCleaner.init )
        (List.range 0 (count - 1))
        |> Tuple.first
        |> List.reverse


{-| In decibels, of the pieces after the first `skip`.
-}
loudness : Int -> List (List Float) -> Float
loudness skip pieces =
    let
        all : List Float
        all =
            List.drop skip pieces |> List.concat
    in
    10 * logBase 10 (List.sum (List.map (\x -> x * x) all) / toFloat (max 1 (List.length all)) + 1.0e-12)


original : (Int -> Float) -> Int -> List (List Float)
original sound count =
    List.map (\i -> samples sound (960 * i - 480) 960) (List.range 0 (count - 1))


suite : Test
suite =
    Test.describe "Echo canceller"
        [ Test.test "the Fourier transform is that, and can be turned back"
            (\() ->
                let
                    sound : FlatArray Float
                    sound =
                        FlatArray.initialize 960 (\i -> played i + 0.1)

                    spectrum : Fourier.Spectrum
                    spectrum =
                        Fourier.toSpectrum Fourier.size480 sound

                    slowly : Int -> (Float -> Float) -> Float
                    slowly k turn =
                        FlatArray.toIndexedList sound
                            |> List.map (\( i, x ) -> x * turn (-2 * pi * toFloat (modBy 960 (i * k)) / 960))
                            |> List.sum

                    wrongBy : Float
                    wrongBy =
                        List.concatMap
                            (\k ->
                                [ abs ((FlatArray.get (2 * k) spectrum |> Maybe.withDefault 1000) - slowly k cos)
                                , abs ((FlatArray.get (2 * k + 1) spectrum |> Maybe.withDefault 1000) - slowly k sin)
                                ]
                            )
                            [ 0, 1, 2, 7, 100, 239, 240, 241, 479, 480 ]
                            |> List.maximum
                            |> Maybe.withDefault 1000

                    long : FlatArray Float
                    long =
                        FlatArray.initialize 1920 played

                    changedBy : Float
                    changedBy =
                        List.map2
                            (\a b -> abs (a - b))
                            (FlatArray.toList long)
                            (Fourier.toSpectrum Fourier.size960 long
                                |> Fourier.fromSpectrum Fourier.size960
                                |> FlatArray.toList
                            )
                            |> List.maximum
                            |> Maybe.withDefault 1000
                in
                ( wrongBy < 1.0e-9, changedBy < 1.0e-12 ) |> Expect.equal ( True, True )
            )
        , Test.test "with nothing playing, what is heard stays as it is, 10 ms later"
            (\() ->
                List.map2 (List.map2 (\a b -> abs (a - b)))
                    (cleanedPieces 20 { heard = voice, isPlaying = False, microphoneRate = 48000, offMs = 0 }
                        |> List.drop 1
                    )
                    (original voice 20 |> List.drop 1)
                    |> List.concat
                    |> List.maximum
                    |> Maybe.withDefault 1000
                    |> Expect.lessThan 0.001
            )
        , Test.test "the echo goes away within a second"
            (\() ->
                loudness 50 (original echo 100)
                    - loudness
                        50
                        (cleanedPieces 100 { heard = echo, isPlaying = True, microphoneRate = 48000, offMs = 0 })
                    |> Expect.greaterThan 30
            )
        , Test.test "and also when the microphone's clock runs fast, and the times are a little off"
            (\() ->
                loudness 75 (original echo 125)
                    - loudness
                        75
                        (cleanedPieces 125 { heard = echo, isPlaying = True, microphoneRate = 48005, offMs = 0.3 })
                    |> Expect.greaterThan 20
            )
        , Test.test "someone speaking here is still heard while the echo goes away"
            (\() ->
                let
                    -- How much of the voice there is in it, and how loud the rest is
                    parts : { voice : Float, rest : Float }
                    parts =
                        let
                            pairs : List ( Float, Float )
                            pairs =
                                List.map2 Tuple.pair
                                    (cleanedPieces
                                        100
                                        { heard = \i -> echo i + voice i
                                        , isPlaying = True
                                        , microphoneRate = 48000
                                        , offMs = 0
                                        }
                                        |> List.drop 50
                                        |> List.concat
                                    )
                                    (original voice 100 |> List.drop 50 |> List.concat)

                            share : Float
                            share =
                                List.sum (List.map (\( out, spoken ) -> out * spoken) pairs)
                                    / List.sum (List.map (\( _, spoken ) -> spoken * spoken) pairs)
                        in
                        { voice = share
                        , rest = loudness 0 [ List.map (\( out, spoken ) -> out - share * spoken) pairs ]
                        }
                in
                Expect.all
                    [ \found -> Expect.greaterThan 0.7 found.voice
                    , \{ rest } -> loudness 50 (original echo 100) - rest |> Expect.greaterThan 10
                    ]
                    parts
            )
        ]
