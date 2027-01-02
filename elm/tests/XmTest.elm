module XmTest exposing (suite)

import AudioFile
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration
import Expect
import FlatArray
import LargeData
import Test exposing (Test)
import Xm


suite : Test
suite =
    Test.describe "Xm"
        [ Test.test "a song is as long as its rows, at the speed it has then"
            (\_ ->
                -- 2 rows of 6 ticks of 20 ms, then 2 of 3 ticks
                seconds [ [ note, noCell, speed 3, noCell ] ] |> Expect.equal (Ok 0.36)
            )
        , Test.test "a row plays again for a delay, and rows for a loop"
            (\_ ->
                -- Row 1 three times over, then rows 2 and 3 twice
                seconds [ [ note, effect 0x0E 0xE2, effect 0x0E 0x60, effect 0x0E 0x61 ] ]
                    |> Expect.equal (Ok (0.12 * 8))
            )
        , Test.test "a break goes to a row of the next pattern, and a jump back ends the song"
            (\_ ->
                seconds [ [ note, effect 0x0D 0x02, note ], [ note, note, note, effect 0x0B 0, note ] ]
                    |> Expect.equal (Ok (0.12 * 4))
            )
        , Test.test "a song that stops itself ends there"
            (\_ -> seconds [ [ note, effect 0x0F 0, note ] ] |> Expect.equal (Ok 0.12))
        , Test.test "middle C plays its sample at 8,363 Hz, and an octave up at twice that"
            (\_ ->
                -- The sample is a wave 32 long, which goes up through 0 once.
                List.map
                    (\key ->
                        crossings
                            (left
                                [ [ { noCell | note = key, instrument = 1 }
                                  , noCell
                                  , noCell
                                  , noCell
                                  , noCell
                                  , noCell
                                  , noCell
                                  , noCell
                                  , noCell
                                  ]
                                ]
                            )
                    )
                    [ 49, 61 ]
                    -- Whole waves in 1.08 s
                    |> Expect.equal [ 282, 564 ]
            )
        , Test.test "a note has the volume its row says, and key off ends it"
            (\_ ->
                let
                    samples =
                        left
                            [ [ { note | volume = 0x50 }, { noCell | volume = 0x30 }, { noCell | note = 97 }, noCell ] ]

                    -- Halfway through each row
                    loudest row =
                        List.drop (5760 * row + 2880) samples
                            |> List.take 960
                            |> List.map abs
                            |> List.maximum
                            |> Maybe.withDefault 0
                in
                Expect.all
                    [ \_ -> loudest 1 / loudest 0 |> Expect.within (Expect.Absolute 0.01) 0.5
                    , \_ -> loudest 2 |> Expect.within (Expect.Absolute 0) 0
                    ]
                    ()
            )
        , Test.test "started from the middle, it has the same samples as when it got there from the start"
            (\_ ->
                let
                    song =
                        LargeData.set
                            (file
                                [ [ note
                                  , effect 4 0x84
                                  , effect 1 0x03
                                  , { note | volume = 0xF4 }
                                  , effect 0x0A 0x02
                                  , effect 0x1B 0x02
                                  , effect 9 0x01
                                  , note
                                  ]
                                ]
                            )
                in
                blocks (Xm.startAt song 30) |> Expect.equal (blocks (Xm.startAt song 0) |> List.drop 30)
            )
        , Test.test "its title is in the file, and it is told apart by its start, not its name"
            (\_ ->
                AudioFile.fromBytes (LargeData.set (file [ [ note ] ]))
                    |> Result.map AudioFile.tags
                    |> Expect.equal (Ok { title = "Test song", artist = "" })
            )
        , Test.test "the audio process gets the same song"
            (\_ ->
                let
                    sent =
                        AudioFile.fromBytes (LargeData.set (file [ [ note, noCell ] ]))

                    firstBlock audioFile =
                        AudioFile.nextBlock audioFile (AudioFile.decoderAt 1 audioFile)
                            |> Maybe.map (\( samples, _ ) -> FlatArray.toList samples)

                    received =
                        Result.toMaybe sent
                            |> Maybe.andThen
                                (\audioFile ->
                                    Bytes.Decode.decode
                                        AudioFile.decode
                                        (Bytes.Encode.encode (AudioFile.encode { onDisk = False } audioFile))
                                )
                            |> Maybe.andThen identity
                in
                Expect.all
                    [ \_ -> Maybe.map AudioFile.sampleCount received |> Expect.equal (Just 11520)
                    , \_ ->
                        Maybe.andThen firstBlock received
                            |> Expect.equal (Result.toMaybe sent |> Maybe.andThen firstBlock)
                    ]
                    ()
            )
        , Test.test "a file cut short plays what there is of it, or says what is wrong"
            (\_ ->
                List.range 0 40
                    |> List.map (\i -> cut (i * Bytes.width (file [ [ note, note ] ]) // 41) (file [ [ note, note ] ]))
                    |> List.filterMap
                        (\bytes ->
                            Xm.info (LargeData.set bytes)
                                |> Result.toMaybe
                                |> Maybe.map (\_ -> blocks (Xm.startAt (LargeData.set bytes) 0) |> List.length)
                        )
                    |> List.all (\count -> count > 0)
                    |> Expect.equal True
            )
        ]


type alias Cell =
    { note : Int, instrument : Int, volume : Int, effect : Int, param : Int }


noCell : Cell
noCell =
    { note = 0, instrument = 0, volume = 0, effect = 0, param = 0 }


note : Cell
note =
    { noCell | note = 49, instrument = 1 }


effect : Int -> Int -> Cell
effect which param =
    { noCell | effect = which, param = param }


speed : Int -> Cell
speed =
    effect 0x0F


seconds : List (List Cell) -> Result String Float
seconds patterns =
    AudioFile.fromBytes (LargeData.set (file patterns))
        |> Result.map (\audioFile -> Duration.inSeconds (AudioFile.duration audioFile))


blocks : Xm.Decoder -> List (List Float)
blocks decoder =
    case Xm.next decoder of
        Just ( samples, after ) ->
            FlatArray.toList samples :: blocks after

        Nothing ->
            []


{-| The left channel of a whole song.
-}
left : List (List Cell) -> List Float
left patterns =
    let
        everySecond : List Float -> List Float
        everySecond samples =
            case samples of
                first :: _ :: rest ->
                    first :: everySecond rest

                _ ->
                    []
    in
    Xm.startAt (LargeData.set (file patterns)) 0 |> blocks |> List.concatMap everySecond


{-| How often the sound goes from below 0 to above it.
-}
crossings : List Float -> Int
crossings samples =
    List.map2 (\before after -> before < 0 && after >= 0) samples (List.drop 1 samples)
        |> List.filter identity
        |> List.length


cut : Int -> Bytes -> Bytes
cut size bytes =
    LargeData.slice 0 size (LargeData.set bytes)


{-| An XM file with one channel, 6 ticks a row and 125 beats a minute, and one instrument: a sine 32
samples long that loops.
-}
file : List (List Cell) -> Bytes
file patterns =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            [ Bytes.Encode.string "Extended Module: "
            , text 20 "Test song"
            , Bytes.Encode.unsignedInt8 0x1A
            , text 20 "FastTracker v2.00"
            , u16 0x0104
            , u32 276
            , List.map u16 [ List.length patterns, 0, 1, List.length patterns, 1, 1, 6, 125 ] |> Bytes.Encode.sequence
            , bytesOf 256 (List.indexedMap (\i _ -> i) patterns)
            , List.map pattern patterns |> Bytes.Encode.sequence
            , instrument
            ]
        )


u16 : Int -> Bytes.Encode.Encoder
u16 =
    Bytes.Encode.unsignedInt16 Bytes.LE


u32 : Int -> Bytes.Encode.Encoder
u32 =
    Bytes.Encode.unsignedInt32 Bytes.LE


{-| These bytes, filled up with zeros.
-}
bytesOf : Int -> List Int -> Bytes.Encode.Encoder
bytesOf size bytes =
    bytes ++ List.repeat (size - List.length bytes) 0 |> List.map Bytes.Encode.unsignedInt8 |> Bytes.Encode.sequence


text : Int -> String -> Bytes.Encode.Encoder
text size string =
    Bytes.Encode.string (String.padRight size ' ' string)


pattern : List Cell -> Bytes.Encode.Encoder
pattern rows =
    Bytes.Encode.sequence
        [ u32 9
        , Bytes.Encode.unsignedInt8 0
        , u16 (List.length rows)
        , List.map
            (\row ->
                if row == noCell then
                    1

                else
                    5
            )
            rows
            |> List.sum
            |> u16
        , List.map
            (\row ->
                if row == noCell then
                    Bytes.Encode.unsignedInt8 0x80

                else
                    bytesOf 5 [ row.note, row.instrument, row.volume, row.effect, row.param ]
            )
            rows
            |> Bytes.Encode.sequence
        ]


instrument : Bytes.Encode.Encoder
instrument =
    let
        wave : List Int
        wave =
            List.range 0 31 |> List.map (\i -> round (100 * sin (2 * pi * (toFloat i + 0.5) / 32)))
    in
    Bytes.Encode.sequence
        [ u32 263
        , bytesOf 23 []
        , u16 1
        , u32 40
        , bytesOf 230 []
        , -- The sample's length, and where its loop starts and how long it is
          u32 32
        , u32 0
        , u32 32
        , -- Volume, finetune, that it loops, panning, relative note
          bytesOf 28 [ 64, 0, 1, 128, 0 ]
        , List.map2 (-) wave (0 :: wave) |> List.map Bytes.Encode.signedInt8 |> Bytes.Encode.sequence
        ]
