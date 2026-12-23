module AtChat.BackendMsgLog exposing
    ( BackendMsgLog(..)
    , BackendMsgLogData
    )

import AtChat.Effect.Time as Time


type alias BackendMsgLogData =
    { backendMsgLog : BackendMsgLog, startTime : Time.Posix, endTime : Time.Posix }


{-| One variant per BackendMsg variant, so that the admin page can show how often each
kind of update runs and how long it takes without holding on to the messages themselves.
-}
type BackendMsgLog
    = BackendMsgLog_SentLoginEmail
    | BackendMsgLog_UserConnected
    | BackendMsgLog_UserDisconnected
    | BackendMsgLog_UserDisconnectedWithTime
    | BackendMsgLog_RecordingRequestTick
    | BackendMsgLog_BackendGotTime
    | BackendMsgLog_SentLogErrorEmail
    | BackendMsgLog_SentNotificationEmail
    | BackendMsgLog_DiscordUserWebsocketMsg
    | BackendMsgLog_SentDiscordGuildMessage
    | BackendMsgLog_SentDiscordDmMessage
    | BackendMsgLog_DeletedDiscordGuildMessage
    | BackendMsgLog_DeletedDiscordDmMessage
    | BackendMsgLog_EditedDiscordGuildMessage
    | BackendMsgLog_EditedDiscordDmMessage
    | BackendMsgLog_DiscordAddedReactionToGuildMessage
    | BackendMsgLog_DiscordAddedReactionToDmMessage
    | BackendMsgLog_DiscordRemovedReactionToGuildMessage
    | BackendMsgLog_DiscordRemovedReactionToDmMessage
    | BackendMsgLog_DiscordTypingIndicatorSent
    | BackendMsgLog_AiChatBackendMsg
    | BackendMsgLog_GotDiscordUserAvatars
    | BackendMsgLog_SentNotification
    | BackendMsgLog_GotVapidKeys
    | BackendMsgLog_LinkDiscordUserStep1
    | BackendMsgLog_GotSlackUser
    | BackendMsgLog_GotChangedSlackUser
    | BackendMsgLog_SlackChangedReaction
    | BackendMsgLog_SlackDeletedMessage
    | BackendMsgLog_SlackEditedMessage
    | BackendMsgLog_SlackMessageFilesUploaded
    | BackendMsgLog_LinkSlackUserStep1
    | BackendMsgLog_LinkSlackUserStep2
    | BackendMsgLog_RefreshedSlackConversations
    | BackendMsgLog_CaughtUpSlackMessages
    | BackendMsgLog_CheckedSlackAuth
    | BackendMsgLog_SlackGotMessageEmbed
    | BackendMsgLog_SentSlackMessage
    | BackendMsgLog_SlackWebsocketCreatedHandle
    | BackendMsgLog_SlackWebsocketClosedByBackend
    | BackendMsgLog_SlackWebsocketMsg
    | BackendMsgLog_SlackWebsocketSentData
    | BackendMsgLog_SlackWebsocketReconnectTick
    | BackendMsgLog_ReloadDiscordUserStep1
    | BackendMsgLog_HandleReadyDataStep2
    | BackendMsgLog_WebsocketCreatedHandleForUser
    | BackendMsgLog_WebsocketClosedByBackendForUser
    | BackendMsgLog_GatewayReconnectTick
    | BackendMsgLog_WebsocketSentDataForUser
    | BackendMsgLog_DiscordMessageCreate_AttachmentsUploaded
    | BackendMsgLog_DiscordMessageUpdate_AttachmentsUploaded
    | BackendMsgLog_ReloadedDiscordGuildChannel
    | BackendMsgLog_ReloadedDiscordDmChannel
    | BackendMsgLog_ExportBackendStep
      -- No longer created. Removing it would shift the Wire3 tags of the constructors sorting after it
      -- and break decoding backups that contain backendMsgLogs.
    | BackendMsgLog_CountToFrontendStep
    | BackendMsgLog_DownloadBackupChunkStep
    | BackendMsgLog_ScheduledExportBackendStep
    | BackendMsgLog_GotDiscordGuildChannelMessages
    | BackendMsgLog_GotDiscordDmChannelMessages
    | BackendMsgLog_GotTimeForFailedToParseDiscordWebsocket
    | BackendMsgLog_GotTimeForDiscordForumPostRenamed
    | BackendMsgLog_GotTimeForDiscordGuildBan
    | BackendMsgLog_GotGuildMessageEmbed
    | BackendMsgLog_GotDmMessageEmbed
    | BackendMsgLog_DiscordGotGuildMessageEmbed
    | BackendMsgLog_DiscordGotDmMessageEmbed
    | BackendMsgLog_DiscordGotDataForJoinedOrCreatedGuild
    | BackendMsgLog_DiscordGotGuildIcon
    | BackendMsgLog_ToBackendCompleted
    | BackendMsgLog_GotDiscordReadyDataStickers
    | BackendMsgLog_GotDiscordCatchUpMessages
    | BackendMsgLog_GotDiscordMessageStickers
    | BackendMsgLog_GotDiscordReadyDataCustomEmojis
    | BackendMsgLog_GotSlackCustomEmojis
    | BackendMsgLog_GotDiscordMessageCustomEmojis
    | BackendMsgLog_HourlyUpdate
    | BackendMsgLog_GotDiscordStandardStickerPacks
    | BackendMsgLog_ScheduledExportUploadResult
    | BackendMsgLog_RegeneratedServerSecret
    | BackendMsgLog_DeletedOrphanedFiles
    | BackendMsgLog_HourlyDeletedOrphanedFiles
    | BackendMsgLog_ReloadedDiscordGuildForAdmin
    | BackendMsgLog_GotTimeForWebsocketListenClose
    | BackendMsgLog_Rpc_GotFileUpload
    | BackendMsgLog_GotEnglishWordList
    | BackendMsgLog_GotSwedishWordList
    | BackendMsgLog_Rpc_UserJoinedCall
    | BackendMsgLog_Rpc_NotifyAdmins
    | BackendMsgLog_Rpc_RecordingUploadProgress
    | BackendMsgLog_Rpc_RecordingUploadFinished
    | BackendMsgLog_Rpc_RecordingZipBuilt
    | BackendMsgLog_GotTimeForBackendMsg
    | BackendMsgLog_BackendMsgCompleted
