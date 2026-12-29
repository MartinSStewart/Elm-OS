module Evergreen.V71.MediaViewer exposing (..)

{-| The media viewer app: a list of previews of the screenshots, screen recordings and pictures
saved from the web and videos so far (Main's `media`, newest first) and then of the texture atlas everything is drawn
from, and the one picked, which can be dragged around and zoomed. A recording or a video plays (Play, or Space) and has a
bar to move through it; a screenshot is a recording of one frame.

A screenshot is the UI as it was, so it is drawn again, as the screen it was taken on
drew it (with that screen's UI scale, so with the same glyphs), and then scaled: the
picture's pixels are that screen's pixels, and a zoom of 1 puts each on one pixel of the
screen showing it, where it looks as it did. From 2 up they are sampled by the nearest
pixel, so they show as the blocks they are; below that, they are blended, except for what
was already in blocks on the screen (`Sprite.sampledForZoom`).

A saved picture (SavedPictures.elm) shows with what its file says about itself beside it, and if that
includes where it was taken, a button that shows the place in the World map app.

A video is an MP4 file that was added by its address (MediaViewer.Videos), from a link in another app, or by Syncthing.
It goes on from where it was left.

The atlas is a quad showing all of it, as it is now, one of its pixels to a pixel of the picture.

-}

import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V56.PictureInfo
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Atlas
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.VideoFile.FileId
import Evergreen.V66.Sprite
import Evergreen.V69.MediaViewer.Types
import Evergreen.V70.Audio
import Evergreen.V70.MediaViewer.Videos
import Evergreen.V70.VideoFile exposing (VideoFile)
import Evergreen.V71.SavedPictures
import Evergreen.V71.Ui
import Evergreen.V71.UiId exposing (UiId)
import Evergreen.V71.WebViewer.Picture
import LargeData exposing (LargeData)
import Length
import Quantity
import SeqDict exposing (SeqDict)
import Time


type alias Model =
    { -- The picture shown: its place in `pictures`.
      selected : Maybe Int

    -- Pixels of the screen showing it for each pixel of the picture: 1 is its actual size.
    , zoom : Float

    -- Where the picture's top left corner is, from the top left corner of its area, in UI pixels.
    , offset : ( Float, Float )

    -- The picture is as big as fits, and stays so when the window's size changes.
    , isFit : Bool

    -- The mouse button is down on the picture, and moving the mouse moves the picture.
    , dragging : Bool

    -- Delete was pressed once: pressing it again deletes the picture shown.
    , deleting : Bool

    -- Where the recording or video shown is, in milliseconds from its start, as of `playingSince`
    -- (when it started playing), or for good if it isn't playing.
    , position : Int
    , playingSince : Maybe Time.Posix

    -- Where each video was left (milliseconds), by its file's id.
    , leftOff : SeqDict Evergreen.V64.VideoFile.FileId.FileId Int
    , videos : Evergreen.V70.MediaViewer.Videos.Model
    }


init : Model
init =
    { selected = Nothing
    , zoom = 1
    , offset = ( 0, 0 )
    , isFit = True
    , dragging = False
    , deleting = False
    , position = 0
    , playingSince = Nothing
    , leftOff = SeqDict.empty
    , videos = Evergreen.V70.MediaViewer.Videos.init
    }


{-| What Main's list holds.
-}
type Item
    = Recording (LargeData Evergreen.V71.Ui.ScreenRecording)
    | SavedPicture Evergreen.V71.SavedPictures.SavedPicture
    | Video Evergreen.V70.MediaViewer.Videos.Video


{-| What the viewer can show.
-}
type Picture
    = Item Item
    | TextureAtlas



-- UPDATE
-- VIEW
