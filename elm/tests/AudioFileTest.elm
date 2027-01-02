module AudioFileTest exposing (suite)

import Audio
import AudioFile exposing (AudioFile)
import AudioMix
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import ClipMp4
import Duration
import Expect
import LargeData
import SoundOgg
import Test exposing (Test)
import Time
import ToneMp3


suite : Test
suite =
    Test.describe "AudioFile"
        [ Test.test "an MP3 file's length leaves out the silence its encoder put around it"
            (\_ ->
                tone ()
                    |> Result.map (\file -> Duration.inMilliseconds (AudioFile.duration file))
                    |> Expect.equal (Ok 1000)
            )
        , Test.test "it plays with the samples ffmpeg decodes it to"
            (\_ ->
                Result.map (\file -> play 0 8000 file |> pick [ 0, 1, 10, 1000, 4001, 7990 ]) (tone ())
                    |> expectNear [ 1502, 5829, -4914, 3, 5271, 4671 ]
            )
        , Test.test "started from the middle, it has the same samples as when it got there from the start"
            (\_ ->
                Result.map (play 500 100) (tone ())
                    |> Expect.equal
                        (Result.map (\file -> play 0 8000 file |> List.drop 4000 |> List.take 100) (tone ()))
            )
        , Test.test "after its end it is silent"
            (\_ -> Result.map (play 1000 100) (tone ()) |> Expect.equal (Ok (List.repeat 100 0)))
        , Test.test "a file cut short plays up to there"
            (\_ ->
                AudioFile.fromBytes (LargeData.set (firstBytes 800 ToneMp3.bytes))
                    |> Result.map (\file -> play 0 1010 file |> pick [ 0, 1, 10, 1000 ])
                    |> expectNear [ 1502, 5829, -4914, 3 ]
            )
        , Test.test "text isn't an MP3 file"
            (\_ ->
                AudioFile.fromBytes
                    (LargeData.set (Bytes.Encode.encode (Bytes.Encode.string (String.repeat 500 "Not a song. "))))
                    |> Result.map AudioFile.duration
                    |> Expect.err
            )
        , Test.test "an Ogg file is as long as it says, and has its names"
            (\_ ->
                AudioFile.fromBytes (LargeData.set SoundOgg.tone)
                    |> Result.map (\file -> ( Duration.inMilliseconds (AudioFile.duration file), AudioFile.tags file ))
                    |> Expect.equal (Ok ( 1000, { title = "Tone", artist = "Tester" } ))
            )
        , Test.test "an Ogg file plays with the samples ffmpeg decodes it to"
            (\_ ->
                AudioFile.fromBytes (LargeData.set SoundOgg.tone)
                    |> Result.map (\file -> play 0 8000 file |> pick [ 0, 1, 10, 1000, 4001, 7990 ])
                    |> expectNear [ 601, 3130, -2730, -17, 262, 2467 ]
            )
        , Test.test "an Ogg file with two channels and blocks of both sizes does too"
            (\_ ->
                AudioFile.fromBytes (LargeData.set SoundOgg.clicks)
                    |> Result.map
                        (\file -> playAt 44100 0 13230 file |> pick [ 0, 1, 100, 5513, 5530, 5600, 9000, 11050, 13000 ])
                    |> expectNear [ 4930, -6856, -3970, 21277, 5714, 841, 6624, -2129, 8135 ]
            )
        , Test.test "an Ogg file started from the middle has the same samples as when it got there from the start"
            (\_ ->
                let
                    clicks : Result String AudioFile
                    clicks =
                        AudioFile.fromBytes (LargeData.set SoundOgg.clicks)
                in
                Result.map (playAt 44100 200 100) clicks
                    |> Expect.equal
                        (Result.map (\file -> playAt 44100 0 13230 file |> List.drop 8820 |> List.take 100) clicks)
            )
        , Test.test "an Ogg file cut short plays up to there"
            (\_ ->
                AudioFile.fromBytes (LargeData.set (firstBytes 5000 SoundOgg.clicks))
                    |> Result.map (\file -> Duration.inMilliseconds (AudioFile.duration file) < 300)
                    |> Expect.equal (Ok True)
            )
        , Test.test "the AAC sound of an MP4 file plays with the samples ffmpeg decodes it to"
            (\_ ->
                AudioFile.fromBytes (LargeData.set ClipMp4.bytes)
                    |> Result.map (\file -> playAt 16000 0 15001 file |> pick [ 1500, 1501, 1510, 5000, 9001, 15000 ])
                    |> expectNear [ 3883, 3811, -654, 36, -725, 73 ]
            )
        ]


{-| The left channel of `count` samples at 8,000 Hz from `startMs` into the file, as the
audio process plays it: the description goes there as bytes.
-}
play : Float -> Int -> AudioFile -> List Int
play =
    playAt 8000


playAt : Int -> Float -> Int -> AudioFile -> List Int
playAt sampleRate startMs count file =
    let
        ( voices, _ ) =
            Audio.voices
                (Audio.audioWithConfig
                    { loop = Nothing, startAt = Duration.milliseconds startMs }
                    (Audio.fromFile file)
                    (Time.millisToPosix 1800000000000)
                )
    in
    case AudioMix.decodeGraph (AudioMix.encodeGraph { onDisk = False } { voices = voices, files = [ file ] }) of
        Just graph ->
            AudioMix.init
                |> AudioMix.setGraph graph []
                |> AudioMix.mix { startMs = 1800000000000, frames = count, sampleRate = sampleRate }
                |> Tuple.first
                |> Bytes.Decode.decode (Bytes.Decode.loop ( count, [] ) leftSamples)
                |> Maybe.withDefault []

        Nothing ->
            []


leftSamples : ( Int, List Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Int ) (List Int))
leftSamples ( remaining, samples ) =
    if remaining <= 0 then
        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse samples))

    else
        Bytes.Decode.map2
            (\sample _ -> Bytes.Decode.Loop ( remaining - 1, sample :: samples ))
            (Bytes.Decode.signedInt16 Bytes.LE)
            (Bytes.Decode.signedInt16 Bytes.LE)


pick : List Int -> List Int -> List Int
pick indexes samples =
    List.filterMap (\index -> List.drop index samples |> List.head) indexes


{-| Each within 1 of these, as programs round samples differently.
-}
expectNear : List Int -> Result String (List Int) -> Expect.Expectation
expectNear expected result =
    case result of
        Ok samples ->
            if
                List.length samples
                    == List.length expected
                    && List.all (\difference -> abs difference <= 1) (List.map2 (-) samples expected)
            then
                Expect.pass

            else
                Expect.equal expected samples

        Err error ->
            Expect.fail error


firstBytes : Int -> Bytes -> Bytes
firstBytes count bytes =
    Bytes.Decode.decode (Bytes.Decode.bytes count) bytes |> Maybe.withDefault bytes


{-| A function, as a snapshot in another test drops a LargeData that is kept outside a Model.
-}
tone : () -> Result String AudioFile
tone () =
    AudioFile.fromBytes (LargeData.set ToneMp3.bytes)
