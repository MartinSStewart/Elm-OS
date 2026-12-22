module Evergreen.V56.Blogs exposing (..)

{-| The Blogs app: reads blogs on Substack and Medium, and most others that have an RSS
feed, with each post's comments under it (Substack's and Medium's).

The first page is where an address is typed, and lists the blogs read before. A blog's page
lists its posts, and a post's page has its text and comments.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V46.WebViewer.Picture
import Evergreen.V54.Units
import Evergreen.V56.Blogs.Types
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.SavedPictures
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Evergreen.V56.WebViewer
import Evergreen.V56.WebViewer.Types
import Json.Decode
import LargeData exposing (LargeData)


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The blogs read before, which the first page lists.
      saved : List Blog
    , page : Page
    , blog : Maybe BlogState
    , post : Maybe PostState

    -- Counts the blogs and posts loaded, so an answer to an older request is told apart.
    , requestCount : Int

    -- Why the address typed can't be read, on the first page.
    , message : String
    }


type alias Blog =
    { title : String, source : Evergreen.V56.Blogs.Types.Source }


type Page
    = BlogsPage
    | PostsPage
    | PostPage


{-| The blog whose posts are listed. `number` is that of the request its answer is to, and
`opened` that of its first one (which keeps the list's scroll).
-}
type alias BlogState =
    { number : Int
    , opened : Int
    , source : Evergreen.V56.Blogs.Types.Source
    , title : String
    , posts : List Evergreen.V56.Blogs.Types.Post
    , nextCursor : Maybe String
    , state : ListState

    -- A post to open when the list is in (Medium: its text is in the list).
    , wanted : Maybe String
    }


type ListState
    = ListLoading
    | ListLoaded
    | ListFailed String


{-| The post shown. `post` is Nothing while one that was opened by its address loads.
`key` is what it was opened by (a Substack slug or a Medium id).
-}
type alias PostState =
    { number : Int
    , source : Evergreen.V56.Blogs.Types.Source
    , key : String
    , post : Maybe Evergreen.V56.Blogs.Types.Post
    , body : BodyState
    , comments : CommentsState
    }


type BodyState
    = BodyLoading
    | BodyLoaded Content
    | BodyFailed String


type alias Content =
    { blocks : List Evergreen.V56.WebViewer.Types.Block
    , images : Array Evergreen.V56.WebViewer.PageImage
    }


type CommentsState
    = CommentsLoading
    | CommentsLoaded (List Evergreen.V56.Blogs.Types.Comment)
      -- Why there are none to show.
    | CommentsUnavailable String


init : Model
init =
    { saved = [], page = BlogsPage, blog = Nothing, post = Nothing, requestCount = 0, message = "" }



-- EVENTS (see App.Handlers)
-- UPDATE
-- VIEW
