module Evergreen.V57.WebViewer.Picture exposing (..)

{-| The web viewer's pictures (and the other apps', and the ones saved from them), decoded in a worker process (Workers.elm). Here rather
than in WebViewer.elm because Workers can't import a module that imports Effect or Ui.
-}

import Bytes exposing (Bytes)
import Evergreen.V56.PictureInfo
import Evergreen.V57.Image exposing (Image)


{-| A decoded picture: its size in pixels, and its pixels (filled out with transparent
ones to whole chunks).
-}
type alias Picture =
    { width : Int
    , height : Int
    , image : Image
    }
