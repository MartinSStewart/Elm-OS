module Evergreen.V71.ElmDoom.Automap exposing (..)

{-| The automap (am\_map.c): the map drawn as lines over the top 168 rows of the
screen, with the player's arrow, optional grid, marks, and the iddt cheat.


# What the caller does

These follow the C source's split of the work:

  - `responder` is AM\_Responder, called from G\_Responder in a level after the chat
    and the status bar have passed on the event. Tab starts the automap when it is
    off (AM\_Start, and the C sets `viewactive` false) and stops it when it is on
    (AM\_Stop, `viewactive` true): it does both itself. Whenever `active` changes,
    tell the status bar: AM\_Start and AM\_Stop send it AM\_MSGENTERED and
    AM\_MSGEXITED through ST\_Responder.
  - G\_DoCompleted calls `stop` when the automap is showing, and then (like
    G\_InitNew) clears `automapactive` by hand: that is `deactivate`, which doesn't
    mark the automap stopped, so the next AM\_Start calls AM\_Stop first, as in C.
  - P\_KillMobj stops the automap when the console player dies: after P\_Ticker,
    call `stopOnDeath` with the worlds before and after it.
  - `ticker` is AM\_Ticker, run in G\_Ticker after ST\_Ticker.
  - `drawer` is AM\_Drawer, run by D\_Display before the status bar when `active`.
  - The `Int` given to `start`, `ticker`, `responder` and `drawer` is
    `consoleplayer`.

The lines the player has seen carry ML\_MAPPED in `World.lines`; the renderer sets
it, the automap only reads it.

@docs Model, init, active, start, stop, stopOnDeath, deactivate, setSingleDemo
@docs ticker, responder, drawer

-}

import Array exposing (Array)
import Bitwise
import Evergreen.V70.ElmDoom.Angle as Angle exposing (Angle)
import Evergreen.V70.ElmDoom.Defs as Defs
import Evergreen.V70.ElmDoom.Event exposing (Event(..))
import Evergreen.V70.ElmDoom.Fixed as Fixed exposing (Fixed)
import Evergreen.V70.ElmDoom.Level as Level
import Evergreen.V70.ElmDoom.Mobj exposing (Mobj)
import Evergreen.V70.ElmDoom.Play.Env exposing (Env)
import Evergreen.V70.ElmDoom.Player as Player
import Evergreen.V70.ElmDoom.Video as Video exposing (Framebuffer, Patch)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V70.ElmDoom.World as World exposing (World)



-- MODEL


{-| The automap's state: am\_map.c's file-level variables (and the statics inside its
functions), named as there.
-}
type Model
    = Model State


type alias Point =
    { x : Fixed
    , y : Fixed
    }


type alias State =
    { automapactive : Bool
    , stopped : Bool
    , cheating : Int
    , grid : Bool
    , followplayer : Bool
    , bigstate : Bool
    , cheatPos : Int
    , lastLevel : Maybe ( Int, Int )
    , singledemo : Bool
    , paninc : Point
    , mtofZoommul : Fixed
    , ftomZoommul : Fixed
    , mx : Fixed
    , my : Fixed
    , mx2 : Fixed
    , my2 : Fixed
    , mw : Fixed
    , mh : Fixed
    , minX : Fixed
    , minY : Fixed
    , maxX : Fixed
    , maxY : Fixed
    , minScaleMtof : Fixed
    , maxScaleMtof : Fixed
    , oldMx : Fixed
    , oldMy : Fixed
    , oldMw : Fixed
    , oldMh : Fixed
    , oldloc : Point
    , scaleMtof : Fixed
    , scaleFtom : Fixed
    , plr : Int
    , marknums : Array (Maybe Patch)
    , markpoints : Array Point
    , markpointnum : Int
    , -- How wide the window drawn into is: f_w, or more on a wide screen (only while drawing).
      frameWidth : Int
    }



-- CONSTANTS
-- COORDINATES
-- SCALE AND WINDOW
-- RESPONDER
-- LINES
-- WHAT IS DRAWN
