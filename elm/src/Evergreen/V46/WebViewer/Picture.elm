module Evergreen.V46.WebViewer.Picture exposing (..)

{-| The web viewer's pictures, decoded in a worker process (Workers.elm). Here rather
than in WebViewer.elm because Workers can't import a module that imports Effect or Ui.

-}

import Bytes exposing (Bytes)
import Evergreen.V29.Image exposing (Image)


{-| A decoded picture: its size in pixels, and its pixels (filled out with transparent
ones to whole chunks).
-}
type alias Picture =
    { width : Int
    , height : Int
    , image : Image
    }
