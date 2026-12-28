module Evergreen.V70.ElmDoom.Menu exposing (..)

{-| The menus (m\_menu.c): the main menu and everything under it, the messages that
ask "are you sure?", typing a saved game's name, and the function keys (F1 help to
F11 gamma, - and = for the screen size).

The menu doesn't change the game itself: `responder` hands back the `Effect`s for the
game shell to carry out (start a game, load or save one, play a sound, change the
view size), in the order the C source does them.

@docs Menu, Settings, defaultSettings, init, settings, setSettings, active, inHelpScreens, quickSaveSlot
@docs Context, Effect, Response, responder, startControlPanel, ticker, drawer
@docs quitMessages, doom2QuitMessages

-}

import Array exposing (Array)
import Evergreen.V70.ElmDoom.Config as Config
import Evergreen.V70.ElmDoom.Defs as Defs exposing (GameMode(..), Skill(..))
import Evergreen.V70.ElmDoom.Event as Event exposing (Event(..))
import Evergreen.V70.ElmDoom.Gfx as Gfx exposing (Gfx)
import Evergreen.V70.ElmDoom.Info.Sfx exposing (Sfx(..))
import Evergreen.V70.ElmDoom.Video exposing (Framebuffer)


{-| The settings the menu changes: `ElmDoom.Config.Settings`.
-}
type alias Settings =
    Config.Settings


{-| m\_misc.c's defaults: `ElmDoom.Config.defaultSettings`.
-}
defaultSettings : Settings
defaultSettings =
    Config.defaultSettings


type MenuId
    = MainDef
    | EpiDef
    | NewDef
    | OptionsDef
    | ReadDef1
    | ReadDef2
    | SoundDef
    | LoadDef
    | SaveDef



-- THE MODEL


type MessageRoutine
    = QuickSaveResponse
    | QuickLoadResponse
    | VerifyNightmare
    | EndGameResponse
    | QuitResponse


type alias Message =
    { text : String
    , routine : Maybe MessageRoutine
    , needsInput : Bool
    }


{-| m\_menu.c's state: whether the menu is up and which one, where the skull is and
how it blinks, the message on the screen, the saved games' names and the one being
typed, the quicksave slot, the settings, and the mouse's position for moving the
skull.
-}
type Menu
    = Menu Model


type alias Model =
    { gameMode : GameMode
    , active : Bool
    , current : MenuId
    , itemOn : Int
    , lastOn : Array Int
    , skullAnimCounter : Int
    , whichSkull : Int
    , message : Maybe Message
    , messageLastMenuActive : Bool
    , saveStringEnter : Bool
    , saveSlot : Int
    , saveCharIndex : Int
    , saveOldString : String
    , savegamestrings : Array String
    , loadStatus : Array Bool
    , quickSaveSlot : Int
    , epi : Int
    , inhelpscreens : Bool
    , settings : Settings
    , mousewait : Int
    , mousey : Int
    , lasty : Int
    , mousex : Int
    , lastx : Int
    }



-- RESPONDING
-- TICKING
-- DRAWING
