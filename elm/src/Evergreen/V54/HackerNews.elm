module Evergreen.V54.HackerNews exposing (..)

{-| The Hacker News app: the front page's posts, and a page of a post's comments.

The comments are a tree. A comment with replies has a button that shows or hides them,
and replies are hidden at first under a comment with more than 8 of them.

-}

import Dict exposing (Dict)
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Effect
import Evergreen.V45.Sprite
import Evergreen.V51.HackerNews.Types
import Evergreen.V53.UiId exposing (UiId)
import Evergreen.V54.Ui
import Evergreen.V54.Units
import Hex
import SeqDict exposing (SeqDict)


type alias Model =
    { data : HackerNewsState
    , page : Page

    -- The comments of the last few posts opened, by post id. `opened` says when (it
    -- counts up from `openCount`), so the longest unopened can go when there are too many.
    , comments : SeqDict Evergreen.V51.HackerNews.Types.PostId { opened : Int, state : CommentsState }
    , openCount : Int
    }


type HackerNewsState
    = NotLoading
    | Loading (Maybe (List Evergreen.V51.HackerNews.Types.Post))
    | Loaded (List Evergreen.V51.HackerNews.Types.Post)
    | LoadFailed Evergreen.V29.Effect.HttpError


{-| The list of posts, or one post's comments (in `comments`), with its title.
-}
type Page
    = PostsPage
    | CommentsPage Evergreen.V51.HackerNews.Types.PostId String


type CommentsState
    = CommentsLoading
    | CommentsLoaded (List Evergreen.V51.HackerNews.Types.Comment)
    | CommentsLoadFailed Evergreen.V29.Effect.HttpError



-- UPDATE
-- PARSING
-- VIEW
