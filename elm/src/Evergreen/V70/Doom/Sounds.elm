module Evergreen.V70.Doom.Sounds exposing (..)

{-| What Doom plays: it says what starts and stops (ElmDoom.Audio), and this is what is playing now.

Its sound effects are on channels (3 of them), each a sound at a volume and a place between left and right. The music
is worked out as it plays (ElmDoom.Audio.Music).

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Duration exposing (Duration)
import Evergreen.V70.Audio
import Evergreen.V70.AudioFile exposing (AudioFile)
import Evergreen.V70.ElmDoom.Audio.Music
import Evergreen.V70.ElmDoom.Wad
import LargeData
import Quantity
import Time


type alias Sounds =
    { -- By channel.
      playing : Dict Int Sound
    , song : Maybe Song
    , -- 0 to 127.
      songVolume : Int
    }


type alias Sound =
    { lump : String, effect : Effect, startAt : Time.Posix, volume : Int, separation : Int }


{-| A sound from only the left speaker, and from only the right.
-}
type alias Effect =
    { left : Evergreen.V70.Audio.Source, right : Evergreen.V70.Audio.Source }


type alias Song =
    { file : AudioFile
    , isLooping : Bool
    , -- Doom paused it.
      isPaused : Bool
    , progress : Progress
    }


{-| `from` is how long it had played, more than once through perhaps.
-}
type Progress
    = Playing { startAt : Time.Posix, from : Duration }
    | Stopped Duration


none : Sounds
none =
    { playing = Dict.empty, song = Nothing, songVolume = 0 }
