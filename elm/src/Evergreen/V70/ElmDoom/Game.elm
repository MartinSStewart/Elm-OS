module Evergreen.V70.ElmDoom.Game exposing (..)

{-| The game (g\_game.c): starting games and demos, loading levels, running one tic at
a time (G\_Ticker), and moving between levels, the intermission and the finale.

A game is driven one tic at a time with every player's input for that tic, the
`netcmds` of the C source (players who aren't at this computer send empty ones; a
demo replaces them with its own):

    Game.new wad data (Game.newGame Defs.Medium 1 1)
        |> Game.tick (Array.repeat 4 Ticcmd.empty)
        |> Tuple.first
        |> Game.playing

Not translated here: saving and loading games (`ElmDoom.Save` does them; a save request in a ticcmd is ignored), the menus, the
status bar, automap and chat tickers (they don't change the game), the demo loop and
title pages (with `singledemo`, a demo that ends leaves the game on `DemoScreen`, as
`-playdemo` quits; without it, `Tic.demoEnded` tells the demo loop to move on).
The intermission and the finale run here (`ElmDoom.Intermission`, `ElmDoom.Finale`); their
sounds go into `Tic.sounds` with no origin, and the finale's F\_Responder is
`ElmDoom.Finale.responder`.

@docs Game, GameState, GameAction, Tic
@docs new, newGame, playDemo, tick, initNew
@docs withoutWad, restore
@docs playing, consolePlayer, gametic, playerNames

-}

import Array exposing (Array)
import Bitwise
import Evergreen.V70.ElmDoom.Data as Data exposing (Data)
import Evergreen.V70.ElmDoom.Defs as Defs exposing (GameMode(..), PlayerState(..), Skill(..))
import Evergreen.V70.ElmDoom.Demo as Demo exposing (Demo)
import Evergreen.V70.ElmDoom.Finale as Finale
import Evergreen.V70.ElmDoom.Intermission as Intermission exposing (Intermission, WbStart)
import Evergreen.V70.ElmDoom.Level as Level
import Evergreen.V70.ElmDoom.Play.Env as Env exposing (Env, Params)
import Evergreen.V70.ElmDoom.Play.Setup as Setup exposing (BodyQue)
import Evergreen.V70.ElmDoom.Random as Random
import Evergreen.V70.ElmDoom.Sound as Sound
import Evergreen.V70.ElmDoom.Ticcmd as Ticcmd exposing (Ticcmd)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V70.ElmDoom.World as World exposing (Exit(..), World)


{-| g\_game.c's globals.

  - `params`: the settings the play code sees (skill, episode, map, deathmatch...).
    `params.fast` is whether G\_InitNew has sped the monsters up.
  - `respawnparm`, `fastparm`: -respawn and -fast (or a demo's).
  - `world`: the players and, while a level is loaded, everything in it. It outlives
    levels, as the C source's globals do; `world.gametic` is the game's tic count.
  - `env`: the level being played, once one has been loaded.
  - `wminfo`: what the last level's intermission shows and where it goes next.
  - `error`: why a level couldn't be loaded, if one couldn't.
  - `menuactive`: the menu is up (the game shell keeps it; P\_Ticker stands still).
  - `turbodetected`: who ran too fast since their last "is turbo!" turn (DOS v1.9).
  - `skytexture`: the sky G\_InitNew chose (the texture number the renderer draws).

-}
type alias Game =
    { wad : Wad
    , data : Data
    , params : Params
    , respawnparm : Bool
    , fastparm : Bool
    , demoplayback : Bool
    , singledemo : Bool
    , menuactive : Bool
    , turbodetected : Array Bool
    , skytexture : Int
    , netdemo : Bool
    , state : GameState
    , action : GameAction
    , world : World
    , env : Maybe Env
    , levelstarttic : Int
    , paused : Bool
    , secretexit : Bool
    , wminfo : WbStart
    , bodyque : BodyQue
    , demo : Maybe Demo
    , wiStatics : Intermission.Statics
    , error : Maybe String
    }


{-| gamestate\_t. `DemoScreen` is where the game is before anything starts and after a
demo ends.
-}
type GameState
    = Level
    | Intermission Intermission
    | Finale Finale.Model
    | DemoScreen


{-| gameaction\_t: something to do at the start of the next tic.
-}
type GameAction
    = NoAction
    | LoadLevel
    | NewGame Skill Int Int
    | PlayDemo Demo
    | Completed
    | Victory
    | WorldDone



-- G_TICKER
-- STARTING GAMES AND LEVELS
-- ENDING LEVELS
