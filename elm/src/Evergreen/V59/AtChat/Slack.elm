module Evergreen.V59.AtChat.Slack exposing (..)

import Evergreen.V59.Nonempty exposing (Nonempty(..))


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
