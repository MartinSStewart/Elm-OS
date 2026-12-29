module Evergreen.V70.ElmDoom.Intermission exposing (..)

{-| The intermission between levels (wi\_stuff.c's WI\_Start and WI\_Ticker; the
drawing is `ElmDoom.Intermission.Draw`): the statistics counting up, the next level's
spot on the episode map, the background animations' timing, and the button presses
that hurry it along. Its timing matters to demos, which keep recording ticcmds through
it.

`wbs` is the `wbstartstruct_t` G\_DoCompleted fills in; the counters are what the
drawer shows.

The sounds the intermission makes (the pistol while counting, the explosion when a
count is done, the shotgun cock when moving on) go into `World.sounds` with no origin,
as S\_StartSound(NULL, ...) does, for a host to play as menu sounds; the music it
starts is `music`.

@docs WbStart, WbPlayer, Intermission, Stage, Outcome, Context, Statics
@docs start, ticker, statics, initialStatics, music
@docs Anim, AnimKind, animDefs
@docs percent, fragSum

-}

import Array exposing (Array)
import Bitwise
import Evergreen.V70.ElmDoom.Defs as Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Info.Sfx as Sfx exposing (Sfx)
import Evergreen.V70.ElmDoom.Random as Random exposing (Rng)
import Evergreen.V70.ElmDoom.Sound as Sound
import Evergreen.V70.ElmDoom.Ticcmd as Ticcmd
import Evergreen.V70.ElmDoom.World as World exposing (World)


{-| wbstartstruct\_t: `epsd` and `last`/`next` are 0-based; `partime` in tics.
-}
type alias WbStart =
    { epsd : Int
    , didsecret : Bool
    , last : Int
    , next : Int
    , maxkills : Int
    , maxitems : Int
    , maxsecret : Int
    , maxfrags : Int
    , partime : Int
    , pnum : Int
    , plyr : Array WbPlayer
    }


{-| wbplayerstruct\_t.
-}
type alias WbPlayer =
    { in_ : Bool
    , skills : Int
    , sitems : Int
    , ssecret : Int
    , stime : Int
    , frags : Array Int
    }


{-| stateenum\_t.
-}
type Stage
    = StatCount
    | ShowNextLoc
    | NoState


{-| wi\_stuff.c's statics. `statState` is `sp_state`, `ng_state` or `dm_state` (which
one by the kind of game). `anims` are the background animations' `ctr` (the frame
showing, -1 for none) and `nexttic`, in the order of `animDefs`. `pointerOn` is
`snl_pointeron`: whether the "you are here" arrow shows.
-}
type alias Intermission =
    { ctx : Context
    , wbs : WbStart
    , stage : Stage
    , acceleratestage : Bool
    , cnt : Int
    , bcnt : Int
    , statState : Int
    , cntKills : Array Int
    , cntItems : Array Int
    , cntSecret : Array Int
    , cntFrags : Array Int
    , cntTime : Int
    , cntPar : Int
    , cntPause : Int
    , dofrags : Int
    , dmFrags : Array (Array Int)
    , dmTotals : Array Int
    , anims : Array AnimState
    , pointerOn : Bool
    }


type alias AnimState =
    { ctr : Int
    , nexttic : Int
    }


{-| What the intermission needs to know about the game.
-}
type alias Context =
    { gameMode : GameMode
    , deathmatch : Bool
    , netgame : Bool
    , playeringame : Array Bool
    }


{-| The two statics of wi\_stuff.c that outlive an intermission: `dofrags` (which
WI\_initNetgameStats adds to rather than resets) and `snl_pointeron` (which the first
frame of the next episode map shows before the ticker sets it).
-}
type alias Statics =
    { dofrags : Int
    , pointerOn : Bool
    }


{-| The statics when the program starts.
-}
initialStatics : Statics
initialStatics =
    { dofrags = 0, pointerOn = False }



-- BACKGROUND ANIMATIONS
-- STARTING
-- TICKING
