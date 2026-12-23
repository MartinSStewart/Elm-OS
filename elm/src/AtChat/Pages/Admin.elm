module AtChat.Pages.Admin exposing
    ( AdminChange(..)
    , EditedBackendUser
    , ExportProgress(..)
    , ExportSubset(..)
    , ExportSubsetSelection
    , InitAdminData
    , OutMsg(..)
    , ToBackend(..)
    , ToFrontend(..)
    , TypeThatIsAlwaysInvalid(..)
    )

import Array exposing (Array)
import AtChat.BackendMsgLog as BackendMsgLog exposing (BackendMsgLogData)
import AtChat.Discord as Discord
import AtChat.DmChannelId as DmChannelId exposing (DmChannelId)
import AtChat.Effect.Http as Http
import AtChat.Effect.Lamdera as Lamdera exposing (ClientId)
import AtChat.Effect.Time as Time
import AtChat.FileStatus as FileStatus exposing (BackendFileData, FileHash)
import AtChat.Id as Id exposing (GuildId, Id, UserId)
import AtChat.LocalState as LocalState exposing (AdminData_DeletedGuild, AdminData_DiscordDmChannel, AdminData_DiscordGuild, AdminData_DmChannel, AdminData_Guild, AdminData_SlackDmChannel, AdminData_SlackWorkspace, BackupContents(..), ConnectionData, DiscordUserData_ForAdmin(..), LastBackup, LoadingDiscordChannel(..), LogWithTime, PrivateVapidKey(..), WebsocketClosedEvent(..), WordSpellingGameStatus(..))
import AtChat.NonemptyDict as NonemptyDict exposing (NonemptyDict)
import AtChat.Pagination as Pagination exposing (PageId, Pagination)
import AtChat.Postmark as Postmark
import AtChat.SessionIdHash as SessionIdHash exposing (SessionIdHash)
import AtChat.Slack as Slack
import AtChat.ToBackendLog as ToBackendLog exposing (ToBackendLogData)
import AtChat.User as User exposing (BackendUser)
import AtChat.UserSession as UserSession exposing (ToBeFilledInByBackend(..), UserSession)
import Bytes exposing (Bytes)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


type ToBackend
    = ExportBackendRequest ExportSubset
    | DownloadLastBackupRequest
    | ImportBackendChunkRequest { totalBytes : Int, offset : Int } Bytes
    | TypeThatIsAlwaysInvalidRequest TypeThatIsAlwaysInvalid


type ExportSubset
    = ExportSubset ExportSubsetSelection
    | ExportAll


type alias ExportSubsetSelection =
    { guilds : SeqSet (Id GuildId)
    , dmChannels : SeqSet DmChannelId
    , discordGuilds : SeqSet (Discord.Id Discord.GuildId)
    , discordDmChannels : SeqSet (Discord.Id Discord.PrivateChannelId)
    }


type ToFrontend
    = ImportBackendResponse (Result () ())
    | ImportBackendChunkReceived Int
    | ExportBackendProgress ExportSubset ExportProgress
    | ExportBackendFinished
    | DownloadLastBackupChunk BackupContents Int Bytes


type ExportProgress
    = ExportStarting
    | ExportingGuilds { channelsRemaining : Int, encoded : Int, total : Int }
    | ExportingDmChannels { encoded : Int, total : Int }
    | ExportingDiscordGuilds { channelsRemaining : Int, encoded : Int, total : Int }
    | ExportingDiscordDmChannels { encoded : Int, total : Int }


type alias InitAdminData =
    { emailNotificationsEnabled : Bool
    , twoFactorAuthentication : SeqDict (Id UserId) Time.Posix
    , privateVapidKey : PrivateVapidKey
    , openRouterKey : Maybe String
    , notifyAdminsToken : Maybe String
    , notifyAdminsBotUserId : Maybe (Id UserId)
    , postmarkApiKey : Postmark.ApiKey
    , loadingDiscordChannels : SeqDict (Discord.Id Discord.UserId) (LoadingDiscordChannel Int)
    , signupsEnabled : Bool
    , discordLinkingEnabled : Bool
    , discordLinkLimit : Maybe Int
    , slackLinkingEnabled : Bool
    , slackLinkLimit : Maybe Int
    , logs : Pagination LogWithTime
    , connections : List ( SessionIdHash, NonemptyDict ClientId ConnectionData )
    , filesCount : Int
    , vulnerabilityChecks : String
    , checkToFrontendValidation : TypeThatIsAlwaysInvalid
    , serverSecretRegeneratedAt : Maybe Time.Posix
    , lastBackup : Maybe LastBackup
    , wordSpellingGameEnglish : WordSpellingGameStatus
    , wordSpellingGameSwedish : WordSpellingGameStatus
    , seqDictWorks : List ( String, Int )
    }


type TypeThatIsAlwaysInvalid
    = TypeThatIsAlwaysInvalid


type AdminChange
    = ChangeUsers
        { time : Time.Posix
        , changedUsers : SeqDict (Id UserId) EditedBackendUser
        , newUsers : Array EditedBackendUser
        , deletedUsers : SeqSet (Id UserId)
        }
    | LogPageChanged (Id PageId) (ToBeFilledInByBackend (Array LogWithTime))
    | LoadUsers (ToBeFilledInByBackend (NonemptyDict (Id UserId) BackendUser))
    | LoadGuilds (ToBeFilledInByBackend (SeqDict (Id GuildId) AdminData_Guild))
    | LoadDeletedGuilds (ToBeFilledInByBackend (SeqDict (Id GuildId) AdminData_DeletedGuild))
    | LoadDmChannels (ToBeFilledInByBackend (SeqDict DmChannelId AdminData_DmChannel))
    | LoadDiscordGuilds (ToBeFilledInByBackend (SeqDict (Discord.Id Discord.GuildId) AdminData_DiscordGuild))
    | LoadDiscordDmChannels (ToBeFilledInByBackend (SeqDict (Discord.Id Discord.PrivateChannelId) AdminData_DiscordDmChannel))
    | LoadDiscordUsers (ToBeFilledInByBackend (SeqDict (Discord.Id Discord.UserId) DiscordUserData_ForAdmin))
    | LoadSlackWorkspaces (ToBeFilledInByBackend (SeqDict (Slack.Id Slack.TeamId) AdminData_SlackWorkspace))
    | LoadSlackDmChannels (ToBeFilledInByBackend (SeqDict (Slack.Id Slack.DmChannelId) AdminData_SlackDmChannel))
    | LoadSessions (ToBeFilledInByBackend (SeqDict SessionIdHash UserSession))
    | LoadWebsocketCloseEvents (ToBeFilledInByBackend (Array WebsocketClosedEvent))
    | LoadOrphanedFiles (ToBeFilledInByBackend (SeqDict FileHash BackendFileData))
    | LoadToBackendLogs (ToBeFilledInByBackend (Array ToBackendLogData))
    | LoadBackendMsgLogs (ToBeFilledInByBackend (Array BackendMsgLogData))
    | SetEmailNotificationsEnabled Bool
    | SetSignupsEnabled Bool
    | SetDiscordLinkingEnabled Bool
    | SetDiscordLinkLimit (Maybe Int)
    | SetSlackLinkingEnabled Bool
    | SetSlackLinkLimit (Maybe Int)
    | SetPrivateVapidKey PrivateVapidKey
    | SetPublicVapidKey String
    | SetOpenRouterKey (Maybe String)
    | SetNotifyAdminsToken (Maybe String)
    | SetNotifyAdminsBotUserId (Maybe (Id UserId))
    | SetPostmarkKey Postmark.ApiKey
    | DeleteDiscordDmChannel (Discord.Id Discord.PrivateChannelId)
    | DeleteDiscordGuild (Discord.Id Discord.GuildId)
    | DeleteSlackWorkspace (Slack.Id Slack.TeamId)
    | DeleteSlackDmChannel (Slack.Id Slack.DmChannelId)
    | DeleteGuild (Id GuildId)
    | RestoreGuild (Id GuildId)
    | StartReloadingDiscordGuildChannel Time.Posix (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId)
    | StartReloadingDiscordDmChannel Time.Posix (Discord.Id Discord.UserId) (Discord.Id Discord.PrivateChannelId)
    | ReloadDiscordGuild (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (ToBeFilledInByBackend (Result Discord.HttpError (List Discord.Role)))
    | DisconnectClient SessionIdHash ClientId
    | DeleteSession SessionIdHash
    | RegenerateServerSecret (ToBeFilledInByBackend (Result Http.Error Time.Posix))
    | DeleteOrphanedFiles (ToBeFilledInByBackend (Result Http.Error (List FileHash)))


type alias EditedBackendUser =
    { name : String
    , email : String
    , isAdmin : Bool
    , createdAt : Time.Posix
    , deleteAccountAt : Maybe Time.Posix
    }


type OutMsg
    = AdminChange AdminChange
    | AdminChanges (List AdminChange)
    | GoToHomepage
    | NoOutMsg
    | CopyToClipboard String
