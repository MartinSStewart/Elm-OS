module Evergreen.V71.Doom exposing (..)

{-| The Doom app: plays Doom and games made for it with sjalq's elm-doom, a port of DOS Doom to Elm (ElmDoom).

The first page lists the games downloaded, and where to get more (Doom.Wads). The other page is the game being played,
with a page over it to change the controls.

The game can also cover the whole display (the Full screen button, or Alt+Enter), where it is as wide as the display:
more of what is at the sides shows, and nothing is stretched. In the window it has the original's shape.

Each game is kept as it was left (Doom.Machine), so it goes on from there, also after a restart.

While it is played the mouse is the game's, so its cursor is hidden and it stays where it is (`hasMouse`, for
Effect.CapturePointer), until a menu shows, the game is paused, or the window loses the focus.

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Effect
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V70.Audio
import Evergreen.V70.Doom.Controls
import Evergreen.V70.Doom.Screen
import Evergreen.V70.Doom.Sounds
import Evergreen.V70.Doom.Wads
import Evergreen.V70.ElmDoom.Config
import Evergreen.V71.Doom.Machine
import Evergreen.V71.Doom.Types
import Evergreen.V71.GameBoy
import Evergreen.V71.Ui
import Evergreen.V71.UiId exposing (UiId)
import LargeData exposing (LargeData)
import Quantity
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The address typed on the first page.
      address : String
    , -- The games downloaded, newest first.
      games : List Game
    , -- Where the one being played is from.
      playing : Maybe String
    , -- As the game's own menus have left them.
      settings : Evergreen.V70.ElmDoom.Config.Settings
    , bindings : Evergreen.V70.ElmDoom.Config.Bindings
    , controls : Controls
    , -- The game covers the whole display while it is played (`fullScreenView`), not just its window.
      fullScreen : Bool
    , -- For how much longer the way out of that is shown over the game.
      fullScreenNotice : Duration
    , download : Maybe Download
    , -- Counts the downloads, so an answer to an older one is told apart.
      requestCount : Int
    , -- How the last download went, on the first page.
      notice : Notice
    , -- Where the game is from whose Remove button was pressed once: pressing it again
      -- removes the game, and what the player saved in it.
      removing : Maybe String
    }


{-| `address` is where it is from, which also tells it apart from the others. `saves` are the player's own, by their
place in Doom's menu. `machine` is the game as it is now, or was when it was left, and `sounds` is what it plays.
-}
type alias Game =
    { name : String
    , address : String
    , wad : LargeData Bytes
    , saves : Dict Int Bytes
    , machine : Evergreen.V71.Doom.Machine.Machine
    , sounds : Evergreen.V70.Doom.Sounds.Sounds
    }


{-| The page to change them on, and the action that waits for its new key or button.
-}
type Controls
    = ControlsClosed
    | ControlsOpen (Maybe Evergreen.V71.Doom.Types.Action)


{-| `file` and `patches` are as Doom.Wads.Offer's.
-}
type alias Download =
    { number : Int, name : String, address : String, file : String, patches : Maybe String }


type Notice
    = NoNotice
    | -- Something didn't work, and why.
      Problem String
    | -- The name of a game that was downloaded.
      Downloaded String


init : Model
init =
    { address = ""
    , games = []
    , playing = Nothing
    , settings = Evergreen.V70.ElmDoom.Config.defaultSettings
    , bindings = Evergreen.V70.Doom.Controls.modern
    , controls = ControlsClosed
    , fullScreen = False
    , fullScreenNotice = Quantity.zero
    , download = Nothing
    , requestCount = 0
    , notice = NoNotice
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)
-- PLAYING
-- DOWNLOADS
-- VIEW
