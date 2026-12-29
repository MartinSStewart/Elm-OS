module Evergreen.V65.AtChat.Id exposing (..)

import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.Slack as Slack
import SeqDict exposing (SeqDict)


type GuildOrDmId
    = GuildOrDmId_Guild Viewing_ChannelId
    | GuildOrDmId_Dm Viewing_DmId


type DiscordGuildOrDmId
    = DiscordGuildOrDmId_Guild Viewing_DiscordChannelId
    | DiscordGuildOrDmId_Dm Viewing_DiscordDmId


type SlackGuildOrDmId
    = SlackGuildOrDmId_Workspace Viewing_SlackChannelId
    | SlackGuildOrDmId_Dm Viewing_SlackDmId


type alias Viewing_DmId =
    { otherUserId : Id UserId
    }


type alias Viewing_DmThreadId =
    { otherUserId : Id UserId
    , threadId : Id ChannelMessageId
    }


type alias Viewing_DiscordDmId =
    { currentUserId : Discord.Id Discord.UserId
    , channelId : Discord.Id Discord.PrivateChannelId
    }


type alias Viewing_SlackDmId =
    { currentUserId : Slack.Id Slack.UserId
    , channelId : Slack.Id Slack.DmChannelId
    }


type alias Viewing_ChannelId =
    { guildId : Id GuildId
    , channelId : Id ChannelId
    }


type alias Viewing_ChannelThreadId =
    { guildId : Id GuildId
    , channelId : Id ChannelId
    , threadId : Id ChannelMessageId
    }


type alias Viewing_DiscordChannelId =
    { guildId : Discord.Id Discord.GuildId
    , channelId : Discord.Id Discord.ChannelId
    , currentUserId : Discord.Id Discord.UserId
    }


type alias Viewing_DiscordChannelThreadId =
    { guildId : Discord.Id Discord.GuildId
    , channelId : Discord.Id Discord.ChannelId
    , currentUserId : Discord.Id Discord.UserId
    , threadId : Id ChannelMessageId
    }


type alias Viewing_SlackChannelId =
    { teamId : Slack.Id Slack.TeamId
    , channelId : Slack.Id Slack.ChannelId
    , currentUserId : Slack.Id Slack.UserId
    }


{-| A guild, Discord guild or Slack workspace, as listed in the guild column.
-}
type AnyGuildId
    = AnyGuild_Guild (Id GuildId)
    | AnyGuild_Discord (Discord.Id Discord.GuildId)
    | AnyGuild_Slack (Slack.Id Slack.TeamId)


type AnyGuildOrDmId
    = GuildOrDmId GuildOrDmId
    | DiscordGuildOrDmId DiscordGuildOrDmId
    | SlackGuildOrDmId SlackGuildOrDmId


type ThreadRoute
    = NoThread
    | ViewThread (Id ChannelMessageId)


type ThreadRouteWithMessage
    = NoThreadWithMessage (Id ChannelMessageId)
    | ViewThreadWithMessage (Id ChannelMessageId) (Id ThreadMessageId)


type ThreadRouteWithMaybeMessage
    = NoThreadWithMaybeMessage (Maybe (Id ChannelMessageId))
    | ViewThreadWithMaybeMessage (Id ChannelMessageId) (Maybe (Id ThreadMessageId))


type UserId
    = UserId Never


type GuildId
    = GuildId Never


type ChannelId
    = ChannelId Never


type ChannelMessageId
    = ChannelMessageId Never


type ThreadMessageId
    = ThreadMessageId Never


type InviteLinkId
    = InviteLinkId Never


type QuestionId
    = QuestionId Never


type StickerId
    = StickerId Never


type CustomEmojiId
    = CustomEmojiId Never


type GamePublicId
    = GoMatchPublicId Never


{-| OpaqueVariants
-}
type Id a
    = Id Int


fromInt : Int -> Id a
fromInt =
    Id
