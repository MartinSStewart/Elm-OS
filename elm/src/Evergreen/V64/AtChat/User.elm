module Evergreen.V64.AtChat.User exposing (..)

import Array
import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.EmailAddress as EmailAddress exposing (EmailAddress)
import Evergreen.V59.AtChat.Emoji as Emoji exposing (EmojiConfig, EmojiOrCustomEmoji(..))
import Evergreen.V59.AtChat.Id as Id exposing (AnyGuildId, AnyGuildOrDmId(..), ChannelId, ChannelMessageId, CustomEmojiId, DiscordGuildOrDmId(..), GuildId, GuildOrDmId(..), Id, SlackGuildOrDmId(..), StickerId, ThreadMessageId, ThreadRoute(..), ThreadRouteWithMaybeMessage(..), ThreadRouteWithMessage(..), UserId, Viewing_ChannelId, Viewing_DiscordChannelId, Viewing_DmId, Viewing_SlackChannelId)
import Evergreen.V59.AtChat.MuteSettings as MuteSettings
import Evergreen.V59.AtChat.Pagination as Pagination exposing (PageId)
import Evergreen.V59.AtChat.PersonName as PersonName exposing (PersonName)
import Evergreen.V59.AtChat.Slack as Slack
import Evergreen.V59.AtChat.UserAgent as UserAgent exposing (UserAgent)
import Evergreen.V59.AtChat.UserColor as UserColor exposing (UserColor)
import Evergreen.V59.AtChat.X25519 as X25519
import Evergreen.V59.NonemptyDict exposing (NonemptyDict)
import Evergreen.V59.OneOrGreater exposing (OneOrGreater)
import Evergreen.V64.AtChat.CustomEmoji as CustomEmoji exposing (CustomEmojiData)
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (FileHash)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers as LinkedAndOtherDiscordUsers exposing (LinkedAndOtherDiscordUsers)
import Evergreen.V64.AtChat.RichText as RichText exposing (Domain)
import Evergreen.V64.AtChat.Sticker as Sticker exposing (StickerData)
import Evergreen.V64.AtChat.UserSession as UserSession exposing (SlackFrontendUser, UserSession)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


{-| Contains sensitive data that should only be accessible by admins, the backend, and the user themselves.
-}
type alias BackendUser =
    { name : PersonName
    , color : UserColor
    , isAdmin : Bool
    , email : BackendUserStatus
    , recentLoginEmails : List Time.Posix
    , lastLogPageViewed : Id PageId
    , createdAt : Time.Posix
    , emailNotifications : EmailNotifications
    , embedVisibility : EmbedVisibility
    , deletedMessageVisibility : DeletedMessageVisibility
    , lastEmailNotification : Time.Posix
    , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
    , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
    , lastDmViewed : LastDmViewed
    , lastChannelViewed : SeqDict (Id GuildId) ( Id ChannelId, ThreadRoute )
    , lastDiscordChannelViewed : SeqDict (Discord.Id Discord.GuildId) ( Discord.Id Discord.ChannelId, ThreadRoute )
    , lastSlackChannelViewed : SeqDict (Slack.Id Slack.TeamId) ( Slack.Id Slack.ChannelId, ThreadRoute )
    , icon : Maybe FileHash
    , notifyOnAllMessages : SeqSet (Id GuildId)
    , discordNotifyOnAllMessages : SeqSet (Discord.Id Discord.GuildId)
    , slackNotifyOnAllMessages : SeqSet (Slack.Id Slack.TeamId)
    , directMentions : SeqDict (Id GuildId) (NonemptyDict ( Id ChannelId, ThreadRoute ) OneOrGreater)
    , discordDirectMentions :
        SeqDict
            (Discord.Id Discord.GuildId)
            (NonemptyDict
                ( Discord.Id Discord.ChannelId
                , ThreadRoute
                )
                OneOrGreater
            )
    , slackDirectMentions :
        SeqDict
            (Slack.Id Slack.TeamId)
            (NonemptyDict
                ( Slack.Id Slack.ChannelId
                , ThreadRoute
                )
                OneOrGreater
            )
    , lastPushNotification : Maybe Time.Posix
    , linkDiscordAcknowledgementIsChecked : Bool
    , linkSlackAcknowledgementIsChecked : Bool
    , domainWhitelist : SeqSet Domain
    , emojiConfig : EmojiConfig
    , availableStickers : SeqSet (Id StickerId)
    , availableCustomEmojis : SeqSet (Id CustomEmojiId)
    , muteSettings : MuteSettings.Model
    , -- The public half of the key this account encrypts to. The private half is only
      -- ever shown to the user once, when they generate it, and is never sent here.
      publicKey : Maybe X25519.PublicKey
    , -- Whether the warning about losing your private key has been accepted. Kept on the
      -- account rather than per conversation so that it is only answered once.
      e2eeRisksAccepted : Bool
    , deleteAccountAt : Maybe Time.Posix
    , -- The order of the guild column. Guilds that aren't listed go after the ones that are.
      guildOrder : List AnyGuildId
    }


type BackendUserStatus
    = DeletedUser
    | UserHasEmail EmailAddress


type LastDmViewed
    = DmChannelLastViewed (Id UserId) ThreadRoute
    | DiscordDmChannelLastViewed (Discord.Id Discord.PrivateChannelId)
    | NoLastDmViewed


type alias FrontendCurrentUser =
    { name : PersonName
    , color : UserColor
    , isAdmin : Bool
    , email : EmailAddress
    , recentLoginEmails : List Time.Posix
    , lastLogPageViewed : Id PageId
    , createdAt : Time.Posix
    , emailNotifications : EmailNotifications
    , embedVisibility : EmbedVisibility
    , deletedMessageVisibility : DeletedMessageVisibility
    , lastEmailNotification : Time.Posix
    , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
    , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
    , lastDmViewed : LastDmViewed
    , lastChannelViewed : SeqDict (Id GuildId) ( Id ChannelId, ThreadRoute )
    , lastDiscordChannelViewed : SeqDict (Discord.Id Discord.GuildId) ( Discord.Id Discord.ChannelId, ThreadRoute )
    , lastSlackChannelViewed : SeqDict (Slack.Id Slack.TeamId) ( Slack.Id Slack.ChannelId, ThreadRoute )
    , icon : Maybe FileHash
    , notifyOnAllMessages : SeqSet (Id GuildId)
    , discordNotifyOnAllMessages : SeqSet (Discord.Id Discord.GuildId)
    , slackNotifyOnAllMessages : SeqSet (Slack.Id Slack.TeamId)
    , directMentions : SeqDict (Id GuildId) (NonemptyDict ( Id ChannelId, ThreadRoute ) OneOrGreater)
    , discordDirectMentions :
        SeqDict
            (Discord.Id Discord.GuildId)
            (NonemptyDict
                ( Discord.Id Discord.ChannelId
                , ThreadRoute
                )
                OneOrGreater
            )
    , slackDirectMentions :
        SeqDict
            (Slack.Id Slack.TeamId)
            (NonemptyDict
                ( Slack.Id Slack.ChannelId
                , ThreadRoute
                )
                OneOrGreater
            )
    , lastPushNotification : Maybe Time.Posix
    , linkDiscordAcknowledgementIsChecked : Bool
    , linkSlackAcknowledgementIsChecked : Bool
    , domainWhitelist : SeqSet Domain
    , emojiConfig : EmojiConfig
    , availableStickers : SeqSet (Id StickerId)
    , availableCustomEmojis : SeqSet (Id CustomEmojiId)
    , muteSettings : MuteSettings.Model
    , publicKey : Maybe X25519.PublicKey
    , e2eeRisksAccepted : Bool
    , deleteAccountAt : Maybe Time.Posix
    , -- The order of the guild column. Guilds that aren't listed go after the ones that are.
      guildOrder : List AnyGuildId
    }


type NotificationLevel
    = NotifyOnEveryMessage
    | NotifyOnMention


type EmailNotifications
    = NeverNotifyMe
    | NotifyMeWhenMentioned


type EmbedVisibility
    = ShowEmbeds
    | HideEmbeds


type DeletedMessageVisibility
    = ShowDeletedMessages
    | HideDeletedMessages


{-| User containing only publicly visible data
-}
type alias FrontendUser =
    { name : PersonName
    , color : UserColor
    , icon : Maybe FileHash
    , publicKey : Maybe X25519.PublicKey
    }


type alias LocalUser =
    { session : UserSession
    , currentlyViewing : UserSession.Viewing
    , user : FrontendCurrentUser
    , otherUsers : SeqDict (Id UserId) FrontendUser
    , discordUsers : LinkedAndOtherDiscordUsers
    , slackUsers : SeqDict (Slack.Id Slack.UserId) SlackFrontendUser
    , linkedSlackUsers : SeqDict (Slack.Id Slack.UserId) (Slack.Id Slack.TeamId)
    , slackUsersNeedingAuth : SeqSet (Slack.Id Slack.UserId)
    , -- This data is redundant as it already exists in FrontendLoading and FrontendLoaded. We need it here anyway to reduce the number of parameters passed into messageView so lazy rendering is possible.
      timezone : Time.Zone
    , userAgent : UserAgent
    , stickers : SeqDict (Id StickerId) StickerData
    , customEmojis : SeqDict (Id CustomEmojiId) CustomEmojiData
    }
