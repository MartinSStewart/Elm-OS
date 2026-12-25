module Evergreen.V63.Blogs exposing (..)

{-| The Blogs app: reads blogs on Substack and Medium, and most others that have an RSS
feed, with each post's comments under it (Substack's and Medium's).

The first page is where an address or words to search for are typed, and lists the favorite
blogs and the ones read before. A search's page lists the blogs found on Substack and Medium,
a blog's page lists its posts, and a post's page has its text and comments.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Evergreen.V54.Units
import Evergreen.V56.WebViewer.Types
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V57.SavedPictures
import Evergreen.V57.WebViewer.Picture
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Blogs.PostId
import Evergreen.V63.Blogs.Types
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Sprite
import Evergreen.V63.TextInput
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Evergreen.V63.WebViewer
import Json.Decode
import LargeData exposing (LargeData)


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The blogs read before, which the first page lists.
      saved : List Blog
    , favorites : List Blog
    , search : Maybe SearchState
    , page : Page
    , blog : Maybe BlogState
    , post : Maybe PostState

    -- Counts the blogs and posts loaded, so an answer to an older request is told apart.
    , requestCount : Int

    -- Why the address typed can't be read, on the first page.
    , message : String
    }


type alias Blog =
    { title : String, source : Evergreen.V63.Blogs.Types.Source }


type Page
    = BlogsPage
    | SearchPage
    | PostsPage
    | PostPage


{-| The blog whose posts are listed. `number` is that of the request its answer is to, and
`opened` that of its first one (which keeps the list's scroll).
-}
type alias BlogState =
    { number : Int
    , opened : Int
    , source : Evergreen.V63.Blogs.Types.Source
    , title : String
    , posts : List Evergreen.V63.Blogs.Types.Post
    , nextCursor : Maybe String
    , state : ListState

    -- A post to open when the list is in (Medium: its text is in the list).
    , wanted : Maybe String

    -- Whether it was opened from the search's page, which back then goes to.
    , fromSearch : Bool
    }


type alias SearchState =
    { number : Int
    , query : String
    , substack : SearchPart
    , medium : SearchPart
    }


type SearchPart
    = SearchLoading
    | SearchLoaded (List Evergreen.V63.Blogs.Types.Found)
    | SearchFailed String


type ListState
    = ListLoading
    | ListLoaded
    | ListFailed String


{-| The post shown. `post` is Nothing while one that was opened by its address loads.
`key` is what it was opened by (a Substack slug or a Medium id).
-}
type alias PostState =
    { number : Int
    , source : Evergreen.V63.Blogs.Types.Source
    , key : String
    , post : Maybe Evergreen.V63.Blogs.Types.Post
    , body : BodyState
    , comments : CommentsState
    }


type BodyState
    = BodyLoading
    | BodyLoaded Content
    | BodyFailed String


type alias Content =
    { blocks : List Evergreen.V56.WebViewer.Types.Block
    , images : Array Evergreen.V63.WebViewer.PageImage
    }


type CommentsState
    = CommentsLoading
    | CommentsLoaded (List Evergreen.V63.Blogs.Types.Comment)
      -- Why there are none to show.
    | CommentsUnavailable String


init : Model
init =
    { saved = []
    , favorites = []
    , search = Nothing
    , page = BlogsPage
    , blog = Nothing
    , post = Nothing
    , requestCount = 0
    , message = ""
    }



-- EVENTS (see App.Handlers)
-- UPDATE
-- VIEW
