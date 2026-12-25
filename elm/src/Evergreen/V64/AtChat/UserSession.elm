module Evergreen.V64.AtChat.UserSession exposing (..)

import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.Effect.Http as Http
import Evergreen.V59.AtChat.Effect.Lamdera exposing (ClientId)
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Id as Id exposing (AnyGuildOrDmId(..), ChannelId, ChannelMessageId, DiscordGuildOrDmId(..), GuildId, GuildOrDmId(..), Id, QuestionId, SlackGuildOrDmId(..), ThreadMessageId, ThreadRoute(..), UserId, Viewing_ChannelId, Viewing_ChannelThreadId, Viewing_DiscordChannelId, Viewing_DiscordChannelThreadId, Viewing_DiscordDmId, Viewing_DmId, Viewing_DmThreadId, Viewing_SlackChannelId, Viewing_SlackDmId)
import Evergreen.V59.AtChat.IdArray as IdArray exposing (IdArray)
import Evergreen.V59.AtChat.PersonName as PersonName exposing (PersonName)
import Evergreen.V59.AtChat.Ports as Ports exposing (SubscribeData)
import Evergreen.V59.AtChat.SessionIdHash as SessionIdHash exposing (SessionIdHash)
import Evergreen.V59.AtChat.Slack as Slack
import Evergreen.V59.AtChat.UserAgent as UserAgent exposing (UserAgent)
import Evergreen.V59.AtChat.UserColor as UserColor exposing (UserColor)
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (FileHash, FileId, FileStatus)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Message as Message exposing (Message, RepliedToGame)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


type alias UserSession =
    { userId : Id UserId
    , notificationMode : NotificationMode
    , pushSubscription : PushSubscription
    , userAgent : UserAgent
    , sessionIdHash : SessionIdHash
    , signedInAt : Time.Posix
    , lastClientDisconnect : Maybe Time.Posix
    , expandedUserOptions : SeqSet UserOptionSection
    , savedSheepGameQuestions : IdArray QuestionId SheepGameQuestion
    , lastViewedGuild : Maybe LastViewedGuild
    }


type LastViewedGuild
    = LastViewedGuild (Id GuildId)
    | LastViewedDiscordGuild (Discord.Id Discord.GuildId)
    | LastViewedSlackWorkspace (Slack.Id Slack.TeamId)


type alias SheepGameQuestion =
    { text : String, attachedFiles : SeqDict (Id FileId) FileStatus }


type UserOptionSection
    = UserOption_TwoFactorAuthentication
    | UserOption_Settings
    | UserOption_WhitelistedDomains
    | UserOption_E2ee
    | UserOption_Discord
    | UserOption_ConnectedDevices
    | UserOption_Debug
    | UserOption_Privacy
    | UserOption_Slack
    | UserOption_GuildOrder


type alias FrontendUserSession =
    { notificationMode : NotificationMode
    , currentlyViewing : SeqDict ClientId Viewing
    , userAgent : UserAgent
    , lastActiveAt : Time.Posix
    }


type ChannelHeaderTab
    = ChannelHeaderTab_VoiceChat
    | ChannelHeaderTab_Games (Maybe (Id ChannelMessageId)) (Maybe RepliedToGame)
    | ChannelHeaderTab_ChannelDescription
    | ChannelHeaderTab_Draw


type PushSubscription
    = NotSubscribed
    | Subscribed SubscribeData Time.Posix
    | SubscriptionError SubscribeData Http.Error
    | SubscriptionJsException String Time.Posix


type NotificationMode
    = NoNotifications
    | NotifyWhenRunning
    | PushNotifications


type Viewing
    = Viewing_Dm Viewing_DmData
    | Viewing_DmThread Viewing_DmThreadData
    | Viewing_DiscordDm Viewing_DiscordDmData
    | Viewing_Channel Viewing_ChannelData
    | Viewing_ChannelThread Viewing_ChannelThreadData
    | Viewing_DiscordChannel Viewing_DiscordChannelData
    | Viewing_DiscordChannelThread Viewing_DiscordChannelThreadData
    | Viewing_SlackChannel Viewing_SlackChannelData
    | Viewing_SlackChannelThread Viewing_SlackChannelThreadData
    | Viewing_SlackDm Viewing_SlackDmData
    | Viewing_SlackDmThread Viewing_SlackDmThreadData
    | Viewing_None
    | Viewing_Overview


type PreviouslyLastViewedMessage messageId
    = DontCare
    | PreviouslyLastViewedMessage (Id messageId)


type alias Viewing_DmData =
    { id : Viewing_DmId
    , channelHeaderTab : Maybe ChannelHeaderTab
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ChannelMessageId
    }


type alias Viewing_DmThreadData =
    { id : Viewing_DmThreadId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ThreadMessageId
    }


type alias Viewing_DiscordDmData =
    { id : Viewing_DiscordDmId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ChannelMessageId
    }


type alias Viewing_ChannelData =
    { id : Viewing_ChannelId
    , channelHeaderTab : Maybe ChannelHeaderTab
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ChannelMessageId
    }


type alias Viewing_ChannelThreadData =
    { id : Viewing_ChannelThreadId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ThreadMessageId
    }


type alias Viewing_DiscordChannelData =
    { id : Viewing_DiscordChannelId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ChannelMessageId
    }


type alias Viewing_SlackChannelData =
    { id : Viewing_SlackChannelId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ChannelMessageId
    }


type alias Viewing_SlackDmData =
    { id : Viewing_SlackDmId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ChannelMessageId
    }


type alias Viewing_SlackChannelThreadData =
    { id : Viewing_SlackChannelId
    , threadId : Id ChannelMessageId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ThreadMessageId
    }


type alias Viewing_SlackDmThreadData =
    { id : Viewing_SlackDmId
    , threadId : Id ChannelMessageId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ThreadMessageId
    }


type alias Viewing_DiscordChannelThreadData =
    { id : Viewing_DiscordChannelThreadId
    , previouslyLastViewedMessage : PreviouslyLastViewedMessage ThreadMessageId
    }


{-| What the unread overview needs from the backend: the unread messages of every channel
the user hasn't read to the end, keyed by the index they sit at in that channel. Only the
newest `unreadOverviewMessageLimit` messages of a channel are included, since a channel
that has gone unread for a long time can hold thousands of them.

The frontend holds the newest message of every channel already, but nothing older than
that for channels the user hasn't opened, and it never has the Discord users of a guild
it isn't looking at, so those come along too.

The threads of a channel are unread separately from the channel itself, so they come
along as well, keyed by the message they were started from. Discord DM channels can't
contain threads, so there's nothing to send for those.

-}
type alias UnreadOverviewData =
    { guildChannels :
        SeqDict
            ( Id GuildId, Id ChannelId )
            (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Id UserId) (Id ChannelId)))
    , guildThreads :
        SeqDict
            ( Id GuildId, Id ChannelId, Id ChannelMessageId )
            (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Id UserId) (Id ChannelId)))
    , dmChannels : SeqDict (Id UserId) (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Id UserId) (Id ChannelId)))
    , dmThreads :
        SeqDict
            ( Id UserId, Id ChannelMessageId )
            (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Id UserId) (Id ChannelId)))
    , discordGuildChannels :
        SeqDict
            ( Discord.Id Discord.GuildId, Discord.Id Discord.ChannelId )
            (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)))
    , discordGuildThreads :
        SeqDict
            ( Discord.Id Discord.GuildId, Discord.Id Discord.ChannelId, Id ChannelMessageId )
            (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)))
    , discordDmChannels :
        SeqDict
            (Discord.Id Discord.PrivateChannelId)
            (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)))
    , discordUsers : SeqDict (Discord.Id Discord.UserId) DiscordFrontendUser
    , slackChannels :
        SeqDict
            ( Slack.Id Slack.TeamId, Slack.Id Slack.ChannelId )
            (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)))
    , slackThreads :
        SeqDict
            ( Slack.Id Slack.TeamId, Slack.Id Slack.ChannelId, Id ChannelMessageId )
            (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)))
    , slackDmChannels :
        SeqDict
            (Slack.Id Slack.DmChannelId)
            (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)))
    , slackDmThreads :
        SeqDict
            ( Slack.Id Slack.DmChannelId, Id ChannelMessageId )
            (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)))
    }


type alias ViewDiscordGuildData messageId =
    { messages : SeqDict (Id messageId) (Message messageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))
    , newUsers : SeqDict (Discord.Id Discord.UserId) DiscordFrontendUser
    }


type alias SlackFrontendUser =
    { name : PersonName
    , icon : Maybe FileHash
    , color : UserColor
    , teamId : Slack.Id Slack.TeamId
    }


type alias DiscordFrontendUser =
    { name : PersonName
    , icon : Maybe FileHash
    , color : UserColor
    }


type ToBeFilledInByBackend a
    = EmptyPlaceholder
    | FilledInByBackend a
