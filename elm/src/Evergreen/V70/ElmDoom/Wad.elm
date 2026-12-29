module Evergreen.V70.ElmDoom.Wad exposing (..)

{-| A WAD file (w\_wad.c): a directory of named lumps.

A WAD starts with a 12-byte header ("IWAD" or "PWAD", the number of lumps and where
the directory is), and its directory has 16 bytes per lump: where the lump's data
starts, how long it is, and its name (8 characters, padded with zeroes).

`fromBytes` reads the directory and cuts every lump out in a single pass over the
file, in file order, so that no lump read goes back over the bytes.

    case Wad.fromBytes bytes of
        Ok wad ->
            Wad.lump "PLAYPAL" wad

        Err problem ->
            Nothing

@docs Wad, Kind, Lump, fromBytes, kind
@docs numLumps, lumpAt, checkNumForName, lump
@docs between, MapLumps, mapLumps
@docs patch, toBytes
@docs name8
@docs noWad

-}

import Array exposing (Array)
import Bytes exposing (Bytes, Endianness(..))
import Bytes.Decode as Decode exposing (Decoder)
import Bytes.Encode as Encode
import Dict exposing (Dict)


{-| A loaded WAD: its lumps, in directory order (a lump's number is its position).
-}
type Wad
    = Wad
        { kind : Kind
        , lumps : Array Lump
        , numsByName : Dict String Int
        }


{-| An IWAD (a whole game) or a PWAD (a patch to one).
-}
type Kind
    = Iwad
    | Pwad


{-| A lump: its name as the directory gives it and its data.
-}
type alias Lump =
    { name : String
    , bytes : Bytes
    }


{-| No lumps: Elm OS doesn't save the WAD with the game (tools/wire).
-}
noWad : Wad
noWad =
    Wad { kind = Iwad, lumps = Array.empty, numsByName = Dict.empty }



-- PATCHING
-- DECODING
