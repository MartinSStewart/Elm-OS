module Evergreen.V63.WebViewer exposing (..)

{-| The website viewer: type an address, and it fetches the page and shows it as the
text in it with its links and pictures (WebViewer.Page), or as the raw HTML string. A
press on a link opens it here, and Back and Forward go through the pages opened.

It has no scripts or styles: it is a way to read a page and to look at what a server
sends. Pictures are PNG, JPEG and WebP (Png.elm, Jpeg.elm, WebP.elm), fetched once the page is in (each
address once, however often the page shows it), decoded in a worker process
(Workers.elm), as that takes a while, and kept as LargeData.

A link to an MP3, M4A or Ogg file gets a player (one to a video opens in the Media viewer): the file stays on the disk, and the audio process
decodes it as it plays (AudioFile.elm).

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V56.WebViewer.Types
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V57.SavedPictures
import Evergreen.V57.WebViewer.Picture
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Audio
import Evergreen.V63.AudioFile exposing (AudioFile)
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Sprite
import Evergreen.V63.TextInput
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Evergreen.V63.VideoFile
import LargeData exposing (LargeData)
import Quantity
import Time


type alias Model =
    { mode : Mode

    -- The page shown, and its number: how many pages had been asked for when it was,
    -- which its requests' ids have, so that the answers find it.
    , page : Page
    , number : Int

    -- The pages Back and Forward go to, the nearest first.
    , back : List Visit
    , forward : List Visit
    , requestCount : Int
    }


{-| A page opened before.
-}
type alias Visit =
    { number : Int, page : Page }


{-| The page's own content (all of it, if the page doesn't tell it from the rest), all the
text, or the HTML.
-}
type Mode
    = ArticleMode
    | TextMode
    | HtmlMode


type Page
    = NoPage
    | Loading String
    | Loaded
        { url : String
        , status : Int
        , html : String
        , blocks : List Evergreen.V56.WebViewer.Types.Block
        , article : Maybe { first : Int, count : Int }
        , images : Array PageImage
        }
    | -- A link to a sound file itself.
      SoundPage Sound
    | Failed { url : String, error : String }
      -- Opened before, but too long ago for its contents to be kept: it is loaded again.
    | Forgotten String


{-| A sound file, and where it is: `position` as of `playingSince`, or where it is paused.
-}
type alias Sound =
    { url : String
    , file : AudioFile
    , position : Duration
    , playingSince : Maybe Time.Posix
    }


{-| A picture on a page: where it is from, its alternative text, and how fetching it went.
-}
type alias PageImage =
    { url : String
    , alt : String
    , state : ImageState
    }


type ImageState
    = ImageLoading
    | ImageLoaded (LargeData Picture)
    | ImageFailed String


{-| A decoded picture (WebViewer.Picture).
-}
type alias Picture =
    Evergreen.V57.WebViewer.Picture.Picture


init : Model
init =
    { mode = ArticleMode, page = NoPage, number = 0, back = [], forward = [], requestCount = 0 }



-- UPDATE
-- SOUND
-- VIEW
