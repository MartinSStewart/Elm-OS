module Evergreen.V64.AtChat.Id exposing (..)

import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.Id exposing (AnyGuildId(..), AnyGuildOrDmId(..), ChannelId(..), ChannelMessageId(..), CustomEmojiId(..), DiscordGuildOrDmId(..), GamePublicId(..), GuildId(..), GuildOrDmId(..), Id(..), InviteLinkId(..), QuestionId(..), SlackGuildOrDmId(..), StickerId(..), ThreadMessageId(..), ThreadRoute(..), ThreadRouteWithMaybeMessage(..), ThreadRouteWithMessage(..), UserId(..), Viewing_ChannelId, Viewing_ChannelThreadId, Viewing_DiscordChannelId, Viewing_DiscordChannelThreadId, Viewing_DiscordDmId, Viewing_DmId, Viewing_DmThreadId, Viewing_SlackChannelId, Viewing_SlackDmId)
import Evergreen.V59.AtChat.Slack as Slack
import SeqDict exposing (SeqDict)


fromInt : Int -> Id a
fromInt =
    Id
