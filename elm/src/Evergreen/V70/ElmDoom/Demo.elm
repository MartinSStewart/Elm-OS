module Evergreen.V70.ElmDoom.Demo exposing (..)

{-| Demos (g\_game.c's G\_DoPlayDemo and G\_ReadDemoTiccmd): a recording of a game's
settings and of every player's ticcmd, tic by tic.

A demo is a 13-byte header (version, skill, episode, map, deathmatch, respawnparm,
fastparm, nomonsters, consoleplayer, then playeringame for the four players), then
four bytes per player in the game per tic: forwardmove and sidemove (signed),
angleturn's high byte, buttons. A byte of 0x80 where a tic would start ends it.

    Demo.fromBytes bytes
        |> Result.map (\demo -> (Demo.header demo).map)

@docs Demo, Header, fromBytes, header, readTiccmd, marker

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode as Decode exposing (Decoder)
import Evergreen.V70.ElmDoom.Defs as Defs exposing (Skill)
import Evergreen.V70.ElmDoom.Ticcmd exposing (Ticcmd)


{-| A demo being played: its header, its tic data and where playback is in it.
-}
type Demo
    = Demo
        { header : Header
        , data : Array Int
        , pos : Int
        }


{-| The settings the demo was recorded with. `skill` is clamped to Nightmare, as
G\_InitNew does with a bigger number.
-}
type alias Header =
    { version : Int
    , skill : Skill
    , episode : Int
    , map : Int
    , deathmatch : Int
    , respawnparm : Bool
    , fastparm : Bool
    , nomonsters : Bool
    , consoleplayer : Int
    , playeringame : Array Bool
    }
