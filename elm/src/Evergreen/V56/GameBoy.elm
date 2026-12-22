module Evergreen.V56.GameBoy exposing (..)

{-| The Game Boy app: plays Game Boy games with elmboy (Elmboy.elm), an emulator by Manuel
Fuchs (Malax).

The first page lists the games downloaded, and where to get more: an address typed in, or the
games on Homebrew Hub (<https://hh.gbdev.io>, games people made themselves) whose license lets
them be shared. The other page is the game being played.

A game goes on where it was left, also after a restart: all of the Game Boy is in the Model. The
game itself (its ROM) isn't in the Game Boy that is saved, but next to it as LargeData, as it
never changes and can be megabytes: `emulate` puts it in for a frame at a time.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Dict
import Duration exposing (Duration)
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Image exposing (Image)
import Evergreen.V54.Units
import Evergreen.V56.Audio
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Elmboy
import Evergreen.V56.GameBoy.Types
import Evergreen.V56.Image
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Json.Decode
import LargeData exposing (LargeData)
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The address typed on the first page.
      address : String
    , -- The games downloaded, newest first.
      games : List Game
    , playing : Maybe Playing
    , soundOn : Bool
    , catalogue : Catalogue
    , download : Maybe Download
    , -- Counts the downloads, so an answer to an older request is told apart.
      requestCount : Int
    , -- Why the last download didn't work, on the first page.
      message : String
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
    }


{-| A Game Boy with a cartridge whose ROM is taken out (`withRom`).
-}
type alias Machine =
    Evergreen.V56.Elmboy.GameBoy


type alias Playing =
    { game : Game
    , machine : Machine
    , isPaused : Bool
    , -- The last whole picture it drew.
      screen : Maybe Image
    , -- Emulated time still to do, in the processor's cycles, less than an instruction's worth.
      cyclesLeft : Float
    , -- Samples not yet enough for a SoundChunk, newest first.
      samples : List Float
    , sounds : List SoundChunk
    }


type alias SoundChunk =
    { startAt : Time.Posix, source : Evergreen.V56.Audio.Source }


{-| Homebrew Hub's list of games.
-}
type Catalogue
    = NotLoaded
    | -- The games in the pages so far.
      LoadingPage Int (List CatalogueGame)
    | Loaded (List CatalogueGame)
    | LoadFailed String


type alias CatalogueGame =
    { title : String
    , author : String
    , license : String
    , address : String
    }


type alias Download =
    { number : Int, title : String, address : String }


init : Model
init =
    { address = ""
    , games = []
    , playing = Nothing
    , soundOn = True
    , catalogue = NotLoaded
    , download = Nothing
    , requestCount = 0
    , message = ""
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)
-- PLAYING
-- SOUND
-- DOWNLOADS
-- VIEW
