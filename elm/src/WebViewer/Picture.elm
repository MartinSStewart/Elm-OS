module WebViewer.Picture exposing (Picture, decode, isPicture, maxSize)

{-| The web viewer's pictures, decoded in a worker process (Workers.elm). Here rather
than in WebViewer.elm because Workers can't import a module that imports Effect or Ui.
-}

import Bytes exposing (Bytes)
import Image exposing (Image)
import Jpeg
import Png


{-| A decoded picture: its size in pixels, and its pixels (filled out with transparent
ones to whole chunks).
-}
type alias Picture =
    { width : Int
    , height : Int
    , image : Image
    }


{-| A picture's biggest width and height, in pixels: a bigger one is shrunk to fit, so
a page's pictures fit in the image texture (Image.elm).
-}
maxSize : Int
maxSize =
    800


{-| Whether some bytes are a picture this can decode.
-}
isPicture : Bytes -> Bool
isPicture body =
    Png.isPng body || Jpeg.isJpeg body


{-| A fetched picture, decoded and shrunk to at most `limit` pixels across and down: what
a worker does with the web viewer's and the Bluesky app's `Decode`.
-}
decode : Int -> Bytes -> Result String Picture
decode limit body =
    let
        decoded =
            if Png.isPng body then
                Png.decode limit body

            else if Jpeg.isJpeg body then
                Jpeg.decode limit body

            else
                Err "not a PNG or JPEG"
    in
    Result.map
        (\pixels ->
            { width = pixels.width
            , height = pixels.height
            , image = Image.fromPixels pixels
            }
        )
        decoded
