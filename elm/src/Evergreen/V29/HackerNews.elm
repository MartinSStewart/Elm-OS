module Evergreen.V29.HackerNews exposing (..)

{-| The Hacker News app: the front page's posts, and a page of a post's comments.

The comments are a tree. A comment with replies has a button that shows or hides them,
and replies are hidden at first under a comment with more than 8 of them.

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Effect
import Evergreen.V29.HackerNews.Types exposing (Comment(..), Post, PostId(..), Span)
import Evergreen.V29.Sprite exposing (Font(..), FontSize(..), Style(..))
import Evergreen.V29.Ui exposing (Element)
import Evergreen.V29.UiId exposing (UiId(..))
import Evergreen.V29.Units exposing (UiPixels)
import Hex
import SeqDict exposing (SeqDict)


type alias Model =
    { data : HackerNewsState
    , page : Page

    -- The comments of the last few posts opened, by post id. `opened` says when (it
    -- counts up from `openCount`), so the longest unopened can go when there are too many.
    , comments : SeqDict PostId { opened : Int, state : CommentsState }
    , openCount : Int
    , isOpen : Bool
    }


type HackerNewsState
    = NotLoading
    | Loading (Maybe (List Post))
    | Loaded (List Post)
    | LoadFailed Evergreen.V29.Effect.HttpError


{-| The list of posts, or one post's comments (in `comments`), with its title.
-}
type Page
    = PostsPage
    | CommentsPage PostId String


type CommentsState
    = CommentsLoading
    | CommentsLoaded (List Comment)
    | CommentsLoadFailed Evergreen.V29.Effect.HttpError



-- UPDATE
-- PARSING
-- VIEW
