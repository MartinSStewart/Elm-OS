module Evergreen.V71.WebViewer.Picture exposing (..)

{-| The web viewer's pictures (and the other apps', and the ones saved from them), decoded in a worker process (Workers.elm). Here rather
than in WebViewer.elm because Workers can't import a module that imports Effect or Ui.
-}

import Bytes exposing (Bytes)
import Evergreen.V56.PictureInfo
import Evergreen.V64.Image exposing (Image)
import LargeData exposing (LargeData)


{-| A decoded picture: its size in pixels, and its pixels (filled out with transparent
ones to whole chunks).
-}
type alias Picture =
    { width : Int
    , height : Int
    , image : Image
    }


{-| A picture whose pixels are only read when it is shown (`Ui.picture`), so its size is here too, for laying out what is
around it.
-}
type alias Stored =
    { width : Int
    , height : Int
    , picture : LargeData Picture
    }
