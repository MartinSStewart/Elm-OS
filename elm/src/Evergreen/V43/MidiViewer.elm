module Evergreen.V43.MidiViewer exposing (..)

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
Files are opened from a USB stick: the host mounts sticks read-only under /media
(host/init/src/removable.rs), and the app looks through their folders.

-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Effect
import Evergreen.V29.Sprite exposing (Font(..), FontSize(..), Style(..), Triangle)
import Evergreen.V29.TextInput
import Evergreen.V29.Units exposing (UiPixels)
import Evergreen.V32.Ui
import Evergreen.V40.MidiViewer.Midi as Midi exposing (Channel, MidiEvent(..), Note, Velocity)
import Evergreen.V40.MidiViewer.MidiFile as MidiFile
import Evergreen.V43.MidiViewer.Types exposing (Device, UiId(..))
import Evergreen.V43.UiId
import Json.Encode as E
import Time


type alias Model =
    { isOpen : Bool
    , devices : List Device
    , -- Each device's messages read so far, by its id.
      parsers : List ( Int, Midi.Parser )
    , -- The keys down now.
      held : List HeldNote
    , -- The notes let go, newest first.
      played : List PlayedNote
    , -- The last message, for the line under the keyboard.
      lastEvent : Maybe MidiEvent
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
    , -- Looking for a .mid file to open.
      browser : Maybe Browser
    }


{-| A folder on a USB stick, and what is in it once listed (Nothing until then); or why
the last thing clicked couldn't be opened.
-}
type alias Browser =
    { path : String
    , entries : Maybe (List String)
    , problem : Maybe String
    }


{-| A song, and where it is: `position` (ms into it) as of `playingSince`, or where it
is paused.
-}
type alias Song =
    { name : String
    , song : MidiFile.Song
    , position : Int
    , playingSince : Maybe Time.Posix
    , -- How fast it plays, in percent, as the Tempo box says.
      tempoPercent : Int
    , -- Where Space goes back to.
      startPoint : Int
    }


type alias HeldNote =
    { device : Int
    , channel : Channel
    , note : Note
    , velocity : Velocity
    , start : Time.Posix
    }


type alias PlayedNote =
    { channel : Channel
    , note : Note
    , velocity : Velocity
    , start : Time.Posix
    , end : Time.Posix
    }



-- SOUND
-- VIEW
-- THE PIANO ROLL
