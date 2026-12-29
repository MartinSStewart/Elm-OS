module Evergreen.V65.FilePicker exposing (..)

{-| Picking one of the files Elm OS has, for an app to send somewhere (at-chat's attachments).
Elm OS has no folders of files, so the picker lists what the apps keep: pictures saved in the Media
viewer (those from Syncthing too), Paint and Vector editor pictures, songs in Music, videos, and
the text files Syncthing brought. Pictures and drawings show a small preview, and a Vector editor
drawing can go as a WebP picture or as SVG.

It goes over the window of the app that asked, and only the file picked goes to that app: the
app never sees the others.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V56.PictureInfo
import Evergreen.V57.Color
import Evergreen.V63.AudioFile
import Evergreen.V63.Music
import Evergreen.V63.Music.SongId
import Evergreen.V63.Syncthing
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.FilePicker.Types
import Evergreen.V64.Image
import Evergreen.V64.MediaViewer
import Evergreen.V64.MediaViewer.Videos
import Evergreen.V64.Paint
import Evergreen.V64.Sprite
import Evergreen.V64.Ui
import Evergreen.V64.VideoFile
import Evergreen.V64.WebViewer.Picture
import Evergreen.V65.UiId exposing (UiId)
import LargeData exposing (LargeData)


{-| Which app it picks a file for, and the kind of file it lists; Nothing when it isn't open.
-}
type alias Model =
    Maybe { for : Evergreen.V65.UiId.App, tab : Evergreen.V64.FilePicker.Types.Tab }


init : Model
init =
    Nothing



-- VIEW
