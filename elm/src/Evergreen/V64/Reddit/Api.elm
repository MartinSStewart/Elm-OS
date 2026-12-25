module Evergreen.V64.Reddit.Api exposing (..)

{-| Reddit's own JSON (the addresses its website has, with ".json"), which it only answers
for someone logged in: their `reddit_session` cookie goes with each request.

See <https://www.reddit.com/dev/api>

-}

import Evergreen.V63.Reddit.CommentId
import Evergreen.V63.Reddit.PostId
import Evergreen.V64.WebViewer.Types
import Json.Decode


type Sort
    = Hot
    | New
    | Top


type Listing
    = Home
    | Popular
    | Subreddit String


type Screen
    = ListingScreen Listing Sort
      -- A post and its comments, by its path ("/r/elm/comments/abc/title/"). A path that
      -- goes on to a comment's id shows that comment and the replies to it.
    | ThreadScreen String


type alias Post =
    { id : Evergreen.V63.Reddit.PostId.PostId
    , title : String
    , subreddit : String
    , author : String
    , score : Int
    , comments : Int
    , created : Int
    , permalink : String

    -- Where a link post goes; Nothing for a text post.
    , url : Maybe String
    , domain : String
    , flair : String
    , pinned : Bool

    -- Marked adult or spoiler: its pictures are only shown when asked for.
    , hidden : Maybe String
    , video : Bool
    , pictures : List Picture
    , body : List Evergreen.V64.WebViewer.Types.Block
    }


type alias Picture =
    { url : String, width : Int, height : Int }


type alias Comment =
    { id : Evergreen.V63.Reddit.CommentId.CommentId
    , author : String
    , score : Maybe Int
    , created : Int
    , depth : Int
    , pinned : Bool
    , body : List Evergreen.V64.WebViewer.Types.Block
    }


type CommentRow
    = CommentRow Comment
      -- Replies Reddit left out: how many (0 when it doesn't say), and the comment they
      -- are under (its id), at the depth they would be.
    | MoreReplies { count : Int, parent : Evergreen.V63.Reddit.CommentId.CommentId, depth : Int }



-- DECODING
