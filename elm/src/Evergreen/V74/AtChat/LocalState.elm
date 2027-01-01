module Evergreen.V74.AtChat.LocalState exposing (..)

import Array exposing (Array)
import Date exposing (Date)
import Evergreen.V59.AtChat.BackendMsgLog as BackendMsgLog exposing (BackendMsgLogData)
import Evergreen.V59.AtChat.ChannelDescription as ChannelDescription exposing (ChannelDescription)
import Evergreen.V59.AtChat.ChannelName as ChannelName exposing (ChannelName)
import Evergreen.V59.AtChat.Discord as Discord exposing (OptionalData)
import Evergreen.V59.AtChat.DiscordUserData as DiscordUserData exposing (DiscordUserLoadingData)
import Evergreen.V59.AtChat.Effect.Http as Http
import Evergreen.V59.AtChat.Effect.Lamdera exposing (ClientId)
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Effect.Websocket as Websocket
import Evergreen.V59.AtChat.Encryption as Encryption exposing (EncryptedData)
import Evergreen.V59.AtChat.GuildName as GuildName exposing (GuildName)
import Evergreen.V59.AtChat.IdArray as IdArray exposing (IdArray)
import Evergreen.V59.AtChat.MembersAndOwner as MembersAndOwner exposing (MembersAndOwner)
import Evergreen.V59.AtChat.PersonName as PersonName exposing (PersonName)
import Evergreen.V59.AtChat.Postmark as Postmark
import Evergreen.V59.AtChat.SecretId as SecretId exposing (SecretId)
import Evergreen.V59.AtChat.SessionIdHash as SessionIdHash exposing (SessionIdHash)
import Evergreen.V59.AtChat.Slack as Slack
import Evergreen.V59.AtChat.UInt64 as UInt64
import Evergreen.V59.AtChat.Url as Url exposing (Url)
import Evergreen.V59.Nonempty exposing (Nonempty)
import Evergreen.V59.NonemptyDict exposing (NonemptyDict)
import Evergreen.V59.NonemptySet exposing (NonemptySet)
import Evergreen.V64.AtChat.Embed as Embed exposing (EmbedData)
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (BackendFileData, FileHash, PeerToPeerId)
import Evergreen.V65.AtChat.Call as Call
import Evergreen.V65.AtChat.DmChannel as DmChannel exposing (DiscordFrontendDmChannel, FrontendDmChannel)
import Evergreen.V65.AtChat.DmChannelId as DmChannelId exposing (DmChannelId)
import Evergreen.V65.AtChat.Drawing as Drawing exposing (Drawing)
import Evergreen.V65.AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji)
import Evergreen.V65.AtChat.Game as Game
import Evergreen.V65.AtChat.Id as Id exposing (AnyGuildOrDmId(..), ChannelId, ChannelMessageId, CustomEmojiId, DiscordGuildOrDmId(..), GamePublicId, GuildId, GuildOrDmId(..), Id, InviteLinkId, SlackGuildOrDmId(..), StickerId, ThreadMessageId, ThreadRoute(..), ThreadRouteWithMaybeMessage(..), ThreadRouteWithMessage(..), UserId, Viewing_ChannelId, Viewing_DmId)
import Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers as LinkedAndOtherDiscordUsers
import Evergreen.V65.AtChat.Log as Log exposing (Log)
import Evergreen.V65.AtChat.Message as Message exposing (ChangeAttachments, Message(..), MessageContent)
import Evergreen.V65.AtChat.MessageArray as MessageArray exposing (MessageArray)
import Evergreen.V65.AtChat.Pagination as Pagination exposing (Pagination)
import Evergreen.V65.AtChat.PeerToPeer as PeerToPeer
import Evergreen.V65.AtChat.RichText as RichText exposing (RichText)
import Evergreen.V65.AtChat.TextEditor as TextEditor
import Evergreen.V65.AtChat.Thread as Thread exposing (DiscordFrontendThread, FrontendGenericThread, FrontendThread, LastTypedAt, SlackFrontendThread)
import Evergreen.V65.AtChat.ToBackendLog as ToBackendLog exposing (ToBackendLogData)
import Evergreen.V65.AtChat.User as User exposing (BackendUser, FrontendCurrentUser, LocalUser)
import Evergreen.V65.AtChat.UserSession as UserSession exposing (ChannelHeaderTab, FrontendUserSession, PreviouslyLastViewedMessage(..), UserSession)
import Evergreen.V65.AtChat.VisibleMessages as VisibleMessages exposing (VisibleMessages)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


type alias LocalState =
    { adminData : AdminStatus
    , guilds : SeqDict (Id GuildId) FrontendGuild
    , discordGuilds : SeqDict (Discord.Id Discord.GuildId) DiscordFrontendGuild
    , dmChannels : SeqDict (Id UserId) FrontendDmChannel
    , discordDmChannels : SeqDict (Discord.Id Discord.PrivateChannelId) DiscordFrontendDmChannel
    , slackWorkspaces : SeqDict (Slack.Id Slack.TeamId) SlackFrontendWorkspace
    , slackDmChannels : SeqDict (Slack.Id Slack.DmChannelId) SlackFrontendDmChannel
    , joinGuildError : Maybe JoinGuildError
    , localUser : LocalUser
    , otherSessions : SeqDict SessionIdHash FrontendUserSession
    , publicVapidKey : String
    , textEditor : TextEditor.LocalState
    }


type JoinGuildError
    = AlreadyJoined
    | InviteIsInvalid
    | YouAreBanned


{-| `lastPostedAt` is `Nothing` for a member who joined and never wrote anything.
-}
type alias GuildMember =
    { joinedAt : Time.Posix, lastPostedAt : Maybe Time.Posix }


type alias FrontendGuild =
    { createdAt : Time.Posix
    , createdBy : Id UserId
    , name : GuildName
    , icon : Maybe FileHash
    , channels : SeqDict (Id ChannelId) FrontendChannel
    , membersAndOwner : MembersAndOwner (Id UserId) GuildMember
    , invites : SeqDict (SecretId InviteLinkId) { createdAt : Time.Posix, createdBy : Id UserId }
    , lastTypedAt : SeqDict (Id UserId) (LastTypedAt (Id ChannelId))
    }


type alias DiscordFrontendGuild =
    { name : GuildName
    , icon : Maybe FileHash
    , channels : SeqDict (Discord.Id Discord.ChannelId) DiscordFrontendChannel
    , categories : SeqDict (Discord.Id Discord.ChannelId) DiscordCategory
    , membersAndOwner :
        MembersAndOwner
            (Discord.Id Discord.UserId)
            { joinedAt : Maybe Time.Posix
            , roles : SeqSet (Discord.Id Discord.RoleId)
            }
    , stickers : SeqSet (Id StickerId)
    , customEmojis : SeqSet (Id CustomEmojiId)
    , roles : SeqDict (Discord.Id Discord.RoleId) DiscordRole
    , lastTypedAt : SeqDict (Discord.Id Discord.UserId) (LastTypedAt (Discord.Id Discord.ChannelId))
    }


type alias DiscordCategory =
    { name : ChannelName
    , position : Int
    }


type alias DiscordRole =
    { name : String
    , description : Maybe String
    , permissions : Discord.Permissions
    }


type alias FrontendChannel =
    { createdAt : Time.Posix
    , createdBy : Id UserId
    , name : ChannelName
    , description : ChannelDescription
    , messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , isArchived : Maybe Archived
    , threads : SeqDict (Id ChannelMessageId) FrontendThread
    , dateDividerDrawings : SeqDict Date (Drawing (Id UserId))
    , games : SeqDict (Id ChannelMessageId) Game.MatchData
    }


type alias SlackFrontendWorkspace =
    { name : String
    , icon : Maybe FileHash
    , channels : SeqDict (Slack.Id Slack.ChannelId) SlackFrontendChannel
    , customEmojis : SeqSet (Id CustomEmojiId)
    }


type alias SlackFrontendChannel =
    { name : ChannelName
    , isPrivate : Bool
    , messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
    }


type alias SlackFrontendDmChannel =
    { teamId : Slack.Id Slack.TeamId
    , members : NonemptySet (Slack.Id Slack.UserId)
    , messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
    }


type alias DiscordFrontendChannel =
    { name : ChannelName
    , description : ChannelDescription
    , isForum : Bool
    , messages : MessageArray ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , threads : SeqDict (Id ChannelMessageId) DiscordFrontendThread
    , dateDividerDrawings : SeqDict Date (Drawing (Discord.Id Discord.UserId))
    , permissionOverwrites : List Discord.Overwrite
    , position : Int
    , parentId : Maybe (Discord.Id Discord.ChannelId)
    }


type alias Archived =
    { archivedAt : Time.Posix, archivedBy : Id UserId }


type AdminStatus
    = IsAdmin AdminData
    | IsAdminButDataNotLoaded
    | IsNotAdmin


type alias LogWithTime =
    { time : Time.Posix, log : Log }


type alias AdminData =
    { users : AdminDataStatus (NonemptyDict (Id UserId) BackendUser)
    , emailNotificationsEnabled : Bool
    , twoFactorAuthentication : SeqDict (Id UserId) Time.Posix
    , privateVapidKey : PrivateVapidKey
    , openRouterKey : Maybe String
    , notifyAdminsToken : Maybe String
    , notifyAdminsBotUserId : Maybe (Id UserId)
    , postmarkKey : Postmark.ApiKey
    , dmChannels : AdminDataStatus (SeqDict DmChannelId AdminData_DmChannel)
    , discordDmChannels :
        AdminDataStatus
            (SeqDict
                (Discord.Id Discord.PrivateChannelId)
                AdminData_DiscordDmChannel
            )
    , discordUsers : AdminDataStatus (SeqDict (Discord.Id Discord.UserId) DiscordUserData_ForAdmin)
    , discordGuilds : AdminDataStatus (SeqDict (Discord.Id Discord.GuildId) AdminData_DiscordGuild)
    , slackWorkspaces : AdminDataStatus (SeqDict (Slack.Id Slack.TeamId) AdminData_SlackWorkspace)
    , slackDmChannels : AdminDataStatus (SeqDict (Slack.Id Slack.DmChannelId) AdminData_SlackDmChannel)
    , guilds : AdminDataStatus (SeqDict (Id GuildId) AdminData_Guild)
    , deletedGuilds : AdminDataStatus (SeqDict (Id GuildId) AdminData_DeletedGuild)
    , loadingDiscordChannels : SeqDict (Discord.Id Discord.UserId) (LoadingDiscordChannel Int)
    , signupsEnabled : Bool
    , discordLinkingEnabled : Bool
    , discordLinkLimit : Maybe Int
    , slackLinkingEnabled : Bool
    , slackLinkLimit : Maybe Int
    , logs : Pagination LogWithTime
    , connections : List ( SessionIdHash, NonemptyDict ClientId ConnectionData )
    , filesCount : Int
    , toBackendLogs : AdminDataStatus (Array ToBackendLogData)
    , backendMsgLogs : AdminDataStatus (Array BackendMsgLogData)
    , vulnerabilityChecks : String
    , serverSecretRefreshedAt : ServerSecretStatus
    , lastBackup : Maybe LastBackup
    , websocketCloseEvents : AdminDataStatus (Array WebsocketClosedEvent)
    , orphanedFiles : AdminDataStatus (SeqDict FileHash BackendFileData)
    , deleteOrphanedFiles : DeleteOrphanedFilesStatus
    , sessions : AdminDataStatus (SeqDict SessionIdHash UserSession)
    , wordSpellingGameEnglish : WordSpellingGameStatus
    , wordSpellingGameSwedish : WordSpellingGameStatus
    , seqDictWorks : List ( String, Int )
    }


{-| Admin data that isn't sent when the admin page loads. These are the parts that grow with
how much the backend has stored, so they're only asked for once the admin opens a section
that shows them.
-}
type AdminDataStatus a
    = AdminDataNotLoaded
    | AdminDataLoading
    | AdminDataLoaded a


{-| A summary of the backend's word spelling game word list state, suitable for showing in the
admin page without sending the entire word list to the frontend.
-}
type WordSpellingGameStatus
    = WordSpellingGameStatus_NotLoaded
    | WordSpellingGameStatus_Loading
    | WordSpellingGameStatus_Error Http.Error
    | WordSpellingGameStatus_Loaded


type WebsocketClosedEvent
    = WebsocketClosed_CloseAndReopenForUser (Discord.Id Discord.UserId) Time.Posix
    | WebsocketClosed_UnlinkDiscordUser (Discord.Id Discord.UserId) Time.Posix
    | WebsocketClosed_ClosedByBackendForUser (Discord.Id Discord.UserId) Time.Posix
    | WebsocketClosed_ListenCloseEvent (Discord.Id Discord.UserId) Websocket.CloseEventCode String Time.Posix


type alias ConnectionData =
    { lastRequest : LastRequest
    , call : CallStatus
    , remoteCallData : Call.RemoteCallData
    , currentlyViewing : UserSession.Viewing
    , peerToPeerFiles : SeqDict PeerToPeerId PeerToPeer.SharedFile
    }


type CallStatus
    = NotInCall
    | ConnectedToCall Call.CallId


{-| What the backend knows about the most recent backup it generated. The bytes stay on
the backend until the admin asks for them, so this is only enough to label the download
button with.
-}
type alias LastBackup =
    { createdAt : Time.Posix
    , contents : BackupContents
    }


type BackupContents
    = FullBackup
    | SubsetBackup


type DeleteOrphanedFilesStatus
    = NotDeletingOrphanedFiles
    | DeletingOrphanedFiles
    | DeletingOrphanedFilesFailed Http.Error


type ServerSecretStatus
    = NotBeingRegenerated (Maybe Time.Posix)
    | BeingRegenerated
    | RegenerationFailed Http.Error


type LastRequest
    = NoRequestsMade
    | LastRequest Time.Posix


type LoadingDiscordChannel messages
    = LoadingDiscordDmChannel Time.Posix (Discord.Id Discord.PrivateChannelId) (LoadingDiscordChannelStep messages)
    | LoadingDiscordGuildChannel Time.Posix (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) (LoadingDiscordChannelStep messages)


type LoadingDiscordChannelStep messages
    = LoadingDiscordChannelMessages
    | LoadingDiscordChannelMessagesFailed Discord.HttpError
    | LoadingDiscordChannelAttachments Time.Posix messages


type alias AdminData_DiscordDmChannel =
    { members : NonemptyDict (Discord.Id Discord.UserId) { messagesSent : Int }
    , messageCount : Int
    , firstMessage : Maybe (Message ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))
    }


type alias AdminData_DmChannel =
    { messageCount : Int
    , threadCount : Int
    }


type alias AdminData_Guild =
    { name : GuildName
    , channels : SeqDict (Id ChannelId) AdminData_GuildChannel
    , memberCount : Int
    , owner : Id UserId
    }


type alias AdminData_DeletedGuild =
    { name : GuildName
    , owner : Id UserId
    , memberCount : Int
    , deletedAt : Time.Posix
    }


type alias AdminData_GuildChannel =
    { name : ChannelName
    , messageCount : Int
    }


type alias AdminData_DiscordGuild =
    { name : GuildName
    , channels : SeqDict (Discord.Id Discord.ChannelId) AdminData_DiscordChannel
    , membersAndOwner :
        MembersAndOwner
            (Discord.Id Discord.UserId)
            { joinedAt : Maybe Time.Posix
            , roles : SeqSet (Discord.Id Discord.RoleId)
            }
    , roles : SeqDict (Discord.Id Discord.RoleId) DiscordRole
    }


type alias AdminData_SlackWorkspace =
    { name : String
    , domain : String
    , channels :
        SeqDict
            (Slack.Id Slack.ChannelId)
            { name : ChannelName
            , isPrivate : Bool
            , linkedMembers : SeqSet (Slack.Id Slack.UserId)
            , messageCount : Int
            , firstMessage : Maybe (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
            }
    , linkedUsers : SeqDict (Slack.Id Slack.UserId) { name : String, linkedTo : Id UserId }
    , userCount : Int
    }


type alias AdminData_SlackDmChannel =
    { teamId : Slack.Id Slack.TeamId
    , members : List { id : Slack.Id Slack.UserId, name : String }
    , messageCount : Int
    , firstMessage : Maybe (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
    }


type alias AdminData_DiscordChannel =
    { name : ChannelName
    , messageCount : Int
    , threadCount : Int
    , threadMessageCount : Int
    , firstMessage : Maybe (Message ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))
    , permissionOverwrites : List Discord.Overwrite
    }


type DiscordUserData_ForAdmin
    = BasicData_ForAdmin { user : Discord.PartialUser, icon : Maybe FileHash }
    | FullData_ForAdmin
        { user : Discord.User
        , linkedTo : Id UserId
        , icon : Maybe FileHash
        , linkedAt : Time.Posix
        , isLoadingData : DiscordUserLoadingData
        , gateway : DiscordGatewayStatus
        }
    | NeedsAuthAgain_ForAdmin
        { user : Discord.User
        , linkedTo : Id UserId
        , icon : Maybe FileHash
        , linkedAt : Time.Posix
        }


{-| What the backend's gateway websocket for a Discord user is currently up to.
`failedReconnectAttempts` is how many reconnects in a row have been started without the connection
getting as far as ready or resumed, which is what `Discord.nextReconnectDelay` backs off on.
-}
type alias DiscordGatewayStatus =
    { websocketIsOpen : Bool
    , failedReconnectAttempts : Int
    }


type PrivateVapidKey
    = PrivateVapidKey String
