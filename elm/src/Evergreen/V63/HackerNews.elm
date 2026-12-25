module Evergreen.V63.HackerNews exposing (..)

{-| The Hacker News app: the front page's posts, and a page of a post's comments.

The comments are a tree. A comment with replies has a button that shows or hides them,
and replies are hidden at first under a comment with more than 8 of them.

-}

import Evergreen.V54.Units
import Evergreen.V56.HackerNews.Types
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Sprite
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Hex
import SeqDict exposing (SeqDict)


type alias Model =
    { data : HackerNewsState
    , morePosts : MorePosts
    , page : Page

    -- The comments of the last few posts opened, by post id. `opened` says when (it
    -- counts up from `openCount`), so the longest unopened can go when there are too many.
    , comments : SeqDict Evergreen.V56.HackerNews.Types.PostId { opened : Int, state : CommentsState }
    , openCount : Int
    }


type HackerNewsState
    = NotLoading
    | Loading (Maybe (List Evergreen.V56.HackerNews.Types.Post))
    | Loaded (List Evergreen.V56.HackerNews.Types.Post)
      -- With the posts loaded before, if there were any.
    | LoadFailed Evergreen.V63.Effect.HttpError (List Evergreen.V56.HackerNews.Types.Post)


{-| The pages of posts after the first, which are added to the list one at a time.
`pages` is how many are in it.
-}
type alias MorePosts =
    { pages : Int, state : MorePostsState }


type MorePostsState
    = MoreNotLoading
    | MoreLoading
    | MoreFailed Evergreen.V63.Effect.HttpError


{-| The list of posts, or one post's comments (in `comments`), with its title.
-}
type Page
    = PostsPage
    | CommentsPage Evergreen.V56.HackerNews.Types.PostId String


type CommentsState
    = CommentsLoading
    | CommentsLoaded PostPage
    | CommentsLoadFailed Evergreen.V63.Effect.HttpError


{-| What a post's own page has: the post, the text written with it (an Ask HN's question,
mostly nothing), and its comments. There is no post on the page of a comment.
-}
type alias PostPage =
    { post : Maybe Evergreen.V56.HackerNews.Types.Post
    , text : List Evergreen.V56.HackerNews.Types.Span
    , comments : List Evergreen.V56.HackerNews.Types.Comment
    }


init : Model
init =
    { data = NotLoading, morePosts = firstPage, page = PostsPage, comments = SeqDict.empty, openCount = 0 }


firstPage : MorePosts
firstPage =
    { pages = 1, state = MoreNotLoading }



-- UPDATE
-- PARSING
-- VIEW
