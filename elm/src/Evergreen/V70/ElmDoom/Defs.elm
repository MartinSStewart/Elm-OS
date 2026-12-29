module Evergreen.V70.ElmDoom.Defs exposing (..)

{-| The game's enums and constants (doomdef.h, p\_local.h, d\_items.c, d\_player.h).

Enums the game indexes arrays by (weapons, ammo, powers, cards) have an `...Index`
function giving their position in the C enum, which is also their position in the
player's arrays.


# Game

@docs GameMode, Skill, skillIndex, skillFromIndex


# Weapons and ammo

@docs Weapon, weaponIndex, weaponFromIndex, allWeapons, WeaponInfo, weaponInfo
@docs Ammo, ammoIndex, allAmmo, maxAmmo, clipAmmo


# Players

@docs Power, powerIndex, Card, cardIndex
@docs PlayerState, Psp


# Constants

@docs ticrate, maxPlayers, maxHealth, viewHeight, playerRadius, maxRadius, gravity, maxMove
@docs useRange, meleeRange, missileRange, floatSpeed, baseThreshold, onFloorZ, onCeilingZ
@docs mapBlockShift, mapBlockSize, mapBtoFrac, invulnTics, invisTics, infraTics, ironTics
@docs cfNoclip, cfGodmode, cfNomomentum, ffFullbright, ffFrameMask

-}

import Evergreen.V70.ElmDoom.Fixed as Fixed exposing (Fixed)
import Evergreen.V70.ElmDoom.Info.State as State exposing (State)



-- GAME


{-| Which game the WAD is (GameMode\_t). Freedoom: Phase 1 plays as `Retail`, Phase 2 as
`Commercial`.
-}
type GameMode
    = Shareware
    | Registered
    | Commercial
    | Retail


{-| Skill level (skill\_t).
-}
type Skill
    = Baby
    | Easy
    | Medium
    | Hard
    | Nightmare



-- WEAPONS


{-| weapontype\_t. C's `wp_nochange` is `Nothing` where a `Maybe Weapon` is expected.
-}
type Weapon
    = Fist
    | Pistol
    | Shotgun
    | Chaingun
    | Missile
    | Plasma
    | Bfg
    | Chainsaw
    | SuperShotgun



-- AMMO


{-| ammotype\_t. C's `am_noammo` is `Nothing` where a `Maybe Ammo` is expected.
-}
type Ammo
    = Clip
    | Shell
    | Cell
    | Misl



-- PLAYERS


{-| playerstate\_t.
-}
type PlayerState
    = Live
    | Dead
    | Reborn


{-| psprnum\_t: the player's two weapon sprites.
-}
type Psp
    = WeaponPsp
    | FlashPsp



-- CONSTANTS


{-| MAXPLAYERS.
-}
maxPlayers : Int
maxPlayers =
    4
