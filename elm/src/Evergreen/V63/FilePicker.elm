module Evergreen.V63.FilePicker exposing (..)

{-| Picking one of the files Elm OS has, for an app to send somewhere (at-chat's attachments).
Elm OS has no folders of files, so the picker lists what the apps keep: pictures saved in the Media
viewer (those from Syncthing too), Paint and Vector editor pictures, songs in Music, videos, and
the text files Syncthing brought.

It goes over the window of the app that asked, and only the file picked goes to that app: the
app never sees the others.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V56.PictureInfo
import Evergreen.V57.Color
import Evergreen.V57.Image
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V61.FilePicker.Types
import Evergreen.V63.AudioFile
import Evergreen.V63.Coord
import Evergreen.V63.Image
import Evergreen.V63.MediaViewer
import Evergreen.V63.MediaViewer.Videos
import Evergreen.V63.Music
import Evergreen.V63.Music.SongId
import Evergreen.V63.Syncthing
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Evergreen.V63.VideoFile
import LargeData exposing (LargeData)


{-| Which app it picks a file for, and the kind of file it lists; Nothing when it isn't open.
-}
type alias Model =
    Maybe { for : Evergreen.V63.UiId.App, tab : Evergreen.V61.FilePicker.Types.Tab }


init : Model
init =
    Nothing



-- VIEW
