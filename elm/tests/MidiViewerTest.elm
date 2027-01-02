module MidiViewerTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Encode
import Expect
import MidiViewer
import MidiViewer.Midi
import MidiViewer.Types
import Syncthing.Types
import Test exposing (Test)
import TestEvent
import Time


{-| Feeds each list of bytes in turn, as separate reads, and gives every event.
-}
parse : List (List Int) -> List MidiViewer.Midi.MidiEvent
parse reads =
    List.foldl
        (\chunk ( parser, events ) ->
            let
                ( next, new ) =
                    MidiViewer.Midi.feed chunk parser
            in
            ( next, events ++ new )
        )
        ( MidiViewer.Midi.initParser, [] )
        reads
        |> Tuple.second


bytes : List Int -> Bytes
bytes list =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 list))


at : Int -> Time.Posix
at ms =
    Time.millisToPosix (1796342400000 + ms)


{-| Messages from device 7, each at its time.
-}
play : List ( Int, List Int ) -> MidiViewer.Model
play messages =
    List.foldl
        (\( ms, data ) model -> MidiViewer.received 7 (at ms) (bytes data) model)
        (MidiViewer.devicesChanged [ { id = 7, name = "MC70" } ] MidiViewer.init)
        messages


suite : Test
suite =
    Test.describe "MidiViewer"
        [ Test.test "MuseScore search keeps a title in a single query parameter"
            (\_ ->
                MidiViewer.searchUrl "  A & B#é  "
                    |> Expect.equal "https://musescore.com/sheetmusic?text=A%20%26%20B%23%C3%A9"
            )
        , Test.test "synced MIDI files are recognized, except hidden files or lookalikes"
            (\_ ->
                List.map Syncthing.Types.kindOf [ "Music/one.MID", "two.midi", ".hidden.mid", "file.mid.exe" ]
                    |> Expect.equal [ Just Syncthing.Types.Midi, Just Syncthing.Types.Midi, Nothing, Nothing ]
            )
        , Test.test "a note on and off"
            (\_ ->
                parse [ [ 0x90, 60, 100, 0x80, 60, 64 ] ]
                    |> Expect.equal [ MidiViewer.Midi.NoteOn 0 60 100, MidiViewer.Midi.NoteOff 0 60 64 ]
            )
        , Test.test "running status: a chord with one status byte"
            (\_ ->
                parse [ [ 0x91, 60, 100, 64, 90, 67, 80 ] ]
                    |> Expect.equal
                        [ MidiViewer.Midi.NoteOn 1 60 100
                        , MidiViewer.Midi.NoteOn 1 64 90
                        , MidiViewer.Midi.NoteOn 1 67 80
                        ]
            )
        , Test.test "velocity 0 is a note off"
            (\_ ->
                parse [ [ 0x90, 60, 100, 60, 0 ] ]
                    |> Expect.equal [ MidiViewer.Midi.NoteOn 0 60 100, MidiViewer.Midi.NoteOff 0 60 0 ]
            )
        , Test.test "a message split between reads"
            (\_ ->
                parse [ [ 0x90 ], [ 60 ], [ 100, 62 ], [ 50 ] ]
                    |> Expect.equal [ MidiViewer.Midi.NoteOn 0 60 100, MidiViewer.Midi.NoteOn 0 62 50 ]
            )
        , Test.test "real-time bytes in the middle of a message"
            (\_ -> parse [ [ 0x90, 0xF8, 60, 0xFE, 100 ] ] |> Expect.equal [ MidiViewer.Midi.NoteOn 0 60 100 ])
        , Test.test "one data byte messages, and pitch bend"
            (\_ ->
                parse [ [ 0xC0, 5, 0xD2, 70, 0xE0, 0, 64, 0xB0, 64, 127 ] ]
                    |> Expect.equal
                        [ MidiViewer.Midi.ProgramChange 0 5
                        , MidiViewer.Midi.ChannelAfterTouch 2 70
                        , MidiViewer.Midi.PitchBend 0 0
                        , MidiViewer.Midi.ControlChange 0 64 127
                        ]
            )
        , Test.test "SysEx, after which running status is gone"
            (\_ ->
                parse [ [ 0x90, 60, 100, 0xF0, 0x43, 0x10, 0xF7, 62, 100 ] ]
                    |> Expect.equal [ MidiViewer.Midi.NoteOn 0 60 100, MidiViewer.Midi.SysEx [ 0x43, 0x10 ] ]
            )
        , Test.test "data bytes before any status are skipped"
            (\_ -> parse [ [ 60, 100, 0x90, 61, 90 ] ] |> Expect.equal [ MidiViewer.Midi.NoteOn 0 61 90 ])
        , Test.test
            "a release whose velocity byte has its top bit set (a cheap USB MIDI cable's), as Martin's MC70 sent it"
            (\_ ->
                parse [ [ 0x90, 0x40, 0x3F ], [ 0x90, 0x40, 0x00 ], [ 0x90, 0x40, 0x37 ], [ 0x90, 0x40, 0x80 ] ]
                    |> Expect.equal
                        [ MidiViewer.Midi.NoteOn 0 64 63
                        , MidiViewer.Midi.NoteOff 0 64 0
                        , MidiViewer.Midi.NoteOn 0 64 55
                        , MidiViewer.Midi.NoteOff 0 64 0
                        ]
            )
        , Test.test "the same, with more in the same read"
            (\_ ->
                parse [ [ 0x90, 0x40, 0x37, 0x90, 0x40, 0x80, 0x90, 0x41, 0x20 ] ]
                    |> Expect.equal
                        [ MidiViewer.Midi.NoteOn 0 64 55
                        , MidiViewer.Midi.NoteOff 0 64 0
                        , MidiViewer.Midi.NoteOn 0 65 32
                        ]
            )
        , Test.test "a status byte cutting a message off still starts a message"
            (\_ -> parse [ [ 0x90, 0x40, 0x80, 0x41, 0x10 ] ] |> Expect.equal [ MidiViewer.Midi.NoteOff 0 65 16 ])
        , Test.test "note names"
            (\_ -> List.map MidiViewer.Midi.noteName [ 21, 60, 61, 108 ] |> Expect.equal [ "A0", "C4", "C#4", "C8" ])
        , Test.test "a key held, then let go, is a played note"
            (\_ ->
                let
                    held =
                        play [ ( 0, [ 0x90, 60, 100 ] ) ]

                    released =
                        play [ ( 0, [ 0x90, 60, 100 ] ), ( 500, [ 0x80, 60, 0 ] ) ]
                in
                ( List.map .note held.held
                , List.map (\n -> ( n.note, Time.posixToMillis n.end - Time.posixToMillis n.start )) released.played
                )
                    |> Expect.equal ( [ 60 ], [ ( 60, 500 ) ] )
            )
        , Test.test "a key unplugged while held is let go of"
            (\_ ->
                play [ ( 0, [ 0x90, 60, 100 ] ) ]
                    |> MidiViewer.devicesChanged []
                    |> .held
                    |> Expect.equal []
            )
        , Test.test "the same keyboard opened again (a restart) lets go of its keys too"
            (\_ ->
                play [ ( 0, [ 0x90, 60, 100 ] ) ]
                    |> MidiViewer.devicesChanged [ { id = 8, name = "MC70" } ]
                    |> .held
                    |> Expect.equal []
            )
        , Test.test "the last bytes are kept as they came"
            (\_ ->
                play [ ( 0, List.range 1 20 ), ( 10, List.range 21 30 ) ]
                    |> .lastBytes
                    |> Expect.equal (List.range 7 30)
            )
        , Test.test "Clear lets go of held keys"
            (\_ ->
                play [ ( 0, [ 0x90, 60, 100 ] ) ]
                    |> MidiViewer.onClick TestEvent.event MidiViewer.Types.ClearButton
                    |> Tuple.first
                    |> .held
                    |> Expect.equal []
            )
        , Test.test "old notes are dropped"
            (\_ ->
                play [ ( 0, [ 0x90, 60, 100, 60, 0 ] ), ( 10 * 60 * 1000, [ 0x90, 62, 100, 62, 0 ] ) ]
                    |> .played
                    |> List.map .note
                    |> Expect.equal [ 62 ]
            )
        , Test.test "space pauses and resets, space again plays"
            (\_ ->
                let
                    startedAt =
                        Just (Time.millisToPosix 1000)

                    laterAt =
                        Just (Time.millisToPosix 4000)

                    playing =
                        { name = "song"
                        , song = { notes = [], durationMs = 60000 }
                        , position = 5000
                        , playingSince = startedAt
                        , tempoPercent = 100
                        , startPoint = 2000
                        }

                    start =
                        withSong playing

                    withSong song =
                        let
                            model =
                                MidiViewer.init
                        in
                        { model | song = Just song }

                    positionAndPlaying model =
                        Maybe.map (\song -> ( song.position, song.playingSince /= Nothing )) model.song
                in
                [ MidiViewer.spacebar laterAt start |> positionAndPlaying
                , MidiViewer.spacebar laterAt start |> MidiViewer.spacebar laterAt |> positionAndPlaying
                , MidiViewer.spacebar laterAt start
                    |> MidiViewer.scrolled laterAt -100
                    |> MidiViewer.spacebar laterAt
                    |> positionAndPlaying
                ]
                    |> Expect.equal [ Just ( 2000, False ), Just ( 2000, True ), Just ( 2000, False ) ]
            )
        , Test.test "tempo speeds the song up and Space waits for the delay"
            (\_ ->
                let
                    base =
                        MidiViewer.init

                    song =
                        { name = "song"
                        , song = { notes = [], durationMs = 60000 }
                        , position = 0
                        , playingSince = Nothing
                        , tempoPercent = 100
                        , startPoint = 0
                        }

                    typed =
                        MidiViewer.settingsTyped
                            (Just (at 0))
                            { tempo = "200", delay = "2.5" }
                            { base | song = Just song }

                    started =
                        MidiViewer.spacebar (Just (at 1000)) typed

                    positionAtMs ms model =
                        Maybe.map (\s -> MidiViewer.positionAt (Just (at ms)) s) model.song
                in
                [ positionAtMs 3000 started, positionAtMs 4500 started ]
                    |> Expect.equal [ Just 0, Just 2000 ]
            )
        ]
