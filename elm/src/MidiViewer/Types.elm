module MidiViewer.Types exposing (Device, UiId(..))

{-| The MIDI app's element ids, and the MIDI inputs as the host names them: here rather
than in MidiViewer.elm, as UiId.elm and HostMessage.elm can't import a module that
imports them.
-}


{-| A MIDI input (a USB piano keyboard, say). `id` is new each time the host opens it
(host/protocol's MidiDevice), so notes held on one from before can be let go.
-}
type alias Device =
    { id : Int
    , name : String
    }


type UiId
    = AppFrame
    | ClearButton
    | PlayButton
    | ToStartButton
    | SetStartButton
    | BackButton
    | ForwardButton
    | MuteButton
    | OpenFileButton
    | UpButton
    | CancelButton
    | FileEntry String
    | BuiltInSong String
    | FilesViewport
    | RollArea
    | TempoInput
    | DelayInput
      -- Where the song is, along its length: the mouse moves it.
    | SeekBar
