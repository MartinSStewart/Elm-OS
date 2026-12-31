module Evergreen.V72.MidiViewer exposing (..)

{-| The MIDI app: what is being played on a piano keyboard plugged in by USB, live. An
Elm OS take on github.com/MartinSStewart/midi-viewer's piano roll: its notes coloured by
channel and see-through by velocity, its key lanes and the keys lighting up while they
sound, with notes coming in as they are played rather than from a file.

The keyboard lies along the bottom, so its keys are where the real keyboard's are; each
note grows up out of its key while the key is down, then rises away as time goes on.

The host (host/init/src/midi.rs) sends the keyboard's bytes as they come
(`received`), with the time it read them; `Midi.feed` puts them together into
messages. Only the last `keepFor` of notes is kept.

A .mid file can be played too, to practise along with: its notes fall towards the
keys, sounding as they reach them (MidiViewer/Piano.elm) unless muted. Space goes back
to a start point and plays from there, so a hard bit can be tried again and again.
Songs come from `builtInSongs` or MIDI files opened in Syncthing.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Evergreen.V40.MidiViewer.Midi
import Evergreen.V54.MidiViewer.MidiFile
import Evergreen.V54.Units
import Evergreen.V56.Wikipedia.Api
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V70.Audio
import Evergreen.V71.Ui
import Evergreen.V72.MidiViewer.Types
import Evergreen.V72.UiId exposing (UiId)
import Json.Encode
import LargeData exposing (LargeData)
import Time


type alias Model =
    { devices : List Evergreen.V72.MidiViewer.Types.Device
    , -- Each device's messages read so far, by its id.
      parsers : List ( Int, Evergreen.V40.MidiViewer.Midi.Parser )
    , -- The keys down now.
      held : List HeldNote
    , -- The notes let go, newest first.
      played : List PlayedNote
    , -- The last message, for the line under the keyboard.
      lastEvent : Maybe Evergreen.V40.MidiViewer.Midi.MidiEvent
    , -- The last `keepBytes` bytes that came, oldest first, shown as they are under the
      -- keyboard: what a keyboard (or a USB MIDI cable) really sends.
      lastBytes : List Int
    , -- The .mid file being practised, if any.
      song : Maybe Song
    , muted : Bool
    , -- How fast the song plays, in percent (what the Tempo box says).
      tempoPercent : Int
    , -- How long Space waits before it plays, in ms (the Delay box).
      delayMs : Int
    , -- The songs to choose from, while they are shown.
      songList : Maybe SongList
    }


{-| The songs to choose from, and why the last one clicked couldn't be opened.
-}
type alias SongList =
    { problem : Maybe String }


{-| A song, and where it is: `position` (ms into it) as of `playingSince`, or where it
is paused.
-}
type alias Song =
    { name : String
    , song : Evergreen.V54.MidiViewer.MidiFile.Song
    , position : Int
    , playingSince : Maybe Time.Posix
    , -- How fast it plays, in percent, as the Tempo box says.
      tempoPercent : Int
    , -- Where Space goes back to.
      startPoint : Int
    }


type alias HeldNote =
    { device : Int
    , channel : Evergreen.V40.MidiViewer.Midi.Channel
    , note : Evergreen.V40.MidiViewer.Midi.Note
    , velocity : Evergreen.V40.MidiViewer.Midi.Velocity
    , start : Time.Posix
    }


type alias PlayedNote =
    { channel : Evergreen.V40.MidiViewer.Midi.Channel
    , note : Evergreen.V40.MidiViewer.Midi.Note
    , velocity : Evergreen.V40.MidiViewer.Midi.Velocity
    , start : Time.Posix
    , end : Time.Posix
    }


init : Model
init =
    { devices = []
    , parsers = []
    , held = []
    , played = []
    , lastEvent = Nothing
    , lastBytes = []
    , song = Nothing
    , muted = False
    , tempoPercent = 100
    , delayMs = 0
    , songList = Nothing
    }



-- SOUND
-- VIEW
-- THE PIANO ROLL
