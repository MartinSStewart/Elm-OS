module Evergreen.V69.Reddit.Messages exposing (..)

{-| A person's messages on Reddit, of both kinds. Read only.

  - The private messages of before 2025, when Reddit replaced them with chat: its JSON
    still has them in the boxes `messages` and `sent`, for the login cookie.
  - Chat, which is a Matrix server of Reddit's own. The cookie gets a token from
    reddit.com (as its chat page does), the chat server takes that token for a login of
    its own, and then Matrix's "sync" gives the chats.

See <https://spec.matrix.org/latest/client-server-api/>

-}

import Evergreen.V69.WebViewer.Types
import Json.Decode
import Json.Encode
import SeqDict exposing (SeqDict)
import SeqSet



-- PRIVATE MESSAGES


type MessageId
    = MessageId String


type alias PrivateMessage =
    { id : MessageId

    -- The first message of the conversation this one is in (its own id for that one).
    , first : MessageId
    , subject : String

    -- Names of users, or "r/name" for a subreddit's.
    , from : String
    , to : String
    , created : Int
    , body : List Evergreen.V69.WebViewer.Types.Block
    }



-- CHAT


type RoomId
    = RoomId String


type UserId
    = UserId String


type EventId
    = EventId String


{-| What the chat server gave for the token: kept, so that each look doesn't log in anew.
-}
type alias ChatLogin =
    { accessToken : String, userId : UserId }


type alias ChatMessage =
    { id : EventId
    , sender : UserId

    -- Seconds since 1970.
    , sent : Int
    , text : String
    }


type alias Room =
    { name : Maybe String
    , members : SeqDict UserId String

    -- Who else is in it, when the server says so without listing the members.
    , heroes : List UserId

    -- The oldest first.
    , messages : List ChatMessage

    -- What gets the messages before these; Nothing when these are from the start.
    , before : Maybe String

    -- A message request, not accepted yet.
    , invited : Bool
    }


emptyRoom : Room
emptyRoom =
    { name = Nothing, members = SeqDict.empty, heroes = [], messages = [], before = Nothing, invited = False }
