module StreamedTest exposing (suite)

import AudioFile exposing (AudioFile)
import AudioStream
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import ClipMp4
import Coord
import Duration
import Effect exposing (Effect)
import Expect
import LargeData
import Sprite
import Streamed exposing (Streamed)
import Test exposing (Test)
import VideoFile exposing (VideoFile)
import VideoStream


suite : Test
suite =
    Test.describe "Streamed"
        [ Test.test "the starts of the files say how long it is, how big, and which pieces there are"
            (\_ ->
                clip ()
                    |> Result.map
                        (\streamed ->
                            ( Duration.inMilliseconds (Streamed.duration streamed)
                            , VideoFile.size (Streamed.video streamed)
                            , Streamed.needed (Duration.seconds 0) streamed
                                |> List.map (\request -> ( request.track, request.from, request.to ))
                            )
                        )
                    |> Expect.equal
                        (Ok
                            ( 1000
                            , { width = 64, height = 48 }
                            , [ ( Streamed.Sound, 845, 2696 )
                              , ( Streamed.Pictures, 903, 2100 )
                              , ( Streamed.Sound, 2697, 4396 )
                              , ( Streamed.Pictures, 2101, 2636 )
                              , ( Streamed.Sound, 4397, 4692 )
                              ]
                            )
                        )
            )
        , Test.test "with all its pieces, the pictures are those of the whole file"
            (\_ ->
                Result.map2
                    Tuple.pair
                    (Result.map (\streamed -> Streamed.video (withPieces everything streamed)) (clip ()))
                    (whole ())
                    |> Result.map (\( pieces, file ) -> ( pictures 0 pieces, pictures 0 file ))
                    |> expectSame
            )
        , Test.test "with all its pieces, the sound is that of the whole file"
            (\_ ->
                Result.map2 Tuple.pair
                    (Result.map (\streamed -> withPieces everything streamed |> Streamed.sound |> encoded) (clip ()))
                    (AudioFile.fromBytes (LargeData.set ClipMp4.bytes))
                    |> Result.map
                        (\( pieces, file ) ->
                            ( List.map (\sample -> sampleOf sample pieces) someSamples
                            , List.map (\sample -> sampleOf sample file) someSamples
                            )
                        )
                    |> expectSame
            )
        , Test.test "it is ready up to the first piece that is missing"
            (\_ ->
                let
                    readyWith : List ( Streamed.Track, Int ) -> Result String Float
                    readyWith have =
                        clip ()
                            |> Result.map
                                (\streamed ->
                                    withPieces have streamed
                                        |> Streamed.readyUntil (Duration.seconds 0)
                                        |> Duration.inMilliseconds
                                )
                in
                [ readyWith []
                , readyWith [ ( Streamed.Pictures, 0 ) ]
                , readyWith [ ( Streamed.Pictures, 0 ), ( Streamed.Sound, 0 ) ]
                , readyWith [ ( Streamed.Pictures, 0 ), ( Streamed.Pictures, 1 ), ( Streamed.Sound, 0 ) ]
                , readyWith everything
                ]
                    |> Expect.equal [ Ok 0, Ok 0, Ok 448, Ok 448, Ok 1000 ]
            )
        , Test.test "the sound of a missing piece is silent, and the pieces after it are heard"
            (\_ ->
                clip ()
                    |> Result.map
                        (\streamed ->
                            let
                                some : AudioFile
                                some =
                                    withPieces [ ( Streamed.Sound, 1 ) ] streamed |> Streamed.sound

                                all : AudioFile
                                all =
                                    withPieces everything streamed |> Streamed.sound
                            in
                            ( [ sampleOf 3000 some, sampleOf 12000 some ], [ 0, sampleOf 12000 all ] )
                        )
                    |> expectSame
            )
        , Test.test "pictures are sent as their pieces come, and none twice"
            (\_ ->
                case clip () of
                    Ok streamed ->
                        let
                            frame :
                                Float
                                -> Streamed
                                -> ( VideoStream.VideoStreams, List String )
                                -> ( VideoStream.VideoStreams, List String )
                            frame time now ( streams, sent ) =
                                let
                                    ( after, _, effects ) =
                                        VideoStream.place
                                            [ Streamed.video now ]
                                            streams
                                            [ Sprite.video
                                                (Streamed.video now)
                                                (Duration.milliseconds time)
                                                (Coord.xy 64 48)
                                            ]
                                in
                                ( after, sent ++ List.filterMap sentPictures effects )
                        in
                        ( VideoStream.noStreams, [] )
                            |> frame 0 streamed
                            |> frame 0 (withPieces [ ( Streamed.Pictures, 0 ) ] streamed)
                            |> frame 100 (withPieces [ ( Streamed.Pictures, 0 ) ] streamed)
                            |> frame 200 (withPieces [ ( Streamed.Pictures, 0 ), ( Streamed.Pictures, 1 ) ] streamed)
                            |> frame 300 (withPieces [ ( Streamed.Pictures, 0 ), ( Streamed.Pictures, 1 ) ] streamed)
                            |> Tuple.second
                            |> Expect.equal [ "afresh:", "0 400 200 100 300", "500 900 700 600 800" ]

                    Err error ->
                        Expect.fail error
            )
        , Test.test "after a jump, decoding starts in the piece that plays then"
            (\_ ->
                clip ()
                    |> Result.map
                        (\streamed ->
                            let
                                file : VideoFile
                                file =
                                    withPieces everything streamed |> Streamed.video
                            in
                            pictures (VideoFile.startingAt (Duration.milliseconds 850) file) file
                                |> List.map (\picture -> round (Duration.inMilliseconds picture.time))
                        )
                    |> Expect.equal (Ok [ 500, 900, 700, 600, 800 ])
            )
        , Test.test "a whole file isn't one in pieces"
            (\_ ->
                Streamed.fromStarts { video = LargeData.set ClipMp4.bytes, sound = LargeData.set ClipMp4.bytes }
                    |> Result.map Streamed.duration
                    |> Expect.err
            )
        ]


expectSame : Result String ( a, a ) -> Expect.Expectation
expectSame result =
    case result of
        Ok ( a, b ) ->
            Expect.equal b a

        Err error ->
            Expect.fail error


{-| Made in each test, as VideoFileTest's is.
-}
clip : () -> Result String Streamed
clip () =
    Streamed.fromStarts
        { video = LargeData.set (part 0 902 ClipMp4.videoInPieces)
        , sound = LargeData.set (part 0 844 ClipMp4.soundInPieces)
        }


whole : () -> Result String VideoFile
whole () =
    VideoFile.fromBytes (LargeData.set ClipMp4.bytes)


everything : List ( Streamed.Track, Int )
everything =
    [ ( Streamed.Sound, 0 )
    , ( Streamed.Sound, 1 )
    , ( Streamed.Sound, 2 )
    , ( Streamed.Pictures, 0 )
    , ( Streamed.Pictures, 1 )
    ]


withPieces : List ( Streamed.Track, Int ) -> Streamed -> Streamed
withPieces have streamed =
    Streamed.needed (Duration.seconds 0) streamed
        |> List.filter (\request -> List.member ( request.track, request.piece ) have)
        |> List.foldl
            (\request ->
                Streamed.gotPiece (Duration.seconds 0)
                    request.track
                    request.piece
                    (LargeData.set
                        (part request.from
                            request.to
                            (case request.track of
                                Streamed.Pictures ->
                                    ClipMp4.videoInPieces

                                Streamed.Sound ->
                                    ClipMp4.soundInPieces
                            )
                        )
                    )
            )
            streamed


{-| From one byte to another, both included, as a server counts them.
-}
part : Int -> Int -> Bytes -> Bytes
part from to bytes =
    Bytes.Decode.decode
        (Bytes.Decode.map2 (\_ found -> found) (Bytes.Decode.bytes from) (Bytes.Decode.bytes (to - from + 1)))
        bytes
        |> Maybe.withDefault (Bytes.Encode.encode (Bytes.Encode.sequence []))


pictures : Int -> VideoFile -> List VideoFile.Picture
pictures from file =
    VideoFile.picturesUntil (Duration.seconds 5) from file |> Tuple.second


{-| As the audio process gets it.
-}
encoded : AudioFile -> AudioFile
encoded file =
    Bytes.Encode.encode (AudioFile.encode { onDisk = False } file)
        |> Bytes.Decode.decode AudioFile.decode
        |> Maybe.andThen identity
        |> Maybe.withDefault file


someSamples : List Int
someSamples =
    [ 0, 500, 1500, 7000, 7168, 7200, 8191, 8192, 12000, 14900 ]


sampleOf : Int -> AudioFile -> Float
sampleOf sample file =
    AudioStream.open file
        |> AudioStream.prepare (AudioFile.blockAt sample file).block
        |> AudioStream.sampleAt 0 sample


sentPictures : Effect -> Maybe String
sentPictures effect =
    case effect of
        Effect.VideoData data ->
            Just
                ((if data.restart then
                    "afresh:"

                  else
                    ""
                 )
                    ++ String.join
                        " "
                        (List.map
                            (\picture -> String.fromInt (round (Duration.inMilliseconds picture.time)))
                            data.pictures
                        )
                )

        _ ->
            Nothing
