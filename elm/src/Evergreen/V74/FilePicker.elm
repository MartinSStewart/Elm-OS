module Evergreen.V74.FilePicker exposing (..)

{-| Picking one of the files Elm OS has, for an app to send somewhere (at-chat's attachments).
Elm OS has no folders of files, so the picker lists what the apps keep: pictures saved in the Media
viewer (those from Syncthing too), Paint and Vector editor pictures, songs in Music, videos, and
the text files saved in the Text editor or brought by Syncthing. Pictures and drawings show a
small preview, and a Vector editor drawing can go as a WebP picture or as SVG.

It goes over the window of the app that asked, and only the file picked goes to that app: the
app never sees the others.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V56.PictureInfo
import Evergreen.V57.Color
import Evergreen.V63.Music.SongId
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.FilePicker.Types
import Evergreen.V64.Image
import Evergreen.V68.Syncthing
import Evergreen.V69.Editor.Types
import Evergreen.V70.AudioFile
import Evergreen.V70.MediaViewer.Videos
import Evergreen.V70.Music
import Evergreen.V70.VideoFile
import Evergreen.V71.MediaViewer
import Evergreen.V71.Ui
import Evergreen.V71.WebViewer.Picture
import Evergreen.V74.Paint
import Evergreen.V74.UiId exposing (UiId)
import Evergreen.V74.VectorEditor.Shape
import LargeData exposing (LargeData)


{-| Which app it picks a file for, and the kind of file it lists; Nothing when it isn't open.
-}
type alias Model =
    Maybe { for : Evergreen.V74.UiId.App, tab : Evergreen.V64.FilePicker.Types.Tab }


init : Model
init =
    Nothing



-- VIEW
