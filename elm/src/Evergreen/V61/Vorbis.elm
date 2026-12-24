module Evergreen.V61.Vorbis exposing (..)

{-| Decodes Vorbis (the Vorbis I specification, <https://xiph.org/vorbis/doc/Vorbis_I_spec.html>), the
sound of most `.ogg` files, as it is played.

As in Mp3.elm, the file is read through a function that gives a part of it, and never has to be in memory
whole: `info` goes through its packets once, looking only at how long each one's sound is, and a `Decoder`
reads each packet when it gets to it.

A packet gives between 32 and 4096 samples, so what comes out is cut into blocks of `samplesPerBlock`. Each
overlaps the one before it, which is why `startAt` decodes one packet more than it gives the sound of.

The packets are made of what the file itself describes at its start (`Setup`): its own Huffman codes and
the numbers they stand for.

Not read: floors and residues of type 0, which only encoders from before Vorbis 1.0 made. Of files put behind
each other, the first is played.

@docs Info, Point, info, samplesPerBlock, tags
@docs Decoder, startAt, next

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import Set exposing (Set)


{-| What `info` finds out about a file, all that is needed to play it from anywhere.
-}
type alias Info =
    { sampleRate : Int
    , -- 1, or 2 also for a file with more, which are mixed together
      channels : Int
    , -- The number of the sound's stream in the file
      stream : Int
    , -- The samples to leave out at the start, and how many there are after them
      skip : Int
    , samples : Int
    , -- Places to start reading from, about a second apart, the first at the start
      points : List Point
    }


type alias Point =
    { -- Where a page starts in the file
      page : Int
    , -- How many samples there are before the end of the first packet that starts in it
      samples : Int
    }



-- THE WHOLE FILE
-- BITS
-- PARSING
-- HOW THE PACKETS ARE CODED
-- CODEBOOKS
-- FLOORS: how loud each line is, roughly
-- RESIDUES: what the lines are, before the floor makes them as loud as they should be
-- PACKETS TO WAVES
-- PLAYING
