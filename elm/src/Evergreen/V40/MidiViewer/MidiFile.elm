module Evergreen.V40.MidiViewer.MidiFile exposing (..)

{-| Standard MIDI files (.mid), read into the notes they play, each with its start and
end in milliseconds: what the MIDI app plays and draws.

The reading follows github.com/MartinSStewart/midi-viewer's Midi.elm (its header and
track decoders, running status kept from the last channel status byte, SysEx and meta
events cancelling it, the end-of-track event rather than the chunk length ending a
track), keeping only what playing needs: the notes, and the tempo changes that turn
ticks into time.

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode as Decode exposing (Decoder, Step(..))
import Evergreen.V40.MidiViewer.Midi exposing (Channel, Note, Velocity)


type alias Song =
    { -- In the order they start.
      notes : List SongNote
    , -- When the last note ends.
      durationMs : Int
    }


type alias SongNote =
    { channel : Channel
    , note : Note
    , velocity : Velocity
    , startMs : Int
    , endMs : Int
    }



-- READING
-- TIMING
