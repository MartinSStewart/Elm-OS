module Evergreen.V64.AtChat.Thread exposing (..)

import Array exposing (Array)
import Date exposing (Date)
import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Id as Id exposing (ChannelId, Id, ThreadMessageId, ThreadRouteWithMaybeMessage, UserId)
import Evergreen.V59.AtChat.IdArray as IdArray exposing (IdArray)
import Evergreen.V59.AtChat.Slack as Slack
import Evergreen.V59.AtChat.VisibleMessages as VisibleMessages exposing (VisibleMessages)
import Evergreen.V64.AtChat.Drawing as Drawing
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Message as Message exposing (Message)
import Evergreen.V64.AtChat.MessageArray as MessageArray exposing (MessageArray)
import Evergreen.V64.AtChat.VisibleMessages as VisibleMessages
import SeqDict exposing (SeqDict)


type alias FrontendGenericThread userId channelId =
    { messages : MessageArray ThreadMessageId userId channelId
    , visibleMessages : VisibleMessages ThreadMessageId
    , dateDividerDrawings : SeqDict Date (Drawing.Drawing userId)
    }


type alias FrontendThread =
    { messages : MessageArray ThreadMessageId (Id UserId) (Id ChannelId)
    , visibleMessages : VisibleMessages ThreadMessageId
    , dateDividerDrawings : SeqDict Date (Drawing.Drawing (Id UserId))
    }


type alias DiscordFrontendThread =
    { messages : MessageArray ThreadMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)
    , visibleMessages : VisibleMessages ThreadMessageId
    , dateDividerDrawings : SeqDict Date (Drawing.Drawing (Discord.Id Discord.UserId))
    }


type alias SlackFrontendThread =
    FrontendGenericThread (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)


type alias LastTypedAt channelId =
    { channelId : channelId, threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }


frontendInit : FrontendGenericThread userId channelId
frontendInit =
    { messages = MessageArray.empty
    , visibleMessages = VisibleMessages.empty
    , dateDividerDrawings = SeqDict.empty
    }
