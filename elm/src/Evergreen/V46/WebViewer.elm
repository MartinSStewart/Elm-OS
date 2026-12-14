module Evergreen.V46.WebViewer exposing (..)

{-| The website viewer: type an address, and it fetches the page and shows it as the
text in it with its pictures (`pageBlocks`), or as the raw HTML string.

It shows one page at a time and has no links, scripts or styles: it is a way to look at
what a server sends. Pictures are PNG and JPEG (Png.elm, Jpeg.elm), fetched once the
page is in (each address once, however often the page shows it), decoded in a worker
process (Workers.elm), as that takes a while, and kept as LargeData.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Effect
import Evergreen.V29.Units exposing (UiPixels)
import Evergreen.V29.WebViewer.Types as Types
import Evergreen.V45.Sprite exposing (Font(..), FontSize(..), Sampling(..), Style(..))
import Evergreen.V45.TextInput
import Evergreen.V46.Ui exposing (Element)
import Evergreen.V46.UiId exposing (UiId(..))
import Evergreen.V46.WebViewer.Picture
import LargeData exposing (LargeData)


type alias Model =
    { isOpen : Bool
    , mode : Mode
    , page : Page

    -- How many pages have been asked for. A reply for an earlier one is ignored.
    , requestCount : Int
    }


type Mode
    = TextMode
    | HtmlMode


type Page
    = NoPage
    | Loading String
    | Loaded { url : String, status : Int, html : String, blocks : List Block, images : Array PageImage }
    | Failed { url : String, error : String }


{-| A piece of a page's text view: a paragraph's text, or a picture (by its place in the
page's `images`).
-}
type Block
    = TextBlock String
    | ImageBlock Int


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
    Evergreen.V46.WebViewer.Picture.Picture



-- UPDATE
-- THE TEXT OF A PAGE
-- VIEW
