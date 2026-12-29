module Evergreen.V70.ElmDoom.Hud.StatusBar exposing (..)

{-| The status bar (st\_stuff.c, st\_lib.c) and the cheats it handles (m\_cheat.c):
ammo, health, arms, the face, armour, keys, and in deathmatch frags.

The original draws the bar incrementally: ST\_Drawer copies the whole bar onto the
screen only on a refresh (just after ST\_Start, after the automap opens, after a wipe or
a change of screen size), and otherwise redraws the numbers every frame and the icons
(the face, the keys, the arms numbers) only when they change, erasing the old icon
with the bar's background picture first. `drawer` does the same on the screen it is
given, so it must be given the previous frame's screen (C's `screens[0]` persists),
and the pixels come out the same as the original's, stale ones included: a key icon
lost without a refresh (a reborn in co-op) stays on the bar, and an arms number that
changes is erased with STBAR's pixels rather than STARMS's.

The background picture (C's `screens[4]`) is STBAR, with the player's face
background in a netgame. Before its first refresh C's buffer holds whatever
`Z_Malloc` gave; here it is that picture from the start (nothing draws from it
before a refresh in the game).

@docs Model, init, initFor, start, ticker, automapEntered
@docs Request, Responded, responder
@docs DrawFlags, drawer, palette

-}

import Array exposing (Array)
import Bitwise
import Evergreen.V70.ElmDoom.Angle as Angle
import Evergreen.V70.ElmDoom.Defs as Defs exposing (Ammo(..), GameMode(..), Skill(..), Weapon(..))
import Evergreen.V70.ElmDoom.Event exposing (Event(..))
import Evergreen.V70.ElmDoom.Play.Env exposing (Env)
import Evergreen.V70.ElmDoom.Player as Player exposing (Player)
import Evergreen.V70.ElmDoom.Random as Random
import Evergreen.V70.ElmDoom.Video as Video exposing (Framebuffer, Patch)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V70.ElmDoom.World as World exposing (World)


{-| The status bar's state: its pictures, the face's animation, what the icons last
showed, and the cheat sequences typed so far.
-}
type Model
    = Model State


type alias State =
    { graphics : Graphics
    , background : Framebuffer
    , firsttime : Bool
    , face : Face
    , oldhealth : Int
    , keyboxes : Array Int
    , randomnumber : Int
    , notdeathmatch : Bool
    , fragscount : Int
    , ready : ReadyAmmo
    , oldArms : Array Int
    , oldFace : Int
    , oldKeys : Array Int
    , oldArmsbg : Bool
    , cheats : Cheats
    }


{-| The face widget's state. `priority` and `lastattackdown` are statics of
ST\_updateFaceWidget that nothing resets, so they carry over from level to level.
-}
type alias Face =
    { priority : Int
    , index : Int
    , count : Int
    , lastattackdown : Int
    , oldweaponsowned : Array Bool
    }


{-| What the ready-weapon number (`w_ready.num`) points at. ST\_createWidgets points it
at `ammo[weaponinfo[readyweapon].ammo]`, which for a weapon without ammo is one past
the end of `ammo`: `maxammo[0]`. ST\_updateWidgets points it at the "n/a" number 1994
instead.
-}
type ReadyAmmo
    = AmmoOf Ammo
    | MaxClips
    | NotApplicable


type alias Graphics =
    { tallnum : Array (Maybe Patch)
    , shortnum : Array (Maybe Patch)
    , tallpercent : Maybe Patch
    , keys : Array (Maybe Patch)
    , armsbg : Maybe Patch
    , grayArms : Array (Maybe Patch)
    , faceback : Maybe Patch
    , sbar : Maybe Patch
    , faces : Array (Maybe Patch)
    , minus : Maybe Patch
    }



-- LAYOUT (st_stuff.c's constants)
-- ST_Init
-- ST_Start
-- ST_Ticker
-- ST_doPaletteStuff
-- ST_Drawer
-- CHEATS (m_cheat.c)


{-| A cheat sequence (cheatseq\_t): its scrambled bytes (parameter slots are 0 until
typed into, and hold what was typed until cht\_GetParam reads them), and how far
along it the player has typed.
-}
type alias Cheat =
    { sequence : Array Int
    , p : Int
    }


type alias Cheats =
    { mus : Cheat
    , god : Cheat
    , ammo : Cheat
    , ammonokey : Cheat
    , noclip : Cheat
    , commercialNoclip : Cheat
    , powerup : Array Cheat
    , choppers : Cheat
    , clev : Cheat
    , mypos : Cheat
    }


cheat : List Int -> Cheat
cheat bytes =
    { sequence = Array.fromList bytes, p = 0 }


initialCheats : Cheats
initialCheats =
    let
        behold last =
            cheat ([ 0xB2, 0x26, 0x62, 0xA6, 0x32, 0xF6, 0x36, 0x26 ] ++ last ++ [ 0xFF ])
    in
    { mus = cheat [ 0xB2, 0x26, 0xB6, 0xAE, 0xEA, 1, 0, 0, 0xFF ]
    , god = cheat [ 0xB2, 0x26, 0x26, 0xAA, 0x26, 0xFF ]
    , ammo = cheat [ 0xB2, 0x26, 0xF2, 0x66, 0xA2, 0xFF ]
    , ammonokey = cheat [ 0xB2, 0x26, 0x66, 0xA2, 0xFF ]
    , noclip = cheat [ 0xB2, 0x26, 0xEA, 0x2A, 0xB2, 0xEA, 0x2A, 0xF6, 0x2A, 0x26, 0xFF ]
    , commercialNoclip = cheat [ 0xB2, 0x26, 0xE2, 0x36, 0xB2, 0x2A, 0xFF ]
    , powerup =
        Array.fromList
            [ behold [ 0x6E ]
            , behold [ 0xEA ]
            , behold [ 0xB2 ]
            , behold [ 0x6A ]
            , behold [ 0xA2 ]
            , behold [ 0x36 ]
            , behold []
            ]
    , choppers = cheat [ 0xB2, 0x26, 0xE2, 0x32, 0xF6, 0x2A, 0x2A, 0xA6, 0x6A, 0xEA, 0xFF ]
    , clev = cheat [ 0xB2, 0x26, 0xE2, 0x36, 0xA6, 0x6E, 1, 0, 0, 0xFF ]
    , mypos = cheat [ 0xB2, 0x26, 0xB6, 0xBA, 0x2A, 0xF6, 0xEA, 0xFF ]
    }



-- ST_Responder
