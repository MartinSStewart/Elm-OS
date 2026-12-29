module Evergreen.V71.ElmDoom.Shell exposing (..)

{-| The game shell (d\_main.c, with g\_game.c's G\_Responder and the parts of G\_Ticker
around the game): one pass of D\_DoomLoop at a time.

A pass (`iteration`) takes the events that arrived since the last one and does what
the original's -singletics loop does: D\_ProcessEvents (the menu first, then
G\_Responder: the spy key, the menu during demos, the heads-up, status bar and
automap responders, the pause key and the controls), G\_BuildTiccmd, D\_DoAdvanceDemo
when the demo loop moves on, M\_Ticker, G\_Ticker with the status bar, automap and
heads-up tickers and the title pages' timer, S\_UpdateSounds, and D\_Display.

D\_Display draws in the original's order onto the screen as the last frame left it
(the status bar and the border are only redrawn when needed, as in the original):
the level's automap or status bar, the intermission, the finale or the title page,
then the 3D view, the heads-up messages, the view's border, the pause sign and the
menu on top. When the game state changes (a level starts, the intermission comes),
the new screen melts in over the old one: `iteration` gives the melt's first frame
and `wiping` is True until `wipeStep` has given the others, one per frame, as
D\_Display's wipe loop does (the first step moves the melt by 2 tics, the others by
1, as the original's I\_GetTime gives them in the C oracle).

@docs Shell, Options, defaultOptions, init
@docs Output, iteration, wiping, wipeStep
@docs screen, game, menuSettings, savedGames, saveCount, setSavedGames, finished
@docs menuActive, bindings, setBindings
@docs setScreenWidth
@docs withoutWad, restore

-}

import Array
import Bitwise
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V70.ElmDoom.Audio.Sound as Sound
import Evergreen.V70.ElmDoom.Data as Data exposing (Data)
import Evergreen.V70.ElmDoom.Defs exposing (GameMode(..), PlayerState(..), Skill(..))
import Evergreen.V70.ElmDoom.Demo as Demo
import Evergreen.V70.ElmDoom.Event as Event exposing (Event(..))
import Evergreen.V70.ElmDoom.Finale as Finale
import Evergreen.V70.ElmDoom.Game as Game exposing (Game, GameAction(..), GameState(..))
import Evergreen.V70.ElmDoom.Gfx as Gfx exposing (Gfx)
import Evergreen.V70.ElmDoom.Hud.Messages as Messages
import Evergreen.V70.ElmDoom.Hud.StatusBar as StatusBar
import Evergreen.V70.ElmDoom.Info.Sfx exposing (Sfx)
import Evergreen.V70.ElmDoom.Input as Input exposing (Bindings, Controls)
import Evergreen.V70.ElmDoom.Intermission as Intermission
import Evergreen.V70.ElmDoom.Menu as Menu exposing (Menu, Settings)
import Evergreen.V70.ElmDoom.Play.Env exposing (Env)
import Evergreen.V70.ElmDoom.Random as Random exposing (Rng)
import Evergreen.V70.ElmDoom.Sound
import Evergreen.V70.ElmDoom.Ticcmd as Ticcmd exposing (Ticcmd)
import Evergreen.V70.ElmDoom.Video as Video exposing (Framebuffer)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V70.ElmDoom.Wipe as Wipe exposing (Melt)
import Evergreen.V70.ElmDoom.World as World exposing (World)
import Evergreen.V71.ElmDoom.Automap as Automap
import Evergreen.V71.ElmDoom.Render.Data as RenderData exposing (RenderData)


{-| gamestate\_t, without the state's data (for D\_Display's comparisons).
-}
type Gs
    = GsLevel
    | GsIntermission
    | GsFinale
    | GsDemoScreen


{-| The whole program's state: the game, the menu, the status bar, heads-up, automap
and sound, the controls, the demo loop, D\_Display's statics, the screen and palette,
a melt under way, and I\_GetTime's counter.
-}
type Shell
    = Shell Model


type alias Model =
    { wad : Wad
    , data : Data
    , gfx : Gfx
    , renderData : Maybe RenderData
    , game : Game
    , menu : Menu
    , sound : Sound.Model
    , statusBar : StatusBar.Model
    , messages : Messages.Model
    , automap : Automap.Model
    , controls : Controls
    , bindings : Bindings
    , sendpause : Bool
    , sendsave : Maybe ( Int, String )
    , savedescription : String
    , savegame : Maybe ( Int, String )
    , loadgame : Maybe Int
    , slots : Dict Int Bytes
    , saveCount : Int
    , usergame : Bool
    , singledemo : Bool
    , quitToTitle : Bool
    , advancedemo : Bool
    , demosequence : Int
    , pagetic : Int
    , pagename : String
    , displayplayer : Int

    -- ST_Start's plyr and HU_Start's plr: the console player when the level (or the
    -- console player's body) started; G_CheckDemoStatus setting consoleplayer back
    -- to 0 at the end of a demo leaves them on the demo's console player
    , hudPlayer : Int
    , time : Int

    -- D_Display's statics and R_SetViewSize's request
    , setsizeneeded : Bool
    , viewBlocks : Int
    , viewDetail : Int
    , viewactivestate : Bool
    , menuactivestate : Bool
    , inhelpscreensstate : Bool
    , fullscreen : Bool
    , oldgamestate : Maybe Gs
    , wipegamestate : Maybe Gs
    , borderdrawcount : Int
    , backScreen : Maybe ( Int, Maybe Framebuffer )

    -- the screen
    , screen : Framebuffer
    , palette : Int
    , stPalette : Int
    , stStopped : Bool
    , melt : Maybe Melt
    , finished : Bool

    -- what the level's frames will read, read ahead during the melt
    , precache : List RenderData.Precache
    , precacheBudget : Int
    }



-- ONE PASS OF THE LOOP
-- SOUND
-- EVENTS
-- THE DEMO LOOP
-- G_TICKER
-- D_DISPLAY
