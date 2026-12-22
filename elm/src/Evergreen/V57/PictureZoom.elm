module Evergreen.V57.PictureZoom exposing (..)

{-| A web picture over an app's window, the page behind it dimmed: opened with the Zoom button
that a large one has while the mouse is over it (SavedPictures.saveable). One at a time, as a big
picture takes much of the image texture.

It is moved and zoomed as the Media viewer's pictures are (PanZoom.elm). A press beside it or
Escape closes it, and so does moving it off the window: when the edge it trails comes close to
the far side, it flies off and the dimming fades.

The app shows its pictures shrunk, so the file is fetched again (the full-size one, where it is
known where that is) and decoded bigger.

-}

import Bytes exposing (Bytes)
import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V57.Coord exposing (Coord)
import Evergreen.V57.SavedPictures
import Evergreen.V57.Sprite
import Evergreen.V57.Ui
import Evergreen.V57.UiId exposing (UiId)
import Evergreen.V57.WebViewer.Picture
import LargeData exposing (LargeData)


type alias Model =
    { zoom : Maybe Zoom

    -- How many have been opened, so that an answer for a closed one is told apart.
    , count : Int
    }


{-| `address` is the one the app shows the picture from.
-}
type alias Zoom =
    { app : Evergreen.V57.UiId.App
    , number : Int
    , address : String
    , description : String
    , state : State

    -- Nothing while it has not been moved or zoomed: it fits the window, whatever its size.
    , placement : Maybe Placement
    , dragging : Bool
    , leaving : Maybe Leaving
    }


{-| Where the picture is in the window (PanZoom.View).
-}
type alias Placement =
    { zoom : Float, offset : ( Float, Float ) }


{-| Flying off the window: for how long, in milliseconds, and how far it goes.
-}
type alias Leaving =
    { elapsed : Float, by : ( Float, Float ) }


type State
    = -- The file at this address is on its way.
      Fetching String
    | -- It came from this address, and a worker is decoding it.
      Decoding String
    | Shown (LargeData Evergreen.V57.WebViewer.Picture.Picture)
    | Failed


init : Model
init =
    { zoom = Nothing, count = 0 }



-- MOVING AND ZOOMING. `window` is the size of the app's window, and points are from its top left.
-- VIEW
