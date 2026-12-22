module Evergreen.V57.MediaViewer exposing (..)

{-| The media viewer app: a list of previews of the screenshots, screen recordings and pictures
saved from the web so far (Main's `media`, newest first) and then of the textures everything is drawn
from (`textures`), and the one picked, which can be dragged around and zoomed. A recording plays (Play, or Space) and has a bar to move through it; a
screenshot is a recording of one frame.

A screenshot is the UI as it was, so it is drawn again, as the screen it was taken on
drew it (with that screen's UI scale, so with the same glyphs), and then scaled: the
picture's pixels are that screen's pixels, and a zoom of 1 puts each on one pixel of the
screen showing it. From 2 up they are sampled by the nearest pixel, so they show as the
blocks they are; below that, they are blended (`Sprite.Linear`).

A saved picture (SavedPictures.elm) shows with what its file says about itself beside it, and if that
includes where it was taken, a button that shows the place in the Map app.

A texture is a quad showing all of it, as it is now, one of its pixels to a pixel of the picture.

-}

import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V56.Effect
import Evergreen.V56.MediaViewer.Types
import Evergreen.V56.PictureInfo
import Evergreen.V57.Color
import Evergreen.V57.Coord exposing (Coord)
import Evergreen.V57.ImageCache
import Evergreen.V57.Layout
import Evergreen.V57.SavedPictures
import Evergreen.V57.Sprite
import Evergreen.V57.Ui
import Evergreen.V57.UiId exposing (UiId)
import Evergreen.V57.WebViewer.Picture
import LargeData exposing (LargeData)
import Length
import Quantity
import Time


type alias Model =
    { -- The picture shown: its place in `pictures`.
      selected : Maybe Int

    -- Pixels of the screen showing it for each pixel of the picture: 1 is its actual size.
    , zoom : Float

    -- Where the picture's top left corner is, from the top left corner of its area, in UI pixels.
    , offset : ( Float, Float )

    -- The mouse button is down on the picture, and moving the mouse moves the picture.
    , dragging : Bool

    -- Delete was pressed once: pressing it again deletes the picture shown.
    , deleting : Bool

    -- Where the recording shown is, in milliseconds from its start, as of `playingSince`
    -- (when it started playing), or for good if it isn't playing.
    , position : Int
    , playingSince : Maybe Time.Posix

    -- The mouse button is down on the seek bar, and the recording follows the mouse.
    , seeking : Bool
    }


init : Model
init =
    { selected = Nothing
    , zoom = 1
    , offset = ( 0, 0 )
    , dragging = False
    , deleting = False
    , position = 0
    , playingSince = Nothing
    , seeking = False
    }


{-| What Main's list holds.
-}
type Item
    = Recording (LargeData Evergreen.V57.Ui.ScreenRecording)
    | SavedPicture Evergreen.V57.SavedPictures.SavedPicture


{-| What the viewer can show.
-}
type Picture
    = Item Item
    | Texture Evergreen.V56.Effect.Texture



-- UPDATE
-- VIEW
