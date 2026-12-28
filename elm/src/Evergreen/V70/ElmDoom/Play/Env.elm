module Evergreen.V70.ElmDoom.Play.Env exposing (..)

{-| What every function of the game's play code (the C source's p\_\*.c) is given
besides the `World`: the map, the WAD's tables, the game's settings, and hooks.


# Hooks

In the C source, p\_mobj.c's P\_SetMobjState calls the monsters' and weapons' action
functions, which call p\_map.c, which calls P\_SetMobjState again; p\_map.c's moves
cross line specials, which move floors, which call p\_map.c. Elm modules can't import
each other in a circle, so the few functions that close those circles are reached
through `Hooks`, which `ElmDoom.Play.Action` fills in with the real ones:

  - `setMobjState`: P\_SetMobjState (runs the state's action).
  - `setPsprite`: P\_SetPsprite (runs the weapon state's action).
  - `crossSpecialLine`, `shootSpecialLine`: p\_spec.c's.
  - `useSpecialLine`: p\_switch.c's P\_UseSpecialLine.

Call them through the functions of the same name here.

@docs Env, Params, Hooks, HookFunctions, noHooks
@docs stateDef, mobjInfo
@docs setMobjState, setPsprite, crossSpecialLine, shootSpecialLine, useSpecialLine

-}

import Bitwise
import Evergreen.V70.ElmDoom.Data exposing (Data)
import Evergreen.V70.ElmDoom.Defs exposing (GameMode, Psp, Skill)
import Evergreen.V70.ElmDoom.Fixed as Fixed
import Evergreen.V70.ElmDoom.Info.MobjType as MobjType exposing (MobjType)
import Evergreen.V70.ElmDoom.Info.State as State exposing (State)
import Evergreen.V70.ElmDoom.Level exposing (Level, LineId)
import Evergreen.V70.ElmDoom.Mobj exposing (ThinkerId)
import Evergreen.V70.ElmDoom.World exposing (World)


{-| The context of a level being played.
-}
type alias Env =
    { level : Level
    , data : Data
    , params : Params
    , hooks : Hooks
    }


{-| The game's settings for this level (g\_game.c's globals the play code reads).

  - `fast`: monsters and their shots are faster (-fast, and Nightmare).
  - `deathmatch`: 0 for none, 1 for deathmatch, 2 for altdeath.
  - `consoleplayer`: the player whose view is shown and who hears sounds.

-}
type alias Params =
    { gameMode : GameMode
    , skill : Skill
    , episode : Int
    , map : Int
    , deathmatch : Int
    , netgame : Bool
    , respawnmonsters : Bool
    , fast : Bool
    , nomonsters : Bool
    , consoleplayer : Int
    }


{-| The functions that close the C source's circles of calls (see above).
-}
type Hooks
    = Hooks HookFunctions


{-| The hooks' functions.
-}
type alias HookFunctions =
    { setMobjState : Env -> ThinkerId -> State -> World -> ( Bool, World )
    , setPsprite : Env -> Int -> Psp -> State -> World -> World
    , crossSpecialLine : Env -> LineId -> Int -> ThinkerId -> World -> World
    , shootSpecialLine : Env -> ThinkerId -> LineId -> World -> World
    , useSpecialLine : Env -> ThinkerId -> LineId -> Int -> World -> ( Bool, World )
    }


{-| They do nothing: functions can't be saved, so Elm OS doesn't save them with the game (tools/wire).
-}
noHooks : Hooks
noHooks =
    Hooks
        { setMobjState = \_ _ _ world -> ( False, world )
        , setPsprite = \_ _ _ _ world -> world
        , crossSpecialLine = \_ _ _ _ world -> world
        , shootSpecialLine = \_ _ _ world -> world
        , useSpecialLine = \_ _ _ _ world -> ( False, world )
        }
