module VideoFileTest exposing (suite)

import AudioFile
import Bounds
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import ClipMp4
import Color
import Coord
import Duration exposing (Duration)
import Effect exposing (Effect)
import Expect
import LargeData
import Sprite
import Test exposing (Test)
import Units
import VideoFile exposing (VideoFile)
import VideoStream


suite : Test
suite =
    Test.describe "VideoFile and VideoStream"
        [ Test.test "a file's length, size and sound"
            (\_ ->
                clip ()
                    |> Result.map
                        (\file ->
                            ( Duration.inMilliseconds (VideoFile.duration file)
                            , VideoFile.size file
                            , Maybe.map
                                (\sound -> Duration.inMilliseconds (AudioFile.duration sound))
                                (VideoFile.audio file)
                            )
                        )
                    |> Expect.equal (Ok ( 1000, { width = 64, height = 48 }, Just 1000 ))
            )
        , Test.test "its pictures come in the order they are decoded in, with the times they are shown at"
            (\_ ->
                Result.map
                    (\file ->
                        VideoFile.picturesUntil (Duration.seconds 1) 0 file |> Tuple.second |> List.map milliseconds
                    )
                    (clip ())
                    |> Expect.equal (Ok [ 0, 400, 200, 100, 300, 500, 900, 700, 600, 800 ])
            )
        , Test.test
            "every part of a picture starts with a start code, and a first picture has what the decoder needs in front"
            (\_ ->
                Result.map
                    (\file ->
                        VideoFile.picturesUntil (Duration.seconds 1) 0 file
                            |> Tuple.second
                            |> List.map (\picture -> firstUnit picture.data)
                    )
                    (clip ())
                    |> Expect.equal (Ok (List.map Just [ 7, 1, 1, 1, 1, 7, 1, 1, 1, 1 ]))
            )
        , Test.test "decoding starts at the last picture that can be decoded on its own"
            (\_ ->
                Result.map
                    (\file ->
                        List.map
                            (\ms -> VideoFile.startingAt (Duration.milliseconds ms) file)
                            [ 0, 450, 500, 850, 5000 ]
                    )
                    (clip ())
                    |> Expect.equal (Ok [ 0, 0, 5, 5, 5 ])
            )
        , Test.test "text, and a file cut off before its index, aren't videos"
            (\_ ->
                [ Bytes.Encode.encode (Bytes.Encode.string (String.repeat 500 "Not a video. "))
                , firstBytes 1000 ClipMp4.bytes
                ]
                    |> List.map
                        (\bytes ->
                            VideoFile.fromBytes (LargeData.set bytes) |> Result.toMaybe |> Maybe.map VideoFile.size
                        )
                    |> Expect.equal [ Nothing, Nothing ]
            )
        , Test.test "addresses of videos"
            (\_ ->
                List.map
                    VideoFile.isVideoAddress
                    [ "https://a.example/b.MP4?c=d"
                    , "https://a.example/b.mp4#t=5"
                    , "https://a.example/mp4"
                    , "https://a.example/?b=c.mp4"
                    ]
                    |> Expect.equal [ True, True, False, False ]
            )
        , Test.test "a video that comes on the screen is sent from its start, and then goes on"
            (\_ ->
                withClip
                    (\file ->
                        let
                            ( first, _, firstEffects ) =
                                VideoStream.place [ file ] VideoStream.noStreams [ showing 0 file ]

                            ( second, _, secondEffects ) =
                                VideoStream.place [ file ] first [ showing 100 file ]

                            ( _, _, gone ) =
                                VideoStream.place [ file ] second [ [] ]
                        in
                        Expect.equal
                            [ [ "video 0 afresh: 0 400 200 100 300 500 900 700 600 800", "show 0 at 0" ]
                            , [ "show 0 at 100" ]
                            , [ "show" ]
                            ]
                            (List.map (List.map describe) [ firstEffects, secondEffects, gone ])
                    )
            )
        , Test.test "after a jump it is sent afresh from the picture to start at"
            (\_ ->
                withClip
                    (\file ->
                        let
                            ( first, _, _ ) =
                                VideoStream.place [ file ] VideoStream.noStreams [ showing 900 file ]

                            ( _, _, effects ) =
                                VideoStream.place [ file ] first [ showing 100 file ]
                        in
                        Expect.equal
                            [ "video 0 afresh: 0 400 200 100 300 500 900 700 600 800", "show 0 at 100" ]
                            (List.map describe effects)
                    )
            )
        , Test.test "the same moment of a video twice is one video, two moments are two"
            (\_ ->
                withClip
                    (\file ->
                        let
                            ( _, scenes, effects ) =
                                VideoStream.place
                                    [ file ]
                                    VideoStream.noStreams
                                    [ showing 0 file ++ showing 0 file, showing 700 file ]
                        in
                        Expect.equal
                            ( [ "show 0 at 0 1 at 700" ], [ 4, 2 ], [] )
                            ( List.map describe effects |> List.filter (String.startsWith "show")
                            , List.map List.length scenes
                            , List.concat scenes |> List.filterMap Sprite.videoIn
                            )
                    )
            )
        , Test.test "a video that isn't there any more isn't drawn, and the rest is"
            (\_ ->
                withClip
                    (\file ->
                        let
                            ( _, scenes, effects ) =
                                VideoStream.place
                                    []
                                    VideoStream.noStreams
                                    [ showing 0 file
                                        ++ Sprite.rectangle
                                            Color.black
                                            (Bounds.fromTopLeftAndSize (Coord.xy 0 0) (Coord.xy 9 9))
                                            (Coord.xy 0 0)
                                            (Coord.xy 5 5)
                                    ]
                        in
                        Expect.equal ( [], [ 2 ] ) ( List.map describe effects, List.map List.length scenes )
                    )
            )
        ]


{-| Made in each test: one kept at the top would lose its bytes to the snapshots of other tests.
-}
clip : () -> Result String VideoFile
clip () =
    VideoFile.fromBytes (LargeData.set ClipMp4.bytes)


withClip : (VideoFile -> Expect.Expectation) -> Expect.Expectation
withClip check =
    case clip () of
        Ok file ->
            check file

        Err error ->
            Expect.fail error


showing : Float -> VideoFile -> List (Sprite.Triangle Units.UiPixels)
showing ms file =
    Sprite.video file (Duration.milliseconds ms) (Coord.xy 64 48)


milliseconds : { a | time : Duration } -> Int
milliseconds { time } =
    round (Duration.inMilliseconds time)


describe : Effect -> String
describe effect =
    case effect of
        Effect.ShowVideos videos ->
            String.join
                " "
                ("show"
                    :: List.map
                        (\shown -> String.fromInt shown.video ++ " at " ++ String.fromInt (milliseconds shown))
                        videos
                )

        Effect.VideoData { video, restart, pictures } ->
            "video "
                ++ String.fromInt video
                ++ (if restart then
                        " afresh: "

                    else
                        ": "
                   )
                ++ String.join " " (List.map (\picture -> String.fromInt (milliseconds picture)) pictures)

        _ ->
            "something else"


{-| The kind of what comes after the start code: 7 is a sequence parameter set, 1 a part of a picture, 5 one of
a picture that can be decoded on its own.
-}
firstUnit : Bytes -> Maybe Int
firstUnit bytes =
    Bytes.Decode.decode
        (Bytes.Decode.map2
            (\start kind ->
                if start == 1 then
                    modBy 32 kind

                else
                    -1
            )
            (Bytes.Decode.unsignedInt32 Bytes.BE)
            Bytes.Decode.unsignedInt8
        )
        bytes


firstBytes : Int -> Bytes -> Bytes
firstBytes count bytes =
    Bytes.Decode.decode (Bytes.Decode.bytes count) bytes |> Maybe.withDefault bytes
