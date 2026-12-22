module MidiFileTest exposing (suite)

import App
import Audio
import Bytes exposing (Bytes)
import Bytes.Encode
import Effect exposing (Effect)
import Expect
import Keyboard
import LargeData
import MidiViewer
import MidiViewer.MidiFile
import MidiViewer.Songs
import MidiViewer.Types
import Test exposing (Test)
import TestEvent
import Time


{-| A MIDI file: the header (format, division) and each track's bytes, which should end
with the end-of-track event.
-}
file : Int -> Int -> List (List Int) -> Bytes
file format division tracks =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            (Bytes.Encode.string "MThd"
                :: Bytes.Encode.unsignedInt32 Bytes.BE 6
                :: Bytes.Encode.unsignedInt16 Bytes.BE format
                :: Bytes.Encode.unsignedInt16 Bytes.BE (List.length tracks)
                :: Bytes.Encode.unsignedInt16 Bytes.BE division
                :: List.concatMap
                    (\track ->
                        [ Bytes.Encode.string "MTrk"
                        , Bytes.Encode.unsignedInt32 Bytes.BE (List.length track)
                        , Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 track)
                        ]
                    )
                    tracks
            )
        )


endOfTrack : List Int
endOfTrack =
    [ 0, 0xFF, 0x2F, 0 ]


{-| (note, start ms, end ms) of each note.
-}
times : Bytes -> Result String (List ( Int, Int, Int ))
times data =
    MidiViewer.MidiFile.fromBytes data |> Result.map (\song -> List.map (\n -> ( n.note, n.startMs, n.endMs )) song.notes)


{-| A song of four notes, a second apart, each half a second long (C4 D4 E4 F4).
-}
fourNotes : Bytes
fourNotes =
    file 0
        96
        [ 0
            :: List.concatMap (\note -> [ 0x90, note, 100, 96, 0x80, note, 0, 96 ]) [ 60, 62, 64, 65 ]
            |> (\track -> List.take (List.length track - 1) track ++ endOfTrack)
        ]


loaded : MidiViewer.Model
loaded =
    case MidiViewer.loadSong "four.mid" fourNotes MidiViewer.init of
        Ok model ->
            model

        Err _ ->
            MidiViewer.init


at : Int -> Maybe Time.Posix
at ms =
    Just (Time.millisToPosix (1796342400000 + ms))


position : Int -> MidiViewer.Model -> Maybe Int
position now model =
    model.song |> Maybe.map (\song -> song.position + (Maybe.map2 (\since t -> Time.posixToMillis t - Time.posixToMillis since) song.playingSince (at now) |> Maybe.withDefault 0))


click : Maybe Time.Posix -> MidiViewer.Types.UiId -> MidiViewer.Model -> MidiViewer.Model
click now id model =
    Tuple.first (MidiViewer.onClick (timed now) id model)


{-| Opening a file from a stick: the effects of each click, and the model after.
-}
browse : List ( MidiViewer.Types.UiId, Maybe ( String, Maybe (List String) ) ) -> ( List (List Effect), MidiViewer.Model )
browse steps =
    List.foldl
        (\( id, answer ) ( effects, model ) ->
            let
                ( clicked, new ) =
                    MidiViewer.onClick (timed (at 0)) id model
                        |> Tuple.mapSecond hostEffects

                ( answered, more ) =
                    case answer of
                        Just ( path, entries ) ->
                            MidiViewer.listed path entries clicked

                        Nothing ->
                            ( clicked, [] )
            in
            ( effects ++ [ new ++ more ], answered )
        )
        ( [], MidiViewer.init )
        steps


{-| How many notes would sound, at time `now`.
-}
sounds : Int -> MidiViewer.Model -> Int
sounds now model =
    MidiViewer.audio (at now) model |> Audio.voices |> Tuple.first |> List.length


suite : Test
suite =
    Test.describe "MidiFile"
        [ Test.test "four notes, read"
            (\_ ->
                fourNotes
                    |> times
                    |> Expect.equal (Ok [ ( 60, 0, 500 ), ( 62, 1000, 1500 ), ( 64, 2000, 2500 ), ( 65, 3000, 3500 ) ])
            )
        , Test.test "playing moves on with the clock, and pausing keeps the place"
            (\_ ->
                loaded
                    |> click (at 0) MidiViewer.Types.PlayButton
                    |> click (at 1500) MidiViewer.Types.PlayButton
                    |> position 5000
                    |> Expect.equal (Just 1500)
            )
        , Test.test "Space goes back to the start point and waits, space again plays"
            (\_ ->
                loaded
                    |> click (at 0) MidiViewer.Types.ForwardButton
                    |> click (at 0) MidiViewer.Types.BackButton
                    |> click (at 0) MidiViewer.Types.PlayButton
                    |> click (at 2200) MidiViewer.Types.SetStartButton
                    |> MidiViewer.spacebar (at 3000)
                    |> MidiViewer.spacebar (at 3000)
                    |> position 3500
                    |> Expect.equal (Just 2700)
            )
        , Test.test "Space held down plays once, and past its end the song stays there"
            (\_ ->
                let
                    space repeat now model =
                        MidiViewer.onKey (timed now) { key = Keyboard.Spacebar, repeat = repeat } model |> Tuple.first

                    held =
                        loaded |> space False (at 0) |> space True (at 500) |> space True (at 530)

                    positionLater model =
                        Maybe.map (MidiViewer.positionAt (at 1000000)) model.song
                in
                Expect.equal
                    ( positionLater held, Maybe.map (MidiViewer.positionAt (at 700)) held.song )
                    ( Maybe.map (\song -> song.song.durationMs) loaded.song, Just 700 )
            )
        , Test.test "the seek bar moves the song along with the mouse until it is let go"
            (\_ ->
                let
                    duration =
                        Maybe.map (\song -> song.song.durationMs) loaded.song |> Maybe.withDefault 0

                    drag x model =
                        MidiViewer.seek (at 0) { windowWidth = 2 * App.smallWindowPadding + 100, x = App.smallWindowPadding + x } model

                    down =
                        MidiViewer.startSeeking (at 0) { windowWidth = 2 * App.smallWindowPadding + 100, x = App.smallWindowPadding + 50 } loaded
                in
                Expect.equal [ Just (duration // 2), Just duration, Just duration ]
                    [ position 0 down, position 0 (drag 300 down), position 0 (drag 300 down |> MidiViewer.stopSeeking |> drag 10) ]
            )
        , Test.test "notes sound only while playing, and not muted"
            (\_ ->
                let
                    playing =
                        click (at 0) MidiViewer.Types.PlayButton loaded
                in
                [ sounds 100 loaded, sounds 100 playing, sounds 100 (click (at 0) MidiViewer.Types.MuteButton playing) ]
                    |> Expect.equal [ 0, 4, 0 ]
            )
        , Test.test "notes from before where it starts playing don't sound"
            (\_ ->
                loaded
                    |> click (at 0) MidiViewer.Types.ForwardButton
                    |> click (at 0) MidiViewer.Types.BackButton
                    |> click (at 0) MidiViewer.Types.PlayButton
                    |> click (at 1200) MidiViewer.Types.SetStartButton
                    |> MidiViewer.spacebar (at 5000)
                    |> MidiViewer.spacebar (at 5000)
                    |> sounds 5000
                    |> Expect.equal 2
            )
        , Test.test "opening a .mid file on a USB stick"
            (\_ ->
                let
                    ( effects, model ) =
                        browse
                            [ ( MidiViewer.Types.OpenFileButton, Just ( "/media", Just [ "sdb1" ] ) )
                            , ( MidiViewer.Types.FileEntry "sdb1", Just ( "/media/sdb1", Just [ ".Trashes", "waltz 2.mid", "Songs", "System Volume Information", "notes.txt", "Waltz.MID" ] ) )
                            , ( MidiViewer.Types.FileEntry "Waltz.MID", Nothing )
                            ]

                    opened =
                        MidiViewer.fileRead "/media/sdb1/Waltz.MID" (Just fourNotes) model
                in
                Expect.equal
                    ( effects, model.browser |> Maybe.andThen .entries, Maybe.map .name opened.song )
                    ( [ [ Effect.MountRemovable ], [ Effect.ListDir "/media/sdb1" ], [ Effect.ReadFile "/media/sdb1/Waltz.MID" ] ]
                    , Just [ "Songs", "waltz 2.mid", "Waltz.MID" ]
                    , Just "Waltz.MID"
                    )
            )
        , Test.test "every built-in song reads"
            (\_ ->
                MidiViewer.Songs.builtIn
                    |> List.map (\song -> ( song.name, MidiViewer.MidiFile.fromBytes (LargeData.get song.file) |> Result.map (\read -> List.length read.notes > 100) ))
                    |> Expect.equal (List.map (\song -> ( song.name, Ok True )) MidiViewer.Songs.builtIn)
            )
        , Test.test "a file that isn't a folder, clicked, goes back up and says so"
            (\_ ->
                browse
                    [ ( MidiViewer.Types.OpenFileButton, Just ( "/media", Just [ "sdb1" ] ) )
                    , ( MidiViewer.Types.FileEntry "sdb1", Just ( "/media/sdb1", Nothing ) )
                    ]
                    |> Tuple.mapSecond (\model -> Maybe.map (\b -> ( b.path, b.problem )) model.browser)
                    |> Expect.equal
                        ( [ [ Effect.MountRemovable ], [ Effect.ListDir "/media/sdb1", Effect.ListDir "/media" ] ]
                        , Just ( "/media", Just "sdb1 isn't a .mid file or a folder." )
                        )
            )
        , Test.test
            "a note a beat long at the default 120 bpm"
            (\_ ->
                file 0 96 [ [ 0, 0x90, 60, 100, 96, 0x80, 60, 0 ] ++ endOfTrack ]
                    |> times
                    |> Expect.equal (Ok [ ( 60, 0, 500 ) ])
            )
        , Test.test "running status and velocity 0 note-offs"
            (\_ ->
                file 0 96 [ [ 0, 0x90, 60, 100, 0, 64, 90, 48, 60, 0, 48, 64, 0 ] ++ endOfTrack ]
                    |> times
                    |> Expect.equal (Ok [ ( 60, 0, 250 ), ( 64, 0, 500 ) ])
            )
        , Test.test "a tempo change part way through"
            (\_ ->
                -- 96 ticks at 120 bpm (500 ms), then 60 bpm: 96 more ticks is 1000 ms.
                file 0 96 [ [ 0, 0x90, 60, 100, 96, 0xFF, 0x51, 3, 0x0F, 0x42, 0x40, 96, 0x80, 60, 0 ] ++ endOfTrack ]
                    |> times
                    |> Expect.equal (Ok [ ( 60, 0, 1500 ) ])
            )
        , Test.test "format 1: tempo in the first track applies to the others"
            (\_ ->
                file 1
                    480
                    [ [ 0, 0xFF, 0x51, 3, 0x0F, 0x42, 0x40 ] ++ endOfTrack
                    , [ 0x83, 0x60, 0x91, 67, 80, 0x83, 0x60, 0x81, 67, 0 ] ++ endOfTrack
                    ]
                    |> times
                    |> Expect.equal (Ok [ ( 67, 1000, 2000 ) ])
            )
        , Test.test "SysEx and other meta events cancel nothing that follows a full status"
            (\_ ->
                file 0 96 [ [ 0, 0xF0, 2, 0x7E, 0xF7, 0, 0xFF, 0x03, 2, 65, 66, 0, 0xB0, 7, 100, 0, 0x90, 62, 70, 96, 0x80, 62, 0 ] ++ endOfTrack ]
                    |> times
                    |> Expect.equal (Ok [ ( 62, 0, 500 ) ])
            )
        , Test.test "a note still held at the end of the track ends there"
            (\_ ->
                file 0 96 [ [ 0, 0x90, 60, 100, 0x81, 0x40, 0xFF, 0x2F, 0 ] ]
                    |> times
                    |> Expect.equal (Ok [ ( 60, 0, 1000 ) ])
            )
        , Test.test "SMPTE division: 25 frames a second, 40 ticks a frame"
            (\_ ->
                file 0 (0xE7 * 256 + 40) [ [ 0, 0x90, 60, 100, 0x87, 0x68, 0x80, 60, 0 ] ++ endOfTrack ]
                    |> times
                    |> Expect.equal (Ok [ ( 60, 0, 1000 ) ])
            )
        , Test.test "not a MIDI file"
            (\_ ->
                Bytes.Encode.encode (Bytes.Encode.string "hello there, this is text")
                    |> MidiViewer.MidiFile.fromBytes
                    |> Result.map .durationMs
                    |> Expect.equal (Err "This isn't a MIDI file (it doesn't start with MThd).")
            )
        ]


timed : Maybe Time.Posix -> App.Event
timed now =
    let
        event =
            TestEvent.event
    in
    { event | time = now }


{-| The host effects a MidiViewer event asks for.
-}
hostEffects : MidiViewer.OutMsg -> List Effect
hostEffects outMsg =
    case outMsg of
        MidiViewer.Host effects ->
            effects

        MidiViewer.NoOutMsg ->
            []

        MidiViewer.LeaveBox ->
            []
