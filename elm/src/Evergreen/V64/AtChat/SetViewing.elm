module Evergreen.V64.AtChat.SetViewing exposing (..)

import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.Id as Id exposing (ChannelId, ChannelMessageId, Id, ThreadMessageId, UserId)
import Evergreen.V59.AtChat.Slack as Slack
import Evergreen.V64.AtChat.DmChannel as DmChannel
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Message as Message exposing (Message)
import Evergreen.V64.AtChat.UserSession as UserSession exposing (ToBeFilledInByBackend, UnreadOverviewData, ViewDiscordGuildData, Viewing(..), Viewing_ChannelData, Viewing_ChannelThreadData, Viewing_DiscordChannelData, Viewing_DiscordChannelThreadData, Viewing_DiscordDmData, Viewing_DmData, Viewing_DmThreadData, Viewing_SlackChannelData, Viewing_SlackChannelThreadData, Viewing_SlackDmData, Viewing_SlackDmThreadData)
import SeqDict exposing (SeqDict)


type SetViewing
    = ViewDm Viewing_DmData (ToBeFilledInByBackend DmChannel.LoadedMessages)
    | ViewDmThread Viewing_DmThreadData (ToBeFilledInByBackend (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Id UserId) (Id ChannelId))))
    | ViewDiscordDm Viewing_DiscordDmData (ToBeFilledInByBackend (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))))
    | ViewChannel Viewing_ChannelData (ToBeFilledInByBackend DmChannel.LoadedMessages)
    | ViewChannelThread Viewing_ChannelThreadData (ToBeFilledInByBackend (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Id UserId) (Id ChannelId))))
    | ViewDiscordChannel Viewing_DiscordChannelData (ToBeFilledInByBackend (ViewDiscordGuildData ChannelMessageId))
    | ViewDiscordChannelThread Viewing_DiscordChannelThreadData (ToBeFilledInByBackend (ViewDiscordGuildData ThreadMessageId))
    | ViewSlackChannel Viewing_SlackChannelData (ToBeFilledInByBackend (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))))
    | ViewSlackDm Viewing_SlackDmData (ToBeFilledInByBackend (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))))
    | ViewSlackChannelThread Viewing_SlackChannelThreadData (ToBeFilledInByBackend (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))))
    | ViewSlackDmThread Viewing_SlackDmThreadData (ToBeFilledInByBackend (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))))
    | StopViewingChannel
    | ViewOverview (ToBeFilledInByBackend UnreadOverviewData)
