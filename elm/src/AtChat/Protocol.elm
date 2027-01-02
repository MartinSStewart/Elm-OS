module AtChat.Protocol exposing
    ( AdminStatusLoginData(..)
    , ChannelDataToDecrypt
    , ChannelDataToEncrypt
    , ImportChannelError(..)
    , InitialLoadRequest(..)
    , LinkDiscordFailure(..)
    , LinkSlackResult(..)
    , LinkSlackWorkspaceError(..)
    , LocalChange(..)
    , LocalMsg(..)
    , LoginData
    , LoginResult(..)
    , LoginType(..)
    , RepliedToData(..)
    , ServerChange(..)
    , ToBackend(..)
    , ToFrontend(..)
    )

import AtChat.AiChat as AiChat
import AtChat.Call as Call exposing (CallId)
import AtChat.ChannelDescription as ChannelDescription exposing (ChannelDescription)
import AtChat.ChannelName as ChannelName exposing (ChannelName)
import AtChat.CustomEmoji as CustomEmoji exposing (CustomEmojiData)
import AtChat.Discord as Discord exposing (OptionalData)
import AtChat.DmChannel as DmChannel exposing (DiscordFrontendDmChannel, FrontendDmChannel)
import AtChat.DmChannelId as DmChannelId exposing (DmChannelId)
import AtChat.Drawing as Drawing
import AtChat.Effect.Http as Http
import AtChat.Effect.Lamdera exposing (ClientId)
import AtChat.Effect.Time as Time
import AtChat.EmailAddress as EmailAddress exposing (EmailAddress)
import AtChat.Embed as Embed exposing (EmbedData)
import AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji, SkinTone)
import AtChat.Encryption as Encryption exposing (EncryptedData)
import AtChat.FileStatus as FileStatus exposing (Attachment, FileHash, FileId, PeerToPeerId)
import AtChat.Game as Game
import AtChat.Go as Go
import AtChat.GuildName as GuildName exposing (GuildName)
import AtChat.Id as Id exposing (AnyGuildId, AnyGuildOrDmId, ChannelId, ChannelMessageId, CustomEmojiId, DiscordGuildOrDmId, ExportChannelId, GamePublicId, GuildId, GuildOrDmId, Id, InviteLinkId, QuestionId, SlackGuildOrDmId, StickerId, ThreadMessageId, ThreadRoute, ThreadRouteWithMaybeMessage, ThreadRouteWithMessage, UserId, Viewing_DiscordDmId, Viewing_DmId)
import AtChat.IdArray as IdArray exposing (IdArray)
import AtChat.ImageEditor as ImageEditor
import AtChat.LinkedAndOtherDiscordUsers as LinkedAndOtherDiscordUsers exposing (DiscordFrontendCurrentUser, LinkedAndOtherDiscordUsers)
import AtChat.Local as Local exposing (ChangeId)
import AtChat.LocalState as LocalState exposing (DiscordCategory, DiscordFrontendGuild, DiscordRole, FrontendChannel, FrontendGuild, JoinGuildError, LastBackup, LoadingDiscordChannel, SlackFrontendDmChannel, SlackFrontendWorkspace)
import AtChat.Log as Log exposing (Log)
import AtChat.MembersAndOwner as MembersAndOwner exposing (MembersAndOwner)
import AtChat.Message as Message exposing (CallRecordingFile, CallRecordingZip, ChangeAttachments, Message, MessageContent)
import AtChat.MuteSettings as MuteSettings exposing (IsMuted)
import AtChat.Pages.Admin exposing (AdminChange, InitAdminData)
import AtChat.Pagination as Pagination exposing (PageId)
import AtChat.PeerToPeer as PeerToPeer
import AtChat.PersonName as PersonName exposing (PersonName)
import AtChat.Ports as Ports exposing (RegisterPushSubscription, SubscribeData)
import AtChat.RichText as RichText exposing (Domain, RichText)
import AtChat.SecretId as SecretId exposing (SecretId)
import AtChat.SessionIdHash as SessionIdHash exposing (SessionIdHash)
import AtChat.SetViewing as SetViewing exposing (SetViewing)
import AtChat.Slack as Slack exposing (SlackData)
import AtChat.Sticker as Sticker exposing (StickerData)
import AtChat.TextEditor as TextEditor
import AtChat.TwoFactorAuthentication as TwoFactorAuthentication
import AtChat.Url as Url exposing (Url)
import AtChat.User as User exposing (DeletedMessageVisibility, EmailNotifications, EmbedVisibility, FrontendCurrentUser, FrontendUser, NotificationLevel)
import AtChat.UserAgent as UserAgent exposing (UserAgent)
import AtChat.UserColor as UserColor exposing (UserColor)
import AtChat.UserSession as UserSession exposing (ChannelHeaderTab, DiscordFrontendUser, FrontendUserSession, NotificationMode, SlackFrontendUser, ToBeFilledInByBackend, UserOptionSection, UserSession)
import AtChat.VisibleMessages as VisibleMessages exposing (PageRequest)
import AtChat.X25519 as X25519
import Maybe exposing (Maybe)
import Nonempty exposing (Nonempty)
import NonemptyDict exposing (NonemptyDict)
import NonemptySet exposing (NonemptySet)
import NonemptyString exposing (NonemptyString)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


{-| The backend can't email login codes to anyone if it doesn't have a Postmark API key. That
happens when the BackendModel has been reset, which is also when we most need to log in (in order
to upload a backup). In that situation the admin page asks for the recovery password instead.
-}
type LoginType
    = LoginWithEmail
    | LoginWithRecoveryPassword


{-| Why a file the guild owner picked didn't turn into a channel.
-}
type ImportChannelError
    = NotAChannelExport


type InitialLoadRequest
    = InitialLoadRequested_Guild (Id GuildId) (Id ChannelId) ThreadRoute (Maybe ChannelHeaderTab)
    | InitialLoadRequested_Dm DmChannelId ThreadRoute (Maybe ChannelHeaderTab)
    | InitialLoadRequested_DiscordGuild (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRoute
    | InitialLoadRequested_DiscordDm (Discord.Id Discord.UserId) (Discord.Id Discord.PrivateChannelId)
    | InitialLoadRequested_Admin (Maybe (Id PageId))
    | InitialLoadRequested_None


type ToBackend
    = CheckLoginRequest InitialLoadRequest
    | LoginWithTokenRequest InitialLoadRequest Int UserAgent
    | LoginWithTwoFactorRequest InitialLoadRequest Int UserAgent
    | GetLoginTokenRequest EmailAddress
    | LoginWithRecoveryPasswordRequest InitialLoadRequest String UserAgent
    | AdminToBackend AtChat.Pages.Admin.ToBackend
    | LogOutRequest SessionIdHash
    | LocalModelChangeRequest ChangeId LocalChange
    | TwoFactorToBackend TwoFactorAuthentication.ToBackend
    | JoinGuildByInviteRequest (Id GuildId) (SecretId InviteLinkId)
    | FinishUserCreationRequest InitialLoadRequest PersonName UserAgent
    | AiChatToBackend AiChat.ToBackend
    | ReloadDataRequest InitialLoadRequest
    | LinkDiscordRequest Discord.UserAuth
    | LinkSlackRequest SlackData
    | ProfilePictureEditorToBackend ImageEditor.ToBackend
    | AdminDataRequest (Maybe (Id PageId))
    | GetPublicGoMatchRequest (SecretId GamePublicId)
    | ExportChannelRequest ExportChannelId
    | ImportChannelRequest (Id GuildId) { fileName : String, json : String }
    | SharePeerToPeerFileRequest PeerToPeerId PeerToPeer.SharedFile
    | PeerToPeerDownloadRequest GuildOrDmId ThreadRouteWithMessage (Id UserId) PeerToPeerId


type LinkDiscordFailure
    = LinkDiscordHttpError Discord.HttpError
    | LinkDiscordLimitReached


type LinkSlackResult
    = SlackLinkingDisabled
    | LoadedSlackWorkspaces (Nonempty (Result LinkSlackWorkspaceError String))


type LinkSlackWorkspaceError
    = SlackWorkspaceHttpError Slack.HttpError
    | SlackLinkLimitReached


type LoginResult
    = LoginSuccess LoginData
    | LoginTokenInvalid Int
    | NeedsTwoFactorToken
    | NeedsAccountSetup
    | RecoveryPasswordInvalid
    | UserIsDeleted


type ToFrontend
    = CheckLoginResponse LoginType (Result () LoginData)
    | LoginWithTokenResponse LoginResult
    | GetLoginTokenRateLimited
    | SignupsDisabledResponse
    | LoggedOutSession
    | AdminToFrontend AtChat.Pages.Admin.ToFrontend
    | LocalChangeResponse ChangeId LocalChange
    | ChangeBroadcast LocalMsg
    | TwoFactorAuthenticationToFrontend TwoFactorAuthentication.ToFrontend
    | AiChatToFrontend AiChat.ToFrontend
    | YouConnected ClientId
    | ReloadDataResponse (Result () LoginData)
    | PeerToPeerDownloadResponse (Id UserId) PeerToPeerId (Maybe String)
    | PeerToPeerSendFileRequest PeerToPeerId String
    | LinkDiscordResponse (Result LinkDiscordFailure ())
    | LinkSlackResponse LinkSlackResult
    | ProfilePictureEditorToFrontend ImageEditor.ToFrontend
    | GetPublicGoMatchResponse (Result () Go.PublicGoMatchResponse)
    | ExportChannelResponse { fileName : String, json : String }
    | ImportChannelResponse (Id GuildId) (Result ImportChannelError { encryptedMessages : Int })


type alias LoginData =
    { session : UserSession
    , currentlyViewing : UserSession.Viewing
    , adminData : AdminStatusLoginData
    , twoFactorAuthenticationEnabled : Maybe Time.Posix
    , guilds : SeqDict (Id GuildId) FrontendGuild
    , dmChannels : SeqDict (Id UserId) FrontendDmChannel
    , discordDmChannels : SeqDict (Discord.Id Discord.PrivateChannelId) DiscordFrontendDmChannel
    , discordGuilds : SeqDict (Discord.Id Discord.GuildId) DiscordFrontendGuild
    , slackWorkspaces : SeqDict (Slack.Id Slack.TeamId) SlackFrontendWorkspace
    , slackDmChannels : SeqDict (Slack.Id Slack.DmChannelId) SlackFrontendDmChannel
    , slackUsers : SeqDict (Slack.Id Slack.UserId) SlackFrontendUser
    , linkedSlackUsers : SeqDict (Slack.Id Slack.UserId) (Slack.Id Slack.TeamId)
    , slackUsersNeedingAuth : SeqSet (Slack.Id Slack.UserId)
    , user : FrontendCurrentUser
    , otherUsers : SeqDict (Id UserId) FrontendUser
    , discordUsers : LinkedAndOtherDiscordUsers
    , otherSessions : SeqDict SessionIdHash FrontendUserSession
    , publicVapidKey : String
    , textEditor : TextEditor.LocalState
    , stickers : SeqDict (Id StickerId) StickerData
    , customEmojis : SeqDict (Id CustomEmojiId) CustomEmojiData
    , voiceChatPeers : SeqDict CallId (NonemptyDict ( Id UserId, ClientId ) Call.RemoteCallData)
    , callRecordings : SeqDict CallId Call.RecordingStatus
    }


type AdminStatusLoginData
    = IsAdminLoginData InitAdminData
    | IsAdminButNoData
    | IsNotAdminLoginData


type LocalMsg
    = LocalChange (Id UserId) LocalChange
    | ServerChange ServerChange


type RepliedToData
    = NoReplyData
    | RepliedToMessage (Message ChannelMessageId (Id UserId) (Id ChannelId))
    | RepliedToThreadMessage (Message ThreadMessageId (Id UserId) (Id ChannelId))
    | RepliedToGame Game.LoadedMatch


type ServerChange
    = Server_SendMessage
        { senderId : Id UserId
        , sender : FrontendUser
        , sentAt : Time.Posix
        , guildOrDmId : GuildOrDmId
        , content : Nonempty (RichText (Id UserId) (Id ChannelId))
        , threadRoute : Message.ThreadRouteWithRepliedTo
        , attachedFiles : SeqDict (Id FileId) Attachment
        , stickers : SeqDict (Id StickerId) StickerData
        , repliedToData : RepliedToData
        }
    | Server_Slack_SendMessage Time.Posix SlackGuildOrDmId ThreadRoute (Nonempty (RichText (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))) (SeqDict (Id FileId) Attachment) (Maybe (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)))
    | Server_Slack_EditMessage Time.Posix (Slack.Id Slack.UserId) SlackGuildOrDmId ThreadRouteWithMessage (Nonempty (RichText (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)))
    | Server_Slack_DeleteMessage SlackGuildOrDmId ThreadRouteWithMessage
    | Server_Slack_UnlinkUser (Slack.Id Slack.UserId)
    | Server_Slack_UserLoaded (Slack.Id Slack.UserId) SlackFrontendUser
    | Server_Slack_WorkspaceRenamed (Slack.Id Slack.TeamId) String
    | Server_Slack_ChannelRenamed (Slack.Id Slack.TeamId) (Slack.Id Slack.ChannelId) ChannelName
    | Server_Slack_NeedsAuthAgain (Slack.Id Slack.UserId)
    | Server_Slack_GotMessageEmbed SlackGuildOrDmId ThreadRouteWithMessage ( Url, Result () EmbedData )
    | Server_Slack_LinkedUserLoaded
        (Slack.Id Slack.UserId)
        (Slack.Id Slack.TeamId)
        { workspaces : SeqDict (Slack.Id Slack.TeamId) SlackFrontendWorkspace
        , dmChannels : SeqDict (Slack.Id Slack.DmChannelId) SlackFrontendDmChannel
        , users : SeqDict (Slack.Id Slack.UserId) SlackFrontendUser
        , customEmojis : SeqDict (Id CustomEmojiId) CustomEmojiData
        , markNewDmsAsViewed : Bool
        }
    | Server_Slack_CustomEmojisLoaded (SeqDict (Id CustomEmojiId) CustomEmojiData)
    | Server_Slack_CustomEmojiAdded (Slack.Id Slack.TeamId) (Id CustomEmojiId) CustomEmojiData
    | Server_Slack_AddReactionEmoji (Slack.Id Slack.UserId) SlackGuildOrDmId ThreadRouteWithMessage EmojiOrCustomEmoji
    | Server_Slack_RemoveReactionEmoji (Slack.Id Slack.UserId) SlackGuildOrDmId ThreadRouteWithMessage EmojiOrCustomEmoji
    | Server_Discord_SendMessage Time.Posix DiscordGuildOrDmId DiscordFrontendUser (Nonempty (RichText (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))) ThreadRouteWithMaybeMessage (SeqDict (Id FileId) Attachment) (SeqDict (Id StickerId) StickerData)
    | Server_NewChannel Time.Posix (Id GuildId) ChannelName ChannelDescription
    | Server_ImportedChannel (Id GuildId) (Id ChannelId) FrontendChannel
    | Server_EditChannel (Id GuildId) (Id ChannelId) ChannelName ChannelDescription
    | Server_DeleteChannel (Id GuildId) (Id ChannelId)
    | Server_EditGuildName (Id GuildId) GuildName
    | Server_DeleteGuild (Id GuildId)
    | Server_NewInviteLink Time.Posix (Id UserId) (Id GuildId) (SecretId InviteLinkId)
    | Server_DeleteInviteLink (Id GuildId) (SecretId InviteLinkId)
    | Server_MemberJoined Time.Posix (Id UserId) (Id GuildId) FrontendUser
    | Server_MemberLeft (Id UserId) (Id GuildId)
    | Server_YouJoinedGuildByInvite
        (Result
            JoinGuildError
            { guildId : Id GuildId
            , guild : FrontendGuild
            , owner : FrontendUser
            , members : SeqDict (Id UserId) FrontendUser
            }
        )
    | Server_MemberTyping Time.Posix (Id UserId) GuildOrDmId ThreadRoute
    | Server_DiscordGuildMemberTyping Time.Posix (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRoute
    | Server_DiscordDmMemberTyping Time.Posix (Discord.Id Discord.UserId) (Discord.Id Discord.PrivateChannelId)
    | Server_AddReactionEmoji (Id UserId) GuildOrDmId ThreadRouteWithMessage EmojiOrCustomEmoji
    | Server_CallRecordingStarted GuildOrDmId (Id ChannelMessageId) Time.Posix (NonemptySet (Id UserId))
    | Server_CallRecordingUploadProgress GuildOrDmId (Id ChannelMessageId) (CallRecordingFile (Id UserId))
    | Server_CallRecordingUploadFinished GuildOrDmId (Id ChannelMessageId) (Id UserId)
    | Server_CallRecordingZipBuilt GuildOrDmId (Id ChannelMessageId) CallRecordingZip
    | Server_RemoveReactionEmoji (Id UserId) GuildOrDmId ThreadRouteWithMessage EmojiOrCustomEmoji
    | Server_DiscordAddReactionGuildEmoji (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage EmojiOrCustomEmoji
    | Server_DiscordAddReactionDmEmoji (Discord.Id Discord.UserId) (Discord.Id Discord.PrivateChannelId) (Id ChannelMessageId) EmojiOrCustomEmoji
    | Server_DiscordRemoveReactionGuildEmoji (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage EmojiOrCustomEmoji
    | Server_DiscordRemoveReactionDmEmoji (Discord.Id Discord.UserId) (Discord.Id Discord.PrivateChannelId) (Id ChannelMessageId) EmojiOrCustomEmoji
    | Server_SendEditMessage Time.Posix (Id UserId) GuildOrDmId ThreadRouteWithMessage (Nonempty (RichText (Id UserId) (Id ChannelId))) (SeqDict (Id FileId) Attachment)
    | Server_DiscordSendEditGuildMessage Time.Posix (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage (Nonempty (RichText (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))) ChangeAttachments
    | Server_DiscordSendEditDmMessage Time.Posix Viewing_DiscordDmId (Id ChannelMessageId) (Nonempty (RichText (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))) ChangeAttachments
    | Server_MemberEditTyping Time.Posix (Id UserId) AnyGuildOrDmId ThreadRouteWithMessage
    | Server_DeleteMessage AnyGuildOrDmId ThreadRouteWithMessage
    | Server_DiscordDeleteGuildMessage (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage
    | Server_DiscordForumPostDeleted (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) (Id ChannelMessageId)
    | Server_DiscordDeleteDmMessage (Discord.Id Discord.PrivateChannelId) (Id ChannelMessageId)
    | Server_SetName (Id UserId) PersonName
    | Server_SetUserColor (Id UserId) UserColor
    | Server_SetUserIcon (Id UserId) (Maybe FileHash)
    | Server_SetGuildIcon (Id GuildId) (Maybe FileHash)
    | Server_PushNotificationsReset String
    | Server_SetGuildNotificationLevel (Id GuildId) NotificationLevel
    | Server_SetDiscordGuildNotificationLevel (Discord.Id Discord.GuildId) NotificationLevel
    | Server_SetSlackWorkspaceNotificationLevel (Slack.Id Slack.TeamId) NotificationLevel
    | Server_PushNotificationFailed SubscribeData Http.Error
    | Server_NewSession SessionIdHash FrontendUserSession
    | Server_LoggedOut SessionIdHash
    | Server_CurrentlyViewing SessionIdHash ClientId UserSession.Viewing
    | Server_ClientDisconnected SessionIdHash ClientId Time.Posix
    | Server_TextEditor TextEditor.ServerChange
    | Server_LinkDiscordUser (Discord.Id Discord.UserId) DiscordFrontendCurrentUser
    | Server_UnlinkDiscordUser (Discord.Id Discord.UserId)
    | Server_DiscordChannelCreated (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) Bool ChannelName (OptionalData (Maybe String)) (List Discord.Overwrite) Int (Maybe (Discord.Id Discord.ChannelId))
    | Server_DiscordDmChannelCreated (Discord.Id Discord.PrivateChannelId) (NonemptyDict (Discord.Id Discord.UserId) { messagesSent : Int })
    | Server_DiscordDmChannelRecipientRemoved (Discord.Id Discord.PrivateChannelId) (Discord.Id Discord.UserId)
    | Server_DiscordNeedsAuthAgain (Discord.Id Discord.UserId)
    | Server_DiscordUserLoadingDataIsDone
        (Discord.Id Discord.UserId)
        (Result
            Time.Posix
            { discordGuilds : SeqDict (Discord.Id Discord.GuildId) DiscordFrontendGuild
            , discordDms : SeqDict (Discord.Id Discord.PrivateChannelId) DiscordFrontendDmChannel
            , discordUsers : SeqDict (Discord.Id Discord.UserId) DiscordFrontendUser
            , markEverythingAsViewed : Bool
            }
        )
    | Server_StartReloadingDiscordUser Time.Posix (Discord.Id Discord.UserId)
    | Server_LoadingDiscordChannelChanged (Discord.Id Discord.UserId) (Maybe (LoadingDiscordChannel Int))
    | Server_LoadAdminData InitAdminData
    | Server_NewLog Time.Posix Log
    | Server_BackupGenerated LastBackup
    | Server_GotGuildMessageEmbed (Id GuildId) (Id ChannelId) ThreadRouteWithMessage ( Url, Result () EmbedData )
    | Server_GotDmMessageEmbed (Id UserId) ThreadRouteWithMessage ( Url, Result () EmbedData )
    | Server_GotDiscordGuildMessageEmbed
        (Discord.Id Discord.GuildId)
        (Discord.Id Discord.ChannelId)
        ThreadRouteWithMessage
        ( Url
        , Result () EmbedData
        )
    | Server_GotDiscordDmMessageEmbed
        (Discord.Id Discord.PrivateChannelId)
        (Id ChannelMessageId)
        ( Url
        , Result () EmbedData
        )
    | Server_DiscordGuildJoinedOrCreated (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) DiscordFrontendGuild
    | Server_DiscordGuildLeftOrDeleted (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId)
    | Server_DiscordUpdateChannel (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) (OptionalData (Maybe String)) (OptionalData (Maybe String)) (List Discord.Overwrite) Int (Maybe (Discord.Id Discord.ChannelId))
    | Server_DiscordChannelDeleted (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId)
    | Server_DiscordUpdateCategory (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) DiscordCategory
    | Server_DiscordCategoryDeleted (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId)
    | Server_DiscordUpdateGuild (Discord.Id Discord.GuildId) GuildName (Maybe FileHash) (SeqDict (Discord.Id Discord.RoleId) DiscordRole)
    | Server_DiscordUpdateRole (Discord.Id Discord.GuildId) (Discord.Id Discord.RoleId) DiscordRole
    | Server_DiscordUpdateGuildCustomEmojis (Discord.Id Discord.GuildId) (SeqSet (Id CustomEmojiId))
    | Server_UpdateDiscordMembers
        (Discord.Id Discord.GuildId)
        (MembersAndOwner
            (Discord.Id Discord.UserId)
            { joinedAt : Maybe Time.Posix
            , roles : SeqSet (Discord.Id Discord.RoleId)
            }
        )
    | Server_DiscordGuildMemberJoined Time.Posix (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) (Discord.Id Discord.UserId) PersonName UserColor
    | Server_LinkedDiscordUserStickersLoaded (SeqDict (Id StickerId) StickerData)
    | Server_LinkedDiscordUserCustomEmojisLoaded (SeqDict (Id CustomEmojiId) CustomEmojiData)
    | Server_VoiceChatChange Call.ServerChange
    | Server_Game (Id UserId) GuildOrDmId Game.LocalChange
    | Server_Drawing (Id UserId) AnyGuildOrDmId Drawing.AnchorType Drawing.LocalChange
    | Server_SetMuteChannel (Id GuildId) (Id ChannelId) IsMuted
    | Server_SetMuteThread (Id GuildId) (Id ChannelId) (Id ChannelMessageId) IsMuted
    | Server_SetMuteDiscordChannel (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) IsMuted
    | Server_SetMuteDiscordThread (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) (Id ChannelMessageId) IsMuted
    | Server_SetMuteGuild (Id GuildId) IsMuted
    | Server_SetGuildOrder (List AnyGuildId)
    | Server_SetMuteDiscordGuild (Discord.Id Discord.GuildId) IsMuted
    | Server_SetMuteSlackWorkspace (Slack.Id Slack.TeamId) IsMuted
    | Server_SetMuteSlackChannel (Slack.Id Slack.TeamId) (Slack.Id Slack.ChannelId) IsMuted
    | Server_SetMuteSlackThread (Slack.Id Slack.TeamId) (Slack.Id Slack.ChannelId) (Id ChannelMessageId) IsMuted
    | Server_SetMuteDiscordDm (Discord.Id Discord.PrivateChannelId) IsMuted
    | Server_SetMuteSlackDm (Slack.Id Slack.DmChannelId) IsMuted
    | Server_SetMuteSlackDmThread (Slack.Id Slack.DmChannelId) (Id ChannelMessageId) IsMuted
    | Server_DiscordAvatarsLoaded (Discord.Id Discord.UserId) DiscordFrontendUser
      -- The DM is named from the point of view of whoever is receiving this, so the user
      -- that asked for encryption is named separately.
    | Server_E2eeRequested Viewing_DmId ( Id UserId, SessionIdHash )
    | Server_E2eeRequestCancelled Viewing_DmId
    | Server_E2eeRequestDeclined Viewing_DmId (Id UserId)
    | Server_E2eeAccepted Viewing_DmId Time.Posix
    | Server_SetPublicKey (Id UserId) X25519.PublicKey
    | Server_SendEncryptedMessage
        { senderId : Id UserId
        , sender : FrontendUser
        , sentAt : Time.Posix
        , id : Viewing_DmId
        , content : EncryptedData (MessageContent (Id UserId) (Id ChannelId))
        , threadRoute : Message.ThreadRouteWithRepliedTo
        , fileHashes : SeqSet FileHash
        , repliedToData : RepliedToData
        }
    | Server_SendEncryptedEditMessage Time.Posix (Id UserId) Viewing_DmId ThreadRouteWithMessage (SeqSet FileHash) (EncryptedData (MessageContent (Id UserId) (Id ChannelId)))
    | Server_DisableE2ee Time.Posix (Id UserId) Viewing_DmId


type LocalChange
    = Local_Invalid
    | Local_Admin AdminChange
      -- The emojis used in the message are worked out by the frontend (less work for the backend and it doesn't matter if the frontend lies)
    | Local_SendMessage Time.Posix Time.Zone GuildOrDmId NonemptyString Message.ThreadRouteWithRepliedTo (SeqDict (Id FileId) Attachment) (List EmojiOrCustomEmoji)
    | Local_Discord_SendMessage Time.Posix Time.Zone DiscordGuildOrDmId NonemptyString ThreadRouteWithMaybeMessage (SeqDict (Id FileId) Attachment)
    | Local_Slack_SendMessage Time.Posix Time.Zone SlackGuildOrDmId ThreadRoute NonemptyString (SeqDict (Id FileId) Attachment)
    | Local_Slack_SendEditMessage Time.Posix Time.Zone SlackGuildOrDmId ThreadRouteWithMessage NonemptyString
    | Local_Slack_UnlinkUser (Slack.Id Slack.UserId)
    | Local_Slack_ReloadUser (Slack.Id Slack.UserId)
    | Local_NewChannel Time.Posix (Id GuildId) ChannelName ChannelDescription
    | Local_EditChannel (Id GuildId) (Id ChannelId) ChannelName ChannelDescription
    | Local_DeleteChannel (Id GuildId) (Id ChannelId)
    | Local_EditGuildName (Id GuildId) GuildName
    | Local_DeleteGuild (Id GuildId)
    | Local_LeaveGuild (Id GuildId)
    | Local_NewInviteLink Time.Posix (Id GuildId) (ToBeFilledInByBackend (SecretId InviteLinkId))
    | Local_DeleteInviteLink (Id GuildId) (SecretId InviteLinkId)
    | Local_BanMember (Id GuildId) (Id UserId)
    | Local_NewGuild Time.Posix GuildName (ToBeFilledInByBackend (Id GuildId))
    | Local_MemberTyping Time.Posix ( AnyGuildOrDmId, ThreadRoute )
    | Local_AddReactionEmoji AnyGuildOrDmId ThreadRouteWithMessage EmojiOrCustomEmoji
    | Local_RemoveReactionEmoji AnyGuildOrDmId ThreadRouteWithMessage EmojiOrCustomEmoji
    | Local_SendEditMessage Time.Posix Time.Zone GuildOrDmId ThreadRouteWithMessage NonemptyString (SeqDict (Id FileId) Attachment)
    | Local_Discord_SendEditGuildMessage Time.Posix Time.Zone (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) ThreadRouteWithMessage NonemptyString
    | Local_Discord_SendEditDmMessage Time.Posix Time.Zone Viewing_DiscordDmId (Id ChannelMessageId) NonemptyString
    | Local_MemberEditTyping Time.Posix AnyGuildOrDmId ThreadRouteWithMessage
    | Local_SetLastViewed AnyGuildOrDmId ThreadRouteWithMessage
    | Local_DeleteMessage AnyGuildOrDmId ThreadRouteWithMessage
    | Local_CurrentlyViewing { markMessagesAsViewed : Bool } SetViewing
    | Local_SetName PersonName
    | Local_LoadChannelMessages GuildOrDmId (PageRequest ChannelMessageId) (ToBeFilledInByBackend DmChannel.LoadedMessages)
    | Local_LoadThreadMessages GuildOrDmId (Id ChannelMessageId) (PageRequest ThreadMessageId) (ToBeFilledInByBackend (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Id UserId) (Id ChannelId))))
    | Local_Slack_LoadChannelMessages SlackGuildOrDmId (PageRequest ChannelMessageId) (ToBeFilledInByBackend (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))))
    | Local_Slack_LoadThreadMessages SlackGuildOrDmId (Id ChannelMessageId) (PageRequest ThreadMessageId) (ToBeFilledInByBackend (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))))
    | Local_Discord_LoadChannelMessages DiscordGuildOrDmId (PageRequest ChannelMessageId) (ToBeFilledInByBackend (SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))))
    | Local_Discord_LoadThreadMessages DiscordGuildOrDmId (Id ChannelMessageId) (PageRequest ThreadMessageId) (ToBeFilledInByBackend (SeqDict (Id ThreadMessageId) (Message ThreadMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))))
    | Local_SetGuildNotificationLevel (Id GuildId) NotificationLevel
    | Local_SetDiscordGuildNotificationLevel (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) NotificationLevel
    | Local_SetSlackWorkspaceNotificationLevel (Slack.Id Slack.UserId) (Slack.Id Slack.TeamId) NotificationLevel
    | Local_SetNotificationMode NotificationMode
    | Local_ExpandUserOptionSection UserOptionSection { collapseOthers : Bool }
    | Local_CollapseUserOptionSection UserOptionSection
    | Local_SetSheepGameQuestions (IdArray QuestionId UserSession.SheepGameQuestion)
    | Local_SetEmailNotifications EmailNotifications
    | Local_SetEmbedVisibility EmbedVisibility
    | Local_SetDeletedMessageVisibility DeletedMessageVisibility
    | Local_ScheduleAccountDeletion Time.Posix
    | Local_CancelAccountDeletion
    | Local_RegisterPushSubscription Time.Posix RegisterPushSubscription
    | Local_TextEditor TextEditor.LocalChange
    | Local_UnlinkDiscordUser (Discord.Id Discord.UserId)
    | Local_StartReloadingDiscordUser Time.Posix (Discord.Id Discord.UserId)
    | Local_LinkDiscordAcknowledgementIsChecked Bool
    | Local_LinkSlackAcknowledgementIsChecked Bool
    | Local_SetDomainWhitelist Bool Domain
    | Local_SetEmojiSkinTone (Maybe SkinTone)
    | Local_SetUserColor UserColor
    | Local_AddCustomEmojisAndStickersToUser (SeqSet (Id CustomEmojiId)) (SeqSet (Id StickerId))
    | Local_VoiceChatChange Call.LocalChange
    | Local_Game GuildOrDmId Game.LocalChange
    | Local_Drawing AnyGuildOrDmId Drawing.AnchorType Drawing.LocalChange
    | Local_SetMuteChannel (Id GuildId) (Id ChannelId) IsMuted
    | Local_SetMuteThread (Id GuildId) (Id ChannelId) (Id ChannelMessageId) IsMuted
    | Local_SetMuteDiscordChannel (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) IsMuted
    | Local_SetMuteDiscordThread (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) (Discord.Id Discord.ChannelId) (Id ChannelMessageId) IsMuted
    | Local_SetMuteGuild (Id GuildId) IsMuted
    | Local_SetMuteDiscordGuild (Discord.Id Discord.UserId) (Discord.Id Discord.GuildId) IsMuted
    | Local_SetMuteSlackWorkspace (Slack.Id Slack.UserId) (Slack.Id Slack.TeamId) IsMuted
    | Local_SetMuteSlackChannel (Slack.Id Slack.UserId) (Slack.Id Slack.TeamId) (Slack.Id Slack.ChannelId) IsMuted
    | Local_SetMuteSlackThread (Slack.Id Slack.UserId) (Slack.Id Slack.TeamId) (Slack.Id Slack.ChannelId) (Id ChannelMessageId) IsMuted
    | Local_SetMuteDiscordDm (Discord.Id Discord.UserId) (Discord.Id Discord.PrivateChannelId) IsMuted
    | Local_SetMuteSlackDm (Slack.Id Slack.UserId) (Slack.Id Slack.DmChannelId) IsMuted
    | Local_SetMuteSlackDmThread (Slack.Id Slack.UserId) (Slack.Id Slack.DmChannelId) (Id ChannelMessageId) IsMuted
    | Local_RequestE2ee Viewing_DmId
    | Local_DeclineE2eeRequestAsInitiator Viewing_DmId
    | Local_DeclineE2eeRequest Viewing_DmId
    | Local_SetPublicKey X25519.PublicKey (ToBeFilledInByBackend (SeqDict Viewing_DmId ChannelDataToEncrypt))
    | Local_EncryptOldMessages
        Viewing_DmId
        (List
            ( ThreadRouteWithMessage
            , SeqSet FileHash
            , EncryptedData (MessageContent (Id UserId) (Id ChannelId))
            )
        )
    | Local_DisableE2ee Viewing_DmId (ToBeFilledInByBackend ChannelDataToDecrypt)
    | Local_DecryptOldMessages
        Viewing_DmId
        Time.Posix
        (List
            ( ThreadRouteWithMessage
            , MessageContent (Id UserId) (Id ChannelId)
            )
        )
    | Local_SetE2eeRisksAccepted Bool
    | Local_SetGuildOrder (List AnyGuildId)
    | Local_AcceptE2ee Viewing_DmId Time.Posix (ToBeFilledInByBackend (SeqDict Viewing_DmId ChannelDataToEncrypt))
    | -- The second ciphertext is the line the recipient's push notification shows. The
      -- server can't write one for a message it can't read, so the sender encrypts it too.
      Local_SendEncryptedMessage Time.Posix Viewing_DmId (SeqSet FileHash) (EncryptedData (MessageContent (Id UserId) (Id ChannelId))) (EncryptedData String) Message.ThreadRouteWithRepliedTo
    | Local_SendEncryptedEditMessage Time.Posix Viewing_DmId ThreadRouteWithMessage (SeqSet FileHash) (EncryptedData (MessageContent (Id UserId) (Id ChannelId)))


{-| The ciphertext of every message in one conversation, handed to the client that is
turning encryption off so it can put the plain text back.
-}
type alias ChannelDataToDecrypt =
    { channel : SeqDict (Id ChannelMessageId) (EncryptedData (MessageContent (Id UserId) (Id ChannelId)))
    , threads :
        SeqDict
            (Id ChannelMessageId)
            (NonemptyDict (Id ThreadMessageId) (EncryptedData (MessageContent (Id UserId) (Id ChannelId))))
    }


type alias ChannelDataToEncrypt =
    { channel : SeqDict (Id ChannelMessageId) (MessageContent (Id UserId) (Id ChannelId))
    , threads : SeqDict (Id ChannelMessageId) (SeqDict (Id ThreadMessageId) (MessageContent (Id UserId) (Id ChannelId)))
    }
