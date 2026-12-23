module Evergreen.V59.AtChat.Log exposing (..)

import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.Effect.Http as Http
import Evergreen.V59.AtChat.EmailAddress as EmailAddress exposing (EmailAddress)
import Evergreen.V59.AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji(..))
import Evergreen.V59.AtChat.Id as Id exposing (ChannelMessageId, CustomEmojiId, Id, SlackGuildOrDmId(..), StickerId, ThreadRouteWithMaybeMessage, ThreadRouteWithMessage, UserId)
import Evergreen.V59.AtChat.Postmark as Postmark
import Evergreen.V59.AtChat.Slack as Slack
import Evergreen.V59.Nonempty exposing (Nonempty)


type Log
    = LoginEmail (Result Postmark.SendEmailError ()) EmailAddress
    | FailedToSendNotificationEmail Postmark.SendEmailError EmailAddress
    | LoginsRateLimited (Id UserId)
    | ChangedUsers (Id UserId)
    | SendLogErrorEmailFailed Postmark.SendEmailError EmailAddress
    | PushNotificationError (Id UserId) Http.Error
    | FailedToDeleteDiscordGuildMessage (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage (Discord.Id Discord.MessageId) Discord.HttpError
    | FailedToDeleteDiscordDmMessage (Discord.Id Discord.PrivateChannelId) (Id ChannelMessageId) (Discord.Id Discord.MessageId) Discord.HttpError
    | FailedToEditDiscordGuildMessage (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage (Discord.Id Discord.MessageId) Discord.HttpError
    | FailedToEditDiscordDmMessage (Discord.Id Discord.PrivateChannelId) (Id ChannelMessageId) (Discord.Id Discord.MessageId) Discord.HttpError
    | FailedToAddReactionToDiscordGuildMessage (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage (Discord.Id Discord.MessageId) EmojiOrCustomEmoji Discord.HttpError
    | FailedToAddReactionToDiscordDmMessage (Discord.Id Discord.PrivateChannelId) (Id ChannelMessageId) (Discord.Id Discord.MessageId) EmojiOrCustomEmoji Discord.HttpError
    | FailedToRemoveReactionToDiscordGuildMessage (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage (Discord.Id Discord.MessageId) EmojiOrCustomEmoji Discord.HttpError
    | FailedToRemoveReactionToDiscordDmMessage (Discord.Id Discord.PrivateChannelId) (Id ChannelMessageId) (Discord.Id Discord.MessageId) EmojiOrCustomEmoji Discord.HttpError
    | FailedToLoadDiscordUserData (Discord.Id Discord.UserId) Discord.HttpError
    | FailedToSendDiscordGuildMessage (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMaybeMessage Discord.HttpError
    | FailedToSendDiscordDmMessage (Discord.Id Discord.UserId) (Discord.Id Discord.PrivateChannelId) Discord.HttpError
    | FailedToGetDiscordUserAvatars Discord.HttpError
    | FailedToParseDiscordWebsocket (Maybe String) String
    | FailedToGetDataForJoinedOrCreatedDiscordGuild (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) Discord.HttpError
    | FailedToReloadDiscordGuild (Discord.Id Discord.GuildId) Discord.HttpError
    | EmptyDiscordMessage String
    | FailedToLoadDiscordGuildStickers (Nonempty ( Id StickerId, Http.Error )) Int
    | FailedToLoadDiscordStandardStickerPacks Discord.HttpError
    | FailedToLoadDiscordGuildCustomEmojis (Nonempty ( Id CustomEmojiId, Http.Error )) Int
    | FailedToGenerateScheduledBackup Http.Error Int
    | FailedToRegenerateServerSecret Http.Error
    | FailedToDeleteOrphanedFiles Http.Error
    | FailedToLoadSlackConversations (Slack.Id Slack.TeamId) Slack.HttpError
    | FailedToLoadSlackCustomEmojis (Slack.Id Slack.TeamId) (Nonempty ( Id CustomEmojiId, Http.Error )) Int
    | FailedToSendSlackMessage SlackGuildOrDmId Slack.HttpError
    | FailedToChangeSlackReaction SlackGuildOrDmId Slack.HttpError
    | FailedToDeleteSlackMessage SlackGuildOrDmId Slack.HttpError
    | FailedToEditSlackMessage SlackGuildOrDmId Slack.HttpError
    | ReceivedTypeThatIsAlwaysInvalid
    | DeletedLog
