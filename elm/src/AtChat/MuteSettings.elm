module AtChat.MuteSettings exposing
    ( IsMuted(..)
    , Model
    , MutedChannel
    , MutedDiscordGuild
    , MutedGuild
    , MutedSlackWorkspace
    )

import AtChat.Discord as Discord
import AtChat.Id as Id exposing (ChannelId, ChannelMessageId, GuildId, Id, UserId)
import AtChat.Slack as Slack
import SeqDict exposing (SeqDict)


type alias Model =
    { mutedGuilds : SeqDict (Id GuildId) MutedGuild
    , mutedDms : SeqDict (Id UserId) MutedChannel
    , mutedDiscordGuilds : SeqDict (Discord.Id Discord.GuildId) MutedDiscordGuild
    , mutedDiscordDms : SeqDict (Discord.Id Discord.PrivateChannelId) IsMuted
    , mutedSlackWorkspaces : SeqDict (Slack.Id Slack.TeamId) MutedSlackWorkspace
    , mutedSlackDms : SeqDict (Slack.Id Slack.DmChannelId) MutedChannel
    }


type IsMuted
    = IsNotMuted
    | IsPartiallyMuted
    | IsFullyMuted


type alias MutedGuild =
    { mutedGuild : IsMuted
    , channels : SeqDict (Id ChannelId) MutedChannel
    }


type alias MutedChannel =
    { mutedChannel : IsMuted, mutedThreads : SeqDict (Id ChannelMessageId) IsMuted }


type alias MutedDiscordGuild =
    { mutedGuild : IsMuted
    , channels : SeqDict (Discord.Id Discord.ChannelId) MutedChannel
    }


type alias MutedSlackWorkspace =
    { mutedWorkspace : IsMuted
    , channels : SeqDict (Slack.Id Slack.ChannelId) MutedChannel
    }
