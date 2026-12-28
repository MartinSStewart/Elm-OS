module Evergreen.V70.ElmDoom.Input exposing (..)

{-| Turning what the player holds down into a ticcmd (g\_game.c's G\_BuildTiccmd), for
the keyboard and the mouse's sideways movement.

    Input.buildTiccmd { Input.none | forward = True, run = True } Input.notTurning
    --> ( { forwardmove = 0x32, ... }, turning )

@docs Input, none, Turning, notTurning, buildTiccmd
@docs forwardMove, sideMove, angleTurn, slowTurnTics


# The whole of G\_BuildTiccmd

G\_Responder keeps which keys are down (`gamekeydown`), the mouse's buttons and last
movement; G\_BuildTiccmd makes the tic's command from them with the key bindings,
including the mouse's forward button and its double clicks for "use".

@docs Bindings, defaultBindings, Controls, noControls, respond, clear, build

-}

import Array exposing (Array)
import Bitwise
import Evergreen.V70.ElmDoom.Config as Config
import Evergreen.V70.ElmDoom.Event exposing (Event(..))
import Evergreen.V70.ElmDoom.Ticcmd as Ticcmd exposing (Ticcmd)



-- G_RESPONDER AND G_BUILDTICCMD


{-| The key and mouse button bindings: `ElmDoom.Config.Bindings`.
-}
type alias Bindings =
    Config.Bindings


{-| m\_misc.c's defaults: `ElmDoom.Config.defaultBindings`.
-}
defaultBindings : Bindings
defaultBindings =
    Config.defaultBindings


{-| g\_game.c's input state: `gamekeydown`, `mousebuttons`, the mouse movement since
the last tic, `turnheld`, and the double click counters.
-}
type alias Controls =
    { keys : Array Bool
    , mouseButtons : Array Bool
    , mousex : Int
    , mousey : Int
    , turnheld : Int
    , dclicktime : Int
    , dclickstate : Bool
    , dclicks : Int
    , dclicktime2 : Int
    , dclickstate2 : Bool
    , dclicks2 : Int
    }


{-| Nothing held, as at the start.
-}
noControls : Controls
noControls =
    { keys = Array.repeat 256 False
    , mouseButtons = Array.repeat 3 False
    , mousex = 0
    , mousey = 0
    , turnheld = 0
    , dclicktime = 0
    , dclickstate = False
    , dclicks = 0
    , dclicktime2 = 0
    , dclickstate2 = False
    , dclicks2 = 0
    }
