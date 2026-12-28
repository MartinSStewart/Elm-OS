module Evergreen.V70.ElmDoom.Audio.Music exposing (..)

{-| Doom's music: notes (a MUS lump, ElmDoom.Audio.Mus, or a MIDI file, as Freedoom has) and the instruments to play them with (the
WAD's GENMIDI lump), played on the chip in ElmDoom.Audio.Opl.

What a note does to the chip is as in Chocolate Doom's i\_oplmusic.c, by Simon Howard
(GPL-2.0-or-later), which does what DOS Doom v1.9's sound library does, also where that is odd: which
notes stop when there are more than the chip has voices for, and the frequency table.

The song is worked out as it is played, a block at a time, like the other sound files (AudioFile.elm).


# Songs

@docs Info, toFile, isSong, info


# Playing

@docs sampleRate, samplesPerBlock, Decoder, startAt, next


# How loud

@docs volumeOf

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V54.MidiViewer.MidiFile
import FlatArray exposing (FlatArray)


{-| How long a song is, in samples.
-}
type alias Info =
    { samples : Int }



-- INSTRUMENTS
-- VOLUME
-- NOTES
-- PLAYING
