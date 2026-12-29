module Evergreen.V70.ElmDoom.Finale exposing (..)

{-| The end of an episode (f\_finale.c): the story text typing itself out over a
tiled flat, then the art screens (Doom 1's last pictures, the bunny scroll and "THE
END" after episode 3), and Doom II's cast call.

Sounds have no origin (S\_StartSound(NULL, ...)): a host plays them as menu sounds.
Each draws its pitch variation from M\_Random as it starts (`StartDrawn`).
The bunny scroll's pistol shots are made by F\_BunnyScroll, which is drawing code in
the original; here the ticker makes them, on the same tics, since the original draws
once per tic.

@docs Model, Tick, Music
@docs start, ticker, responder, drawer
@docs music, finalestage, finalecount, wipeRequested

-}

import Array exposing (Array)
import Bitwise
import Evergreen.V70.ElmDoom.Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Event exposing (Event(..))
import Evergreen.V70.ElmDoom.Info.MobjType as MobjType exposing (MobjType)
import Evergreen.V70.ElmDoom.Info.Sfx as Sfx exposing (Sfx)
import Evergreen.V70.ElmDoom.Info.Sprite as Sprite
import Evergreen.V70.ElmDoom.Info.State as State exposing (State)
import Evergreen.V70.ElmDoom.Random as Random exposing (Rng)
import Evergreen.V70.ElmDoom.Sound as Sound
import Evergreen.V70.ElmDoom.Video as Video exposing (Framebuffer, Patch)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)


{-| The finale's state: f\_finale.c's statics.
-}
type Model
    = Model Internal


type alias Internal =
    { gameMode : GameMode
    , episode : Int
    , map : Int
    , text : String
    , flat : String
    , stage : Stage
    , count : Int
    , laststage : Int
    , wipe : Bool
    }


type Stage
    = Text
    | Art
    | Cast CastState


{-| The cast call: which monster (`castnum`, into `castorder`), its state and how long
is left in it, whether it is dying, how many frames it has walked or attacked, and
whether its next attack is the melee one.
-}
type alias CastState =
    { castnum : Int
    , casttics : Int
    , caststate : State
    , castdeath : Bool
    , castframes : Int
    , castonmelee : Bool
    , castattacking : Bool
    }



-- TICKING
-- THE CAST


{-| F\_StartCast: the zombieman, walking.
-}
startCast : CastState
startCast =
    let
        see =
            (MobjType.info MobjType.Possessed).seestate
    in
    { castnum = 0
    , casttics = (State.def see).tics
    , caststate = see
    , castdeath = False
    , castframes = 0
    , castonmelee = False
    , castattacking = False
    }



-- DRAWING
-- THE TEXTS (d_englsh.h)
