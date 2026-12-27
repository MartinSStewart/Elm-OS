module Evergreen.V69.Reddit.Api exposing (..)

{-| Reddit's own JSON (the addresses its website has, with ".json"), which it only answers
for someone logged in: their `reddit_session` cookie goes with each request.

Since November 2026 it refuses (403) a login cookie the sorted listings as JSON ("hot.json"
and the like). So a listing is read in two steps: old.reddit.com's page says which posts it
holds (`readListingPage`), and they are then asked for by name (`postsUrl`).

See <https://www.reddit.com/dev/api>

-}

import Evergreen.V63.Reddit.CommentId
import Evergreen.V63.Reddit.PostId
import Evergreen.V69.Reddit.Messages
import Evergreen.V69.WebViewer.Types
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
      -- The chats, one of them, the old private messages' conversations, and one of those.
    | ChatsScreen
    | ChatScreen Evergreen.V69.Reddit.Messages.RoomId
    | OldMessagesScreen
    | OldMessageScreen Evergreen.V69.Reddit.Messages.MessageId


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
    , body : List Evergreen.V69.WebViewer.Types.Block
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
    , body : List Evergreen.V69.WebViewer.Types.Block
    }


type CommentRow
    = CommentRow Comment
      -- Replies Reddit left out: how many (0 when it doesn't say), and the comment they
      -- are under (its id), at the depth they would be.
    | MoreReplies { count : Int, parent : Evergreen.V63.Reddit.CommentId.CommentId, depth : Int }



-- DECODING
