module Evergreen.V64.AtChat.DmChannel exposing (..)

import Date exposing (Date)
import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.DmChannelId as DmChannelId
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Id as Id exposing (ChannelId, ChannelMessageId, GamePublicId, Id, ThreadMessageId, ThreadRouteWithMaybeMessage, UserId)
import Evergreen.V59.AtChat.IdArray as IdArray exposing (IdArray)
import Evergreen.V59.AtChat.SecretId as SecretId exposing (SecretId)
import Evergreen.V59.AtChat.SessionIdHash as SessionIdHash exposing (SessionIdHash)
import Evergreen.V59.AtChat.VisibleMessages as VisibleMessages exposing (PageRequest(..), VisibleMessages)
import Evergreen.V59.NonemptyDict exposing (NonemptyDict)
import Evergreen.V64.AtChat.Drawing as Drawing exposing (Drawing)
import Evergreen.V64.AtChat.Game as Game exposing (BackendGameData)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Message as Message exposing (Message)
import Evergreen.V64.AtChat.MessageArray as MessageArray exposing (MessageArray)
import Evergreen.V64.AtChat.Thread as Thread exposing (FrontendThread)
import Evergreen.V64.AtChat.UserSession as UserSession exposing (ChannelHeaderTab(..), ToBeFilledInByBackend(..))
import Evergreen.V64.AtChat.VisibleMessages as VisibleMessages
import Evergreen.V64.OneToOne exposing (OneToOne)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


type E2eeStatus
    = E2eeDisabled (Maybe ( Id UserId, Time.Posix ))
    | E2eeRequestedBy ( Id UserId, SessionIdHash )
    | E2eeDeclinedBy (Id UserId)
    | E2eeEnabled E2eeEnabledData


type alias E2eeEnabledData =
    { enabledAt : Time.Posix, requestedBy : ( Id UserId, SessionIdHash ) }


type alias DiscordFrontendDmChannel =
    { messages : MessageArray ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , lastTypedAt :
        SeqDict
            (Discord.Id Discord.UserId)
            { time : Time.Posix
            , messageIndex : Maybe (Id ChannelMessageId)
            }
    , members : NonemptyDict (Discord.Id Discord.UserId) { messagesSent : Int }
    , dateDividerDrawings : SeqDict Date (Drawing (Discord.Id Discord.UserId))
    }


type alias FrontendDmChannel =
    { messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , lastTypedAt : SeqDict (Id UserId) { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }
    , threads : SeqDict (Id ChannelMessageId) FrontendThread
    , games : SeqDict (Id ChannelMessageId) Game.MatchData
    , dateDividerDrawings : SeqDict Date (Drawing (Id UserId))
    , e2ee : E2eeStatus
    }


frontendInit : FrontendDmChannel
frontendInit =
    { messages = MessageArray.empty
    , visibleMessages = VisibleMessages.empty
    , lastTypedAt = SeqDict.empty
    , threads = SeqDict.empty
    , games = SeqDict.empty
    , dateDividerDrawings = SeqDict.empty
    , e2ee = E2eeDisabled Nothing
    }


{-| A page of a channel's messages, sent along with every match one of them replies to
something inside of. The line drawn above those replies needs the match to say what they
replied to.
-}
type alias LoadedMessages =
    { messages : SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Id UserId) (Id ChannelId))
    , repliedToMatches : SeqDict (Id ChannelMessageId) Game.LoadedMatch
    }
