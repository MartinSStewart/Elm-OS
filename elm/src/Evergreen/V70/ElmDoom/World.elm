module Evergreen.V70.ElmDoom.World exposing (..)

{-| Everything about a level that changes while it is played: the thinkers and things,
sector heights and lights, line specials, switch textures, the players, the random
number index, and the C source's file-level variables, so that the game is one value
that one tic turns into the next.

Static map data is in `ElmDoom.Level`; `sectors`, `lines` and `sides` here are indexed
the same way as there.


# The world

@docs World, SectorState, LineState, SideState, Button, ButtonWhere, ItemRespawn, Exit
@docs BlockmapHeader
@docs Scratch, Divline, emptyScratch, maxButtons, itemQueSize


# Things

@docs mobj, setMobj, updateMobj, mobjSector


# Sectors, lines and sides

@docs sector, updateSector, lineState, updateLine, sideState, updateSide


# Players

@docs player, updatePlayer, playerMobj


# Thinkers

@docs addThinker, thinker, setThinker, removeThinker


# Randomness, sound and the rest

@docs pRandom, startSound, stopSound, buttonOrigin
@docs nextValidcount, setScratch

-}

import Array exposing (Array)
import Dict exposing (Dict)
import Evergreen.V70.ElmDoom.Fixed exposing (Fixed)
import Evergreen.V70.ElmDoom.Info.Sfx exposing (Sfx)
import Evergreen.V70.ElmDoom.Level as Level exposing (Level, LineId, MapThing, SectorId, SideId)
import Evergreen.V70.ElmDoom.Mobj exposing (Mobj, ThinkerId)
import Evergreen.V70.ElmDoom.Player exposing (Player)
import Evergreen.V70.ElmDoom.Random as Random exposing (Rng)
import Evergreen.V70.ElmDoom.Sound as Sound
import Evergreen.V70.ElmDoom.Thinker exposing (Thinker(..))


{-| The changing state of a level.

  - `thinkers`: every thinker, by id; P\_RunThinkers runs them in id order, which is
    the order the C source's thinker list has them in.
  - `mobjs`: every thing's data, by id. A removed thing's thinker becomes `Removed`
    and is later dropped from `thinkers`, but its data stays here until the level
    ends, so a stale `target` still reads what C's freed memory would.
  - `blocklinks`: for each blockmap cell, the things in it, most recently linked
    first (P\_SetThingPosition pushes on the front, as C's `blocklinks` does).
  - `sectorThings`: each sector's thing list, likewise.
  - `activePlats`, `activeCeilings`: C's `activeplats[]` and `activeceilings[]`.
  - `exit`: set when something ends the level (G\_ExitLevel, G\_SecretExitLevel).
  - `sounds`: sounds asked for this tic, newest first.
  - `validcount`: C's global `validcount`.
  - `scratch`: the file-level variables p\_map.c, p\_maputl.c and p\_sight.c pass
    results through.
  - `bmap`: p\_setup.c's `bmaporgx`, `bmaporgy`, `bmapwidth`, `bmapheight`, as loaded
    from the map's blockmap, unless an intercepts overrun (MapUtil.pathTraverse) has
    since written over them as the DOS executable's does.
  - `gametic`: g\_game.c's `gametic`, the number of tics the game has run since it
    started (a new level doesn't reset it). A\_Tracer reads it. Whoever runs the tic
    loop keeps it: it is the number of the tic being run, going up by one after each
    tic, as TryRunTics does after G\_Ticker.

-}
type alias World =
    { leveltime : Int
    , rng : Rng
    , validcount : Int
    , thinkers : Dict ThinkerId Thinker
    , mobjs : Dict ThinkerId Mobj
    , nextThinkerId : Int
    , sectors : Array SectorState
    , lines : Array LineState
    , sides : Array SideState
    , blocklinks : Array (List ThinkerId)
    , sectorThings : Array (List ThinkerId)
    , players : Array Player
    , playeringame : Array Bool
    , playerStarts : Array (Maybe MapThing)
    , deathmatchStarts : List MapThing
    , activePlats : Array (Maybe ThinkerId)
    , activeCeilings : Array (Maybe ThinkerId)
    , buttons : Array (Maybe Button)
    , itemRespawn : ItemRespawn
    , brainTargets : Array ThinkerId
    , brainTargetOn : Int
    , brainEasy : Bool
    , lineSpecialList : List LineId
    , totalkills : Int
    , totalitems : Int
    , totalsecret : Int
    , exit : Maybe Exit
    , sounds : List Sound.Event
    , scratch : Scratch
    , bmap : BlockmapHeader
    , gametic : Int
    }


{-| The blockmap's origin and size in cells.
-}
type alias BlockmapHeader =
    { orgx : Fixed
    , orgy : Fixed
    , width : Int
    , height : Int
    }


{-| The parts of sector\_t that change. `floorpic`/`ceilingpic` are flat numbers;
`soundtarget` the thing that last made a noise monsters in the sector heard;
`specialdata` the thinker moving its floor or ceiling, if one is.
-}
type alias SectorState =
    { floorheight : Fixed
    , ceilingheight : Fixed
    , floorpic : Int
    , ceilingpic : Int
    , lightlevel : Int
    , special : Int
    , tag : Int
    , soundtraversed : Int
    , soundtarget : Maybe ThinkerId
    , validcount : Int
    , specialdata : Maybe ThinkerId
    }


{-| The parts of line\_t that change: `flags` (ML\_MAPPED gets set), `special`
(cleared once a one-time special has run), `validcount`.
-}
type alias LineState =
    { flags : Int
    , special : Int
    , validcount : Int
    }


{-| The parts of side\_t that change: offsets (scrolling walls) and texture numbers
(switches).
-}
type alias SideState =
    { textureoffset : Fixed
    , rowoffset : Fixed
    , toptexture : Int
    , bottomtexture : Int
    , midtexture : Int
    }


{-| button\_t: a switch waiting to flip back. `soundorg` is the sector whose middle
its click comes from.
-}
type alias Button =
    { line : LineId
    , where_ : ButtonWhere
    , btexture : Int
    , btimer : Int
    , soundorg : SectorId
    }


{-| bwhere\_e: which texture of the line the switch is.
-}
type ButtonWhere
    = ButtonTop
    | ButtonMiddle
    | ButtonBottom


{-| The deathmatch item respawn queue (p\_mobj.c's itemrespawnque).
-}
type alias ItemRespawn =
    { things : Array MapThing
    , times : Array Int
    , head : Int
    , tail : Int
    }


{-| How the level ended.
-}
type Exit
    = NormalExit
    | SecretExit


{-| divline\_t.
-}
type alias Divline =
    { x : Fixed
    , y : Fixed
    , dx : Fixed
    , dy : Fixed
    }


{-| The C source's file-level variables that functions leave results in for other
functions to read (named as there):

  - p\_map.c: `tmbbox`, `tmthing`, `tmflags`, `tmx`, `tmy`, `floatok`, `tmfloorz`,
    `tmceilingz`, `tmdropoffz`, `ceilingline`, `spechit` (in the order added),
    the sliding-move variables, the attack variables (`linetarget`, `shootthing`,
    `shootz`, `laDamage`, `attackrange`, `aimslope`, `aimTopslope`,
    `aimBottomslope`), `bombspot`, `bombsource`, `bombdamage`, `crushchange`,
    `nofit`, `usething`.
  - p\_maputl.c: `opentop`, `openbottom`, `openrange`, `lowfloor`, `trace`,
    `earlyout`, `ptflags`.
  - p\_sight.c: `sightzstart`, `sightTopslope`, `sightBottomslope`, `strace`, `t2x`,
    `t2y`.
  - p\_enemy.c: `soundtarget`, `vileobj`, `viletryx`, `viletryy`, `corpsehit`
    (listed last).
  - p\_pspr.c: `swingx`, `swingy`, `bulletslope`.
  - p\_user.c: `onground`.

-}
type alias Scratch =
    { tmbbox : Level.Box
    , tmthing : Maybe ThinkerId
    , tmflags : Int
    , tmx : Fixed
    , tmy : Fixed
    , floatok : Bool
    , tmfloorz : Fixed
    , tmceilingz : Fixed
    , tmdropoffz : Fixed
    , ceilingline : Maybe LineId
    , spechit : List LineId
    , bestslidefrac : Fixed
    , secondslidefrac : Fixed
    , bestslideline : Maybe LineId
    , secondslideline : Maybe LineId
    , slidemo : Maybe ThinkerId
    , tmxmove : Fixed
    , tmymove : Fixed
    , linetarget : Maybe ThinkerId
    , shootthing : Maybe ThinkerId
    , shootz : Fixed
    , laDamage : Int
    , attackrange : Fixed
    , aimslope : Fixed
    , aimTopslope : Fixed
    , aimBottomslope : Fixed
    , bombspot : Maybe ThinkerId
    , bombsource : Maybe ThinkerId
    , bombdamage : Int
    , crushchange : Bool
    , nofit : Bool
    , usething : Maybe ThinkerId
    , opentop : Fixed
    , openbottom : Fixed
    , openrange : Fixed
    , lowfloor : Fixed
    , trace : Divline
    , earlyout : Bool
    , ptflags : Int
    , sightzstart : Fixed
    , sightTopslope : Fixed
    , sightBottomslope : Fixed
    , strace : Divline
    , t2x : Fixed
    , t2y : Fixed
    , soundtarget : Maybe ThinkerId
    , vileobj : Maybe ThinkerId
    , viletryx : Fixed
    , viletryy : Fixed
    , swingx : Fixed
    , swingy : Fixed
    , bulletslope : Fixed
    , onground : Bool
    , corpsehit : Maybe ThinkerId
    }


{-| All zero, as C's statics start.
-}
emptyScratch : Scratch
emptyScratch =
    let
        noLine =
            { x = 0, y = 0, dx = 0, dy = 0 }
    in
    { tmbbox = { top = 0, bottom = 0, left = 0, right = 0 }
    , tmthing = Nothing
    , tmflags = 0
    , tmx = 0
    , tmy = 0
    , floatok = False
    , tmfloorz = 0
    , tmceilingz = 0
    , tmdropoffz = 0
    , ceilingline = Nothing
    , spechit = []
    , bestslidefrac = 0
    , secondslidefrac = 0
    , bestslideline = Nothing
    , secondslideline = Nothing
    , slidemo = Nothing
    , tmxmove = 0
    , tmymove = 0
    , linetarget = Nothing
    , shootthing = Nothing
    , shootz = 0
    , laDamage = 0
    , attackrange = 0
    , aimslope = 0
    , aimTopslope = 0
    , aimBottomslope = 0
    , bombspot = Nothing
    , bombsource = Nothing
    , bombdamage = 0
    , crushchange = False
    , nofit = False
    , usething = Nothing
    , opentop = 0
    , openbottom = 0
    , openrange = 0
    , lowfloor = 0
    , trace = noLine
    , earlyout = False
    , ptflags = 0
    , sightzstart = 0
    , sightTopslope = 0
    , sightBottomslope = 0
    , strace = noLine
    , t2x = 0
    , t2y = 0
    , soundtarget = Nothing
    , vileobj = Nothing
    , viletryx = 0
    , viletryy = 0
    , swingx = 0
    , swingy = 0
    , bulletslope = 0
    , onground = False
    , corpsehit = Nothing
    }



-- THINGS
-- SECTORS, LINES, SIDES
-- PLAYERS
-- THINKERS
-- RANDOMNESS, SOUND
