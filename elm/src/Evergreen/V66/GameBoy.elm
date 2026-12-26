module Evergreen.V66.GameBoy exposing (..)

{-| The Game Boy app: plays Game Boy games with elmboy (Elmboy.elm), an emulator by Manuel
Fuchs (Malax).

The first page lists the games downloaded, and where to get more: an address typed in, or the
games on Homebrew Hub (<https://hh.gbdev.io>, games people made themselves; GameBoy.Catalogue). The other page is the game being played.

A game goes on where it was left, also after a restart: all of the Game Boy is in the Model. The
game itself (its ROM) isn't in the Game Boy that is saved, but next to it as LargeData, as it
never changes and can be megabytes: `emulate` puts it in for a frame at a time.

A save state is a copy of the whole Game Boy, the cartridge's RAM included, so loading one also
takes what the game itself has saved back to how it was then. Each game has a few, one a `Slot`.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V56.Elmboy
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.GameBoy.Catalogue
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Audio
import Evergreen.V63.Effect
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Image exposing (Image)
import Evergreen.V64.WebViewer.Picture
import Evergreen.V66.GameBoy.Types
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V66.Ui
import Evergreen.V66.UiId exposing (UiId)
import Json.Decode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The address typed on the first page.
      address : String
    , -- The games downloaded, newest first.
      games : List Game
    , playing : Maybe Playing
    , -- How the games look, 0 to 1, and 0.5 as they are (Color.gameBoyShade).
      brightness : Float
    , contrast : Float
    , catalogue : Catalogue
    , -- Where Save state puts the game, and where Load state takes it from.
      slot : Evergreen.V66.GameBoy.Types.Slot
    , -- What is typed to search it.
      search : Search
    , -- How many of the games found are shown.
      shownCount : Int
    , -- Games' screenshots, by their addresses.
      pictures : SeqDict String PictureEntry
    , download : Maybe Download
    , -- Counts the downloads (the pictures' too), so an answer to an older request is told apart.
      requestCount : Int
    , -- How the last download went, on the first page.
      notice : Notice
    , -- The address of the game whose Remove button was pressed once: pressing it again
      -- removes the game, and what it saved with it.
      removing : Maybe String
    }


{-| `address` is where it is from, which also tells it apart from the others. `machine` is the
Game Boy as it was when the game was left.
-}
type alias Game =
    { title : String
    , address : String
    , rom : LargeData (Array Int)
    , machine : Maybe Machine
    , -- Only the list's copy of the game is kept up to date, not `Playing.game`.
      saveStates : SeqDict Evergreen.V66.GameBoy.Types.Slot SaveState
    }


{-| The Game Boy at the moment Save state was pressed, and what was on its screen.
-}
type alias SaveState =
    { machine : Machine, screen : Maybe Evergreen.V56.Elmboy.GameBoyScreen }


{-| What the last press of Save state or Load state did, and to which slot.
-}
type StateNotice
    = NoStateNotice
    | StateSaved Evergreen.V66.GameBoy.Types.Slot
    | StateLoaded Evergreen.V66.GameBoy.Types.Slot
    | SlotEmpty Evergreen.V66.GameBoy.Types.Slot


{-| A Game Boy with a cartridge whose ROM is taken out (`withRom`).
-}
type alias Machine =
    Evergreen.V56.Elmboy.GameBoy


type alias Playing =
    { game : Game
    , machine : Machine
    , isPaused : Bool
    , -- The last whole picture it drew.
      screen : Maybe Picture
    , -- Emulated time still to do, in the processor's cycles, less than an instruction's worth.
      cyclesLeft : Float
    , -- Samples not yet enough for a SoundChunk, newest first.
      samples : List Float
    , sounds : List SoundChunk
    , stateNotice : StateNotice
    }


{-| What the Game Boy drew, and that with the brightness and contrast.
-}
type alias Picture =
    { drawn : Evergreen.V56.Elmboy.GameBoyScreen, image : Image }


type alias SoundChunk =
    { startAt : Time.Posix, source : Evergreen.V63.Audio.Source }


{-| Homebrew Hub's list of games.
-}
type Catalogue
    = NotLoaded
    | -- The games in the pages so far.
      LoadingPage Int (List Evergreen.V57.GameBoy.Catalogue.Game)
    | Loaded (List Evergreen.V57.GameBoy.Catalogue.Game)
    | LoadFailed String


type alias Search =
    { title : String, author : String }


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded (LargeData Evergreen.V64.WebViewer.Picture.Picture)
    | PictureFailed


type alias Download =
    { number : Int, title : String, address : String }


type Notice
    = NoNotice
    | -- Something didn't work, and why.
      Problem String
    | -- The title of a game that was downloaded.
      Downloaded String


init : Model
init =
    { address = ""
    , games = []
    , playing = Nothing
    , brightness = 0.5
    , contrast = 0.5
    , catalogue = NotLoaded
    , slot = Evergreen.V66.GameBoy.Types.Slot1
    , search = noSearch
    , shownCount = morePerClick
    , pictures = SeqDict.empty
    , download = Nothing
    , requestCount = 0
    , notice = NoNotice
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)


noSearch : Search
noSearch =
    { title = "", author = "" }


{-| How many games the list starts with, and how many more a press of its button shows.
-}
morePerClick : Int
morePerClick =
    20



-- PLAYING
-- SAVE STATES
-- SOUND
-- DOWNLOADS
-- VIEW
