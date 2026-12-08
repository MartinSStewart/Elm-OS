module Evergreen.V39.MidiViewer exposing (..)

{-| The MIDI app: what is being played on a piano keyboard plugged in by USB, live. An
Elm OS take on github.com/MartinSStewart/midi-viewer's piano roll: its notes coloured by
channel and see-through by velocity, its key lanes and the keys lighting up while they
sound, with notes coming in as they are played rather than from a file.

The keyboard lies along the bottom, so its keys are where the real keyboard's are; each
note grows up out of its key while the key is down, then rises away as time goes on.

The host (host/init/src/midi.rs) sends the keyboard's bytes as they come
(`received`), with the time it read them; `Midi.feed` puts them together into
messages. Only the last `keepFor` of notes is kept.

-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Sprite exposing (Triangle)
import Evergreen.V29.Units exposing (UiPixels)
import Evergreen.V32.Ui
import Evergreen.V39.MidiViewer.Midi as Midi exposing (Channel, MidiEvent(..), Note, Velocity)
import Evergreen.V39.MidiViewer.Types exposing (Device, UiId(..))
import Evergreen.V39.UiId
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



-- VIEW
-- THE PIANO ROLL
