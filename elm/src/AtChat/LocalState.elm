module AtChat.LocalState exposing
    ( AdminData
    , AdminDataStatus(..)
    , AdminData_DeletedGuild
    , AdminData_DiscordChannel
    , AdminData_DiscordDmChannel
    , AdminData_DiscordGuild
    , AdminData_DmChannel
    , AdminData_Guild
    , AdminData_GuildChannel
    , AdminData_SlackDmChannel
    , AdminData_SlackWorkspace
    , AdminStatus(..)
    , Archived
    , BackendChannel
    , BackendGuild
    , BackupContents(..)
    , CallStatus(..)
    , ChannelStatus(..)
    , ConnectionData
    , DeleteOrphanedFilesStatus(..)
    , DiscordCategory
    , DiscordChannelGroups
    , DiscordFrontendChannel
    , DiscordFrontendGuild
    , DiscordGatewayStatus
    , DiscordRole
    , DiscordUserData_ForAdmin(..)
    , FrontendChannel
    , FrontendGuild
    , GuildMember
    , JoinGuildError(..)
    , LastBackup
    , LastRequest(..)
    , LoadingDiscordChannel(..)
    , LoadingDiscordChannelStep(..)
    , LocalState
    , LogWithTime
    , PrivateVapidKey(..)
    , ServerSecretStatus(..)
    , SlackFrontendChannel
    , SlackFrontendDmChannel
    , SlackFrontendWorkspace
    , WebsocketClosedEvent(..)
    , WordSpellingGameStatus(..)
    , addEmbedFrontend
    , addMemberFrontend
    , addReactionEmojiFrontend
    , addReactionEmojiFrontendHelper
    , announcementChannel
    , callEndedText
    , callStartedText
    , canSendDiscordMessage
    , canViewDiscordGuild
    , channelToFrontend
    , compareDiscordPosition
    , createChannelFrontend
    , createChannelMessageFrontend
    , createDiscordDmMessageFrontend
    , createGuild
    , createMessageFrontend
    , createThreadMessageFrontend
    , defaultChannelName
    , deleteChannelFrontend
    , deleteForumPostFrontend
    , deleteMessageFrontend
    , deleteMessageFrontendHelper
    , deleteMessageFrontendNoThread
    , discordChannelsInDiscordOrder
    , discordDmForgetEditTyping
    , discordDmMemberIsEditTypingFrontend
    , discordDmMemberIsTyping
    , discordGuildChannelMentions
    , discordThreadMentionName
    , discordTopicToDescription
    , dmForgetEditTyping
    , dmMemberIsEditTypingFrontend
    , dmMemberIsTyping
    , editChannel
    , editEncryptedMessageFrontendHelper
    , editEncryptedMessageFrontendHelperNoThread
    , editGuildName
    , editMessageFrontendHelper
    , editMessageFrontendHelperNoThread
    , forgetEditTyping
    , gameStartedText
    , getDiscordGuildAndChannel
    , getGuildAndChannel
    , getSlackWorkspaceAndChannel
    , guildChannelMentions
    , guildToFrontend
    , hasCaughtUp
    , incrementLastViewedMessageFrontend
    , isAuthor
    , isOwnMessageFrontend
    , markAllChannelsAndThreadsAsViewedFrontend
    , markAllDiscordChannelsAndThreadsAsViewedFrontend
    , markDiscordDmAsViewedFrontend
    , memberIsEditTypingFrontend
    , memberIsTyping
    , memberPosted
    , messageDeleted
    , messageToString
    , notEnoughDiscordMessagesError
    , onlyNewMessageIsUnread
    , ownMessageIsReadFrontend
    , previouslyLastViewedMessage
    , previouslyLastViewedThreadMessage
    , removeReactionEmojiFrontend
    , removeReactionEmojiFrontendHelper
    , repliedToUserIdFrontend
    , sentEnoughDiscordDmMessages
    , setDmE2ee
    , slackChannelMentions
    , threadMentionName
    , threadName
    , updateChannel
    , usersMentionedOrRepliedToFrontend
    )

import Array exposing (Array)
import AtChat.BackendMsgLog as BackendMsgLog exposing (BackendMsgLogData)
import AtChat.Call as Call
import AtChat.ChannelDescription as ChannelDescription exposing (ChannelDescription)
import AtChat.ChannelName as ChannelName exposing (ChannelName)
import AtChat.Discord as Discord exposing (OptionalData)
import AtChat.DiscordUserData as DiscordUserData exposing (DiscordUserLoadingData)
import AtChat.DmChannel as DmChannel exposing (DiscordFrontendDmChannel, FrontendDmChannel)
import AtChat.DmChannelId as DmChannelId exposing (DmChannelId, GuildOrFullDmId(..))
import AtChat.Drawing as Drawing exposing (Drawing)
import AtChat.Effect.Http as Http
import AtChat.Effect.Lamdera exposing (ClientId)
import AtChat.Effect.Time as Time
import AtChat.Effect.Websocket as Websocket
import AtChat.Embed as Embed exposing (EmbedData)
import AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji)
import AtChat.Encryption as Encryption exposing (BytesHash, EncryptedData)
import AtChat.FileStatus as FileStatus exposing (BackendFileData, FileHash, PeerToPeerId)
import AtChat.Game as Game
import AtChat.GuildName as GuildName exposing (GuildName)
import AtChat.Id as Id exposing (AnyGuildOrDmId(..), ChannelId, ChannelMessageId, CustomEmojiId, DiscordGuildOrDmId(..), GamePublicId, GuildId, GuildOrDmId(..), Id, InviteLinkId, SlackGuildOrDmId(..), StickerId, ThreadMessageId, ThreadRoute(..), ThreadRouteWithMaybeMessage(..), ThreadRouteWithMessage(..), UserId, Viewing_ChannelId, Viewing_DmId)
import AtChat.IdArray as IdArray exposing (IdArray)
import AtChat.LinkedAndOtherDiscordUsers as LinkedAndOtherDiscordUsers
import AtChat.Log as Log exposing (Log)
import AtChat.MembersAndOwner as MembersAndOwner exposing (MembersAndOwner)
import AtChat.Message as Message exposing (ChangeAttachments, Message(..), MessageContent)
import AtChat.MessageArray as MessageArray exposing (MessageArray)
import AtChat.Pagination as Pagination exposing (Pagination)
import AtChat.PeerToPeer as PeerToPeer
import AtChat.PersonName as PersonName exposing (PersonName)
import AtChat.Postmark as Postmark
import AtChat.RichText as RichText exposing (RichText)
import AtChat.SecretId as SecretId exposing (SecretId)
import AtChat.SessionIdHash as SessionIdHash exposing (SessionIdHash)
import AtChat.Slack as Slack
import AtChat.TextEditor as TextEditor
import AtChat.Thread as Thread exposing (BackendThread, DiscordFrontendThread, FrontendGenericThread, FrontendThread, LastTypedAt, SlackFrontendThread)
import AtChat.ToBackendLog as ToBackendLog exposing (ToBackendLogData)
import AtChat.UInt64 as UInt64
import AtChat.Unsafe as Unsafe
import AtChat.Url as Url exposing (Url)
import AtChat.User as User exposing (BackendUser, FrontendCurrentUser, LocalUser)
import AtChat.UserSession as UserSession exposing (ChannelHeaderTab, FrontendUserSession, PreviouslyLastViewedMessage(..), UserSession)
import AtChat.VisibleMessages as VisibleMessages exposing (VisibleMessages)
import Date exposing (Date)
import Nonempty exposing (Nonempty)
import NonemptyDict exposing (NonemptyDict)
import NonemptySet exposing (NonemptySet)
import OneToOne exposing (OneToOne)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


callEndedText : String
callEndedText =
    "Call ended"


notEnoughDiscordMessagesError : String
notEnoughDiscordMessagesError =
    "Send at least 4 messages using Discord first"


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


type alias BackendGuild =
    { createdAt : Time.Posix
    , createdBy : Id UserId
    , name : GuildName
    , icon : Maybe FileHash
    , channels : SeqDict (Id ChannelId) BackendChannel
    , membersAndOwner : MembersAndOwner (Id UserId) GuildMember
    , bannedUsers : SeqSet (Id UserId)
    , invites : SeqDict (SecretId InviteLinkId) { createdAt : Time.Posix, createdBy : Id UserId }
    , lastTypedAt : SeqDict (Id UserId) (LastTypedAt (Id ChannelId))
    }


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


guildToFrontend :
    Id GuildId
    -> Maybe ( Id ChannelId, ( ThreadRoute, Maybe ChannelHeaderTab ) )
    -> OneToOne (SecretId GamePublicId) ( GuildOrFullDmId, Id ChannelMessageId )
    -> BackendGuild
    -> FrontendGuild
guildToFrontend guildId requestMessagesFor goMatchPublicIds guild =
    { createdAt = guild.createdAt
    , createdBy = guild.createdBy
    , name = guild.name
    , icon = guild.icon
    , channels =
        SeqDict.filterMap
            (\channelId channel ->
                channelToFrontend
                    guildId
                    channelId
                    (case requestMessagesFor of
                        Just ( channelIdB, threadRoute ) ->
                            if channelId == channelIdB then
                                Just threadRoute

                            else
                                Nothing

                        _ ->
                            Nothing
                    )
                    goMatchPublicIds
                    channel
            )
            guild.channels
    , membersAndOwner = guild.membersAndOwner
    , invites = guild.invites
    , lastTypedAt = guild.lastTypedAt
    }


type alias BackendChannel =
    { createdAt : Time.Posix
    , createdBy : Id UserId
    , name : ChannelName
    , description : ChannelDescription
    , messages : IdArray ChannelMessageId (Message ChannelMessageId (Id UserId) (Id ChannelId))
    , status : ChannelStatus
    , threads : SeqDict (Id ChannelMessageId) BackendThread
    , dateDividerDrawings : SeqDict Date (Drawing (Id UserId))
    , games : SeqDict (Id ChannelMessageId) Game.BackendGameData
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


setDmE2ee : Viewing_DmId -> DmChannel.E2eeStatus -> LocalState -> LocalState
setDmE2ee { otherUserId } e2ee local =
    let
        emptyDmChannel : FrontendDmChannel
        emptyDmChannel =
            DmChannel.frontendInit
    in
    { local
        | dmChannels =
            SeqDict.update
                otherUserId
                (\maybeDmChannel ->
                    (case maybeDmChannel of
                        Just dmChannel ->
                            { dmChannel | e2ee = e2ee }

                        Nothing ->
                            { emptyDmChannel | e2ee = e2ee }
                    )
                        |> Just
                )
                local.dmChannels
    }


slackChannelMentions :
    SlackGuildOrDmId
    -> LocalState
    -> SeqDict ( Slack.Id Slack.ChannelId, Maybe (Id ChannelMessageId) ) { name : String }
slackChannelMentions guildOrDmId local =
    case guildOrDmId of
        SlackGuildOrDmId_Workspace { teamId } ->
            case SeqDict.get teamId local.slackWorkspaces of
                Just workspace ->
                    SeqDict.foldl
                        (\channelId channel dict ->
                            SeqDict.insert ( channelId, Nothing ) { name = ChannelName.toString channel.name } dict
                        )
                        SeqDict.empty
                        workspace.channels

                Nothing ->
                    SeqDict.empty

        SlackGuildOrDmId_Dm _ ->
            SeqDict.empty


threadMentionName :
    Id ChannelMessageId
    -> { a | name : ChannelName, messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId) }
    -> LocalUser
    -> String
threadMentionName threadId channel localUser =
    threadName
        channel.name
        (case MessageArray.get threadId channel.messages of
            Just message ->
                messageToString
                    localUser.timezone
                    (User.allUsers localUser)
                    SeqDict.empty
                    SeqDict.empty
                    message

            Nothing ->
                "<missing>"
        )


discordThreadMentionName :
    Id ChannelMessageId
    ->
        { a
            | name : ChannelName
            , messages : MessageArray ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)
        }
    -> LocalUser
    -> String
discordThreadMentionName threadId channel localUser =
    threadName
        channel.name
        (case MessageArray.get threadId channel.messages of
            Just message ->
                messageToString
                    localUser.timezone
                    (LinkedAndOtherDiscordUsers.allDiscordUsers localUser.discordUsers)
                    SeqDict.empty
                    SeqDict.empty
                    message

            Nothing ->
                "<missing>"
        )


guildChannelMentions :
    LocalUser
    -> SeqDict (Id ChannelId) FrontendChannel
    -> SeqDict ( Id ChannelId, Maybe (Id ChannelMessageId) ) { name : String }
guildChannelMentions localUser channels =
    SeqDict.foldl
        (\channelId channel dict ->
            SeqDict.foldl
                (\threadId _ dict2 ->
                    SeqDict.insert
                        ( channelId, Just threadId )
                        { name = threadMentionName threadId channel localUser }
                        dict2
                )
                (SeqDict.insert ( channelId, Nothing ) { name = ChannelName.toString channel.name } dict)
                channel.threads
        )
        SeqDict.empty
        channels


discordGuildChannelMentions :
    LocalUser
    -> SeqDict (Discord.Id Discord.ChannelId) DiscordFrontendChannel
    -> SeqDict ( Discord.Id Discord.ChannelId, Maybe (Id ChannelMessageId) ) { name : String }
discordGuildChannelMentions localUser channels =
    SeqDict.foldl
        (\channelId channel dict ->
            SeqDict.foldl
                (\threadId _ dict2 ->
                    SeqDict.insert
                        ( channelId, Just threadId )
                        { name = discordThreadMentionName threadId channel localUser }
                        dict2
                )
                (SeqDict.insert ( channelId, Nothing ) { name = ChannelName.toString channel.name } dict)
                channel.threads
        )
        SeqDict.empty
        channels


{-| How a thread is written in a #mention: the name of its channel and the start of the message
the thread hangs off of. The backend reads mentions with these names, so they have to come out the
same there as they do on the frontend.
-}
threadName : ChannelName -> String -> String
threadName channelName threadMessage =
    ChannelName.toString channelName ++ "/" ++ String.left 50 threadMessage


messageToString :
    Time.Zone
    -> SeqDict userId { a | name : PersonName }
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> SeqDict BytesHash (Result () (MessageContent userId channelId))
    -> Message messageId userId channelId
    -> String
messageToString timezone allUsers3 channels decrypted message =
    case message of
        UserTextMessage a ->
            RichText.toString timezone False allUsers3 channels a.content.content

        EncryptedUserTextMessage a ->
            case SeqDict.get (Encryption.hash a.content) decrypted of
                Just result ->
                    case result of
                        Ok ok ->
                            RichText.toString timezone False allUsers3 channels ok.content

                        Err () ->
                            RichText.failedToDecryptMessageText

                Nothing ->
                    ""

        UserJoinedMessage _ userId _ _ ->
            User.toString userId allUsers3
                ++ " joined!"

        DeletedMessage _ ->
            messageDeleted

        CallStarted callStarted ->
            callStartedText callStarted.endedAt

        GameStarted gameStarted ->
            gameStartedText gameStarted.gameType


callStartedText : Maybe Time.Posix -> String
callStartedText endedAt =
    case endedAt of
        Just _ ->
            callEndedText

        Nothing ->
            "Call started"


gameStartedText : Message.GameType -> String
gameStartedText game =
    case game of
        Message.GameType_Go ->
            "Go match started"

        Message.GameType_WordSpellingGame ->
            "Word Spelling Game started"

        Message.GameType_SheepGame ->
            "Sheep Game started"


messageDeleted : String
messageDeleted =
    "Message deleted"


channelToFrontend :
    Id GuildId
    -> Id ChannelId
    -> Maybe ( ThreadRoute, Maybe ChannelHeaderTab )
    -> OneToOne (SecretId GamePublicId) ( GuildOrFullDmId, Id ChannelMessageId )
    -> BackendChannel
    -> Maybe FrontendChannel
channelToFrontend guildId channelId threadRoute goMatchPublicIds channel =
    case channel.status of
        ChannelActive ->
            let
                preloadMessages =
                    Just NoThread == Maybe.map Tuple.first threadRoute

                messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
                messages =
                    DmChannel.toFrontendHelper preloadMessages channel
            in
            { createdAt = channel.createdAt
            , createdBy = channel.createdBy
            , name = channel.name
            , description = channel.description
            , messages = messages
            , visibleMessages = VisibleMessages.init preloadMessages (IdArray.length channel.messages)
            , isArchived = Nothing
            , threads =
                SeqDict.map
                    (\threadId thread ->
                        Thread.toFrontend (Just (ViewThread threadId) == Maybe.map Tuple.first threadRoute) thread
                    )
                    channel.threads
            , dateDividerDrawings = channel.dateDividerDrawings
            , games =
                DmChannel.gamesToFrontend
                    (GuildOrFullDmId_Guild guildId channelId)
                    threadRoute
                    goMatchPublicIds
                    messages
                    channel
            }
                |> Just

        ChannelDeleted _ ->
            Nothing


{-| We can only see a Discord guild for as long as one of our linked Discord accounts is
still a member of it.
-}
canViewDiscordGuild :
    SeqDict (Discord.Id Discord.UserId) a
    -> MembersAndOwner (Discord.Id Discord.UserId) b
    -> Bool
canViewDiscordGuild linkedDiscordUsers membersAndOwner =
    SeqDict.member (MembersAndOwner.owner membersAndOwner) linkedDiscordUsers
        || not (SeqDict.isEmpty (SeqDict.intersect (MembersAndOwner.members membersAndOwner) linkedDiscordUsers))


type alias Archived =
    { archivedAt : Time.Posix, archivedBy : Id UserId }


type ChannelStatus
    = ChannelActive
    | ChannelDeleted { deletedAt : Time.Posix, deletedBy : Id UserId }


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


createThreadMessageFrontend :
    Id ChannelMessageId
    -> Message ThreadMessageId userId channelId
    ->
        { d
            | messages : MessageArray ChannelMessageId userId channelId
            , visibleMessages : VisibleMessages ChannelMessageId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
    ->
        { d
            | messages : MessageArray ChannelMessageId userId channelId
            , visibleMessages : VisibleMessages ChannelMessageId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
createThreadMessageFrontend threadId message channel =
    { channel
        | threads =
            SeqDict.update
                threadId
                (\maybe ->
                    Maybe.withDefault Thread.frontendInit maybe
                        |> createMessageFrontend [] message
                        |> Just
                )
                channel.threads
    }


createChannelMessageFrontend :
    Message ChannelMessageId userId channelId
    ->
        { d
            | messages : MessageArray ChannelMessageId userId channelId
            , visibleMessages : VisibleMessages ChannelMessageId
            , threads : SeqDict (Id ChannelMessageId) thread
        }
    ->
        { d
            | messages : MessageArray ChannelMessageId userId channelId
            , visibleMessages : VisibleMessages ChannelMessageId
            , threads : SeqDict (Id ChannelMessageId) thread
        }
createChannelMessageFrontend message channel =
    createMessageFrontend (SeqDict.keys channel.threads) message channel


{-| Discord DMs don't have threads, so there are no thread starters to hold on to.
-}
createDiscordDmMessageFrontend :
    Message ChannelMessageId userId channelId
    ->
        { d
            | messages : MessageArray ChannelMessageId userId channelId
            , visibleMessages : VisibleMessages ChannelMessageId
        }
    ->
        { d
            | messages : MessageArray ChannelMessageId userId channelId
            , visibleMessages : VisibleMessages ChannelMessageId
        }
createDiscordDmMessageFrontend message channel =
    createMessageFrontend [] message channel


{-| `keep` is the messages to hold on to if the new message pushes the oldest visible message out,
see `VisibleMessages.unloadHidden`.
-}
createMessageFrontend :
    List (Id messageId)
    -> Message messageId userId channelId
    ->
        { d
            | messages : MessageArray messageId userId channelId
            , visibleMessages : VisibleMessages messageId
        }
    ->
        { d
            | messages : MessageArray messageId userId channelId
            , visibleMessages : VisibleMessages messageId
        }
createMessageFrontend keep message channel =
    let
        visibleMessages : VisibleMessages messageId
        visibleMessages =
            VisibleMessages.increment (MessageArray.length channel.messages) channel.visibleMessages
    in
    if visibleMessages.oldest == channel.visibleMessages.oldest then
        { channel
            | messages = MessageArray.push message channel.messages
            , visibleMessages = visibleMessages
        }

    else
        { channel
            | messages = MessageArray.push message channel.messages
            , visibleMessages = visibleMessages
        }
            |> VisibleMessages.unloadHidden keep


createGuild : Time.Posix -> Id UserId -> GuildName -> BackendGuild
createGuild time userId guildName =
    { createdAt = time
    , createdBy = userId
    , name = guildName
    , icon = Nothing
    , channels =
        SeqDict.fromList
            [ ( Id.fromInt 0
              , { createdAt = time
                , createdBy = userId
                , name = defaultChannelName
                , description = ChannelDescription.empty
                , messages = IdArray.empty
                , status = ChannelActive
                , threads = SeqDict.empty
                , dateDividerDrawings = SeqDict.empty
                , games = SeqDict.empty
                }
              )
            ]
    , membersAndOwner = MembersAndOwner.init SeqDict.empty userId
    , bannedUsers = SeqSet.empty
    , invites = SeqDict.empty
    , lastTypedAt = SeqDict.empty
    }


defaultChannelName : ChannelName
defaultChannelName =
    Unsafe.channelName "general"


discordTopicToDescription : OptionalData (Maybe String) -> ChannelDescription -> ChannelDescription
discordTopicToDescription topic existingDescription =
    case topic of
        Discord.Included (Just topic2) ->
            ChannelDescription.fromStringLossy topic2

        Discord.Included Nothing ->
            ChannelDescription.empty

        Discord.Missing ->
            existingDescription


createChannelFrontend : Time.Posix -> Id UserId -> ChannelName -> ChannelDescription -> FrontendGuild -> FrontendGuild
createChannelFrontend time userId channelName channelDescription guild =
    { guild
        | channels =
            SeqDict.insert
                (Id.nextId guild.channels)
                { createdAt = time
                , createdBy = userId
                , name = channelName
                , description = channelDescription
                , messages = MessageArray.empty
                , visibleMessages = VisibleMessages.empty
                , isArchived = Nothing
                , threads = SeqDict.empty
                , dateDividerDrawings = SeqDict.empty
                , games = SeqDict.empty
                }
                guild.channels
    }


editChannel :
    ChannelName
    -> ChannelDescription
    -> Id ChannelId
    -> { c | channels : SeqDict (Id ChannelId) { d | name : ChannelName, description : ChannelDescription } }
    -> { c | channels : SeqDict (Id ChannelId) { d | name : ChannelName, description : ChannelDescription } }
editChannel channelName channelDescription channelId guild =
    updateChannel (\channel -> { channel | name = channelName, description = channelDescription }) channelId guild


editGuildName : GuildName -> { a | name : GuildName } -> { a | name : GuildName }
editGuildName guildName guild =
    { guild | name = guildName }


deleteChannelFrontend : Id ChannelId -> FrontendGuild -> FrontendGuild
deleteChannelFrontend channelId guild =
    { guild | channels = SeqDict.remove channelId guild.channels }


memberIsTyping :
    userId
    -> Time.Posix
    -> channelId
    -> ThreadRoute
    -> { a | lastTypedAt : SeqDict userId (LastTypedAt channelId) }
    -> { a | lastTypedAt : SeqDict userId (LastTypedAt channelId) }
memberIsTyping userId time channelId threadRoute guild =
    { guild
        | lastTypedAt =
            SeqDict.insert
                userId
                { channelId = channelId, threadRoute = Id.threadRouteWithNoMessage threadRoute, time = time }
                guild.lastTypedAt
    }


dmMemberIsTyping :
    userId
    -> Time.Posix
    -> ThreadRoute
    -> { a | lastTypedAt : SeqDict userId { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix } }
    -> { a | lastTypedAt : SeqDict userId { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix } }
dmMemberIsTyping userId time threadRoute dmChannel =
    { dmChannel
        | lastTypedAt =
            SeqDict.insert
                userId
                { threadRoute = Id.threadRouteWithNoMessage threadRoute, time = time }
                dmChannel.lastTypedAt
    }


discordDmMemberIsTyping :
    userId
    -> Time.Posix
    -> { a | lastTypedAt : SeqDict userId { time : Time.Posix, messageIndex : Maybe (Id messageId) } }
    -> { a | lastTypedAt : SeqDict userId { time : Time.Posix, messageIndex : Maybe (Id messageId) } }
discordDmMemberIsTyping userId time dmChannel =
    { dmChannel
        | lastTypedAt =
            SeqDict.insert userId { time = time, messageIndex = Nothing } dmChannel.lastTypedAt
    }


memberIsEditTypingFrontend :
    userId
    -> Time.Posix
    -> channelId
    -> ThreadRouteWithMessage
    ->
        { d
            | channels :
                SeqDict
                    channelId
                    { e
                        | messages : MessageArray ChannelMessageId userId channelId
                        , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                    }
            , lastTypedAt : SeqDict userId (LastTypedAt channelId)
        }
    ->
        Result
            ()
            { d
                | channels :
                    SeqDict
                        channelId
                        { e
                            | messages : MessageArray ChannelMessageId userId channelId
                            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                        }
                , lastTypedAt : SeqDict userId (LastTypedAt channelId)
            }
memberIsEditTypingFrontend userId time channelId threadRoute guild =
    case SeqDict.get channelId guild.channels of
        Just channel ->
            if isOwnMessageFrontend userId threadRoute channel then
                { guild
                    | lastTypedAt =
                        SeqDict.insert
                            userId
                            { channelId = channelId
                            , threadRoute = Id.threadRouteWithJustMessage threadRoute
                            , time = time
                            }
                            guild.lastTypedAt
                }
                    |> Ok

            else
                Err ()

        Nothing ->
            Err ()


dmMemberIsEditTypingFrontend :
    Time.Posix
    -> userId
    -> ThreadRouteWithMessage
    ->
        { a
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
            , lastTypedAt : SeqDict userId { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }
        }
    ->
        Result
            ()
            { a
                | messages : MessageArray ChannelMessageId userId channelId
                , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                , lastTypedAt : SeqDict userId { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }
            }
dmMemberIsEditTypingFrontend time userId threadRoute dmChannel =
    if isOwnMessageFrontend userId threadRoute dmChannel then
        { dmChannel
            | lastTypedAt =
                SeqDict.insert
                    userId
                    { threadRoute = Id.threadRouteWithJustMessage threadRoute, time = time }
                    dmChannel.lastTypedAt
        }
            |> Ok

    else
        Err ()


discordDmMemberIsEditTypingFrontend :
    Time.Posix
    -> userId
    -> Id messageId
    ->
        { c
            | messages : MessageArray messageId userId channelId
            , lastTypedAt : SeqDict userId { time : Time.Posix, messageIndex : Maybe (Id messageId) }
        }
    ->
        Result
            ()
            { c
                | messages : MessageArray messageId userId channelId
                , lastTypedAt : SeqDict userId { time : Time.Posix, messageIndex : Maybe (Id messageId) }
            }
discordDmMemberIsEditTypingFrontend time userId messageId dmChannel =
    if isAuthor userId (MessageArray.get messageId dmChannel.messages) then
        { dmChannel
            | lastTypedAt =
                SeqDict.insert userId { time = time, messageIndex = Just messageId } dmChannel.lastTypedAt
        }
            |> Ok

    else
        Err ()


isOwnMessageFrontend :
    userId
    -> ThreadRouteWithMessage
    ->
        { a
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
    -> Bool
isOwnMessageFrontend userId threadRoute channel =
    case threadRoute of
        ViewThreadWithMessage threadId messageId ->
            case SeqDict.get threadId channel.threads of
                Just thread ->
                    isAuthor userId (MessageArray.get messageId thread.messages)

                Nothing ->
                    False

        NoThreadWithMessage messageId ->
            isAuthor userId (MessageArray.get messageId channel.messages)


isAuthor : userId -> Maybe (Message messageId userId channelId) -> Bool
isAuthor userId maybeMessage =
    case maybeMessage of
        Just (UserTextMessage data) ->
            data.createdBy == userId

        Just (EncryptedUserTextMessage data) ->
            data.createdBy == userId

        _ ->
            False


addMemberFrontend : Time.Posix -> Id UserId -> FrontendGuild -> Result () FrontendGuild
addMemberFrontend time userId guild =
    case MembersAndOwner.addMember userId { joinedAt = time, lastPostedAt = Nothing } guild.membersAndOwner of
        Ok membersAndOwner ->
            { guild
                | membersAndOwner = membersAndOwner
                , channels =
                    SeqDict.updateIfExists
                        (announcementChannel guild)
                        (createChannelMessageFrontend (Message.userJoined time userId))
                        guild.channels
            }
                |> Ok

        Err () ->
            Err ()


memberPosted :
    Id UserId
    -> Time.Posix
    -> { a | membersAndOwner : MembersAndOwner (Id UserId) GuildMember, lastTypedAt : SeqDict (Id UserId) b }
    -> { a | membersAndOwner : MembersAndOwner (Id UserId) GuildMember, lastTypedAt : SeqDict (Id UserId) b }
memberPosted userId time guild =
    { guild
        | membersAndOwner =
            MembersAndOwner.updateMember
                userId
                (\member -> { member | lastPostedAt = Just time })
                guild.membersAndOwner
        , lastTypedAt = SeqDict.remove userId guild.lastTypedAt
    }


announcementChannel : { a | channels : SeqDict (Id ChannelId) b } -> Id ChannelId
announcementChannel guild =
    SeqDict.keys guild.channels |> List.head |> Maybe.withDefault (Id.fromInt 0)


type alias DiscordChannelGroups channel =
    { uncategorized : List ( Discord.Id Discord.ChannelId, channel )
    , categories :
        List
            { categoryId : Discord.Id Discord.ChannelId
            , category : DiscordCategory
            , channels : List ( Discord.Id Discord.ChannelId, channel )
            }
    }


{-| Orders a guild's channels the way Discord's channel list does: channels outside any category
first, then each category, both by position with ties broken by id. A channel whose category we
don't have is treated as outside any category. Categories with none of the channels in them are left
out.
-}
discordChannelsInDiscordOrder :
    { a
        | channels :
            SeqDict
                (Discord.Id Discord.ChannelId)
                { b
                    | position : Int
                    , parentId : Maybe (Discord.Id Discord.ChannelId)
                }
        , categories : SeqDict (Discord.Id Discord.ChannelId) DiscordCategory
    }
    -> DiscordChannelGroups { b | position : Int, parentId : Maybe (Discord.Id Discord.ChannelId) }
discordChannelsInDiscordOrder guild =
    let
        byCategory :
            SeqDict
                (Maybe (Discord.Id Discord.ChannelId))
                (List
                    ( Discord.Id Discord.ChannelId
                    , { b | position : Int, parentId : Maybe (Discord.Id Discord.ChannelId) }
                    )
                )
        byCategory =
            SeqDict.foldr
                (\channelId channel dict ->
                    let
                        categoryId : Maybe (Discord.Id Discord.ChannelId)
                        categoryId =
                            case channel.parentId of
                                Just parentId ->
                                    if SeqDict.member parentId guild.categories then
                                        Just parentId

                                    else
                                        Nothing

                                Nothing ->
                                    Nothing
                    in
                    SeqDict.update
                        categoryId
                        (\maybeList -> ( channelId, channel ) :: Maybe.withDefault [] maybeList |> Just)
                        dict
                )
                SeqDict.empty
                guild.channels
    in
    { uncategorized =
        SeqDict.get Nothing byCategory
            |> Maybe.withDefault []
            |> List.sortWith (\( idA, a ) ( idB, b ) -> compareDiscordPosition idA a.position idB b.position)
    , categories =
        SeqDict.toList guild.categories
            |> List.sortWith (\( idA, a ) ( idB, b ) -> compareDiscordPosition idA a.position idB b.position)
            |> List.filterMap
                (\( categoryId, category ) ->
                    case SeqDict.get (Just categoryId) byCategory of
                        Just channels ->
                            { categoryId = categoryId
                            , category = category
                            , channels =
                                List.sortWith
                                    (\( idA, a ) ( idB, b ) -> compareDiscordPosition idA a.position idB b.position)
                                    channels
                            }
                                |> Just

                        Nothing ->
                            Nothing
                )
    }


compareDiscordPosition : Discord.Id Discord.ChannelId -> Int -> Discord.Id Discord.ChannelId -> Int -> Order
compareDiscordPosition idA positionA idB positionB =
    case compare positionA positionB of
        EQ ->
            UInt64.compare (Discord.idToUInt64 idA) (Discord.idToUInt64 idB)

        LT ->
            LT

        GT ->
            GT


addReactionEmojiFrontend :
    EmojiOrCustomEmoji
    -> userId
    -> ThreadRouteWithMessage
    ->
        { b
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) { c | messages : MessageArray ThreadMessageId userId channelId }
        }
    ->
        { b
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) { c | messages : MessageArray ThreadMessageId userId channelId }
        }
addReactionEmojiFrontend emoji userId threadRoute channel =
    case threadRoute of
        ViewThreadWithMessage threadId messageId ->
            { channel
                | threads =
                    SeqDict.updateIfExists
                        threadId
                        (addReactionEmojiFrontendHelper emoji userId messageId)
                        channel.threads
            }

        NoThreadWithMessage messageId ->
            addReactionEmojiFrontendHelper emoji userId messageId channel


addReactionEmojiFrontendHelper :
    EmojiOrCustomEmoji
    -> userId
    -> Id messageId
    -> { a | messages : MessageArray messageId userId channelId }
    -> { a | messages : MessageArray messageId userId channelId }
addReactionEmojiFrontendHelper emoji userId messageId channel =
    { channel
        | messages =
            MessageArray.updateIfExists
                messageId
                (Message.addReactionEmoji userId emoji)
                channel.messages
    }


updateChannel :
    (v -> v)
    -> channelId
    -> { a | channels : SeqDict channelId v }
    -> { a | channels : SeqDict channelId v }
updateChannel updateFunc channelId guild =
    { guild | channels = SeqDict.updateIfExists channelId updateFunc guild.channels }


editMessageFrontendHelper :
    Time.Posix
    -> userId
    -> Nonempty (RichText userId channelId)
    -> ChangeAttachments
    -> ThreadRouteWithMessage
    ->
        { b
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
    ->
        Result
            ()
            { b
                | messages : MessageArray ChannelMessageId userId channelId
                , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
            }
editMessageFrontendHelper time editedBy newContent attachedFiles threadRoute channel =
    case threadRoute of
        ViewThreadWithMessage threadMessageIndex messageId ->
            case SeqDict.get threadMessageIndex channel.threads of
                Just thread ->
                    case editMessageFrontendHelperNoThread time editedBy newContent attachedFiles messageId thread of
                        Ok thread2 ->
                            Ok { channel | threads = SeqDict.insert threadMessageIndex thread2 channel.threads }

                        Err () ->
                            Err ()

                Nothing ->
                    Err ()

        NoThreadWithMessage messageId ->
            editMessageFrontendHelperNoThread time editedBy newContent attachedFiles messageId channel


editMessageFrontendHelperNoThread :
    Time.Posix
    -> userId
    -> Nonempty (RichText userId channelId)
    -> ChangeAttachments
    -> Id messageId
    -> { b | messages : MessageArray messageId userId channelId }
    -> Result () { b | messages : MessageArray messageId userId channelId }
editMessageFrontendHelperNoThread time editedBy newContent attachedFiles messageIndex channel =
    case MessageArray.get messageIndex channel.messages of
        Just (UserTextMessage data) ->
            if data.createdBy == editedBy && data.content.content /= newContent then
                { channel
                    | messages =
                        MessageArray.set
                            messageIndex
                            (UserTextMessage (Message.editUserTextMessage time newContent attachedFiles data))
                            channel.messages
                }
                    |> Ok

            else
                Err ()

        _ ->
            Err ()


editEncryptedMessageFrontendHelper :
    Time.Posix
    -> userId
    -> SeqSet FileHash
    -> EncryptedData (MessageContent userId (Id ChannelId))
    -> ThreadRouteWithMessage
    ->
        { b
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
    ->
        Result
            ()
            { b
                | messages : MessageArray ChannelMessageId userId channelId
                , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
            }
editEncryptedMessageFrontendHelper time editedBy fileHashes newContent threadRoute channel =
    case threadRoute of
        ViewThreadWithMessage threadMessageIndex messageId ->
            case SeqDict.get threadMessageIndex channel.threads of
                Just thread ->
                    case
                        editEncryptedMessageFrontendHelperNoThread
                            time
                            editedBy
                            fileHashes
                            newContent
                            messageId
                            thread
                    of
                        Ok thread2 ->
                            Ok { channel | threads = SeqDict.insert threadMessageIndex thread2 channel.threads }

                        Err () ->
                            Err ()

                Nothing ->
                    Err ()

        NoThreadWithMessage messageId ->
            editEncryptedMessageFrontendHelperNoThread time editedBy fileHashes newContent messageId channel


editEncryptedMessageFrontendHelperNoThread :
    Time.Posix
    -> userId
    -> SeqSet FileHash
    -> EncryptedData (MessageContent userId (Id ChannelId))
    -> Id messageId
    -> { b | messages : MessageArray messageId userId channelId }
    -> Result () { b | messages : MessageArray messageId userId channelId }
editEncryptedMessageFrontendHelperNoThread time editedBy fileHashes newContent messageIndex channel =
    case MessageArray.get messageIndex channel.messages of
        Just (EncryptedUserTextMessage data) ->
            if data.createdBy == editedBy then
                { channel
                    | messages =
                        MessageArray.set
                            messageIndex
                            (EncryptedUserTextMessage
                                (Message.editEncryptedUserTextMessage time fileHashes newContent data)
                            )
                            channel.messages
                }
                    |> Ok

            else
                Err ()

        Just (UserTextMessage data) ->
            if data.createdBy == editedBy then
                { channel
                    | messages =
                        MessageArray.set
                            messageIndex
                            (EncryptedUserTextMessage
                                (Message.editAndEncryptUserTextMessage time fileHashes newContent data)
                            )
                            channel.messages
                }
                    |> Ok

            else
                Err ()

        _ ->
            Err ()


forgetEditTyping :
    userId
    -> channelId
    -> ThreadRouteWithMessage
    -> SeqDict userId (LastTypedAt channelId)
    -> SeqDict userId (LastTypedAt channelId)
forgetEditTyping editedBy channelId threadRoute lastTypedAt =
    case SeqDict.get editedBy lastTypedAt of
        Just typing ->
            if typing.channelId == channelId && typing.threadRoute == Id.threadRouteWithJustMessage threadRoute then
                SeqDict.remove editedBy lastTypedAt

            else
                lastTypedAt

        Nothing ->
            lastTypedAt


dmForgetEditTyping :
    userId
    -> ThreadRouteWithMessage
    -> SeqDict userId { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }
    -> SeqDict userId { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }
dmForgetEditTyping editedBy threadRoute lastTypedAt =
    case SeqDict.get editedBy lastTypedAt of
        Just typing ->
            if typing.threadRoute == Id.threadRouteWithJustMessage threadRoute then
                SeqDict.remove editedBy lastTypedAt

            else
                lastTypedAt

        Nothing ->
            lastTypedAt


discordDmForgetEditTyping :
    userId
    -> Id messageId
    -> SeqDict userId { time : Time.Posix, messageIndex : Maybe (Id messageId) }
    -> SeqDict userId { time : Time.Posix, messageIndex : Maybe (Id messageId) }
discordDmForgetEditTyping editedBy messageIndex lastTypedAt =
    case SeqDict.get editedBy lastTypedAt of
        Just typing ->
            if typing.messageIndex == Just messageIndex then
                SeqDict.remove editedBy lastTypedAt

            else
                lastTypedAt

        Nothing ->
            lastTypedAt


removeReactionEmojiFrontend :
    EmojiOrCustomEmoji
    -> userId
    -> ThreadRouteWithMessage
    ->
        { b
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) { c | messages : MessageArray ThreadMessageId userId channelId }
        }
    ->
        { b
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) { c | messages : MessageArray ThreadMessageId userId channelId }
        }
removeReactionEmojiFrontend emoji userId threadRoute channel =
    case threadRoute of
        ViewThreadWithMessage threadId messageId ->
            { channel
                | threads =
                    SeqDict.updateIfExists
                        threadId
                        (removeReactionEmojiFrontendHelper emoji userId messageId)
                        channel.threads
            }

        NoThreadWithMessage messageId ->
            removeReactionEmojiFrontendHelper emoji userId messageId channel


removeReactionEmojiFrontendHelper :
    EmojiOrCustomEmoji
    -> userId
    -> Id messageId
    -> { a | messages : MessageArray messageId userId channelId }
    -> { a | messages : MessageArray messageId userId channelId }
removeReactionEmojiFrontendHelper emoji userId messageId channel =
    { channel
        | messages =
            MessageArray.updateIfExists
                messageId
                (Message.removeReactionEmoji userId emoji)
                channel.messages
    }


markAllChannelsAndThreadsAsViewedFrontend : Id GuildId -> FrontendGuild -> FrontendCurrentUser -> FrontendCurrentUser
markAllChannelsAndThreadsAsViewedFrontend guildId guild user =
    { user
        | lastViewedMessage =
            SeqDict.foldl
                (\channelId channel state ->
                    SeqDict.insert
                        (GuildOrDmId (GuildOrDmId_Guild { guildId = guildId, channelId = channelId }))
                        (DmChannel.latestFrontendMessageId channel)
                        state
                )
                user.lastViewedMessage
                guild.channels
        , lastViewedThreadMessage =
            SeqDict.foldl
                (\channelId channel state ->
                    SeqDict.foldl
                        (\threadId thread state2 ->
                            SeqDict.insert
                                ( GuildOrDmId (GuildOrDmId_Guild { guildId = guildId, channelId = channelId })
                                , threadId
                                )
                                (DmChannel.latestFrontendThreadMessageId thread)
                                state2
                        )
                        state
                        channel.threads
                )
                user.lastViewedThreadMessage
                guild.channels
    }


markAllDiscordChannelsAndThreadsAsViewedFrontend :
    Discord.Id Discord.UserId
    -> Discord.Id Discord.GuildId
    -> DiscordFrontendGuild
    -> FrontendCurrentUser
    -> FrontendCurrentUser
markAllDiscordChannelsAndThreadsAsViewedFrontend currentUserId guildId guild user =
    SeqDict.foldl
        (\channelId channel user2 ->
            let
                guildOrDmId : AnyGuildOrDmId
                guildOrDmId =
                    DiscordGuildOrDmId
                        (DiscordGuildOrDmId_Guild
                            { guildId = guildId, channelId = channelId, currentUserId = currentUserId }
                        )
            in
            { user2
                | lastViewedMessage =
                    SeqDict.insert guildOrDmId (DmChannel.latestFrontendMessageId channel) user2.lastViewedMessage
                , lastViewedThreadMessage =
                    SeqDict.foldl
                        (\threadId thread state ->
                            SeqDict.insert
                                ( guildOrDmId, threadId )
                                (DmChannel.latestFrontendThreadMessageId thread)
                                state
                        )
                        user2.lastViewedThreadMessage
                        channel.threads
            }
        )
        user
        guild.channels


markDiscordDmAsViewedFrontend :
    Discord.Id Discord.UserId
    -> Discord.Id Discord.PrivateChannelId
    -> DiscordFrontendDmChannel
    -> FrontendCurrentUser
    -> FrontendCurrentUser
markDiscordDmAsViewedFrontend currentUserId channelId dmChannel user =
    { user
        | lastViewedMessage =
            SeqDict.insert
                (DiscordGuildOrDmId (DiscordGuildOrDmId_Dm { currentUserId = currentUserId, channelId = channelId }))
                (DmChannel.latestFrontendMessageId dmChannel)
                user.lastViewedMessage
    }


deleteMessageFrontend :
    channelId
    -> ThreadRouteWithMessage
    ->
        { a
            | channels :
                SeqDict
                    channelId
                    { c
                        | messages : MessageArray ChannelMessageId userId channelId
                        , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                    }
        }
    ->
        { a
            | channels :
                SeqDict
                    channelId
                    { c
                        | messages : MessageArray ChannelMessageId userId channelId
                        , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                    }
        }
deleteMessageFrontend channelId threadRoute guild =
    case SeqDict.get channelId guild.channels of
        Just channel ->
            { guild
                | channels =
                    SeqDict.insert
                        channelId
                        (deleteMessageFrontendHelper threadRoute channel)
                        guild.channels
            }

        Nothing ->
            guild


deleteMessageFrontendHelper :
    ThreadRouteWithMessage
    ->
        { a
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
    ->
        { a
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
deleteMessageFrontendHelper threadRoute channel =
    case threadRoute of
        ViewThreadWithMessage threadId messageId ->
            case SeqDict.get threadId channel.threads of
                Just thread ->
                    case MessageArray.get messageId thread.messages of
                        Just message ->
                            case message of
                                UserTextMessage message2 ->
                                    { channel
                                        | threads =
                                            SeqDict.insert
                                                threadId
                                                { thread
                                                    | messages =
                                                        MessageArray.set
                                                            messageId
                                                            (DeletedMessage message2.createdAt)
                                                            thread.messages
                                                }
                                                channel.threads
                                    }

                                EncryptedUserTextMessage message2 ->
                                    { channel
                                        | threads =
                                            SeqDict.insert
                                                threadId
                                                { thread
                                                    | messages =
                                                        MessageArray.set
                                                            messageId
                                                            (DeletedMessage message2.createdAt)
                                                            thread.messages
                                                }
                                                channel.threads
                                    }

                                UserJoinedMessage _ _ _ _ ->
                                    channel

                                DeletedMessage _ ->
                                    channel

                                CallStarted _ ->
                                    channel

                                GameStarted _ ->
                                    channel

                        _ ->
                            channel

                Nothing ->
                    channel

        NoThreadWithMessage messageId ->
            deleteMessageFrontendNoThread messageId channel


{-| Deleting a post in a guild forum deletes the post's title along with everything written
in it. Deleting the message a thread in a normal channel hangs off of leaves the thread
alone instead, which is why this isn't the same as deleting the title on its own.
-}
deleteForumPostFrontend :
    channelId
    -> Id ChannelMessageId
    ->
        { a
            | channels :
                SeqDict
                    channelId
                    { c
                        | messages : MessageArray ChannelMessageId userId channelId
                        , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                    }
        }
    ->
        { a
            | channels :
                SeqDict
                    channelId
                    { c
                        | messages : MessageArray ChannelMessageId userId channelId
                        , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                    }
        }
deleteForumPostFrontend channelId messageId guild =
    case SeqDict.get channelId guild.channels of
        Just channel ->
            let
                channel2 :
                    { c
                        | messages : MessageArray ChannelMessageId userId channelId
                        , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
                    }
                channel2 =
                    deleteMessageFrontendNoThread messageId channel
            in
            { guild
                | channels =
                    SeqDict.insert
                        channelId
                        { channel2 | threads = SeqDict.remove messageId channel2.threads }
                        guild.channels
            }

        Nothing ->
            guild


deleteMessageFrontendNoThread :
    Id messageId
    -> { a | messages : MessageArray messageId userId channelId }
    -> { a | messages : MessageArray messageId userId channelId }
deleteMessageFrontendNoThread messageId channel =
    case MessageArray.get messageId channel.messages of
        Just message ->
            case message of
                UserTextMessage message2 ->
                    { channel
                        | messages = MessageArray.set messageId (DeletedMessage message2.createdAt) channel.messages
                    }

                EncryptedUserTextMessage message2 ->
                    { channel
                        | messages = MessageArray.set messageId (DeletedMessage message2.createdAt) channel.messages
                    }

                UserJoinedMessage _ _ _ _ ->
                    channel

                DeletedMessage _ ->
                    channel

                CallStarted callStarted ->
                    { channel
                        | messages = MessageArray.set messageId (DeletedMessage callStarted.startedAt) channel.messages
                    }

                GameStarted _ ->
                    channel

        _ ->
            channel


getGuildAndChannel : Viewing_ChannelId -> LocalState -> Maybe ( FrontendGuild, FrontendChannel )
getGuildAndChannel { guildId, channelId } local =
    case SeqDict.get guildId local.guilds of
        Just guild ->
            case SeqDict.get channelId guild.channels of
                Just channel ->
                    Just ( guild, channel )

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


getDiscordGuildAndChannel :
    Discord.Id Discord.GuildId
    -> Discord.Id Discord.ChannelId
    ->
        { a
            | discordGuilds :
                SeqDict
                    (Discord.Id Discord.GuildId)
                    { b | channels : SeqDict (Discord.Id Discord.ChannelId) channel }
        }
    -> Maybe ( { b | channels : SeqDict (Discord.Id Discord.ChannelId) channel }, channel )
getDiscordGuildAndChannel guildId channelId local =
    case SeqDict.get guildId local.discordGuilds of
        Just guild ->
            case SeqDict.get channelId guild.channels of
                Just channel ->
                    Just ( guild, channel )

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


getSlackWorkspaceAndChannel :
    Slack.Id Slack.TeamId
    -> Slack.Id Slack.ChannelId
    ->
        { a
            | slackWorkspaces :
                SeqDict
                    (Slack.Id Slack.TeamId)
                    { b | channels : SeqDict (Slack.Id Slack.ChannelId) channel }
        }
    -> Maybe ( { b | channels : SeqDict (Slack.Id Slack.ChannelId) channel }, channel )
getSlackWorkspaceAndChannel teamId channelId local =
    case SeqDict.get teamId local.slackWorkspaces of
        Just workspace ->
            case SeqDict.get channelId workspace.channels of
                Just channel ->
                    Just ( workspace, channel )

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


{-| True when the reader had seen every message in a conversation and the one that just
arrived is the only one they haven't. `Nothing` means they have never opened it, so the
message sitting at index 0 is the only unseen one.
-}
onlyNewMessageIsUnread : Maybe (Id messageId) -> Id messageId -> Bool
onlyNewMessageIsUnread maybeLastViewed newMessageId =
    Id.toInt (Maybe.withDefault (Id.fromInt -1) maybeLastViewed) + 1 == Id.toInt newMessageId


{-| The same as `incrementLastViewedMessageBackend`, plus the unread divider of the
conversation on screen, which moves onto the new message so that nothing appears unread
while the reader is still sitting in it.
-}
incrementLastViewedMessageFrontend :
    AnyGuildOrDmId
    -> ThreadRouteWithMessage
    -> ( UserSession.Viewing, FrontendCurrentUser )
    -> ( UserSession.Viewing, FrontendCurrentUser )
incrementLastViewedMessageFrontend guildOrDmId threadRoute ( viewing, user ) =
    if hasCaughtUp guildOrDmId threadRoute user then
        ( case threadRoute of
            NoThreadWithMessage messageId ->
                UserSession.setPreviouslyLastViewedChannelMessage messageId viewing

            ViewThreadWithMessage _ messageId ->
                UserSession.setPreviouslyLastViewedThreadMessage messageId viewing
        , User.setLastViewedMessage guildOrDmId threadRoute user
        )

    else
        ( viewing, user )


{-| A message the user made themselves is read the moment it exists, whether that's a
message they wrote or the card left behind by a call or a game they started. The unread
divider follows it down only when they had nothing unread above it, so that making one
doesn't quietly clear a divider they still have messages to read under.
-}
ownMessageIsReadFrontend :
    AnyGuildOrDmId
    -> ThreadRouteWithMessage
    -> ( UserSession.Viewing, FrontendCurrentUser )
    -> ( UserSession.Viewing, FrontendCurrentUser )
ownMessageIsReadFrontend guildOrDmId threadRoute ( viewing, user ) =
    ( if hasCaughtUp guildOrDmId threadRoute user then
        case threadRoute of
            NoThreadWithMessage messageId ->
                UserSession.setPreviouslyLastViewedChannelMessage messageId viewing

            ViewThreadWithMessage _ messageId ->
                UserSession.setPreviouslyLastViewedThreadMessage messageId viewing

      else
        viewing
    , User.setLastViewedMessage guildOrDmId threadRoute user
    )


hasCaughtUp :
    AnyGuildOrDmId
    -> ThreadRouteWithMessage
    ->
        { a
            | lastViewedMessage : SeqDict AnyGuildOrDmId (Id ChannelMessageId)
            , lastViewedThreadMessage : SeqDict ( AnyGuildOrDmId, Id ChannelMessageId ) (Id ThreadMessageId)
        }
    -> Bool
hasCaughtUp guildOrDmId threadRoute user =
    case threadRoute of
        NoThreadWithMessage messageId ->
            onlyNewMessageIsUnread (SeqDict.get guildOrDmId user.lastViewedMessage) messageId

        ViewThreadWithMessage threadId messageId ->
            onlyNewMessageIsUnread
                (SeqDict.get ( guildOrDmId, threadId ) user.lastViewedThreadMessage)
                messageId


addEmbedFrontend :
    Id messageId
    -> ( Url, Result e EmbedData )
    -> { a | messages : MessageArray messageId userId channelId }
    -> { a | messages : MessageArray messageId userId channelId }
addEmbedFrontend messageId embed channel =
    { channel
        | messages =
            MessageArray.updateIfExists messageId
                (Message.addEmbed embed)
                channel.messages
    }


usersMentionedOrRepliedToFrontend :
    ThreadRouteWithMaybeMessage
    -> Nonempty (RichText userId channelId)
    ->
        { a
            | messages : MessageArray ChannelMessageId userId channelId
            , threads : SeqDict (Id ChannelMessageId) (FrontendGenericThread userId channelId)
        }
    -> SeqSet userId
usersMentionedOrRepliedToFrontend threadRouteWithRepliedTo content channel =
    (case threadRouteWithRepliedTo of
        ViewThreadWithMaybeMessage threadId maybeRepliedTo ->
            (case SeqDict.get threadId channel.threads of
                Just thread ->
                    repliedToUserIdFrontend maybeRepliedTo thread |> Maybe.map List.singleton |> Maybe.withDefault []

                Nothing ->
                    []
            )
                ++ (case MessageArray.get threadId channel.messages of
                        Just message ->
                            case message of
                                UserTextMessage data ->
                                    [ data.createdBy ]

                                EncryptedUserTextMessage data ->
                                    [ data.createdBy ]

                                UserJoinedMessage _ userJoined _ _ ->
                                    [ userJoined ]

                                DeletedMessage _ ->
                                    []

                                CallStarted { startedBy } ->
                                    [ startedBy ]

                                GameStarted { startedBy } ->
                                    [ startedBy ]

                        _ ->
                            []
                   )

        NoThreadWithMaybeMessage maybeRepliedTo ->
            repliedToUserIdFrontend maybeRepliedTo channel |> Maybe.map List.singleton |> Maybe.withDefault []
    )
        |> List.foldl SeqSet.insert (RichText.mentionsUser content)


repliedToUserIdFrontend :
    Maybe (Id messageId)
    -> { a | messages : MessageArray messageId userId channelId }
    -> Maybe userId
repliedToUserIdFrontend maybeRepliedTo channel =
    case maybeRepliedTo of
        Just repliedTo ->
            case MessageArray.get repliedTo channel.messages of
                Just message ->
                    case message of
                        UserTextMessage repliedToData ->
                            Just repliedToData.createdBy

                        EncryptedUserTextMessage repliedToData ->
                            Just repliedToData.createdBy

                        UserJoinedMessage _ joinedUser _ _ ->
                            Just joinedUser

                        DeletedMessage _ ->
                            Nothing

                        CallStarted { startedBy } ->
                            Just startedBy

                        GameStarted { startedBy } ->
                            Just startedBy

                _ ->
                    Nothing

        Nothing ->
            Nothing


{-| False if Discord's spam bot heuristics is likely to get triggered by sending a message
-}
canSendDiscordMessage : LocalState -> DiscordGuildOrDmId -> Result String ()
canSendDiscordMessage local guildOrDmId =
    case guildOrDmId of
        DiscordGuildOrDmId_Guild _ ->
            Ok ()

        DiscordGuildOrDmId_Dm data ->
            case LinkedAndOtherDiscordUsers.getLinkedUser data.currentUserId local.localUser.discordUsers of
                Just linkedUser ->
                    if linkedUser.needsAuthAgain then
                        Err "Please link your Discord account again"

                    else
                        case SeqDict.get data.channelId local.discordDmChannels of
                            Just channel ->
                                if sentEnoughDiscordDmMessages data.currentUserId channel then
                                    Ok ()

                                else
                                    Err notEnoughDiscordMessagesError

                            Nothing ->
                                Err "Channel not found"

                Nothing ->
                    Err "This Discord user isn't linked to your account"


{-| Discord's spam bot heuristics are likely to trigger if we send messages on behalf of a
linked account in a DM channel it has barely used, so we require a few messages to have
been sent with Discord itself first.
-}
sentEnoughDiscordDmMessages :
    Discord.Id Discord.UserId
    -> { a | members : NonemptyDict (Discord.Id Discord.UserId) { messagesSent : Int } }
    -> Bool
sentEnoughDiscordDmMessages currentUserId channel =
    case NonemptyDict.get currentUserId channel.members of
        Just member ->
            member.messagesSent >= 4

        Nothing ->
            False


{-| Where the last viewed message of a channel sat before the user opened it. Entering a
channel marks it as read, so this is what keeps its unread messages visible while the user is
still looking at them.

A channel with no entry has never been opened, so the reader has seen nothing in it and the
divider belongs above everything rather than nowhere.

-}
previouslyLastViewedMessage : AnyGuildOrDmId -> LocalState -> PreviouslyLastViewedMessage ChannelMessageId
previouslyLastViewedMessage guildOrDmId local =
    SeqDict.get guildOrDmId local.localUser.user.lastViewedMessage
        |> Maybe.withDefault (Id.fromInt -1)
        |> PreviouslyLastViewedMessage


previouslyLastViewedThreadMessage :
    AnyGuildOrDmId
    -> Id ChannelMessageId
    -> LocalState
    -> PreviouslyLastViewedMessage ThreadMessageId
previouslyLastViewedThreadMessage guildOrDmId threadId local =
    SeqDict.get ( guildOrDmId, threadId ) local.localUser.user.lastViewedThreadMessage
        |> Maybe.withDefault (Id.fromInt -1)
        |> PreviouslyLastViewedMessage
