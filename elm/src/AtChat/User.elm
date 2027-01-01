module AtChat.User exposing
    ( BackendUser
    , BackendUserStatus(..)
    , DeletedMessageVisibility(..)
    , EmailNotifications(..)
    , EmbedVisibility(..)
    , FrontendCurrentUser
    , FrontendUser
    , LastDmViewed(..)
    , LocalUser
    , NotificationLevel(..)
    , addDirectMention
    , addDirectMentionHelper
    , addDiscordDirectMention
    , addNewCustomEmojis
    , addNewStickers
    , addRecentlyUsedEmoji
    , addRecentlyUsedEmojis
    , addSlackDirectMention
    , allUsers
    , backendToFrontendForUser
    , missingName
    , privateKeyForAccount
    , setColor
    , setDiscordGuildNotificationLevel
    , setGuildNotificationLevel
    , setIcon
    , setLastChannelViewed
    , setLastDiscordChannelViewed
    , setLastDiscordDmViewed
    , setLastDmViewed
    , setLastSlackChannelViewed
    , setLastViewedMessage
    , setName
    , setSlackWorkspaceNotificationLevel
    , toString
    )

import Array
import AtChat.CustomEmoji as CustomEmoji exposing (CustomEmojiData)
import AtChat.Discord as Discord
import AtChat.Effect.Time as Time
import AtChat.EmailAddress as EmailAddress exposing (EmailAddress)
import AtChat.Emoji as Emoji exposing (EmojiConfig, EmojiOrCustomEmoji(..))
import AtChat.FileStatus as FileStatus exposing (FileHash)
import AtChat.Id as Id exposing (AnyGuildId, AnyGuildOrDmId(..), ChannelId, ChannelMessageId, CustomEmojiId, DiscordGuildOrDmId(..), GuildId, GuildOrDmId(..), Id, SlackGuildOrDmId(..), StickerId, ThreadMessageId, ThreadRoute(..), ThreadRouteWithMaybeMessage(..), ThreadRouteWithMessage(..), UserId, Viewing_ChannelId, Viewing_DiscordChannelId, Viewing_DmId, Viewing_SlackChannelId)
import AtChat.LinkedAndOtherDiscordUsers as LinkedAndOtherDiscordUsers exposing (LinkedAndOtherDiscordUsers)
import AtChat.MuteSettings as MuteSettings
import AtChat.Pagination as Pagination exposing (PageId)
import AtChat.PersonName as PersonName exposing (PersonName)
import AtChat.RichText as RichText exposing (Domain)
import AtChat.Slack as Slack
import AtChat.Sticker as Sticker exposing (StickerData)
import AtChat.UserAgent as UserAgent exposing (UserAgent)
import AtChat.UserColor as UserColor exposing (UserColor)
import AtChat.UserSession as UserSession exposing (SlackFrontendUser, UserSession)
import AtChat.X25519 as X25519
import NonemptyDict exposing (NonemptyDict)
import OneOrGreater exposing (OneOrGreater)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


missingName : String
missingName =
    "<missing>"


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


setLastViewedMessage :
    AnyGuildOrDmId
    -> ThreadRouteWithMessage
    ->
        { b
            | lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
        }
    ->
        { b
            | lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
        }
setLastViewedMessage guildOrDmId threadRoute user =
    case threadRoute of
        ViewThreadWithMessage threadMessageId messageId ->
            { user
                | lastViewedThreadMessage =
                    SeqDict.insert ( guildOrDmId, threadMessageId ) messageId user.lastViewedThreadMessage
            }

        NoThreadWithMessage messageId ->
            { user | lastViewedMessage = SeqDict.insert guildOrDmId messageId user.lastViewedMessage }


addRecentlyUsedEmoji : EmojiOrCustomEmoji -> { a | emojiConfig : EmojiConfig } -> { a | emojiConfig : EmojiConfig }
addRecentlyUsedEmoji emoji user =
    let
        emojiConfig =
            user.emojiConfig

        count =
            Array.length emojiConfig.lastUsedEmojis
    in
    { user
        | emojiConfig =
            { emojiConfig
                | lastUsedEmojis =
                    if count > 50 then
                        Array.push emoji (Array.slice (count - 20) count emojiConfig.lastUsedEmojis)

                    else
                        Array.push emoji emojiConfig.lastUsedEmojis
            }
    }


addRecentlyUsedEmojis :
    List EmojiOrCustomEmoji
    -> { a | emojiConfig : EmojiConfig }
    -> { a | emojiConfig : EmojiConfig }
addRecentlyUsedEmojis emojis user =
    List.foldl addRecentlyUsedEmoji user emojis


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


{-| Read a private key someone has typed in and check it is the one that goes with this
account's public key.

The key is never stored: it is turned into a shared secret and dropped. That means it has
to be asked for again on another device or after a reload, which is the trade for not
keeping it anywhere a script could read it.

-}
privateKeyForAccount : String -> { a | publicKey : Maybe X25519.PublicKey } -> Result String X25519.PrivateKey
privateKeyForAccount text user =
    case user.publicKey of
        Nothing ->
            Err "This account doesn't have a key pair yet"

        Just publicKey ->
            case X25519.privateKeyFromString (String.trim text) of
                Ok privateKey ->
                    if X25519.toPublicKey privateKey == publicKey then
                        Ok privateKey

                    else
                        Err "That isn't the private key for this account"

                Err error ->
                    Err error


type NotificationLevel
    = NotifyOnEveryMessage
    | NotifyOnMention


addDirectMention :
    Id GuildId
    -> Id ChannelId
    -> ThreadRoute
    -> { a | directMentions : SeqDict (Id GuildId) (NonemptyDict ( Id ChannelId, ThreadRoute ) OneOrGreater) }
    -> { a | directMentions : SeqDict (Id GuildId) (NonemptyDict ( Id ChannelId, ThreadRoute ) OneOrGreater) }
addDirectMention guildId channelId threadRoute user =
    { user | directMentions = addDirectMentionHelper guildId channelId threadRoute user.directMentions }


addNewStickers :
    SeqDict (Id StickerId) StickerData
    -> { a | availableStickers : SeqSet (Id StickerId) }
    -> { a | availableStickers : SeqSet (Id StickerId) }
addNewStickers stickers user =
    { user | availableStickers = SeqDict.keys stickers |> SeqSet.fromList |> SeqSet.union user.availableStickers }


addNewCustomEmojis :
    SeqDict (Id CustomEmojiId) CustomEmojiData
    -> { a | availableCustomEmojis : SeqSet (Id CustomEmojiId) }
    -> { a | availableCustomEmojis : SeqSet (Id CustomEmojiId) }
addNewCustomEmojis customEmojis user =
    { user
        | availableCustomEmojis =
            SeqDict.keys customEmojis
                |> SeqSet.fromList
                |> SeqSet.union user.availableCustomEmojis
    }


addDiscordDirectMention :
    Discord.Id Discord.GuildId
    -> Discord.Id Discord.ChannelId
    -> ThreadRoute
    ->
        { a
            | discordDirectMentions :
                SeqDict
                    (Discord.Id Discord.GuildId)
                    (NonemptyDict
                        ( Discord.Id Discord.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
        }
    ->
        { a
            | discordDirectMentions :
                SeqDict
                    (Discord.Id Discord.GuildId)
                    (NonemptyDict
                        ( Discord.Id Discord.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
        }
addDiscordDirectMention guildId channelId threadRoute user =
    { user | discordDirectMentions = addDirectMentionHelper guildId channelId threadRoute user.discordDirectMentions }


addSlackDirectMention :
    Slack.Id Slack.TeamId
    -> Slack.Id Slack.ChannelId
    -> ThreadRoute
    ->
        { a
            | slackDirectMentions :
                SeqDict
                    (Slack.Id Slack.TeamId)
                    (NonemptyDict
                        ( Slack.Id Slack.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
        }
    ->
        { a
            | slackDirectMentions :
                SeqDict
                    (Slack.Id Slack.TeamId)
                    (NonemptyDict
                        ( Slack.Id Slack.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
        }
addSlackDirectMention teamId channelId threadRoute user =
    { user | slackDirectMentions = addDirectMentionHelper teamId channelId threadRoute user.slackDirectMentions }


addDirectMentionHelper :
    guildId
    -> channelId
    -> ThreadRoute
    -> SeqDict guildId (NonemptyDict ( channelId, ThreadRoute ) OneOrGreater)
    -> SeqDict guildId (NonemptyDict ( channelId, ThreadRoute ) OneOrGreater)
addDirectMentionHelper guildId channelId threadRoute =
    SeqDict.update
        guildId
        (\maybeDict ->
            case maybeDict of
                Just dict ->
                    NonemptyDict.updateOrInsert
                        ( channelId, threadRoute )
                        (\maybeCount ->
                            case maybeCount of
                                Just count ->
                                    OneOrGreater.increment count

                                Nothing ->
                                    OneOrGreater.one
                        )
                        dict
                        |> Just

                Nothing ->
                    NonemptyDict.singleton ( channelId, threadRoute ) OneOrGreater.one |> Just
        )


setGuildNotificationLevel :
    Id GuildId
    -> NotificationLevel
    -> { a | notifyOnAllMessages : SeqSet (Id GuildId) }
    -> { a | notifyOnAllMessages : SeqSet (Id GuildId) }
setGuildNotificationLevel guildId notificationLevel user =
    { user
        | notifyOnAllMessages =
            case notificationLevel of
                NotifyOnEveryMessage ->
                    SeqSet.insert guildId user.notifyOnAllMessages

                NotifyOnMention ->
                    SeqSet.remove guildId user.notifyOnAllMessages
    }


setDiscordGuildNotificationLevel :
    Discord.Id Discord.GuildId
    -> NotificationLevel
    -> { a | discordNotifyOnAllMessages : SeqSet (Discord.Id Discord.GuildId) }
    -> { a | discordNotifyOnAllMessages : SeqSet (Discord.Id Discord.GuildId) }
setDiscordGuildNotificationLevel guildId notificationLevel user =
    { user
        | discordNotifyOnAllMessages =
            case notificationLevel of
                NotifyOnEveryMessage ->
                    SeqSet.insert guildId user.discordNotifyOnAllMessages

                NotifyOnMention ->
                    SeqSet.remove guildId user.discordNotifyOnAllMessages
    }


setSlackWorkspaceNotificationLevel :
    Slack.Id Slack.TeamId
    -> NotificationLevel
    -> { a | slackNotifyOnAllMessages : SeqSet (Slack.Id Slack.TeamId) }
    -> { a | slackNotifyOnAllMessages : SeqSet (Slack.Id Slack.TeamId) }
setSlackWorkspaceNotificationLevel teamId notificationLevel user =
    { user
        | slackNotifyOnAllMessages =
            case notificationLevel of
                NotifyOnEveryMessage ->
                    SeqSet.insert teamId user.slackNotifyOnAllMessages

                NotifyOnMention ->
                    SeqSet.remove teamId user.slackNotifyOnAllMessages
    }


setLastChannelViewed :
    Viewing_ChannelId
    -> ThreadRouteWithMaybeMessage
    ->
        { a
            | lastChannelViewed : SeqDict (Id GuildId) ( Id ChannelId, ThreadRoute )
            , directMentions : SeqDict (Id GuildId) (NonemptyDict ( Id ChannelId, ThreadRoute ) OneOrGreater)
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
    ->
        { a
            | lastChannelViewed : SeqDict (Id GuildId) ( Id ChannelId, ThreadRoute )
            , directMentions : SeqDict (Id GuildId) (NonemptyDict ( Id ChannelId, ThreadRoute ) OneOrGreater)
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
setLastChannelViewed id threadRoute user =
    let
        threadRouteNoMessage : ThreadRoute
        threadRouteNoMessage =
            case threadRoute of
                ViewThreadWithMaybeMessage threadId _ ->
                    ViewThread threadId

                NoThreadWithMaybeMessage _ ->
                    NoThread

        user2 =
            { user
                | lastChannelViewed =
                    SeqDict.insert
                        id.guildId
                        ( id.channelId, threadRouteNoMessage )
                        user.lastChannelViewed
                , directMentions =
                    SeqDict.update
                        id.guildId
                        (\maybeDict ->
                            case maybeDict of
                                Just dict ->
                                    NonemptyDict.toSeqDict dict
                                        |> SeqDict.remove ( id.channelId, threadRouteNoMessage )
                                        |> NonemptyDict.fromSeqDict

                                Nothing ->
                                    Nothing
                        )
                        user.directMentions
            }
    in
    case threadRoute of
        ViewThreadWithMaybeMessage threadId (Just messageId) ->
            { user2
                | lastViewedThreadMessage =
                    SeqDict.insert
                        ( GuildOrDmId (GuildOrDmId_Guild id), threadId )
                        messageId
                        user2.lastViewedThreadMessage
            }

        ViewThreadWithMaybeMessage _ Nothing ->
            user2

        NoThreadWithMaybeMessage (Just messageId) ->
            { user2
                | lastViewedMessage =
                    SeqDict.insert (GuildOrDmId (GuildOrDmId_Guild id)) messageId user2.lastViewedMessage
            }

        NoThreadWithMaybeMessage Nothing ->
            user2


setLastDiscordChannelViewed :
    Viewing_DiscordChannelId
    -> ThreadRouteWithMaybeMessage
    ->
        { a
            | lastDiscordChannelViewed :
                SeqDict
                    (Discord.Id Discord.GuildId)
                    ( Discord.Id Discord.ChannelId
                    , ThreadRoute
                    )
            , discordDirectMentions :
                SeqDict
                    (Discord.Id Discord.GuildId)
                    (NonemptyDict
                        ( Discord.Id Discord.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
    ->
        { a
            | lastDiscordChannelViewed :
                SeqDict
                    (Discord.Id Discord.GuildId)
                    ( Discord.Id Discord.ChannelId
                    , ThreadRoute
                    )
            , discordDirectMentions :
                SeqDict
                    (Discord.Id Discord.GuildId)
                    (NonemptyDict
                        ( Discord.Id Discord.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
setLastDiscordChannelViewed id threadRoute user =
    let
        threadRouteNoMessage : ThreadRoute
        threadRouteNoMessage =
            case threadRoute of
                ViewThreadWithMaybeMessage threadId _ ->
                    ViewThread threadId

                NoThreadWithMaybeMessage _ ->
                    NoThread

        user2 =
            { user
                | lastDiscordChannelViewed =
                    SeqDict.insert id.guildId ( id.channelId, threadRouteNoMessage ) user.lastDiscordChannelViewed
                , discordDirectMentions =
                    SeqDict.update
                        id.guildId
                        (\maybeDict ->
                            case maybeDict of
                                Just dict ->
                                    NonemptyDict.toSeqDict dict
                                        |> SeqDict.remove ( id.channelId, threadRouteNoMessage )
                                        |> NonemptyDict.fromSeqDict

                                Nothing ->
                                    Nothing
                        )
                        user.discordDirectMentions
            }
    in
    case threadRoute of
        ViewThreadWithMaybeMessage threadId (Just messageId) ->
            { user2
                | lastViewedThreadMessage =
                    SeqDict.insert
                        ( DiscordGuildOrDmId (DiscordGuildOrDmId_Guild id), threadId )
                        messageId
                        user2.lastViewedThreadMessage
            }

        ViewThreadWithMaybeMessage _ Nothing ->
            user2

        NoThreadWithMaybeMessage (Just messageId) ->
            { user2
                | lastViewedMessage =
                    SeqDict.insert
                        (DiscordGuildOrDmId (DiscordGuildOrDmId_Guild id))
                        messageId
                        user2.lastViewedMessage
            }

        NoThreadWithMaybeMessage Nothing ->
            user2


setLastSlackChannelViewed :
    Viewing_SlackChannelId
    -> ThreadRouteWithMaybeMessage
    ->
        { a
            | lastSlackChannelViewed : SeqDict (Slack.Id Slack.TeamId) ( Slack.Id Slack.ChannelId, ThreadRoute )
            , slackDirectMentions :
                SeqDict
                    (Slack.Id Slack.TeamId)
                    (NonemptyDict
                        ( Slack.Id Slack.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
    ->
        { a
            | lastSlackChannelViewed : SeqDict (Slack.Id Slack.TeamId) ( Slack.Id Slack.ChannelId, ThreadRoute )
            , slackDirectMentions :
                SeqDict
                    (Slack.Id Slack.TeamId)
                    (NonemptyDict
                        ( Slack.Id Slack.ChannelId
                        , ThreadRoute
                        )
                        OneOrGreater
                    )
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
setLastSlackChannelViewed id threadRoute user =
    let
        threadRouteNoMessage : ThreadRoute
        threadRouteNoMessage =
            case threadRoute of
                ViewThreadWithMaybeMessage threadId _ ->
                    ViewThread threadId

                NoThreadWithMaybeMessage _ ->
                    NoThread

        user2 =
            { user
                | lastSlackChannelViewed =
                    SeqDict.insert id.teamId ( id.channelId, threadRouteNoMessage ) user.lastSlackChannelViewed
                , slackDirectMentions =
                    SeqDict.update
                        id.teamId
                        (Maybe.andThen
                            (\dict ->
                                NonemptyDict.toSeqDict dict
                                    |> SeqDict.remove ( id.channelId, threadRouteNoMessage )
                                    |> NonemptyDict.fromSeqDict
                            )
                        )
                        user.slackDirectMentions
            }
    in
    case threadRoute of
        ViewThreadWithMaybeMessage threadId (Just messageId) ->
            { user2
                | lastViewedThreadMessage =
                    SeqDict.insert
                        ( SlackGuildOrDmId (SlackGuildOrDmId_Workspace id), threadId )
                        messageId
                        user2.lastViewedThreadMessage
            }

        ViewThreadWithMaybeMessage _ Nothing ->
            user2

        NoThreadWithMaybeMessage (Just messageId) ->
            { user2
                | lastViewedMessage =
                    SeqDict.insert
                        (SlackGuildOrDmId (SlackGuildOrDmId_Workspace id))
                        messageId
                        user2.lastViewedMessage
            }

        NoThreadWithMaybeMessage Nothing ->
            user2


setLastDmViewed :
    Viewing_DmId
    -> ThreadRouteWithMaybeMessage
    ->
        { a
            | lastDmViewed : LastDmViewed
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
    ->
        { a
            | lastDmViewed : LastDmViewed
            , lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
setLastDmViewed id threadRoute user =
    let
        user2 =
            { user
                | lastDmViewed =
                    DmChannelLastViewed
                        id.otherUserId
                        (case threadRoute of
                            ViewThreadWithMaybeMessage threadId _ ->
                                ViewThread threadId

                            NoThreadWithMaybeMessage _ ->
                                NoThread
                        )
            }
    in
    case threadRoute of
        ViewThreadWithMaybeMessage threadId (Just messageId) ->
            { user2
                | lastViewedThreadMessage =
                    SeqDict.insert
                        ( GuildOrDmId (GuildOrDmId_Dm id), threadId )
                        messageId
                        user2.lastViewedThreadMessage
            }

        ViewThreadWithMaybeMessage _ Nothing ->
            user2

        NoThreadWithMaybeMessage (Just messageId) ->
            { user2
                | lastViewedMessage =
                    SeqDict.insert
                        (GuildOrDmId (GuildOrDmId_Dm id))
                        messageId
                        user2.lastViewedMessage
            }

        NoThreadWithMaybeMessage Nothing ->
            user2


setLastDiscordDmViewed :
    Discord.Id Discord.UserId
    -> Discord.Id Discord.PrivateChannelId
    -> Maybe (Id ChannelMessageId)
    -> { a | lastDmViewed : LastDmViewed, lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId) }
    -> { a | lastDmViewed : LastDmViewed, lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId) }
setLastDiscordDmViewed currentUserId channelId maybeMessageId user =
    case maybeMessageId of
        Just messageId ->
            { user
                | lastDmViewed = DiscordDmChannelLastViewed channelId
                , lastViewedMessage =
                    SeqDict.insert
                        (DiscordGuildOrDmId
                            (DiscordGuildOrDmId_Dm { currentUserId = currentUserId, channelId = channelId })
                        )
                        messageId
                        user.lastViewedMessage
            }

        Nothing ->
            { user | lastDmViewed = DiscordDmChannelLastViewed channelId }


setName : PersonName -> { b | name : PersonName } -> { b | name : PersonName }
setName name user =
    { user | name = name }


setColor : UserColor -> { b | color : UserColor } -> { b | color : UserColor }
setColor color user =
    { user | color = color }


setIcon : Maybe FileHash -> { b | icon : Maybe FileHash } -> { b | icon : Maybe FileHash }
setIcon icon user =
    { user | icon = icon }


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


allUsers : LocalUser -> SeqDict (Id UserId) FrontendUser
allUsers localUser =
    SeqDict.insert
        localUser.session.userId
        (backendToFrontendForUser localUser.user)
        localUser.otherUsers


{-| Convert a BackendUser to a FrontendUser while only including data the current user has permission to see
-}
backendToFrontendForUser :
    { a | name : PersonName, color : UserColor, icon : Maybe FileHash, publicKey : Maybe X25519.PublicKey }
    -> FrontendUser
backendToFrontendForUser user =
    { name = user.name
    , color = user.color
    , icon = user.icon
    , publicKey = user.publicKey
    }


toString : userId -> SeqDict userId { a | name : PersonName } -> String
toString userId allUsers2 =
    case SeqDict.get userId allUsers2 of
        Just user ->
            PersonName.toString user.name

        Nothing ->
            missingName
