module Evergreen.V70.ElmDoom.Audio.Sound exposing (..)

{-| Sound (s\_sound.c): which of the channels a sound goes on and which sound it
pushes off, how loud it is and where it is in the stereo picture from where it is
and where the listener is, keeping moving sounds up to date, and which music each
level has. It gives back `ElmDoom.Audio.Command`s for the host to play, with the C
source's channel numbers.

Volumes are set with the menu's 0 to 15 and used, as DOS Doom v1.9 did, multiplied
by 8 (0 to 120 of DMX's 127; linuxdoom-1.10 commented the `* 8` out, which made its
sounds fade out short of S\_CLIPPING\_DIST and its boss-level floor of 15 loud).
A sound counts as playing for its length: a
lump of N samples at R samples a second started at tic T plays while the game's tic
count is below `T + ceiling (N * 35 / R)` (the C oracle's I\_SoundIsPlaying).


# Starting

@docs Model, Settings, defaults, init


# Sounds

@docs startLevel, play, startSound, startSoundDrawn, updateSounds


# Music

@docs changeMusic, startMusic, stopMusic, levelMusic, pauseSound, resumeSound


# Volume

@docs setSfxVolume, setMusicVolume, sfxVolume, musicVolume


# The WAD's sounds

@docs soundTics, lumpName

-}

import Array exposing (Array)
import Bitwise
import Bytes
import Bytes.Decode as D
import Evergreen.V70.ElmDoom.Angle as Angle
import Evergreen.V70.ElmDoom.Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Fixed as Fixed exposing (Fixed)
import Evergreen.V70.ElmDoom.Info.Sfx as Sfx exposing (Sfx)
import Evergreen.V70.ElmDoom.Level as Level
import Evergreen.V70.ElmDoom.Play.Env exposing (Env, Params)
import Evergreen.V70.ElmDoom.Random as Random exposing (Rng)
import Evergreen.V70.ElmDoom.Sound as Sound exposing (Origin(..), Spot)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V70.ElmDoom.World as World exposing (World)


{-| The channels and what is on them, the volumes, the music playing, and each
sound's lump and length.
-}
type Model
    = Model
        { channels : Array (Maybe Channel)
        , sfxVolume : Int
        , musicVolume : Int
        , music : Maybe String
        , musicPaused : Bool
        , lumps : Array SfxLump
        , hasIntroA : Bool
        }


{-| channel\_t: the sound on a channel, where it comes from, and the tic it ends.
-}
type alias Channel =
    { sfx : Sfx
    , origin : Origin
    , ends : Int
    }


type alias SfxLump =
    { lump : String
    , tics : Int
    }



-- WHERE THINGS ARE
-- STARTING AND STOPPING
-- VOLUME AND STEREO
-- MUSIC
-- VOLUME
