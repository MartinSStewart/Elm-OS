module AtChat.Slack exposing
    ( ChannelId(..)
    , DmChannelId(..)
    , HttpError(..)
    , Id(..)
    , SlackCookie(..)
    , SlackData
    , SlackToken(..)
    , TeamId(..)
    , UserId(..)
    )

import AtChat.List.Nonempty exposing (Nonempty(..))


{-| OpaqueVariants
-}
type SlackToken
    = SlackToken String


{-| OpaqueVariants
-}
type SlackCookie
    = SlackCookie String


type alias SlackData =
    { cookie : SlackCookie
    , tokens : Nonempty SlackToken
    }


type Id a
    = Id String


type UserId
    = UserId Never


type TeamId
    = TeamId Never


type ChannelId
    = ChannelId Never


type DmChannelId
    = DmChannelId Never


type HttpError
    = SlackError String
    | RateLimited
    | BadStatus Int String
    | BadBody String
    | Timeout
    | NetworkError
    | BadUrl String
