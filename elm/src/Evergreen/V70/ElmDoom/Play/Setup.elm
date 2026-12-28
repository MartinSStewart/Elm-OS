module Evergreen.V70.ElmDoom.Play.Setup exposing (..)

{-| Starting a level (p\_setup.c's P\_SetupLevel) and putting players at their starts
(g\_game.c's G\_CheckSpot and G\_DeathMatchSpawnPlayer, which P\_SetupLevel and
G\_DoReborn both use).

    Setup.setupLevel wad data params bodyque world
        |> Result.map (\( env, newWorld, _ ) -> StateHash.line newWorld)

@docs setupLevel, mapName, newWorld, restoreEnv
@docs BodyQue, emptyBodyQue, checkSpot, deathMatchSpawnPlayer, playerStart

-}

import Array exposing (Array)
import Dict
import Evergreen.V70.ElmDoom.Angle as Angle
import Evergreen.V70.ElmDoom.Data exposing (Data)
import Evergreen.V70.ElmDoom.Defs as Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Fixed as Fixed
import Evergreen.V70.ElmDoom.Info.MobjType as MobjType
import Evergreen.V70.ElmDoom.Info.Sfx as Sfx
import Evergreen.V70.ElmDoom.Level as Level exposing (MapThing)
import Evergreen.V70.ElmDoom.Mobj exposing (ThinkerId)
import Evergreen.V70.ElmDoom.Play.Env exposing (Env, Params)
import Evergreen.V70.ElmDoom.Player as Player exposing (Player)
import Evergreen.V70.ElmDoom.Random as Random
import Evergreen.V70.ElmDoom.Sound as Sound
import Evergreen.V70.ElmDoom.Thinker as Thinker
import Evergreen.V70.ElmDoom.Wad exposing (Wad)
import Evergreen.V70.ElmDoom.World as World exposing (World)


{-| g\_game.c's `bodyque`: the last 32 bodies players left behind when they respawned in
a net game; the oldest is removed to make room. `slot` counts bodies queued since the
level started.
-}
type alias BodyQue =
    { bodies : Array (Maybe ThinkerId)
    , slot : Int
    }


{-| An empty queue.
-}
emptyBodyQue : BodyQue
emptyBodyQue =
    { bodies = Array.repeat bodyQueSize Nothing, slot = 0 }


bodyQueSize : Int
bodyQueSize =
    32
