module WebViewer.Picture exposing (Picture, Stored, Studied, decode, isPicture, maxSize, store, study)

{-| The web viewer's pictures (and the other apps', and the ones saved from them), decoded in a worker process (Workers.elm). Here rather
than in WebViewer.elm because Workers can't import a module that imports Effect or Ui.
-}

import Bytes exposing (Bytes)
import Image exposing (Image)
import Jpeg
import LargeData exposing (LargeData)
import PictureInfo
import Png
import WebP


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


store : Picture -> Stored
store picture =
    { width = picture.width, height = picture.height, picture = LargeData.set picture }


{-| A picture's biggest width and height, in pixels: a bigger one is shrunk to fit, so
a page's pictures fit in the texture atlas (Image.elm).
-}
maxSize : Int
maxSize =
    800


{-| Whether some bytes are a picture this can decode.
-}
isPicture : Bytes -> Bool
isPicture body =
    Png.isPng body || Jpeg.isJpeg body || WebP.isWebP body


{-| A fetched picture, decoded, turned upright and shrunk to at most `limit` pixels across and
down: what a worker does with the web viewer's and the Bluesky app's `Decode`.
-}
decode : Int -> Bytes -> Result String Picture
decode limit body =
    Result.map fromPixels (decodePixels limit body)


decodePixels : Int -> Bytes -> Result String Image.Pixels
decodePixels limit body =
    (if Png.isPng body then
        Png.decode limit body

     else if Jpeg.isJpeg body then
        Jpeg.decode limit body

     else if WebP.isWebP body then
        WebP.picture limit body

     else
        Err "not a PNG, JPEG or WebP"
    )
        |> Result.map (Image.turn (PictureInfo.orientation body))


fromPixels : Image.Pixels -> Picture
fromPixels pixels =
    { width = pixels.width
    , height = pixels.height
    , image = Image.fromPixels pixels
    }


{-| What saving a picture keeps besides its file (SavedPictures.elm): the picture as big as it is
shown, a small one for lists, and what the file says about itself.
-}
type alias Studied =
    { picture : LargeData Picture
    , preview : LargeData Picture
    , info : PictureInfo.Info
    }


{-| A saved picture is shown at most this many pixels across and down: up to 2500 chunks of the
texture atlas's 4096 (Image.elm), which leaves room for the other windows'.
-}
savedSize : Int
savedSize =
    1600


{-| Enough for the Media viewer's previews on a screen with a UI scale of 2.
-}
previewSize : Int
previewSize =
    320


study : Bytes -> Result String Studied
study body =
    case PictureInfo.read body of
        Just info ->
            decodePixels savedSize body
                |> Result.map
                    (\pixels ->
                        { picture = LargeData.set (fromPixels pixels)
                        , preview = LargeData.set (fromPixels (Image.shrink previewSize pixels))
                        , info = info
                        }
                    )

        Nothing ->
            Err "not a PNG, JPEG or WebP"
