module Evergreen.V40.MidiViewer.Midi exposing (..)

{-| MIDI as a keyboard sends it, live: the channel messages of
github.com/MartinSStewart/midi-viewer's Midi.elm (its types, names and event text), read
from a stream of bytes rather than from a file.

A raw MIDI device (host/init/src/midi.rs) gives bytes as they come, so a message can be
split between two reads, and keyboards leave out a message's status byte when it is the
same as the last one's ("running status": a chord is one note-on status and then pairs
of note and velocity). `Parser` keeps what it needs between reads.

-}

import Bitwise


type alias Channel =
    Int


type alias Note =
    Int


type alias Velocity =
    Int


{-| A channel message, as midi-viewer's MidiEvent has them, plus a SysEx's bytes. A
note-on with velocity 0 is a note-off, as the MIDI standard says.
-}
type MidiEvent
    = NoteOn Channel Note Velocity
    | NoteOff Channel Note Velocity
    | NoteAfterTouch Channel Note Velocity
    | ControlChange Channel Int Int
    | ProgramChange Channel Int
    | ChannelAfterTouch Channel Velocity
    | PitchBend Channel Int
    | SysEx (List Int)


{-| `status` is the running status (a channel message's status byte), `data` the data
bytes of the message being read so far (newest first), `sysEx` the bytes of a SysEx
being read (newest first), and `maybeData` a byte that is either a status byte or a
broken last data byte (see `step`).
-}
type alias Parser =
    { status : Maybe Int
    , data : List Int
    , sysEx : Maybe (List Int)
    , maybeData : Maybe Int
    }
