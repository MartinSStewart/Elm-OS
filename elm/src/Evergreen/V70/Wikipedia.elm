module Evergreen.V70.Wikipedia exposing (..)

{-| The Wikipedia app: search, read articles with their pictures, follow their links, go
back and forward, and open a random one.

Articles are read as the web viewer reads a page (WebViewer.Page), from the HTML the API
gives, which has the article without the website around it (Wikipedia.Api).

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Evergreen.V54.Units
import Evergreen.V56.Wikipedia.Api
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Effect
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.SavedPictures
import Evergreen.V64.WebViewer.Picture
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V69.WebViewer.Types
import Evergreen.V69.Wikipedia.Types
import Evergreen.V70.Ui
import Evergreen.V70.UiId exposing (UiId)
import Evergreen.V70.WebViewer
import Json.Decode
import LargeData exposing (LargeData)


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { page : Page

    -- The pages Back and Forward go to, the nearest first.
    , back : List Page
    , forward : List Page

    -- Counts the pages asked for, so that an answer finds its page.
    , requestCount : Int
    }


type alias Page =
    { number : Int, address : Address, state : PageState }


{-| What a page is of. `ArticleAt` has the article's path (Wikipedia.Api).
-}
type Address
    = Home
    | SearchFor String
    | ArticleAt String
    | RandomArticle


type PageState
    = Loading
    | Results (List Evergreen.V56.Wikipedia.Api.SearchResult)
    | Article
        { title : String
        , blocks : List Evergreen.V69.WebViewer.Types.Block
        , images : Array Evergreen.V70.WebViewer.PageImage
        }
    | Failed String
      -- Opened too long ago for its contents to be kept: it is loaded again.
    | Forgotten


init : Model
init =
    { page = { number = 0, address = Home, state = Loading }, back = [], forward = [], requestCount = 0 }



-- EVENTS (see App.Handlers)
-- PAGES
-- ANSWERS
-- VIEW
