module Evergreen.V56.PictureZoom exposing (..)

{-| A web picture filling an app's window, over what the app shows: opened with the Zoom button
that a large one has while the mouse is over it (SavedPictures.saveable), and closed with the
Close button or Escape. One at a time, as a big picture takes much of the image texture.

The app shows its pictures shrunk, so the file is fetched again (the full-size one, where it is
known where that is) and decoded bigger.

-}

import Bytes exposing (Bytes)
import Evergreen.V29.Color
import Evergreen.V29.Coord
import Evergreen.V46.WebViewer.Picture
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.SavedPictures
import Evergreen.V56.Sprite
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import LargeData exposing (LargeData)


type alias Model =
    { zoom : Maybe Zoom

    -- How many have been opened, so that an answer for a closed one is told apart.
    , count : Int
    }


{-| `address` is the one the app shows the picture from.
-}
type alias Zoom =
    { app : Evergreen.V56.UiId.App
    , number : Int
    , address : String
    , description : String
    , state : State
    }


type State
    = -- The file at this address is on its way.
      Fetching String
    | -- It came from this address, and a worker is decoding it.
      Decoding String
    | Shown (LargeData Evergreen.V46.WebViewer.Picture.Picture)
    | Failed


init : Model
init =
    { zoom = Nothing, count = 0 }
