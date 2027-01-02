module AtChat.FrontendExtra exposing
    ( addEncryptedDmMessage
    , addMessageSender
    , addReactionEmoji
    , addRepliedToData
    , changeUpdate
    , decryptOldMessages
    , deleteMessage
    , discordDmMemberTyping
    , discordGuildMemberTyping
    , discordGuildSendMessage
    , discordViewMessages
    , editEncryptedDmMessage
    , editMessage
    , encryptOldMessages
    , frontendDmChannel
    , guildSendMessage
    , handleServerSendDmMessage
    , initAdminData
    , isViewing
    , latestMessageThreadRoute
    , loadIfMissing
    , loginDataToLocalState
    , markDiscordDataAsViewed
    , markNewSlackConversationsAsViewed
    , memberEditTyping
    , memberTyping
    , newMessageThreadRoute
    , removeReactionEmoji
    , slackAddMessage
    , slackEditMessage
    , slackLoadThreadStarter
    , slackMessageAddedFrontend
    , slackNextMessageId
    , slackSendMessage
    , textToDiscordRichText
    , textToRichText
    , unlinkSlackUser
    )

import AtChat.ChannelDescription as ChannelDescription
import AtChat.ChannelName as ChannelName
import AtChat.Discord as Discord
import AtChat.DiscordUserData as DiscordUserData exposing (DiscordUserLoadingData(..))
import AtChat.DmChannel as DmChannel exposing (DiscordFrontendDmChannel, E2eeStatus(..), FrontendDmChannel)
import AtChat.Drawing as Drawing
import AtChat.Effect.Time as Time
import AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji)
import AtChat.Encryption as Encryption exposing (EncryptedData)
import AtChat.FileStatus as FileStatus exposing (Attachment, FileHash, FileId)
import AtChat.Game as Game
import AtChat.Id as Id exposing (AnyGuildOrDmId(..), ChannelId, ChannelMessageId, DiscordGuildOrDmId(..), GuildId, GuildOrDmId(..), Id, SlackGuildOrDmId(..), StickerId, ThreadMessageId, ThreadRoute(..), ThreadRouteWithMaybeMessage(..), ThreadRouteWithMessage(..), UserId, Viewing_DmId)
import AtChat.LinkedAndOtherDiscordUsers as LinkedAndOtherDiscordUsers
import AtChat.LocalState as LocalState exposing (AdminData, AdminStatus(..), DiscordFrontendChannel, DiscordFrontendGuild, FrontendChannel, FrontendGuild, LocalState, SlackFrontendChannel, SlackFrontendDmChannel, SlackFrontendWorkspace)
import AtChat.MembersAndOwner as MembersAndOwner
import AtChat.Message as Message exposing (ChangeAttachments(..), Message(..), MessageContent, ThreadRouteWithRepliedTo(..))
import AtChat.MessageArray as MessageArray exposing (MessageArray)
import AtChat.Pages.Admin exposing (InitAdminData)
import AtChat.Protocol as Types exposing (AdminStatusLoginData(..), LocalChange(..), LocalMsg(..), LoginData, RepliedToData(..), ServerChange(..))
import AtChat.RichText as RichText exposing (RichText)
import AtChat.SetViewing as SetViewing exposing (SetViewing(..))
import AtChat.Slack as Slack
import AtChat.Sticker as Sticker exposing (StickerData)
import AtChat.Thread as Thread exposing (FrontendThread, SlackFrontendThread)
import AtChat.User as User exposing (FrontendCurrentUser, FrontendUser, LocalUser)
import AtChat.UserAgent as UserAgent
import AtChat.UserSession as UserSession exposing (DiscordFrontendUser, ToBeFilledInByBackend(..), UserSession)
import AtChat.VisibleMessages as VisibleMessages exposing (VisibleMessages)
import Nonempty exposing (Nonempty)
import NonemptyDict
import NonemptySet
import NonemptyString exposing (NonemptyString)
import OneToOne
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


{-| The messages out of what the backend fills in when a Discord channel or thread is
viewed. The two placeholders carry through rather than being treated as nothing to do, so
that a channel still waiting on its messages is marked as loading.
-}
discordViewMessages :
    ToBeFilledInByBackend (UserSession.ViewDiscordGuildData messageId)
    -> ToBeFilledInByBackend (SeqDict (Id messageId) (Message messageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)))
discordViewMessages backendData =
    case backendData of
        FilledInByBackend data ->
            FilledInByBackend data.messages

        EmptyPlaceholder ->
            EmptyPlaceholder


isViewing : AnyGuildOrDmId -> ThreadRoute -> LocalState -> Bool
isViewing guildOrDmId threadRoute local =
    UserSession.isViewing guildOrDmId threadRoute local.localUser.currentlyViewing
        || List.any
            (\otherSession ->
                List.any
                    (UserSession.isViewing guildOrDmId threadRoute)
                    (SeqDict.values otherSession.currentlyViewing)
            )
            (SeqDict.values local.otherSessions)


textToRichText :
    NonemptyString
    -> List (Id UserId)
    -> SeqDict ( Id ChannelId, Maybe (Id ChannelMessageId) ) { a | name : String }
    -> LocalState
    -> Nonempty (RichText (Id UserId) (Id ChannelId))
textToRichText text memberIds channels local =
    let
        allUsers : SeqDict (Id UserId) FrontendUser
        allUsers =
            User.allUsers local.localUser
    in
    RichText.fromNonemptyString
        local.localUser.timezone
        (List.foldl
            (\memberId dict ->
                case SeqDict.get memberId allUsers of
                    Just member ->
                        SeqDict.insert memberId member dict

                    Nothing ->
                        dict
            )
            SeqDict.empty
            memberIds
        )
        channels
        text


slackLoadThreadStarter :
    ThreadRoute
    -> Maybe (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
    -> { a | messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId) }
    -> { a | messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId) }
slackLoadThreadStarter threadRoute maybeThreadStarter channel =
    case ( threadRoute, maybeThreadStarter ) of
        ( ViewThread threadId, Just threadStarter ) ->
            { channel | messages = MessageArray.setMany [ ( threadId, threadStarter ) ] channel.messages }

        ( ViewThread _, Nothing ) ->
            channel

        ( NoThread, Just _ ) ->
            channel

        ( NoThread, Nothing ) ->
            channel


slackSendMessage :
    Time.Posix
    -> SlackGuildOrDmId
    -> ThreadRoute
    -> Nonempty (RichText (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
    -> SeqDict (Id FileId) Attachment
    -> Maybe (Message ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
    -> LocalState
    -> LocalState
slackSendMessage createdAt guildOrDmId threadRoute content attachedFiles maybeThreadStarter local =
    case guildOrDmId of
        SlackGuildOrDmId_Workspace { currentUserId, teamId, channelId } ->
            case LocalState.getSlackWorkspaceAndChannel teamId channelId local of
                Just ( workspace, channel ) ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser

                        ( currentlyViewing2, user2 ) =
                            slackMessageAddedFrontend
                                guildOrDmId
                                (slackNextMessageId threadRoute channel)
                                content
                                localUser
                    in
                    { local
                        | slackWorkspaces =
                            SeqDict.insert
                                teamId
                                { workspace
                                    | channels =
                                        SeqDict.insert
                                            channelId
                                            (slackAddMessage
                                                createdAt
                                                currentUserId
                                                threadRoute
                                                content
                                                attachedFiles
                                                (slackLoadThreadStarter threadRoute maybeThreadStarter channel)
                                            )
                                            workspace.channels
                                }
                                local.slackWorkspaces
                        , localUser = { localUser | user = user2, currentlyViewing = currentlyViewing2 }
                    }

                Nothing ->
                    local

        SlackGuildOrDmId_Dm { currentUserId, channelId } ->
            case SeqDict.get channelId local.slackDmChannels of
                Just dmChannel ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser

                        ( currentlyViewing2, user2 ) =
                            slackMessageAddedFrontend
                                guildOrDmId
                                (slackNextMessageId threadRoute dmChannel)
                                content
                                localUser
                    in
                    { local
                        | slackDmChannels =
                            SeqDict.insert
                                channelId
                                (slackAddMessage
                                    createdAt
                                    currentUserId
                                    threadRoute
                                    content
                                    attachedFiles
                                    (slackLoadThreadStarter threadRoute maybeThreadStarter dmChannel)
                                )
                                local.slackDmChannels
                        , localUser = { localUser | user = user2, currentlyViewing = currentlyViewing2 }
                    }

                Nothing ->
                    local


slackNextMessageId :
    ThreadRoute
    ->
        { a
            | messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)
            , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
        }
    -> ThreadRouteWithMessage
slackNextMessageId threadRoute channel =
    case threadRoute of
        NoThread ->
            NoThreadWithMessage (MessageArray.length channel.messages |> Id.fromInt)

        ViewThread threadId ->
            case SeqDict.get threadId channel.threads of
                Just thread ->
                    ViewThreadWithMessage threadId (MessageArray.length thread.messages |> Id.fromInt)

                Nothing ->
                    ViewThreadWithMessage threadId (Id.fromInt 0)


slackAddMessage :
    Time.Posix
    -> Slack.Id Slack.UserId
    -> ThreadRoute
    -> Nonempty (RichText (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
    -> SeqDict (Id FileId) Attachment
    ->
        { a
            | messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)
            , visibleMessages : VisibleMessages ChannelMessageId
            , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
        }
    ->
        { a
            | messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)
            , visibleMessages : VisibleMessages ChannelMessageId
            , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
        }
slackAddMessage createdAt author threadRoute content attachedFiles channel =
    case threadRoute of
        NoThread ->
            LocalState.createChannelMessageFrontend
                (Message.userTextMessageFrontend createdAt author content Message.NoReply attachedFiles)
                channel

        ViewThread threadId ->
            LocalState.createThreadMessageFrontend
                threadId
                (Message.userTextMessageFrontend createdAt author content Message.NoReply attachedFiles)
                channel


{-| The frontend's copy of `Backend.slackMessageAdded`, for the one user it belongs to.
-}
slackMessageAddedFrontend :
    SlackGuildOrDmId
    -> ThreadRouteWithMessage
    -> Nonempty (RichText (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
    -> LocalUser
    -> ( UserSession.Viewing, FrontendCurrentUser )
slackMessageAddedFrontend guildOrDmId threadRouteWithMessage content localUser =
    let
        author : Slack.Id Slack.UserId
        author =
            case guildOrDmId of
                SlackGuildOrDmId_Workspace data ->
                    data.currentUserId

                SlackGuildOrDmId_Dm data ->
                    data.currentUserId

        viewingId : Maybe SlackGuildOrDmId
        viewingId =
            case ( localUser.currentlyViewing, guildOrDmId, threadRouteWithMessage ) of
                ( UserSession.Viewing_SlackChannel data, SlackGuildOrDmId_Workspace { teamId, channelId }, NoThreadWithMessage _ ) ->
                    if data.id.teamId == teamId && data.id.channelId == channelId then
                        Just (SlackGuildOrDmId_Workspace data.id)

                    else
                        Nothing

                ( UserSession.Viewing_SlackDm data, SlackGuildOrDmId_Dm { channelId }, NoThreadWithMessage _ ) ->
                    if data.id.channelId == channelId then
                        Just (SlackGuildOrDmId_Dm data.id)

                    else
                        Nothing

                ( UserSession.Viewing_SlackChannelThread data, SlackGuildOrDmId_Workspace { teamId, channelId }, ViewThreadWithMessage threadId _ ) ->
                    if data.id.teamId == teamId && data.id.channelId == channelId && data.threadId == threadId then
                        Just (SlackGuildOrDmId_Workspace data.id)

                    else
                        Nothing

                ( UserSession.Viewing_SlackDmThread data, SlackGuildOrDmId_Dm { channelId }, ViewThreadWithMessage threadId _ ) ->
                    if data.id.channelId == channelId && data.threadId == threadId then
                        Just (SlackGuildOrDmId_Dm data.id)

                    else
                        Nothing

                _ ->
                    Nothing
    in
    if SeqDict.member author localUser.linkedSlackUsers then
        LocalState.ownMessageIsReadFrontend
            (SlackGuildOrDmId guildOrDmId)
            threadRouteWithMessage
            ( localUser.currentlyViewing, localUser.user )

    else
        case viewingId of
            Just viewingId2 ->
                LocalState.incrementLastViewedMessageFrontend
                    (SlackGuildOrDmId viewingId2)
                    threadRouteWithMessage
                    ( localUser.currentlyViewing, localUser.user )

            Nothing ->
                ( localUser.currentlyViewing
                , case guildOrDmId of
                    SlackGuildOrDmId_Workspace { teamId, channelId } ->
                        if
                            SeqSet.toList (RichText.mentionsUser content)
                                |> List.any (\userId -> SeqDict.member userId localUser.linkedSlackUsers)
                        then
                            User.addSlackDirectMention
                                teamId
                                channelId
                                (Id.threadRouteWithoutMessage threadRouteWithMessage)
                                localUser.user

                        else
                            localUser.user

                    SlackGuildOrDmId_Dm _ ->
                        localUser.user
                )


textToDiscordRichText :
    NonemptyString
    -> List (Discord.Id Discord.UserId)
    -> SeqDict ( Discord.Id Discord.ChannelId, Maybe (Id ChannelMessageId) ) { a | name : String }
    -> LocalState
    -> Nonempty (RichText (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))
textToDiscordRichText text memberIds channels local =
    let
        allUsers : SeqDict (Discord.Id Discord.UserId) DiscordFrontendUser
        allUsers =
            LinkedAndOtherDiscordUsers.allDiscordUsers local.localUser.discordUsers
    in
    RichText.fromNonemptyString
        local.localUser.timezone
        (List.foldl
            (\memberId dict ->
                case SeqDict.get memberId allUsers of
                    Just member ->
                        SeqDict.insert memberId member dict

                    Nothing ->
                        dict
            )
            SeqDict.empty
            memberIds
        )
        channels
        text


{-| Where the message a DM channel just took sits. The channel it is read off has the
message in it already, so this is the newest one rather than the one after it.
-}
latestMessageThreadRoute : ThreadRoute -> FrontendDmChannel -> ThreadRouteWithMessage
latestMessageThreadRoute threadRoute dmChannel =
    case threadRoute of
        ViewThread threadId ->
            SeqDict.get threadId dmChannel.threads
                |> Maybe.withDefault Thread.frontendInit
                |> DmChannel.latestFrontendThreadMessageId
                |> ViewThreadWithMessage threadId

        NoThread ->
            DmChannel.latestFrontendMessageId dmChannel |> NoThreadWithMessage


{-| Where a message that has just arrived sits, worked out from the channel as it was
before the message was added, since that is what the message handlers have on hand.
-}
newMessageThreadRoute :
    ThreadRoute
    ->
        { a
            | messages : MessageArray ChannelMessageId c f
            , threads : SeqDict (Id ChannelMessageId) { d | messages : MessageArray ThreadMessageId e g }
        }
    -> ThreadRouteWithMessage
newMessageThreadRoute threadRoute channel =
    case threadRoute of
        ViewThread threadId ->
            SeqDict.get threadId channel.threads
                |> Maybe.map (\thread -> MessageArray.length thread.messages)
                |> Maybe.withDefault 0
                |> Id.fromInt
                |> ViewThreadWithMessage threadId

        NoThread ->
            MessageArray.length channel.messages |> Id.fromInt |> NoThreadWithMessage


changeUpdate : LocalMsg -> LocalState -> LocalState
changeUpdate localMsg local =
    case localMsg of
        LocalChange changedBy localChange ->
            case localChange of
                Local_Invalid ->
                    local

                Local_Admin adminChange ->
                    local

                Local_SendMessage createdAt _ guildOrDmId text threadRouteWithRepliedTo attachedFiles emojis ->
                    case guildOrDmId of
                        GuildOrDmId_Guild id ->
                            case LocalState.getGuildAndChannel id local of
                                Just ( guild, channel ) ->
                                    let
                                        user =
                                            local.localUser.user

                                        localUser =
                                            local.localUser

                                        ( currentlyViewing2, user2 ) =
                                            LocalState.ownMessageIsReadFrontend
                                                (GuildOrDmId guildOrDmId)
                                                (newMessageThreadRoute
                                                    (Message.threadRouteWithoutRepliedTo threadRouteWithRepliedTo)
                                                    channel
                                                )
                                                ( localUser.currentlyViewing, user )
                                    in
                                    { local
                                        | guilds =
                                            guildSendMessage
                                                id.guildId
                                                guild
                                                id.channelId
                                                channel
                                                threadRouteWithRepliedTo
                                                createdAt
                                                localUser.session.userId
                                                (textToRichText
                                                    text
                                                    (MembersAndOwner.membersAndOwner guild.membersAndOwner)
                                                    (LocalState.guildChannelMentions local.localUser guild.channels)
                                                    local
                                                )
                                                attachedFiles
                                                local
                                        , localUser =
                                            { localUser
                                                | currentlyViewing = currentlyViewing2
                                                , user =
                                                    User.addRecentlyUsedEmojis emojis user2
                                            }
                                    }

                                Nothing ->
                                    local

                        GuildOrDmId_Dm { otherUserId } ->
                            let
                                user =
                                    local.localUser.user

                                localUser =
                                    local.localUser

                                dmChannel : FrontendDmChannel
                                dmChannel =
                                    SeqDict.get otherUserId local.dmChannels
                                        |> Maybe.withDefault DmChannel.frontendInit

                                dmChannel2 : FrontendDmChannel
                                dmChannel2 =
                                    case threadRouteWithRepliedTo of
                                        ViewThreadWithRepliedTo threadId maybeReplyTo ->
                                            LocalState.createThreadMessageFrontend
                                                threadId
                                                (Message.userTextMessageFrontend
                                                    createdAt
                                                    localUser.session.userId
                                                    (textToRichText
                                                        text
                                                        [ localUser.session.userId, otherUserId ]
                                                        SeqDict.empty
                                                        local
                                                    )
                                                    (Message.maybeToReply maybeReplyTo)
                                                    attachedFiles
                                                )
                                                dmChannel

                                        NoThreadWithRepliedTo repliedTo ->
                                            LocalState.createChannelMessageFrontend
                                                (Message.userTextMessageFrontend
                                                    createdAt
                                                    localUser.session.userId
                                                    (textToRichText
                                                        text
                                                        [ localUser.session.userId, otherUserId ]
                                                        SeqDict.empty
                                                        local
                                                    )
                                                    repliedTo
                                                    attachedFiles
                                                )
                                                dmChannel

                                ( currentlyViewing2, user2 ) =
                                    LocalState.ownMessageIsReadFrontend
                                        (GuildOrDmId guildOrDmId)
                                        (latestMessageThreadRoute
                                            (Message.threadRouteWithoutRepliedTo threadRouteWithRepliedTo)
                                            dmChannel2
                                        )
                                        ( localUser.currentlyViewing, user )
                            in
                            { local
                                | dmChannels = SeqDict.insert otherUserId dmChannel2 local.dmChannels
                                , localUser =
                                    { localUser
                                        | currentlyViewing = currentlyViewing2
                                        , user = User.addRecentlyUsedEmojis emojis user2
                                    }
                            }

                Local_Discord_SendMessage createdAt _ guildOrDmId text threadRouteWithRepliedTo attachedFiles ->
                    case guildOrDmId of
                        DiscordGuildOrDmId_Guild { currentUserId, guildId, channelId } ->
                            case LocalState.getDiscordGuildAndChannel guildId channelId local of
                                Just ( guild, channel ) ->
                                    let
                                        user =
                                            local.localUser.user

                                        localUser =
                                            local.localUser

                                        ( currentlyViewing2, user2 ) =
                                            LocalState.ownMessageIsReadFrontend
                                                (DiscordGuildOrDmId guildOrDmId)
                                                (newMessageThreadRoute
                                                    (Id.threadRouteWithoutMaybeMessage threadRouteWithRepliedTo)
                                                    channel
                                                )
                                                ( localUser.currentlyViewing, user )
                                    in
                                    { local
                                        | discordGuilds =
                                            discordGuildSendMessage
                                                guildId
                                                guild
                                                channelId
                                                channel
                                                threadRouteWithRepliedTo
                                                createdAt
                                                currentUserId
                                                (textToDiscordRichText
                                                    text
                                                    (MembersAndOwner.membersAndOwner guild.membersAndOwner)
                                                    (LocalState.discordGuildChannelMentions localUser guild.channels)
                                                    local
                                                )
                                                attachedFiles
                                                local
                                        , localUser =
                                            { localUser | user = user2, currentlyViewing = currentlyViewing2 }
                                    }

                                Nothing ->
                                    local

                        DiscordGuildOrDmId_Dm { currentUserId, channelId } ->
                            case SeqDict.get channelId local.discordDmChannels of
                                Just dmChannel ->
                                    let
                                        user =
                                            local.localUser.user

                                        localUser =
                                            local.localUser

                                        ( currentlyViewing2, user2 ) =
                                            LocalState.ownMessageIsReadFrontend
                                                (DiscordGuildOrDmId guildOrDmId)
                                                (MessageArray.length dmChannel.messages
                                                    |> Id.fromInt
                                                    |> NoThreadWithMessage
                                                )
                                                ( localUser.currentlyViewing, user )
                                    in
                                    { local
                                        | discordDmChannels =
                                            SeqDict.insert
                                                channelId
                                                (case threadRouteWithRepliedTo of
                                                    ViewThreadWithMaybeMessage _ _ ->
                                                        -- Not supported for a Discord DM channel
                                                        dmChannel

                                                    NoThreadWithMaybeMessage maybeReplyTo ->
                                                        LocalState.createDiscordDmMessageFrontend
                                                            (Message.userTextMessageFrontend
                                                                createdAt
                                                                currentUserId
                                                                (textToDiscordRichText
                                                                    text
                                                                    (NonemptyDict.keys dmChannel.members
                                                                        |> Nonempty.toList
                                                                    )
                                                                    SeqDict.empty
                                                                    local
                                                                )
                                                                (Message.maybeToReply maybeReplyTo)
                                                                attachedFiles
                                                            )
                                                            dmChannel
                                                )
                                                local.discordDmChannels
                                        , localUser =
                                            { localUser | user = user2, currentlyViewing = currentlyViewing2 }
                                    }

                                Nothing ->
                                    local

                Local_NewChannel time guildId channelName channelDescription ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.createChannelFrontend
                                    time
                                    local.localUser.session.userId
                                    channelName
                                    channelDescription
                                )
                                local.guilds
                    }

                Local_EditChannel guildId channelId channelName channelDescription ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.editChannel channelName channelDescription channelId)
                                local.guilds
                    }

                Local_DeleteChannel guildId channelId ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.deleteChannelFrontend channelId)
                                local.guilds
                    }

                Local_EditGuildName guildId guildName ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.editGuildName guildName)
                                local.guilds
                    }

                Local_DeleteGuild guildId ->
                    { local | guilds = SeqDict.remove guildId local.guilds }

                Local_LeaveGuild guildId ->
                    { local | guilds = SeqDict.remove guildId local.guilds }

                Local_NewInviteLink time guildId inviteLinkId ->
                    local

                Local_DeleteInviteLink guildId inviteLinkId ->
                    local

                Local_BanMember guildId userId ->
                    local

                Local_NewGuild time guildName guildIdPlaceholder ->
                    case guildIdPlaceholder of
                        EmptyPlaceholder ->
                            local

                        FilledInByBackend guildId ->
                            let
                                guild =
                                    LocalState.createGuild time local.localUser.session.userId guildName
                            in
                            { local
                                | guilds =
                                    SeqDict.insert
                                        guildId
                                        (LocalState.guildToFrontend
                                            guildId
                                            (Just ( LocalState.announcementChannel guild, ( NoThread, Nothing ) ))
                                            OneToOne.empty
                                            guild
                                        )
                                        local.guilds
                            }

                Local_MemberTyping time ( guildOrDmId, threadRoute ) ->
                    case guildOrDmId of
                        GuildOrDmId guildOrDmId2 ->
                            memberTyping time local.localUser.session.userId guildOrDmId2 threadRoute local

                        DiscordGuildOrDmId guildOrDmId2 ->
                            case guildOrDmId2 of
                                DiscordGuildOrDmId_Guild { currentUserId, guildId, channelId } ->
                                    discordGuildMemberTyping time currentUserId guildId channelId threadRoute local

                                DiscordGuildOrDmId_Dm data ->
                                    discordDmMemberTyping time data.currentUserId data.channelId local

                        SlackGuildOrDmId _ ->
                            local

                Local_AddReactionEmoji guildOrDmId threadRoute emoji ->
                    addReactionEmoji local.localUser.session.userId guildOrDmId threadRoute emoji local

                Local_RemoveReactionEmoji guildOrDmId threadRoute emoji ->
                    removeReactionEmoji local.localUser.session.userId guildOrDmId threadRoute emoji local

                Local_SendEditMessage time _ guildOrDmId threadRoute newContent attachedFiles ->
                    editMessage
                        time
                        local.localUser.session.userId
                        guildOrDmId
                        newContent
                        attachedFiles
                        threadRoute
                        local

                Local_Discord_SendEditGuildMessage time _ currentUserId guildId channelId threadRoute newContent ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild ->
                                    LocalState.updateChannel
                                        (\channel ->
                                            LocalState.editMessageFrontendHelper
                                                time
                                                currentUserId
                                                (textToDiscordRichText
                                                    newContent
                                                    (MembersAndOwner.membersAndOwner guild.membersAndOwner)
                                                    (LocalState.discordGuildChannelMentions
                                                        local.localUser
                                                        guild.channels
                                                    )
                                                    local
                                                )
                                                DoNotChangeAttachments
                                                threadRoute
                                                channel
                                                |> Result.withDefault channel
                                        )
                                        channelId
                                        guild
                                )
                                local.discordGuilds
                    }

                Local_Discord_SendEditDmMessage time _ dmData messageId newContent ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                dmData.channelId
                                (\dmChannel ->
                                    LocalState.editMessageFrontendHelperNoThread
                                        time
                                        dmData.currentUserId
                                        (textToDiscordRichText
                                            newContent
                                            (NonemptyDict.keys dmChannel.members |> Nonempty.toList)
                                            SeqDict.empty
                                            local
                                        )
                                        DoNotChangeAttachments
                                        messageId
                                        dmChannel
                                        |> Result.withDefault dmChannel
                                )
                                local.discordDmChannels
                    }

                Local_MemberEditTyping time guildOrDmId threadRoute ->
                    memberEditTyping time local.localUser.session.userId guildOrDmId threadRoute local

                Local_SetLastViewed guildOrDmId threadRoute ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | user = User.setLastViewedMessage guildOrDmId threadRoute local.localUser.user

                                -- Marking a message as unread happens in the conversation being
                                -- looked at, and the divider of that conversation is drawn from
                                -- the session rather than from lastViewedMessage. Marking some
                                -- other conversation as read from the unread overview leaves the
                                -- divider of the one being looked at where it is.
                                , currentlyViewing =
                                    if
                                        UserSession.isViewing
                                            guildOrDmId
                                            (Id.threadRouteWithoutMessage threadRoute)
                                            localUser.currentlyViewing
                                    then
                                        case threadRoute of
                                            NoThreadWithMessage messageId ->
                                                UserSession.setPreviouslyLastViewedChannelMessage
                                                    messageId
                                                    localUser.currentlyViewing

                                            ViewThreadWithMessage _ messageId ->
                                                UserSession.setPreviouslyLastViewedThreadMessage
                                                    messageId
                                                    localUser.currentlyViewing

                                    else
                                        localUser.currentlyViewing
                            }
                    }

                Local_DeleteMessage guildOrDmId threadRoute ->
                    deleteMessage guildOrDmId threadRoute local

                Local_CurrentlyViewing { markMessagesAsViewed } viewing ->
                    let
                        localUser : LocalUser
                        localUser =
                            { previousLocalUser
                                | session =
                                    UserSession.setLastViewedGuild
                                        (SetViewing.setViewingToCurrentlyViewing viewing)
                                        previousLocalUser.session
                            }

                        previousLocalUser : LocalUser
                        previousLocalUser =
                            local.localUser
                    in
                    case viewing of
                        ViewDm data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastDmViewed
                                                data.id
                                                (NoThreadWithMaybeMessage
                                                    (if markMessagesAsViewed then
                                                        SeqDict.get data.id.otherUserId local.dmChannels
                                                            |> Maybe.map DmChannel.latestFrontendMessageId

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , dmChannels =
                                    SeqDict.updateIfExists
                                        data.id.otherUserId
                                        (DmChannel.loadChannelMessages messagesLoaded)
                                        local.dmChannels
                            }

                        ViewDmThread data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastDmViewed
                                                { otherUserId = data.id.otherUserId }
                                                (ViewThreadWithMaybeMessage
                                                    data.id.threadId
                                                    (if markMessagesAsViewed then
                                                        SeqDict.get data.id.otherUserId local.dmChannels
                                                            |> Maybe.andThen
                                                                (\dmChannel ->
                                                                    SeqDict.get data.id.threadId dmChannel.threads
                                                                )
                                                            |> Maybe.map DmChannel.latestFrontendThreadMessageId

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , dmChannels =
                                    SeqDict.updateIfExists
                                        data.id.otherUserId
                                        (\dmChannel ->
                                            { dmChannel
                                                | threads =
                                                    SeqDict.updateIfExists
                                                        data.id.threadId
                                                        (DmChannel.loadMessages messagesLoaded)
                                                        dmChannel.threads
                                            }
                                        )
                                        local.dmChannels
                            }

                        ViewSlackChannel data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastSlackChannelViewed
                                                data.id
                                                (NoThreadWithMaybeMessage
                                                    (if markMessagesAsViewed then
                                                        LocalState.getSlackWorkspaceAndChannel
                                                            data.id.teamId
                                                            data.id.channelId
                                                            local
                                                            |> Maybe.map
                                                                (\( _, channel ) ->
                                                                    DmChannel.latestFrontendMessageId channel
                                                                )

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , slackWorkspaces =
                                    SeqDict.updateIfExists
                                        data.id.teamId
                                        (LocalState.updateChannel
                                            (DmChannel.loadMessages messagesLoaded)
                                            data.id.channelId
                                        )
                                        local.slackWorkspaces
                            }

                        ViewSlackDm data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            case SeqDict.get data.id.channelId local.slackDmChannels of
                                                Just dmChannel ->
                                                    if markMessagesAsViewed then
                                                        User.setLastViewedMessage
                                                            (SlackGuildOrDmId (SlackGuildOrDmId_Dm data.id))
                                                            (NoThreadWithMessage
                                                                (DmChannel.latestFrontendMessageId dmChannel)
                                                            )
                                                            localUser.user

                                                    else
                                                        localUser.user

                                                Nothing ->
                                                    localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , slackDmChannels =
                                    SeqDict.updateIfExists
                                        data.id.channelId
                                        (DmChannel.loadMessages messagesLoaded)
                                        local.slackDmChannels
                            }

                        ViewSlackChannelThread data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastSlackChannelViewed
                                                data.id
                                                (ViewThreadWithMaybeMessage
                                                    data.threadId
                                                    (if markMessagesAsViewed then
                                                        LocalState.getSlackWorkspaceAndChannel
                                                            data.id.teamId
                                                            data.id.channelId
                                                            local
                                                            |> Maybe.andThen
                                                                (\( _, channel ) ->
                                                                    SeqDict.get data.threadId channel.threads
                                                                )
                                                            |> Maybe.map DmChannel.latestFrontendThreadMessageId

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , slackWorkspaces =
                                    SeqDict.updateIfExists
                                        data.id.teamId
                                        (LocalState.updateChannel
                                            (\channel ->
                                                { channel
                                                    | threads =
                                                        SeqDict.updateIfExists
                                                            data.threadId
                                                            (DmChannel.loadMessages messagesLoaded)
                                                            channel.threads
                                                }
                                            )
                                            data.id.channelId
                                        )
                                        local.slackWorkspaces
                            }

                        ViewSlackDmThread data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            case
                                                SeqDict.get data.id.channelId local.slackDmChannels
                                                    |> Maybe.andThen
                                                        (\dmChannel -> SeqDict.get data.threadId dmChannel.threads)
                                            of
                                                Just thread ->
                                                    if markMessagesAsViewed then
                                                        User.setLastViewedMessage
                                                            (SlackGuildOrDmId (SlackGuildOrDmId_Dm data.id))
                                                            (ViewThreadWithMessage
                                                                data.threadId
                                                                (DmChannel.latestFrontendThreadMessageId thread)
                                                            )
                                                            localUser.user

                                                    else
                                                        localUser.user

                                                Nothing ->
                                                    localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , slackDmChannels =
                                    SeqDict.updateIfExists
                                        data.id.channelId
                                        (\dmChannel ->
                                            { dmChannel
                                                | threads =
                                                    SeqDict.updateIfExists
                                                        data.threadId
                                                        (DmChannel.loadMessages messagesLoaded)
                                                        dmChannel.threads
                                            }
                                        )
                                        local.slackDmChannels
                            }

                        ViewDiscordDm data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastDiscordDmViewed
                                                data.id.currentUserId
                                                data.id.channelId
                                                (if markMessagesAsViewed then
                                                    SeqDict.get data.id.channelId local.discordDmChannels
                                                        |> Maybe.map DmChannel.latestFrontendMessageId

                                                 else
                                                    Nothing
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , discordDmChannels =
                                    SeqDict.updateIfExists
                                        data.id.channelId
                                        (DmChannel.loadMessages messagesLoaded)
                                        local.discordDmChannels
                            }

                        ViewChannel data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastChannelViewed
                                                data.id
                                                (NoThreadWithMaybeMessage
                                                    (if markMessagesAsViewed then
                                                        LocalState.getGuildAndChannel data.id local
                                                            |> Maybe.map
                                                                (\( _, channel ) ->
                                                                    DmChannel.latestFrontendMessageId channel
                                                                )

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , guilds =
                                    SeqDict.updateIfExists
                                        data.id.guildId
                                        (LocalState.updateChannel
                                            (DmChannel.loadChannelMessages messagesLoaded)
                                            data.id.channelId
                                        )
                                        local.guilds
                            }

                        ViewChannelThread data messagesLoaded ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastChannelViewed
                                                { guildId = data.id.guildId, channelId = data.id.channelId }
                                                (ViewThreadWithMaybeMessage
                                                    data.id.threadId
                                                    (if markMessagesAsViewed then
                                                        LocalState.getGuildAndChannel
                                                            { guildId = data.id.guildId, channelId = data.id.channelId }
                                                            local
                                                            |> Maybe.andThen
                                                                (\( _, channel ) ->
                                                                    SeqDict.get data.id.threadId channel.threads
                                                                )
                                                            |> Maybe.map DmChannel.latestFrontendThreadMessageId

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                                , guilds =
                                    SeqDict.updateIfExists
                                        data.id.guildId
                                        (LocalState.updateChannel
                                            (\channel ->
                                                { channel
                                                    | threads =
                                                        SeqDict.updateIfExists
                                                            data.id.threadId
                                                            (DmChannel.loadMessages messagesLoaded)
                                                            channel.threads
                                                }
                                            )
                                            data.id.channelId
                                        )
                                        local.guilds
                            }

                        StopViewingChannel ->
                            { local
                                | localUser =
                                    { localUser
                                        | currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                    }
                            }

                        ViewDiscordChannel data backendData ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastDiscordChannelViewed
                                                data.id
                                                (NoThreadWithMaybeMessage
                                                    (if markMessagesAsViewed then
                                                        LocalState.getDiscordGuildAndChannel
                                                            data.id.guildId
                                                            data.id.channelId
                                                            local
                                                            |> Maybe.map
                                                                (\( _, channel ) ->
                                                                    DmChannel.latestFrontendMessageId channel
                                                                )

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                        , discordUsers =
                                            case backendData of
                                                FilledInByBackend backendData2 ->
                                                    SeqDict.foldl
                                                        LinkedAndOtherDiscordUsers.addOtherUser
                                                        localUser.discordUsers
                                                        backendData2.newUsers

                                                EmptyPlaceholder ->
                                                    localUser.discordUsers
                                    }
                                , discordGuilds =
                                    SeqDict.updateIfExists
                                        data.id.guildId
                                        (LocalState.updateChannel
                                            (DmChannel.loadMessages (discordViewMessages backendData))
                                            data.id.channelId
                                        )
                                        local.discordGuilds
                            }

                        ViewDiscordChannelThread data backendData ->
                            { local
                                | localUser =
                                    { localUser
                                        | user =
                                            User.setLastDiscordChannelViewed
                                                { guildId = data.id.guildId
                                                , channelId = data.id.channelId
                                                , currentUserId = data.id.currentUserId
                                                }
                                                (ViewThreadWithMaybeMessage
                                                    data.id.threadId
                                                    (if markMessagesAsViewed then
                                                        LocalState.getDiscordGuildAndChannel
                                                            data.id.guildId
                                                            data.id.channelId
                                                            local
                                                            |> Maybe.andThen
                                                                (\( _, channel ) ->
                                                                    SeqDict.get data.id.threadId channel.threads
                                                                )
                                                            |> Maybe.map DmChannel.latestFrontendThreadMessageId

                                                     else
                                                        Nothing
                                                    )
                                                )
                                                localUser.user
                                        , currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing
                                        , discordUsers =
                                            case backendData of
                                                FilledInByBackend backendData2 ->
                                                    SeqDict.foldl
                                                        LinkedAndOtherDiscordUsers.addOtherUser
                                                        localUser.discordUsers
                                                        backendData2.newUsers

                                                EmptyPlaceholder ->
                                                    localUser.discordUsers
                                    }
                                , discordGuilds =
                                    SeqDict.updateIfExists
                                        data.id.guildId
                                        (LocalState.updateChannel
                                            (\channel ->
                                                { channel
                                                    | threads =
                                                        SeqDict.updateIfExists
                                                            data.id.threadId
                                                            (DmChannel.loadMessages (discordViewMessages backendData))
                                                            channel.threads
                                                }
                                            )
                                            data.id.channelId
                                        )
                                        local.discordGuilds
                            }

                        ViewOverview overviewData ->
                            let
                                localUser2 : LocalUser
                                localUser2 =
                                    { localUser | currentlyViewing = SetViewing.setViewingToCurrentlyViewing viewing }
                            in
                            case overviewData of
                                FilledInByBackend overviewData2 ->
                                    let
                                        guilds : SeqDict (Id GuildId) FrontendGuild
                                        guilds =
                                            SeqDict.foldl
                                                (\( guildId, channelId ) messages guilds2 ->
                                                    SeqDict.updateIfExists
                                                        guildId
                                                        (LocalState.updateChannel
                                                            (DmChannel.loadUnreadMessages messages)
                                                            channelId
                                                        )
                                                        guilds2
                                                )
                                                local.guilds
                                                overviewData2.guildChannels

                                        dmChannels : SeqDict (Id UserId) FrontendDmChannel
                                        dmChannels =
                                            SeqDict.foldl
                                                (\otherUserId messages dmChannels2 ->
                                                    SeqDict.updateIfExists
                                                        otherUserId
                                                        (DmChannel.loadUnreadMessages messages)
                                                        dmChannels2
                                                )
                                                local.dmChannels
                                                overviewData2.dmChannels

                                        discordGuilds : SeqDict (Discord.Id Discord.GuildId) DiscordFrontendGuild
                                        discordGuilds =
                                            SeqDict.foldl
                                                (\( guildId, channelId ) messages discordGuilds2 ->
                                                    SeqDict.updateIfExists
                                                        guildId
                                                        (LocalState.updateChannel
                                                            (DmChannel.loadUnreadMessages messages)
                                                            channelId
                                                        )
                                                        discordGuilds2
                                                )
                                                local.discordGuilds
                                                overviewData2.discordGuildChannels

                                        slackWorkspaces : SeqDict (Slack.Id Slack.TeamId) SlackFrontendWorkspace
                                        slackWorkspaces =
                                            SeqDict.foldl
                                                (\( teamId, channelId ) messages slackWorkspaces2 ->
                                                    SeqDict.updateIfExists
                                                        teamId
                                                        (LocalState.updateChannel
                                                            (DmChannel.loadUnreadMessages messages)
                                                            channelId
                                                        )
                                                        slackWorkspaces2
                                                )
                                                local.slackWorkspaces
                                                overviewData2.slackChannels

                                        slackDmChannels : SeqDict (Slack.Id Slack.DmChannelId) SlackFrontendDmChannel
                                        slackDmChannels =
                                            SeqDict.foldl
                                                (\channelId messages slackDmChannels2 ->
                                                    SeqDict.updateIfExists
                                                        channelId
                                                        (DmChannel.loadUnreadMessages messages)
                                                        slackDmChannels2
                                                )
                                                local.slackDmChannels
                                                overviewData2.slackDmChannels
                                    in
                                    { local
                                        | localUser =
                                            { localUser2
                                                | discordUsers =
                                                    SeqDict.foldl
                                                        LinkedAndOtherDiscordUsers.addOtherUser
                                                        localUser2.discordUsers
                                                        overviewData2.discordUsers
                                            }
                                        , guilds =
                                            SeqDict.foldl
                                                (\( guildId, channelId, threadId ) messages guilds2 ->
                                                    SeqDict.updateIfExists
                                                        guildId
                                                        (LocalState.updateChannel
                                                            (\channel ->
                                                                { channel
                                                                    | threads =
                                                                        SeqDict.updateIfExists
                                                                            threadId
                                                                            (DmChannel.loadUnreadMessages messages)
                                                                            channel.threads
                                                                }
                                                            )
                                                            channelId
                                                        )
                                                        guilds2
                                                )
                                                guilds
                                                overviewData2.guildThreads
                                        , dmChannels =
                                            SeqDict.foldl
                                                (\( otherUserId, threadId ) messages dmChannels2 ->
                                                    SeqDict.updateIfExists
                                                        otherUserId
                                                        (\dmChannel ->
                                                            { dmChannel
                                                                | threads =
                                                                    SeqDict.updateIfExists
                                                                        threadId
                                                                        (DmChannel.loadUnreadMessages messages)
                                                                        dmChannel.threads
                                                            }
                                                        )
                                                        dmChannels2
                                                )
                                                dmChannels
                                                overviewData2.dmThreads
                                        , discordGuilds =
                                            SeqDict.foldl
                                                (\( guildId, channelId, threadId ) messages discordGuilds2 ->
                                                    SeqDict.updateIfExists
                                                        guildId
                                                        (LocalState.updateChannel
                                                            (\channel ->
                                                                { channel
                                                                    | threads =
                                                                        SeqDict.updateIfExists
                                                                            threadId
                                                                            (DmChannel.loadUnreadMessages messages)
                                                                            channel.threads
                                                                }
                                                            )
                                                            channelId
                                                        )
                                                        discordGuilds2
                                                )
                                                discordGuilds
                                                overviewData2.discordGuildThreads
                                        , discordDmChannels =
                                            SeqDict.foldl
                                                (\channelId messages discordDmChannels ->
                                                    SeqDict.updateIfExists
                                                        channelId
                                                        (DmChannel.loadUnreadMessages messages)
                                                        discordDmChannels
                                                )
                                                local.discordDmChannels
                                                overviewData2.discordDmChannels
                                        , slackWorkspaces =
                                            SeqDict.foldl
                                                (\( teamId, channelId, threadId ) messages slackWorkspaces2 ->
                                                    SeqDict.updateIfExists
                                                        teamId
                                                        (LocalState.updateChannel
                                                            (\channel ->
                                                                { channel
                                                                    | threads =
                                                                        SeqDict.updateIfExists
                                                                            threadId
                                                                            (DmChannel.loadUnreadMessages messages)
                                                                            channel.threads
                                                                }
                                                            )
                                                            channelId
                                                        )
                                                        slackWorkspaces2
                                                )
                                                slackWorkspaces
                                                overviewData2.slackThreads
                                        , slackDmChannels =
                                            SeqDict.foldl
                                                (\( channelId, threadId ) messages slackDmChannels2 ->
                                                    SeqDict.updateIfExists
                                                        channelId
                                                        (\dmChannel ->
                                                            { dmChannel
                                                                | threads =
                                                                    SeqDict.updateIfExists
                                                                        threadId
                                                                        (DmChannel.loadUnreadMessages messages)
                                                                        dmChannel.threads
                                                            }
                                                        )
                                                        slackDmChannels2
                                                )
                                                slackDmChannels
                                                overviewData2.slackDmThreads
                                    }

                                EmptyPlaceholder ->
                                    { local | localUser = localUser2 }

                Local_SetName name ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local | localUser = { localUser | user = User.setName name localUser.user } }

                Local_LoadChannelMessages guildOrDmId pageRequest messagesLoaded ->
                    case guildOrDmId of
                        GuildOrDmId_Guild { guildId, channelId } ->
                            { local
                                | guilds =
                                    SeqDict.updateIfExists
                                        guildId
                                        (LocalState.updateChannel
                                            (DmChannel.loadChannelPage pageRequest messagesLoaded)
                                            channelId
                                        )
                                        local.guilds
                            }

                        GuildOrDmId_Dm { otherUserId } ->
                            { local
                                | dmChannels =
                                    SeqDict.updateIfExists
                                        otherUserId
                                        (DmChannel.loadChannelPage pageRequest messagesLoaded)
                                        local.dmChannels
                            }

                Local_LoadThreadMessages guildOrDmId threadId pageRequest messagesLoaded ->
                    case guildOrDmId of
                        GuildOrDmId_Guild { guildId, channelId } ->
                            { local
                                | guilds =
                                    SeqDict.updateIfExists
                                        guildId
                                        (LocalState.updateChannel
                                            (\channel ->
                                                { channel
                                                    | threads =
                                                        SeqDict.updateIfExists
                                                            threadId
                                                            (DmChannel.loadPage [] pageRequest messagesLoaded)
                                                            channel.threads
                                                }
                                            )
                                            channelId
                                        )
                                        local.guilds
                            }

                        GuildOrDmId_Dm { otherUserId } ->
                            { local
                                | dmChannels =
                                    SeqDict.updateIfExists
                                        otherUserId
                                        (\dmChannel ->
                                            { dmChannel
                                                | threads =
                                                    SeqDict.updateIfExists
                                                        threadId
                                                        (DmChannel.loadPage [] pageRequest messagesLoaded)
                                                        dmChannel.threads
                                            }
                                        )
                                        local.dmChannels
                            }

                Local_Discord_LoadChannelMessages guildOrDmId pageRequest messagesLoaded ->
                    case guildOrDmId of
                        DiscordGuildOrDmId_Guild { guildId, channelId } ->
                            { local
                                | discordGuilds =
                                    SeqDict.updateIfExists
                                        guildId
                                        (LocalState.updateChannel
                                            (\channel ->
                                                DmChannel.loadPage
                                                    (SeqDict.keys channel.threads)
                                                    pageRequest
                                                    messagesLoaded
                                                    channel
                                            )
                                            channelId
                                        )
                                        local.discordGuilds
                            }

                        DiscordGuildOrDmId_Dm data ->
                            { local
                                | discordDmChannels =
                                    SeqDict.updateIfExists
                                        data.channelId
                                        (DmChannel.loadPage [] pageRequest messagesLoaded)
                                        local.discordDmChannels
                            }

                Local_Slack_LoadChannelMessages guildOrDmId pageRequest messagesLoaded ->
                    case guildOrDmId of
                        SlackGuildOrDmId_Workspace { teamId, channelId } ->
                            { local
                                | slackWorkspaces =
                                    SeqDict.updateIfExists
                                        teamId
                                        (LocalState.updateChannel
                                            (DmChannel.loadPage [] pageRequest messagesLoaded)
                                            channelId
                                        )
                                        local.slackWorkspaces
                            }

                        SlackGuildOrDmId_Dm data ->
                            { local
                                | slackDmChannels =
                                    SeqDict.updateIfExists
                                        data.channelId
                                        (DmChannel.loadPage [] pageRequest messagesLoaded)
                                        local.slackDmChannels
                            }

                Local_Slack_LoadThreadMessages guildOrDmId threadId pageRequest messagesLoaded ->
                    let
                        loadThreadPage :
                            { a | threads : SeqDict (Id ChannelMessageId) SlackFrontendThread }
                            -> { a | threads : SeqDict (Id ChannelMessageId) SlackFrontendThread }
                        loadThreadPage channel =
                            { channel
                                | threads =
                                    SeqDict.updateIfExists
                                        threadId
                                        (DmChannel.loadPage [] pageRequest messagesLoaded)
                                        channel.threads
                            }
                    in
                    case guildOrDmId of
                        SlackGuildOrDmId_Workspace { teamId, channelId } ->
                            { local
                                | slackWorkspaces =
                                    SeqDict.updateIfExists
                                        teamId
                                        (LocalState.updateChannel loadThreadPage channelId)
                                        local.slackWorkspaces
                            }

                        SlackGuildOrDmId_Dm data ->
                            { local
                                | slackDmChannels =
                                    SeqDict.updateIfExists
                                        data.channelId
                                        loadThreadPage
                                        local.slackDmChannels
                            }

                Local_Slack_SendEditMessage editedAt _ guildOrDmId threadRoute text ->
                    slackEditMessage
                        editedAt
                        (case guildOrDmId of
                            SlackGuildOrDmId_Workspace { currentUserId } ->
                                currentUserId

                            SlackGuildOrDmId_Dm { currentUserId } ->
                                currentUserId
                        )
                        guildOrDmId
                        threadRoute
                        (RichText.fromNonemptyString
                            local.localUser.timezone
                            local.localUser.slackUsers
                            (LocalState.slackChannelMentions guildOrDmId local)
                            text
                        )
                        local

                Local_Slack_SendMessage createdAt _ guildOrDmId threadRoute text attachedFiles ->
                    slackSendMessage
                        createdAt
                        guildOrDmId
                        threadRoute
                        (RichText.fromNonemptyString
                            local.localUser.timezone
                            local.localUser.slackUsers
                            (LocalState.slackChannelMentions guildOrDmId local)
                            text
                        )
                        attachedFiles
                        Nothing
                        local

                Local_Discord_LoadThreadMessages guildOrDmId threadId pageRequest messagesLoaded ->
                    case guildOrDmId of
                        DiscordGuildOrDmId_Guild { guildId, channelId } ->
                            { local
                                | discordGuilds =
                                    SeqDict.updateIfExists
                                        guildId
                                        (LocalState.updateChannel
                                            (\channel ->
                                                { channel
                                                    | threads =
                                                        SeqDict.updateIfExists
                                                            threadId
                                                            (DmChannel.loadPage [] pageRequest messagesLoaded)
                                                            channel.threads
                                                }
                                            )
                                            channelId
                                        )
                                        local.discordGuilds
                            }

                        DiscordGuildOrDmId_Dm _ ->
                            local

                Local_SetGuildNotificationLevel guildId notificationLevel ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | user = User.setGuildNotificationLevel guildId notificationLevel localUser.user
                            }
                    }

                Local_SetDiscordGuildNotificationLevel _ guildId notificationLevel ->
                    local

                Local_SetSlackWorkspaceNotificationLevel _ teamId notificationLevel ->
                    local

                Local_SetNotificationMode notificationMode ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser

                        session : UserSession
                        session =
                            localUser.session
                    in
                    { local | localUser = { localUser | session = { session | notificationMode = notificationMode } } }

                Local_ExpandUserOptionSection section collapseOthers ->
                    local

                Local_CollapseUserOptionSection section ->
                    local

                Local_SetSheepGameQuestions questions ->
                    local

                Local_SetEmailNotifications emailNotifications ->
                    local

                Local_SetEmbedVisibility embedVisibility ->
                    local

                Local_SetDeletedMessageVisibility deletedMessageVisibility ->
                    local

                Local_ScheduleAccountDeletion deleteAt ->
                    local

                Local_CancelAccountDeletion ->
                    local

                Local_RegisterPushSubscription time pushSubscription ->
                    local

                Local_TextEditor localChange2 ->
                    local

                Local_Slack_UnlinkUser slackUserId ->
                    local

                Local_Slack_ReloadUser _ ->
                    local

                Local_UnlinkDiscordUser userId ->
                    local

                Local_StartReloadingDiscordUser time discordUserId ->
                    local

                Local_LinkSlackAcknowledgementIsChecked isChecked ->
                    local

                Local_LinkDiscordAcknowledgementIsChecked isChecked ->
                    local

                Local_SetDomainWhitelist enable domain ->
                    local

                Local_SetEmojiSkinTone maybeSkinTone ->
                    local

                Local_SetUserColor color ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local | localUser = { localUser | user = User.setColor color localUser.user } }

                Local_AddCustomEmojisAndStickersToUser customEmojiIds stickerIds ->
                    local

                Local_VoiceChatChange voiceChatChange ->
                    local

                Local_Game guildOrDmId gameChange ->
                    local

                Local_Drawing guildOrDmId threadRoute drawingChange ->
                    local

                Local_SetMuteChannel guildId channelId isMuted ->
                    local

                Local_SetMuteThread guildId channelId threadId isMuted ->
                    local

                Local_SetMuteDiscordChannel _ guildId channelId isMuted ->
                    local

                Local_SetMuteDiscordThread _ guildId channelId threadId isMuted ->
                    local

                Local_SetMuteGuild guildId isMuted ->
                    local

                Local_SetMuteDiscordGuild _ guildId isMuted ->
                    local

                Local_SetMuteSlackWorkspace _ teamId isMuted ->
                    local

                Local_SetMuteSlackChannel _ teamId channelId isMuted ->
                    local

                Local_SetMuteSlackThread _ teamId channelId threadId isMuted ->
                    local

                Local_SetMuteDiscordDm _ channelId isMuted ->
                    local

                Local_SetMuteSlackDm _ channelId isMuted ->
                    local

                Local_SetMuteSlackDmThread _ channelId threadId isMuted ->
                    local

                Local_RequestE2ee id ->
                    LocalState.setDmE2ee
                        id
                        (DmChannel.E2eeRequestedBy
                            ( local.localUser.session.userId, local.localUser.session.sessionIdHash )
                        )
                        local

                Local_DeclineE2eeRequestAsInitiator id ->
                    LocalState.setDmE2ee id (DmChannel.E2eeDisabled Nothing) local

                Local_DeclineE2eeRequest id ->
                    LocalState.setDmE2ee
                        id
                        (DmChannel.E2eeDeclinedBy local.localUser.session.userId)
                        local

                Local_SendEncryptedEditMessage createdAt { otherUserId } threadRoute fileHashes content ->
                    editEncryptedDmMessage
                        createdAt
                        local.localUser.session.userId
                        otherUserId
                        threadRoute
                        fileHashes
                        content
                        local

                Local_SendEncryptedMessage createdAt { otherUserId } fileHashes content _ threadRouteWithRepliedTo ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser

                        local2 : LocalState
                        local2 =
                            addEncryptedDmMessage
                                createdAt
                                localUser.session.userId
                                otherUserId
                                fileHashes
                                content
                                threadRouteWithRepliedTo
                                local

                        ( currentlyViewing2, user2 ) =
                            LocalState.ownMessageIsReadFrontend
                                (GuildOrDmId (GuildOrDmId_Dm { otherUserId = otherUserId }))
                                (latestMessageThreadRoute
                                    (Message.threadRouteWithoutRepliedTo threadRouteWithRepliedTo)
                                    (SeqDict.get otherUserId local2.dmChannels
                                        |> Maybe.withDefault DmChannel.frontendInit
                                    )
                                )
                                ( localUser.currentlyViewing, localUser.user )
                    in
                    { local2
                        | localUser =
                            { localUser | currentlyViewing = currentlyViewing2, user = user2 }
                    }

                Local_AcceptE2ee id time _ ->
                    case SeqDict.get id.otherUserId local.dmChannels of
                        Just dmChannel ->
                            case dmChannel.e2ee of
                                E2eeRequestedBy requestedBy ->
                                    LocalState.setDmE2ee
                                        id
                                        (DmChannel.E2eeEnabled { enabledAt = time, requestedBy = requestedBy })
                                        local

                                E2eeDisabled _ ->
                                    local

                                E2eeDeclinedBy _ ->
                                    local

                                E2eeEnabled _ ->
                                    local

                        Nothing ->
                            local

                Local_SetE2eeRisksAccepted isAccepted ->
                    local

                Local_SetGuildOrder guildOrder ->
                    local

                Local_EncryptOldMessages { otherUserId } messages ->
                    { local
                        | dmChannels =
                            SeqDict.updateIfExists
                                otherUserId
                                (encryptOldMessages messages)
                                local.dmChannels
                    }

                Local_DisableE2ee _ _ ->
                    local

                Local_DecryptOldMessages id time messages ->
                    LocalState.setDmE2ee
                        id
                        (DmChannel.E2eeDisabled (Just ( local.localUser.session.userId, time )))
                        { local
                            | dmChannels =
                                SeqDict.updateIfExists
                                    id.otherUserId
                                    (decryptOldMessages messages)
                                    local.dmChannels
                        }

                Local_SetPublicKey publicKey _ ->
                    local

        ServerChange serverChange ->
            case serverChange of
                Server_SendMessage { senderId, sender, sentAt, guildOrDmId, content, threadRoute, attachedFiles, stickers, repliedToData } ->
                    case guildOrDmId of
                        GuildOrDmId_Guild id ->
                            case LocalState.getGuildAndChannel id local of
                                Just ( guild, channel ) ->
                                    let
                                        localUser : LocalUser
                                        localUser =
                                            local.localUser

                                        user : FrontendCurrentUser
                                        user =
                                            localUser.user

                                        threadRouteNoReply : ThreadRoute
                                        threadRouteNoReply =
                                            Message.threadRouteWithoutRepliedTo threadRoute

                                        isViewing2 : Bool
                                        isViewing2 =
                                            isViewing (GuildOrDmId guildOrDmId) threadRouteNoReply local

                                        ( currentlyViewing2, user2 ) =
                                            case ( isViewing2, senderId == localUser.session.userId ) of
                                                ( _, True ) ->
                                                    LocalState.ownMessageIsReadFrontend
                                                        (GuildOrDmId guildOrDmId)
                                                        (newMessageThreadRoute
                                                            (Message.threadRouteWithoutRepliedTo threadRoute)
                                                            channel
                                                        )
                                                        ( localUser.currentlyViewing, user )

                                                ( True, _ ) ->
                                                    LocalState.incrementLastViewedMessageFrontend
                                                        (GuildOrDmId guildOrDmId)
                                                        (newMessageThreadRoute
                                                            (Message.threadRouteWithoutRepliedTo threadRoute)
                                                            channel
                                                        )
                                                        ( localUser.currentlyViewing, user )

                                                ( False, _ ) ->
                                                    ( localUser.currentlyViewing
                                                    , if
                                                        LocalState.usersMentionedOrRepliedToFrontend
                                                            (Message.toThreadRouteWithMaybeMessage threadRoute)
                                                            content
                                                            channel
                                                            |> SeqSet.member localUser.session.userId
                                                      then
                                                        User.addDirectMention
                                                            id.guildId
                                                            id.channelId
                                                            threadRouteNoReply
                                                            user

                                                      else
                                                        user
                                                    )
                                    in
                                    { local
                                        | guilds =
                                            guildSendMessage
                                                id.guildId
                                                guild
                                                id.channelId
                                                (addRepliedToData threadRoute repliedToData channel)
                                                threadRoute
                                                sentAt
                                                senderId
                                                content
                                                attachedFiles
                                                local
                                        , localUser =
                                            { localUser
                                                | user = user2
                                                , currentlyViewing = currentlyViewing2
                                                , otherUsers = addMessageSender senderId sender localUser
                                                , stickers = SeqDict.union stickers localUser.stickers
                                            }
                                    }

                                Nothing ->
                                    local

                        GuildOrDmId_Dm id ->
                            handleServerSendDmMessage
                                id
                                (frontendDmChannel id local |> addRepliedToData threadRoute repliedToData)
                                senderId
                                sender
                                stickers
                                (\repliedTo ->
                                    Message.userTextMessageFrontend
                                        sentAt
                                        senderId
                                        content
                                        repliedTo
                                        attachedFiles
                                )
                                (\maybeReplyTo ->
                                    Message.userTextMessageFrontend
                                        sentAt
                                        senderId
                                        content
                                        (Message.maybeToReply maybeReplyTo)
                                        attachedFiles
                                )
                                threadRoute
                                local

                Server_Slack_SendMessage createdAt guildOrDmId threadRoute content attachedFiles maybeThreadStarter ->
                    slackSendMessage createdAt guildOrDmId threadRoute content attachedFiles maybeThreadStarter local

                Server_Slack_EditMessage editedAt editedBy guildOrDmId threadRoute content ->
                    slackEditMessage editedAt editedBy guildOrDmId threadRoute content local

                Server_Slack_AddReactionEmoji slackUserId guildOrDmId threadRoute emoji ->
                    case guildOrDmId of
                        SlackGuildOrDmId_Workspace { teamId, channelId } ->
                            { local
                                | slackWorkspaces =
                                    SeqDict.updateIfExists
                                        teamId
                                        (LocalState.updateChannel
                                            (LocalState.addReactionEmojiFrontend emoji slackUserId threadRoute)
                                            channelId
                                        )
                                        local.slackWorkspaces
                            }

                        SlackGuildOrDmId_Dm { channelId } ->
                            { local
                                | slackDmChannels =
                                    SeqDict.updateIfExists
                                        channelId
                                        (LocalState.addReactionEmojiFrontend emoji slackUserId threadRoute)
                                        local.slackDmChannels
                            }

                Server_Slack_RemoveReactionEmoji slackUserId guildOrDmId threadRoute emoji ->
                    case guildOrDmId of
                        SlackGuildOrDmId_Workspace { teamId, channelId } ->
                            { local
                                | slackWorkspaces =
                                    SeqDict.updateIfExists
                                        teamId
                                        (LocalState.updateChannel
                                            (LocalState.removeReactionEmojiFrontend emoji slackUserId threadRoute)
                                            channelId
                                        )
                                        local.slackWorkspaces
                            }

                        SlackGuildOrDmId_Dm { channelId } ->
                            { local
                                | slackDmChannels =
                                    SeqDict.updateIfExists
                                        channelId
                                        (LocalState.removeReactionEmojiFrontend emoji slackUserId threadRoute)
                                        local.slackDmChannels
                            }

                Server_Slack_DeleteMessage guildOrDmId threadRoute ->
                    case guildOrDmId of
                        SlackGuildOrDmId_Workspace { teamId, channelId } ->
                            { local
                                | slackWorkspaces =
                                    SeqDict.updateIfExists
                                        teamId
                                        (LocalState.updateChannel
                                            (LocalState.deleteMessageFrontendHelper threadRoute)
                                            channelId
                                        )
                                        local.slackWorkspaces
                            }

                        SlackGuildOrDmId_Dm { channelId } ->
                            { local
                                | slackDmChannels =
                                    SeqDict.updateIfExists
                                        channelId
                                        (LocalState.deleteMessageFrontendHelper threadRoute)
                                        local.slackDmChannels
                            }

                Server_Discord_SendMessage createdAt guildOrDmId createdByUser text threadRouteWithRepliedTo attachedFiles stickers ->
                    case guildOrDmId of
                        DiscordGuildOrDmId_Guild { currentUserId, guildId, channelId } ->
                            case LocalState.getDiscordGuildAndChannel guildId channelId local of
                                Just ( guild, channel ) ->
                                    let
                                        localUser : LocalUser
                                        localUser =
                                            local.localUser

                                        user : FrontendCurrentUser
                                        user =
                                            localUser.user

                                        threadRouteNoReply : ThreadRoute
                                        threadRouteNoReply =
                                            case threadRouteWithRepliedTo of
                                                ViewThreadWithMaybeMessage threadId _ ->
                                                    ViewThread threadId

                                                NoThreadWithMaybeMessage _ ->
                                                    NoThread

                                        {- A Discord channel keeps its unread state under the
                                           reader's own Discord account, not the account that
                                           wrote the message, so the id has to come from what
                                           they are looking at rather than from the message.
                                        -}
                                        readingItNow : Maybe AnyGuildOrDmId
                                        readingItNow =
                                            case ( localUser.currentlyViewing, threadRouteNoReply ) of
                                                ( UserSession.Viewing_DiscordChannel data, NoThread ) ->
                                                    if data.id.guildId == guildId && data.id.channelId == channelId then
                                                        DiscordGuildOrDmId (DiscordGuildOrDmId_Guild data.id) |> Just

                                                    else
                                                        Nothing

                                                ( UserSession.Viewing_DiscordChannelThread data, ViewThread threadId ) ->
                                                    if
                                                        data.id.guildId
                                                            == guildId
                                                            && (data.id.channelId == channelId)
                                                            && (data.id.threadId == threadId)
                                                    then
                                                        DiscordGuildOrDmId
                                                            (DiscordGuildOrDmId_Guild
                                                                { guildId = data.id.guildId
                                                                , channelId = data.id.channelId
                                                                , currentUserId = data.id.currentUserId
                                                                }
                                                            )
                                                            |> Just

                                                    else
                                                        Nothing

                                                _ ->
                                                    Nothing

                                        ( currentlyViewing2, user2 ) =
                                            if
                                                LinkedAndOtherDiscordUsers.isLinkedUser
                                                    currentUserId
                                                    localUser.discordUsers
                                            then
                                                LocalState.ownMessageIsReadFrontend
                                                    (DiscordGuildOrDmId guildOrDmId)
                                                    (newMessageThreadRoute
                                                        (Id.threadRouteWithoutMaybeMessage threadRouteWithRepliedTo)
                                                        channel
                                                    )
                                                    ( localUser.currentlyViewing, user )

                                            else
                                                case readingItNow of
                                                    Just guildOrDmId2 ->
                                                        LocalState.incrementLastViewedMessageFrontend
                                                            guildOrDmId2
                                                            (newMessageThreadRoute
                                                                (Id.threadRouteWithoutMaybeMessage
                                                                    threadRouteWithRepliedTo
                                                                )
                                                                channel
                                                            )
                                                            ( localUser.currentlyViewing, user )

                                                    Nothing ->
                                                        ( localUser.currentlyViewing
                                                        , if
                                                            LocalState.usersMentionedOrRepliedToFrontend
                                                                threadRouteWithRepliedTo
                                                                text
                                                                channel
                                                                |> SeqSet.intersect
                                                                    (SeqDict.keys
                                                                        (LinkedAndOtherDiscordUsers.linkedUsers
                                                                            localUser.discordUsers
                                                                        )
                                                                        |> SeqSet.fromList
                                                                    )
                                                                |> SeqSet.isEmpty
                                                                |> not
                                                          then
                                                            User.addDiscordDirectMention
                                                                guildId
                                                                channelId
                                                                threadRouteNoReply
                                                                user

                                                          else
                                                            user
                                                        )
                                    in
                                    { local
                                        | discordGuilds =
                                            discordGuildSendMessage
                                                guildId
                                                guild
                                                channelId
                                                channel
                                                threadRouteWithRepliedTo
                                                createdAt
                                                currentUserId
                                                text
                                                attachedFiles
                                                local
                                        , localUser =
                                            { localUser
                                                | user = user2
                                                , currentlyViewing = currentlyViewing2
                                                , discordUsers =
                                                    LinkedAndOtherDiscordUsers.addOtherUser
                                                        currentUserId
                                                        createdByUser
                                                        localUser.discordUsers
                                                , stickers = SeqDict.union stickers localUser.stickers
                                            }
                                    }

                                Nothing ->
                                    local

                        DiscordGuildOrDmId_Dm data ->
                            case SeqDict.get data.channelId local.discordDmChannels of
                                Just dmChannel ->
                                    let
                                        localUser : LocalUser
                                        localUser =
                                            local.localUser

                                        user : FrontendCurrentUser
                                        user =
                                            localUser.user

                                        dmChannel2 : DiscordFrontendDmChannel
                                        dmChannel2 =
                                            LocalState.createDiscordDmMessageFrontend
                                                (Message.userTextMessageFrontend
                                                    createdAt
                                                    data.currentUserId
                                                    text
                                                    (case threadRouteWithRepliedTo of
                                                        NoThreadWithMaybeMessage maybeReplyTo ->
                                                            Message.maybeToReply maybeReplyTo

                                                        ViewThreadWithMaybeMessage _ _ ->
                                                            Message.NoReply
                                                    )
                                                    attachedFiles
                                                )
                                                { dmChannel
                                                    | lastTypedAt =
                                                        SeqDict.remove
                                                            data.currentUserId
                                                            dmChannel.lastTypedAt
                                                }

                                        {- The reader's own Discord account is the one this DM
                                           keeps its unread state under, so the id comes from
                                           what they are looking at rather than from the
                                           account that wrote the message.
                                        -}
                                        readingItNow : Maybe AnyGuildOrDmId
                                        readingItNow =
                                            case localUser.currentlyViewing of
                                                UserSession.Viewing_DiscordDm viewingData ->
                                                    if viewingData.id.channelId == data.channelId then
                                                        DiscordGuildOrDmId (DiscordGuildOrDmId_Dm viewingData.id)
                                                            |> Just

                                                    else
                                                        Nothing

                                                _ ->
                                                    Nothing

                                        ( currentlyViewing2, user2 ) =
                                            if
                                                LinkedAndOtherDiscordUsers.isLinkedUser
                                                    data.currentUserId
                                                    localUser.discordUsers
                                            then
                                                LocalState.ownMessageIsReadFrontend
                                                    (DiscordGuildOrDmId guildOrDmId)
                                                    (DmChannel.latestFrontendMessageId dmChannel2
                                                        |> NoThreadWithMessage
                                                    )
                                                    ( localUser.currentlyViewing, user )

                                            else
                                                case readingItNow of
                                                    Just guildOrDmId2 ->
                                                        LocalState.incrementLastViewedMessageFrontend
                                                            guildOrDmId2
                                                            (DmChannel.latestFrontendMessageId dmChannel2
                                                                |> NoThreadWithMessage
                                                            )
                                                            ( localUser.currentlyViewing, user )

                                                    Nothing ->
                                                        ( localUser.currentlyViewing, user )
                                    in
                                    { local
                                        | discordDmChannels =
                                            SeqDict.insert
                                                data.channelId
                                                dmChannel2
                                                local.discordDmChannels
                                        , localUser =
                                            { localUser
                                                | user = user2
                                                , currentlyViewing = currentlyViewing2
                                                , discordUsers =
                                                    LinkedAndOtherDiscordUsers.addOtherUser
                                                        data.currentUserId
                                                        createdByUser
                                                        localUser.discordUsers
                                                , stickers = SeqDict.union stickers localUser.stickers
                                            }
                                    }

                                Nothing ->
                                    local

                Server_NewChannel time guildId channelName channelDescription ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.createChannelFrontend
                                    time
                                    local.localUser.session.userId
                                    channelName
                                    channelDescription
                                )
                                local.guilds
                    }

                Server_ImportedChannel guildId channelId channel ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | channels = SeqDict.insert channelId channel guild.channels })
                                local.guilds
                    }

                Server_EditChannel guildId channelId channelName channelDescription ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.editChannel channelName channelDescription channelId)
                                local.guilds
                    }

                Server_DeleteChannel guildId channelId ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.deleteChannelFrontend channelId)
                                local.guilds
                    }

                Server_EditGuildName guildId guildName ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.editGuildName guildName)
                                local.guilds
                    }

                Server_DeleteGuild guildId ->
                    { local | guilds = SeqDict.remove guildId local.guilds }

                Server_NewInviteLink time userId guildId inviteLinkId ->
                    local

                Server_DeleteInviteLink guildId inviteLinkId ->
                    local

                Server_MemberJoined time userId guildId user ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | guilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> LocalState.addMemberFrontend time userId guild |> Result.withDefault guild)
                                local.guilds
                        , localUser = { localUser | otherUsers = SeqDict.insert userId user localUser.otherUsers }
                    }

                Server_MemberLeft userId guildId ->
                    if userId == local.localUser.session.userId then
                        { local | guilds = SeqDict.remove guildId local.guilds }

                    else
                        { local
                            | guilds =
                                SeqDict.updateIfExists
                                    guildId
                                    (\guild ->
                                        { guild
                                            | membersAndOwner =
                                                MembersAndOwner.removeMember userId guild.membersAndOwner
                                        }
                                    )
                                    local.guilds
                        }

                Server_YouJoinedGuildByInvite result ->
                    case result of
                        Ok ok ->
                            let
                                localUser =
                                    local.localUser
                            in
                            { local
                                | guilds =
                                    SeqDict.insert ok.guildId ok.guild local.guilds
                                , localUser =
                                    { localUser
                                        | otherUsers =
                                            SeqDict.insert
                                                (MembersAndOwner.owner ok.guild.membersAndOwner)
                                                ok.owner
                                                localUser.otherUsers
                                                |> SeqDict.union ok.members
                                        , user =
                                            LocalState.markAllChannelsAndThreadsAsViewedFrontend
                                                ok.guildId
                                                ok.guild
                                                localUser.user
                                    }
                            }

                        Err error ->
                            { local | joinGuildError = Just error }

                Server_MemberTyping time userId guildOrDmId threadRoute ->
                    memberTyping time userId guildOrDmId threadRoute local

                Server_DiscordGuildMemberTyping time userId guildId channelId threadRoute ->
                    discordGuildMemberTyping time userId guildId channelId threadRoute local

                Server_DiscordDmMemberTyping time userId channelId ->
                    discordDmMemberTyping time userId channelId local

                Server_AddReactionEmoji userId guildOrDmId messageIndex emoji ->
                    addReactionEmoji userId (GuildOrDmId guildOrDmId) messageIndex emoji local

                Server_CallRecordingStarted guildOrDmId messageId startedAt participants ->
                    local

                Server_CallRecordingUploadProgress guildOrDmId messageId file ->
                    local

                Server_CallRecordingUploadFinished guildOrDmId messageId userId ->
                    local

                Server_CallRecordingZipBuilt guildOrDmId messageId zip ->
                    local

                Server_RemoveReactionEmoji userId guildOrDmId messageIndex emoji ->
                    removeReactionEmoji userId (GuildOrDmId guildOrDmId) messageIndex emoji local

                Server_DiscordAddReactionGuildEmoji userId guildId channelId threadRoute emoji ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.updateChannel
                                    (LocalState.addReactionEmojiFrontend emoji userId threadRoute)
                                    channelId
                                )
                                local.discordGuilds
                    }

                Server_DiscordAddReactionDmEmoji userId channelId messageId emoji ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                channelId
                                (LocalState.addReactionEmojiFrontendHelper emoji userId messageId)
                                local.discordDmChannels
                    }

                Server_DiscordRemoveReactionGuildEmoji userId guildId channelId threadRoute emoji ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.updateChannel
                                    (LocalState.removeReactionEmojiFrontend emoji userId threadRoute)
                                    channelId
                                )
                                local.discordGuilds
                    }

                Server_DiscordRemoveReactionDmEmoji userId channelId messageId emoji ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                channelId
                                (LocalState.removeReactionEmojiFrontendHelper emoji userId messageId)
                                local.discordDmChannels
                    }

                Server_SendEditMessage time userId guildOrDmId threadRoute newContent attachedFiles ->
                    case guildOrDmId of
                        GuildOrDmId_Guild { guildId, channelId } ->
                            { local
                                | guilds =
                                    SeqDict.updateIfExists
                                        guildId
                                        (\guild ->
                                            LocalState.updateChannel
                                                (\channel ->
                                                    LocalState.editMessageFrontendHelper
                                                        time
                                                        userId
                                                        newContent
                                                        (ChangeAttachments attachedFiles)
                                                        threadRoute
                                                        channel
                                                        |> Result.withDefault channel
                                                )
                                                channelId
                                                { guild
                                                    | lastTypedAt =
                                                        LocalState.forgetEditTyping
                                                            userId
                                                            channelId
                                                            threadRoute
                                                            guild.lastTypedAt
                                                }
                                        )
                                        local.guilds
                            }

                        GuildOrDmId_Dm { otherUserId } ->
                            { local
                                | dmChannels =
                                    SeqDict.updateIfExists
                                        otherUserId
                                        (\dmChannel ->
                                            LocalState.editMessageFrontendHelper
                                                time
                                                userId
                                                newContent
                                                (ChangeAttachments attachedFiles)
                                                threadRoute
                                                { dmChannel
                                                    | lastTypedAt =
                                                        LocalState.dmForgetEditTyping
                                                            userId
                                                            threadRoute
                                                            dmChannel.lastTypedAt
                                                }
                                                |> Result.withDefault dmChannel
                                        )
                                        local.dmChannels
                            }

                Server_DiscordSendEditGuildMessage time editedBy guildId channelId threadRoute newContent attachedFiles ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild ->
                                    LocalState.updateChannel
                                        (\channel ->
                                            LocalState.editMessageFrontendHelper
                                                time
                                                editedBy
                                                newContent
                                                attachedFiles
                                                threadRoute
                                                channel
                                                |> Result.withDefault channel
                                        )
                                        channelId
                                        { guild
                                            | lastTypedAt =
                                                LocalState.forgetEditTyping
                                                    editedBy
                                                    channelId
                                                    threadRoute
                                                    guild.lastTypedAt
                                        }
                                )
                                local.discordGuilds
                    }

                Server_DiscordSendEditDmMessage time data messageId newContent attachedFiles ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                data.channelId
                                (\dmChannel ->
                                    LocalState.editMessageFrontendHelperNoThread
                                        time
                                        data.currentUserId
                                        newContent
                                        attachedFiles
                                        messageId
                                        { dmChannel
                                            | lastTypedAt =
                                                LocalState.discordDmForgetEditTyping
                                                    data.currentUserId
                                                    messageId
                                                    dmChannel.lastTypedAt
                                        }
                                        |> Result.withDefault dmChannel
                                )
                                local.discordDmChannels
                    }

                Server_MemberEditTyping time userId guildOrDmId messageIndex ->
                    memberEditTyping time userId guildOrDmId messageIndex local

                Server_DeleteMessage guildOrDmId messageIndex ->
                    deleteMessage guildOrDmId messageIndex local

                Server_DiscordDeleteGuildMessage guildId channelId threadRoute ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.deleteMessageFrontend channelId threadRoute)
                                local.discordGuilds
                    }

                Server_DiscordForumPostDeleted guildId forumId messageId ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.deleteForumPostFrontend forumId messageId)
                                local.discordGuilds
                    }

                Server_DiscordDeleteDmMessage channelId messageId ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                channelId
                                (LocalState.deleteMessageFrontendNoThread messageId)
                                local.discordDmChannels
                    }

                Server_SetName userId name ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | otherUsers =
                                    SeqDict.updateIfExists userId (User.setName name) localUser.otherUsers
                            }
                    }

                Server_SetUserColor userId color ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | otherUsers =
                                    SeqDict.updateIfExists userId (User.setColor color) localUser.otherUsers
                            }
                    }

                Server_SetUserIcon userId icon ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | user =
                                    if localUser.session.userId == userId then
                                        User.setIcon icon localUser.user

                                    else
                                        localUser.user
                                , otherUsers =
                                    SeqDict.updateIfExists userId (User.setIcon icon) localUser.otherUsers
                            }
                    }

                Server_SetGuildIcon guildId icon ->
                    { local
                        | guilds =
                            SeqDict.updateIfExists guildId (\guild -> { guild | icon = icon }) local.guilds
                    }

                Server_PushNotificationsReset publicVapidKey ->
                    local

                Server_SetGuildNotificationLevel guildId notificationLevel ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | user = User.setGuildNotificationLevel guildId notificationLevel localUser.user
                            }
                    }

                Server_SetDiscordGuildNotificationLevel guildId notificationLevel ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | user = User.setDiscordGuildNotificationLevel guildId notificationLevel localUser.user
                            }
                    }

                Server_SetSlackWorkspaceNotificationLevel teamId notificationLevel ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | user = User.setSlackWorkspaceNotificationLevel teamId notificationLevel localUser.user
                            }
                    }

                Server_PushNotificationFailed subscribeData error ->
                    local

                Server_NewSession sessionId session ->
                    { local | otherSessions = SeqDict.insert sessionId session local.otherSessions }

                Server_LoggedOut sessionId ->
                    { local | otherSessions = SeqDict.remove sessionId local.otherSessions }

                Server_CurrentlyViewing sessionIdHash clientId currentlyViewing ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    if sessionIdHash == localUser.session.sessionIdHash then
                        { local
                            | localUser =
                                { localUser | currentlyViewing = currentlyViewing }
                        }

                    else
                        { local
                            | otherSessions =
                                SeqDict.updateIfExists
                                    sessionIdHash
                                    (\session ->
                                        { session
                                            | currentlyViewing =
                                                SeqDict.insert clientId currentlyViewing session.currentlyViewing
                                        }
                                    )
                                    local.otherSessions
                        }

                Server_ClientDisconnected sessionId clientId disconnectedAt ->
                    { local
                        | otherSessions =
                            SeqDict.updateIfExists
                                sessionId
                                (\session ->
                                    { session
                                        | currentlyViewing = SeqDict.remove clientId session.currentlyViewing
                                        , lastActiveAt = disconnectedAt
                                    }
                                )
                                local.otherSessions
                    }

                Server_TextEditor serverChange2 ->
                    local

                Server_LinkDiscordUser userId user ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | discordUsers =
                                    LinkedAndOtherDiscordUsers.addLinkedUser userId user localUser.discordUsers
                            }
                    }

                Server_Slack_UnlinkUser slackUserId ->
                    unlinkSlackUser slackUserId local

                Server_Slack_UserLoaded slackUserId user ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser = { localUser | slackUsers = SeqDict.insert slackUserId user localUser.slackUsers }
                    }

                Server_Slack_WorkspaceRenamed teamId name ->
                    { local
                        | slackWorkspaces =
                            SeqDict.updateIfExists
                                teamId
                                (\workspace -> { workspace | name = name })
                                local.slackWorkspaces
                    }

                Server_Slack_GotMessageEmbed guildOrDmId threadRouteWithMessage result ->
                    local

                Server_Slack_NeedsAuthAgain slackUserId ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | slackUsersNeedingAuth = SeqSet.insert slackUserId localUser.slackUsersNeedingAuth
                            }
                    }

                Server_Slack_ChannelRenamed teamId channelId name ->
                    { local
                        | slackWorkspaces =
                            SeqDict.updateIfExists
                                teamId
                                (\workspace ->
                                    { workspace
                                        | channels =
                                            SeqDict.updateIfExists
                                                channelId
                                                (\channel -> { channel | name = name })
                                                workspace.channels
                                    }
                                )
                                local.slackWorkspaces
                    }

                Server_Slack_LinkedUserLoaded slackUserId teamId data ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser

                        existingChannels : SeqDict (Slack.Id Slack.ChannelId) SlackFrontendChannel
                        existingChannels =
                            case SeqDict.get teamId local.slackWorkspaces of
                                Just workspace ->
                                    workspace.channels

                                Nothing ->
                                    SeqDict.empty

                        newChannels : List (Slack.Id Slack.ChannelId)
                        newChannels =
                            case SeqDict.get teamId data.workspaces of
                                Just workspace ->
                                    SeqDict.keys workspace.channels
                                        |> List.filter (\channelId -> not (SeqDict.member channelId existingChannels))

                                Nothing ->
                                    []

                        newDmChannels : List (Slack.Id Slack.DmChannelId)
                        newDmChannels =
                            if data.markNewDmsAsViewed then
                                SeqDict.toList data.dmChannels
                                    |> List.filterMap
                                        (\( channelId, dmChannel ) ->
                                            if
                                                dmChannel.teamId
                                                    == teamId
                                                    && not (SeqDict.member channelId local.slackDmChannels)
                                            then
                                                Just channelId

                                            else
                                                Nothing
                                        )

                            else
                                []
                    in
                    { local
                        | localUser =
                            { localUser
                                | linkedSlackUsers = SeqDict.insert slackUserId teamId localUser.linkedSlackUsers
                                , slackUsersNeedingAuth = SeqSet.remove slackUserId localUser.slackUsersNeedingAuth
                                , slackUsers = SeqDict.union data.users localUser.slackUsers
                                , customEmojis = SeqDict.union data.customEmojis localUser.customEmojis
                                , user = User.addNewCustomEmojis data.customEmojis localUser.user
                            }
                        , slackWorkspaces = SeqDict.union data.workspaces local.slackWorkspaces
                        , slackDmChannels = SeqDict.union data.dmChannels local.slackDmChannels
                    }
                        |> markNewSlackConversationsAsViewed slackUserId teamId newChannels newDmChannels

                Server_Slack_CustomEmojisLoaded customEmojis ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser = { localUser | customEmojis = SeqDict.union customEmojis localUser.customEmojis }
                    }

                Server_Slack_CustomEmojiAdded teamId customEmojiId customEmoji ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser

                        user : FrontendCurrentUser
                        user =
                            localUser.user
                    in
                    { local
                        | localUser =
                            { localUser
                                | customEmojis = SeqDict.insert customEmojiId customEmoji localUser.customEmojis
                                , user =
                                    { user
                                        | availableCustomEmojis = SeqSet.insert customEmojiId user.availableCustomEmojis
                                    }
                            }
                        , slackWorkspaces =
                            SeqDict.updateIfExists
                                teamId
                                (\workspace ->
                                    { workspace | customEmojis = SeqSet.insert customEmojiId workspace.customEmojis }
                                )
                                local.slackWorkspaces
                    }

                Server_UnlinkDiscordUser userId ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | discordUsers = LinkedAndOtherDiscordUsers.unlinkUser userId localUser.discordUsers
                            }
                    }

                Server_DiscordChannelCreated guildId channelId isForum channelName topic permissionOverwrites position parentId ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild ->
                                    { guild
                                        | channels =
                                            SeqDict.update
                                                channelId
                                                (\maybeChannel ->
                                                    case maybeChannel of
                                                        Just channel ->
                                                            { channel
                                                                | name = channelName
                                                                , description =
                                                                    LocalState.discordTopicToDescription
                                                                        topic
                                                                        ChannelDescription.empty
                                                                , isForum = isForum
                                                                , permissionOverwrites = permissionOverwrites
                                                                , position = position
                                                                , parentId = parentId
                                                            }
                                                                |> Just

                                                        Nothing ->
                                                            { name = channelName
                                                            , description =
                                                                LocalState.discordTopicToDescription
                                                                    topic
                                                                    ChannelDescription.empty
                                                            , isForum = isForum
                                                            , messages = MessageArray.empty
                                                            , visibleMessages = VisibleMessages.empty
                                                            , threads = SeqDict.empty
                                                            , dateDividerDrawings = SeqDict.empty
                                                            , permissionOverwrites = permissionOverwrites
                                                            , position = position
                                                            , parentId = parentId
                                                            }
                                                                |> Just
                                                )
                                                guild.channels
                                    }
                                )
                                local.discordGuilds
                    }

                Server_DiscordDmChannelCreated channelId members ->
                    { local
                        | discordDmChannels =
                            SeqDict.update
                                channelId
                                (\maybeChannel ->
                                    case maybeChannel of
                                        Just _ ->
                                            maybeChannel

                                        Nothing ->
                                            { messages = MessageArray.empty
                                            , visibleMessages = VisibleMessages.empty
                                            , lastTypedAt = SeqDict.empty
                                            , members = members
                                            , dateDividerDrawings = SeqDict.empty
                                            }
                                                |> Just
                                )
                                local.discordDmChannels
                    }

                Server_DiscordDmChannelRecipientRemoved channelId removedUserId ->
                    { local
                        | discordDmChannels =
                            SeqDict.update
                                channelId
                                (\maybe ->
                                    case maybe of
                                        Just channel ->
                                            case
                                                NonemptyDict.remove removedUserId channel.members
                                                    |> NonemptyDict.fromSeqDict
                                            of
                                                Just members ->
                                                    Just { channel | members = members }

                                                Nothing ->
                                                    Just channel

                                        Nothing ->
                                            Nothing
                                )
                                local.discordDmChannels
                    }

                Server_DiscordNeedsAuthAgain userId ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | discordUsers =
                                    LinkedAndOtherDiscordUsers.updateLinkedUser
                                        userId
                                        (\user -> { user | needsAuthAgain = True })
                                        localUser.discordUsers
                            }
                    }

                Server_DiscordUserLoadingDataIsDone discordUserId result ->
                    let
                        localUser =
                            local.localUser
                    in
                    case result of
                        Ok data ->
                            let
                                local2 : LocalState
                                local2 =
                                    { local
                                        | localUser =
                                            { localUser
                                                | discordUsers =
                                                    SeqDict.foldl
                                                        LinkedAndOtherDiscordUsers.addOtherUser
                                                        localUser.discordUsers
                                                        data.discordUsers
                                                        |> LinkedAndOtherDiscordUsers.updateLinkedUser
                                                            discordUserId
                                                            (\user ->
                                                                { user | isLoadingData = DiscordUserLoadedSuccessfully }
                                                            )
                                            }
                                        , discordGuilds =
                                            SeqDict.foldl
                                                SeqDict.insert
                                                local.discordGuilds
                                                data.discordGuilds
                                        , discordDmChannels =
                                            SeqDict.foldl
                                                SeqDict.insert
                                                local.discordDmChannels
                                                data.discordDms
                                    }
                            in
                            if data.markEverythingAsViewed then
                                markDiscordDataAsViewed discordUserId local2

                            else
                                local2

                        Err time ->
                            { local
                                | localUser =
                                    { localUser
                                        | discordUsers =
                                            LinkedAndOtherDiscordUsers.updateLinkedUser
                                                discordUserId
                                                (\user -> { user | isLoadingData = DiscordUserLoadingFailed time })
                                                localUser.discordUsers
                                    }
                            }

                Server_StartReloadingDiscordUser time discordUserId ->
                    local

                Server_LoadingDiscordChannelChanged userIdToLoadWith maybeLoading ->
                    local

                Server_LoadAdminData adminData ->
                    local

                Server_BackupGenerated backup ->
                    local

                Server_NewLog time log ->
                    local

                Server_GotGuildMessageEmbed guildId channelId threadRouteWithMessage result ->
                    case LocalState.getGuildAndChannel { guildId = guildId, channelId = channelId } local of
                        Just ( guild, channel ) ->
                            { local
                                | guilds =
                                    SeqDict.insert
                                        guildId
                                        { guild
                                            | channels =
                                                SeqDict.insert
                                                    channelId
                                                    (case threadRouteWithMessage of
                                                        NoThreadWithMessage messageId ->
                                                            LocalState.addEmbedFrontend messageId result channel

                                                        ViewThreadWithMessage threadId messageId ->
                                                            { channel
                                                                | threads =
                                                                    SeqDict.updateIfExists
                                                                        threadId
                                                                        (LocalState.addEmbedFrontend messageId result)
                                                                        channel.threads
                                                            }
                                                    )
                                                    guild.channels
                                        }
                                        local.guilds
                            }

                        Nothing ->
                            local

                Server_GotDmMessageEmbed channelId threadRouteWithMessage result ->
                    case SeqDict.get channelId local.dmChannels of
                        Just channel ->
                            { local
                                | dmChannels =
                                    SeqDict.insert
                                        channelId
                                        (case threadRouteWithMessage of
                                            NoThreadWithMessage messageId ->
                                                LocalState.addEmbedFrontend messageId result channel

                                            ViewThreadWithMessage threadId messageId ->
                                                { channel
                                                    | threads =
                                                        SeqDict.updateIfExists
                                                            threadId
                                                            (LocalState.addEmbedFrontend messageId result)
                                                            channel.threads
                                                }
                                        )
                                        local.dmChannels
                            }

                        Nothing ->
                            local

                Server_GotDiscordGuildMessageEmbed guildId channelId threadRouteWithMessage result ->
                    local

                Server_GotDiscordDmMessageEmbed channelId messageId result ->
                    local

                Server_DiscordGuildJoinedOrCreated discordUserId guildId guild ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | discordGuilds =
                            SeqDict.update
                                guildId
                                (\maybe ->
                                    case maybe of
                                        Just _ ->
                                            maybe

                                        Nothing ->
                                            Just guild
                                )
                                local.discordGuilds
                        , localUser =
                            { localUser
                                | user =
                                    LocalState.markAllDiscordChannelsAndThreadsAsViewedFrontend
                                        discordUserId
                                        guildId
                                        guild
                                        localUser.user
                            }
                    }

                Server_DiscordGuildLeftOrDeleted discordUserId guildId ->
                    { local
                        | discordGuilds =
                            SeqDict.update
                                guildId
                                (\maybe ->
                                    case maybe of
                                        Just guild ->
                                            case MembersAndOwner.isMember discordUserId guild.membersAndOwner of
                                                MembersAndOwner.IsOwner ->
                                                    -- The owner of a guild can't leave it, so the
                                                    -- guild must have been deleted.
                                                    Nothing

                                                _ ->
                                                    let
                                                        guild2 : DiscordFrontendGuild
                                                        guild2 =
                                                            { guild
                                                                | membersAndOwner =
                                                                    MembersAndOwner.removeMember
                                                                        discordUserId
                                                                        guild.membersAndOwner
                                                            }
                                                    in
                                                    if
                                                        LocalState.canViewDiscordGuild
                                                            (LinkedAndOtherDiscordUsers.linkedUsers
                                                                local.localUser.discordUsers
                                                            )
                                                            guild2.membersAndOwner
                                                    then
                                                        Just guild2

                                                    else
                                                        Nothing

                                        Nothing ->
                                            Nothing
                                )
                                local.discordGuilds
                    }

                Server_DiscordUpdateChannel guildId channelId name topic permissionOverwrites position parentId ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (LocalState.updateChannel
                                    (\channel ->
                                        { channel
                                            | name =
                                                case name of
                                                    Discord.Included (Just name2) ->
                                                        ChannelName.fromStringLossy name2

                                                    _ ->
                                                        channel.name
                                            , description =
                                                LocalState.discordTopicToDescription topic channel.description
                                            , permissionOverwrites = permissionOverwrites
                                            , position = position
                                            , parentId = parentId
                                        }
                                    )
                                    channelId
                                )
                                local.discordGuilds
                    }

                Server_DiscordChannelDeleted guildId channelId ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | channels = SeqDict.remove channelId guild.channels })
                                local.discordGuilds
                    }

                Server_DiscordUpdateCategory guildId categoryId category ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | categories = SeqDict.insert categoryId category guild.categories })
                                local.discordGuilds
                    }

                Server_DiscordCategoryDeleted guildId categoryId ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | categories = SeqDict.remove categoryId guild.categories })
                                local.discordGuilds
                    }

                Server_DiscordUpdateGuild guildId name icon roles ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | name = name, icon = icon, roles = roles })
                                local.discordGuilds
                    }

                Server_DiscordUpdateRole guildId roleId role ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | roles = SeqDict.insert roleId role guild.roles })
                                local.discordGuilds
                    }

                Server_DiscordUpdateGuildCustomEmojis guildId customEmojis ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | customEmojis = customEmojis })
                                local.discordGuilds
                    }

                Server_UpdateDiscordMembers guildId members ->
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild -> { guild | membersAndOwner = members })
                                local.discordGuilds
                    }

                Server_DiscordGuildMemberJoined time guildId channelId userJoinedId name color ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | discordGuilds =
                            SeqDict.updateIfExists
                                guildId
                                (\guild ->
                                    { guild
                                        | membersAndOwner =
                                            MembersAndOwner.addMember
                                                userJoinedId
                                                { joinedAt = Just time, roles = SeqSet.empty }
                                                guild.membersAndOwner
                                                |> Result.withDefault guild.membersAndOwner
                                        , channels =
                                            SeqDict.updateIfExists
                                                channelId
                                                (LocalState.createChannelMessageFrontend
                                                    (UserJoinedMessage
                                                        time
                                                        userJoinedId
                                                        SeqDict.empty
                                                        Drawing.emptyDrawing
                                                    )
                                                )
                                                guild.channels
                                    }
                                )
                                local.discordGuilds
                        , localUser =
                            { localUser
                                | discordUsers =
                                    LinkedAndOtherDiscordUsers.updateOtherUser
                                        userJoinedId
                                        (\maybe ->
                                            case maybe of
                                                Just user ->
                                                    { user | name = name }

                                                Nothing ->
                                                    { name = name, icon = Nothing, color = color }
                                        )
                                        localUser.discordUsers
                            }
                    }

                Server_LinkedDiscordUserStickersLoaded newStickers ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | stickers = SeqDict.union newStickers localUser.stickers
                                , user = User.addNewStickers newStickers localUser.user
                            }
                    }

                Server_LinkedDiscordUserCustomEmojisLoaded newCustomEmojis ->
                    let
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | customEmojis = SeqDict.union newCustomEmojis localUser.customEmojis
                                , user = User.addNewCustomEmojis newCustomEmojis localUser.user
                            }
                    }

                Server_VoiceChatChange voiceChatChange ->
                    local

                Server_Game changeBy guildOrDmId gameChange ->
                    local

                Server_Drawing changeBy guildOrDmId threadRoute drawingChange ->
                    local

                Server_SetMuteChannel guildId channelId isMuted ->
                    local

                Server_SetMuteThread guildId channelId threadId isMuted ->
                    local

                Server_SetMuteDiscordChannel guildId channelId isMuted ->
                    local

                Server_SetMuteDiscordThread guildId channelId threadId isMuted ->
                    local

                Server_SetMuteGuild guildId isMuted ->
                    local

                Server_SetGuildOrder guildOrder ->
                    local

                Server_SetMuteDiscordGuild guildId isMuted ->
                    local

                Server_SetMuteSlackWorkspace teamId isMuted ->
                    local

                Server_SetMuteSlackChannel teamId channelId isMuted ->
                    local

                Server_SetMuteSlackThread teamId channelId threadId isMuted ->
                    local

                Server_SetMuteDiscordDm channelId isMuted ->
                    local

                Server_SetMuteSlackDm channelId isMuted ->
                    local

                Server_SetMuteSlackDmThread channelId threadId isMuted ->
                    local

                Server_E2eeRequested id requestedBy ->
                    LocalState.setDmE2ee id (DmChannel.E2eeRequestedBy requestedBy) local

                Server_E2eeRequestCancelled id ->
                    LocalState.setDmE2ee id (DmChannel.E2eeDisabled Nothing) local

                Server_E2eeRequestDeclined id declinedBy ->
                    LocalState.setDmE2ee id (DmChannel.E2eeDeclinedBy declinedBy) local

                Server_DisableE2ee disabledAt disabledBy id ->
                    LocalState.setDmE2ee id (DmChannel.E2eeDisabled (Just ( disabledBy, disabledAt ))) local

                Server_SetPublicKey userId publicKey ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | otherUsers =
                                    SeqDict.updateIfExists
                                        userId
                                        (\otherUser -> { otherUser | publicKey = Just publicKey })
                                        localUser.otherUsers
                            }
                    }

                Server_E2eeAccepted id time ->
                    LocalState.setDmE2ee
                        id
                        (DmChannel.E2eeEnabled
                            { enabledAt = time
                            , requestedBy = ( local.localUser.session.userId, local.localUser.session.sessionIdHash )
                            }
                        )
                        local

                Server_SendEncryptedMessage { senderId, sender, sentAt, id, fileHashes, content, threadRoute, repliedToData } ->
                    handleServerSendDmMessage
                        id
                        (frontendDmChannel id local |> addRepliedToData threadRoute repliedToData)
                        senderId
                        sender
                        -- TODO, solve stickers
                        SeqDict.empty
                        (\repliedTo ->
                            Message.encryptedUserTextMessageFrontend sentAt senderId fileHashes content repliedTo
                        )
                        (\maybeReplyTo ->
                            Message.encryptedUserTextMessageFrontend
                                sentAt
                                senderId
                                fileHashes
                                content
                                (Message.maybeToReply maybeReplyTo)
                        )
                        threadRoute
                        local

                Server_SendEncryptedEditMessage editedAt editedBy id threadRoute fileHashes content ->
                    editEncryptedDmMessage
                        editedAt
                        editedBy
                        id.otherUserId
                        threadRoute
                        fileHashes
                        content
                        local

                Server_DiscordAvatarsLoaded discordUserId discordUser ->
                    let
                        localUser : LocalUser
                        localUser =
                            local.localUser
                    in
                    { local
                        | localUser =
                            { localUser
                                | discordUsers =
                                    LinkedAndOtherDiscordUsers.addOtherUser
                                        discordUserId
                                        discordUser
                                        localUser.discordUsers
                                        |> LinkedAndOtherDiscordUsers.updateLinkedUser
                                            discordUserId
                                            (\linkedUser ->
                                                { linkedUser | name = discordUser.name, icon = discordUser.icon }
                                            )
                            }
                    }


guildSendMessage :
    Id GuildId
    -> FrontendGuild
    -> Id ChannelId
    -> FrontendChannel
    -> ThreadRouteWithRepliedTo
    -> Time.Posix
    -> Id UserId
    -> Nonempty (RichText (Id UserId) (Id ChannelId))
    -> SeqDict (Id FileId) Attachment
    -> LocalState
    -> SeqDict (Id GuildId) FrontendGuild
guildSendMessage guildId guild channelId channel threadRouteWithRepliedTo createdAt userId text attachedFiles local =
    SeqDict.insert
        guildId
        (LocalState.memberPosted userId
            createdAt
            { guild
                | channels =
                    SeqDict.insert
                        channelId
                        (case threadRouteWithRepliedTo of
                            ViewThreadWithRepliedTo threadId maybeReplyTo ->
                                LocalState.createThreadMessageFrontend
                                    threadId
                                    (Message.userTextMessageFrontend
                                        createdAt
                                        userId
                                        text
                                        (Message.maybeToReply maybeReplyTo)
                                        attachedFiles
                                    )
                                    channel

                            NoThreadWithRepliedTo repliedTo ->
                                LocalState.createChannelMessageFrontend
                                    (Message.userTextMessageFrontend
                                        createdAt
                                        userId
                                        text
                                        repliedTo
                                        attachedFiles
                                    )
                                    channel
                        )
                        guild.channels
            }
        )
        local.guilds


discordGuildSendMessage :
    Discord.Id Discord.GuildId
    -> DiscordFrontendGuild
    -> Discord.Id Discord.ChannelId
    -> DiscordFrontendChannel
    -> ThreadRouteWithMaybeMessage
    -> Time.Posix
    -> Discord.Id Discord.UserId
    -> Nonempty (RichText (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId))
    -> SeqDict (Id FileId) Attachment
    -> LocalState
    -> SeqDict (Discord.Id Discord.GuildId) DiscordFrontendGuild
discordGuildSendMessage guildId guild channelId channel threadRouteWithRepliedTo createdAt discordUserId text attachedFiles local =
    SeqDict.insert
        guildId
        { guild
            | channels =
                SeqDict.insert
                    channelId
                    (case threadRouteWithRepliedTo of
                        ViewThreadWithMaybeMessage threadId maybeReplyTo ->
                            LocalState.createThreadMessageFrontend
                                threadId
                                (Message.userTextMessageFrontend
                                    createdAt
                                    discordUserId
                                    text
                                    (Message.maybeToReply maybeReplyTo)
                                    attachedFiles
                                )
                                channel

                        NoThreadWithMaybeMessage maybeReplyTo ->
                            LocalState.createChannelMessageFrontend
                                (Message.userTextMessageFrontend
                                    createdAt
                                    discordUserId
                                    text
                                    (Message.maybeToReply maybeReplyTo)
                                    attachedFiles
                                )
                                channel
                    )
                    guild.channels
            , lastTypedAt = SeqDict.remove discordUserId guild.lastTypedAt
        }
        local.discordGuilds


initAdminData : InitAdminData -> AdminData
initAdminData adminData =
    { users = LocalState.AdminDataNotLoaded
    , emailNotificationsEnabled = adminData.emailNotificationsEnabled
    , twoFactorAuthentication = adminData.twoFactorAuthentication
    , privateVapidKey = adminData.privateVapidKey
    , openRouterKey = adminData.openRouterKey
    , notifyAdminsToken = adminData.notifyAdminsToken
    , notifyAdminsBotUserId = adminData.notifyAdminsBotUserId
    , postmarkKey = adminData.postmarkApiKey
    , dmChannels = LocalState.AdminDataNotLoaded
    , discordDmChannels = LocalState.AdminDataNotLoaded
    , discordUsers = LocalState.AdminDataNotLoaded
    , discordGuilds = LocalState.AdminDataNotLoaded
    , slackWorkspaces = LocalState.AdminDataNotLoaded
    , slackDmChannels = LocalState.AdminDataNotLoaded
    , guilds = LocalState.AdminDataNotLoaded
    , deletedGuilds = LocalState.AdminDataNotLoaded
    , loadingDiscordChannels = adminData.loadingDiscordChannels
    , signupsEnabled = adminData.signupsEnabled
    , discordLinkingEnabled = adminData.discordLinkingEnabled
    , discordLinkLimit = adminData.discordLinkLimit
    , slackLinkingEnabled = adminData.slackLinkingEnabled
    , slackLinkLimit = adminData.slackLinkLimit
    , logs = adminData.logs
    , connections = adminData.connections
    , filesCount = adminData.filesCount
    , toBackendLogs = LocalState.AdminDataNotLoaded
    , backendMsgLogs = LocalState.AdminDataNotLoaded
    , vulnerabilityChecks = adminData.vulnerabilityChecks
    , serverSecretRefreshedAt = LocalState.NotBeingRegenerated adminData.serverSecretRegeneratedAt
    , lastBackup = adminData.lastBackup
    , websocketCloseEvents = LocalState.AdminDataNotLoaded
    , orphanedFiles = LocalState.AdminDataNotLoaded
    , deleteOrphanedFiles = LocalState.NotDeletingOrphanedFiles
    , sessions = LocalState.AdminDataNotLoaded
    , wordSpellingGameEnglish = adminData.wordSpellingGameEnglish
    , wordSpellingGameSwedish = adminData.wordSpellingGameSwedish
    , seqDictWorks = adminData.seqDictWorks
    }


{-| Everything a newly linked Discord account brings with it starts out read. The
messages were written before the user could see them here, so treating them as unread
would bury the app in notifications the moment an account is linked.
-}
markDiscordDataAsViewed : Discord.Id Discord.UserId -> LocalState -> LocalState
markDiscordDataAsViewed discordUserId local =
    let
        localUser : LocalUser
        localUser =
            local.localUser

        guildsViewed : FrontendCurrentUser
        guildsViewed =
            SeqDict.foldl
                (\guildId guild state ->
                    case MembersAndOwner.isMember discordUserId guild.membersAndOwner of
                        MembersAndOwner.IsNotMember ->
                            state

                        _ ->
                            LocalState.markAllDiscordChannelsAndThreadsAsViewedFrontend
                                discordUserId
                                guildId
                                guild
                                state
                )
                localUser.user
                local.discordGuilds
    in
    { local
        | localUser =
            { localUser
                | user =
                    SeqDict.foldl
                        (\channelId dmChannel state ->
                            if NonemptyDict.member discordUserId dmChannel.members then
                                LocalState.markDiscordDmAsViewedFrontend discordUserId channelId dmChannel state

                            else
                                state
                        )
                        guildsViewed
                        local.discordDmChannels
            }
    }


{-| Same as `Backend.markNewSlackConversationsAsViewed`, given the conversations this frontend didn't
have yet, which are the ones `Backend.newSlackConversations` finds.
-}
markNewSlackConversationsAsViewed :
    Slack.Id Slack.UserId
    -> Slack.Id Slack.TeamId
    -> List (Slack.Id Slack.ChannelId)
    -> List (Slack.Id Slack.DmChannelId)
    -> LocalState
    -> LocalState
markNewSlackConversationsAsViewed slackUserId teamId channelIds dmChannelIds local =
    let
        localUser : LocalUser
        localUser =
            local.localUser

        markAsViewed :
            SlackGuildOrDmId
            ->
                { a
                    | messages : MessageArray ChannelMessageId b c
                    , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
                }
            -> FrontendCurrentUser
            -> FrontendCurrentUser
        markAsViewed guildOrDmId conversation user =
            if
                MessageArray.length conversation.messages
                    > 0
                    && not (SeqDict.member (SlackGuildOrDmId guildOrDmId) user.lastViewedMessage)
            then
                SeqDict.foldl
                    (\threadId thread user2 ->
                        User.setLastViewedMessage
                            (SlackGuildOrDmId guildOrDmId)
                            (ViewThreadWithMessage threadId (DmChannel.latestFrontendThreadMessageId thread))
                            user2
                    )
                    (User.setLastViewedMessage
                        (SlackGuildOrDmId guildOrDmId)
                        (NoThreadWithMessage (DmChannel.latestFrontendMessageId conversation))
                        user
                    )
                    conversation.threads

            else
                user

        markChannels : FrontendCurrentUser -> FrontendCurrentUser
        markChannels user =
            case SeqDict.get teamId local.slackWorkspaces of
                Just workspace ->
                    List.foldl
                        (\channelId user2 ->
                            case SeqDict.get channelId workspace.channels of
                                Just channel ->
                                    markAsViewed
                                        (SlackGuildOrDmId_Workspace
                                            { currentUserId = slackUserId, teamId = teamId, channelId = channelId }
                                        )
                                        channel
                                        user2

                                Nothing ->
                                    user2
                        )
                        user
                        channelIds

                Nothing ->
                    user

        markDmChannels : FrontendCurrentUser -> FrontendCurrentUser
        markDmChannels user =
            List.foldl
                (\channelId user2 ->
                    case SeqDict.get channelId local.slackDmChannels of
                        Just dmChannel ->
                            markAsViewed
                                (SlackGuildOrDmId_Dm { currentUserId = slackUserId, channelId = channelId })
                                dmChannel
                                user2

                        Nothing ->
                            user2
                )
                user
                dmChannelIds
    in
    { local | localUser = { localUser | user = markChannels localUser.user |> markDmChannels } }


{-| Add the user that wrote a message to the users we know about. We might not have heard
of them yet, for example when an account created after we connected joins a guild we're in
and writes a message before we're told about them joining.
-}
addMessageSender : Id UserId -> FrontendUser -> LocalUser -> SeqDict (Id UserId) FrontendUser
addMessageSender userId user localUser =
    if userId == localUser.session.userId then
        localUser.otherUsers

    else
        SeqDict.insert userId user localUser.otherUsers


memberTyping : Time.Posix -> Id UserId -> GuildOrDmId -> ThreadRoute -> LocalState -> LocalState
memberTyping time userId guildOrDmId threadRoute local =
    case guildOrDmId of
        GuildOrDmId_Guild { guildId, channelId } ->
            { local
                | guilds =
                    SeqDict.updateIfExists
                        guildId
                        (LocalState.memberIsTyping userId time channelId threadRoute)
                        local.guilds
            }

        GuildOrDmId_Dm { otherUserId } ->
            { local
                | dmChannels =
                    SeqDict.updateIfExists
                        otherUserId
                        (LocalState.dmMemberIsTyping userId time threadRoute)
                        local.dmChannels
            }


discordGuildMemberTyping :
    Time.Posix
    -> Discord.Id Discord.UserId
    -> Discord.Id Discord.GuildId
    -> Discord.Id Discord.ChannelId
    -> ThreadRoute
    -> LocalState
    -> LocalState
discordGuildMemberTyping time userId guildId channelId threadRoute local =
    { local
        | discordGuilds =
            SeqDict.updateIfExists
                guildId
                (LocalState.memberIsTyping userId time channelId threadRoute)
                local.discordGuilds
    }


discordDmMemberTyping :
    Time.Posix
    -> Discord.Id Discord.UserId
    -> Discord.Id Discord.PrivateChannelId
    -> LocalState
    -> LocalState
discordDmMemberTyping time userId channelId local =
    { local
        | discordDmChannels =
            SeqDict.updateIfExists channelId (LocalState.discordDmMemberIsTyping userId time) local.discordDmChannels
    }


addReactionEmoji :
    Id UserId
    -> AnyGuildOrDmId
    -> ThreadRouteWithMessage
    -> EmojiOrCustomEmoji
    -> LocalState
    -> LocalState
addReactionEmoji userId guildOrDmId threadRoute emoji local =
    let
        localUser : LocalUser
        localUser =
            local.localUser

        localUser2 : LocalUser
        localUser2 =
            if userId == localUser.session.userId then
                { localUser | user = User.addRecentlyUsedEmoji emoji localUser.user }

            else
                localUser
    in
    case guildOrDmId of
        GuildOrDmId (GuildOrDmId_Guild { guildId, channelId }) ->
            { local
                | guilds =
                    SeqDict.updateIfExists
                        guildId
                        (LocalState.updateChannel
                            (LocalState.addReactionEmojiFrontend emoji userId threadRoute)
                            channelId
                        )
                        local.guilds
                , localUser = localUser2
            }

        GuildOrDmId (GuildOrDmId_Dm { otherUserId }) ->
            { local
                | dmChannels =
                    SeqDict.updateIfExists
                        otherUserId
                        (LocalState.addReactionEmojiFrontend emoji userId threadRoute)
                        local.dmChannels
                , localUser = localUser2
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Guild { currentUserId, guildId, channelId }) ->
            { local
                | discordGuilds =
                    SeqDict.updateIfExists
                        guildId
                        (LocalState.updateChannel
                            (LocalState.addReactionEmojiFrontend emoji currentUserId threadRoute)
                            channelId
                        )
                        local.discordGuilds
                , localUser = localUser2
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Dm { currentUserId, channelId }) ->
            case threadRoute of
                ViewThreadWithMessage _ _ ->
                    local

                NoThreadWithMessage messageId ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                channelId
                                (LocalState.addReactionEmojiFrontendHelper emoji currentUserId messageId)
                                local.discordDmChannels
                        , localUser = localUser2
                    }

        SlackGuildOrDmId (SlackGuildOrDmId_Workspace { currentUserId, teamId, channelId }) ->
            { local
                | slackWorkspaces =
                    SeqDict.updateIfExists
                        teamId
                        (LocalState.updateChannel
                            (LocalState.addReactionEmojiFrontend emoji currentUserId threadRoute)
                            channelId
                        )
                        local.slackWorkspaces
                , localUser = localUser2
            }

        SlackGuildOrDmId (SlackGuildOrDmId_Dm { currentUserId, channelId }) ->
            { local
                | slackDmChannels =
                    SeqDict.updateIfExists
                        channelId
                        (LocalState.addReactionEmojiFrontend emoji currentUserId threadRoute)
                        local.slackDmChannels
                , localUser = localUser2
            }


removeReactionEmoji :
    Id UserId
    -> AnyGuildOrDmId
    -> ThreadRouteWithMessage
    -> EmojiOrCustomEmoji
    -> LocalState
    -> LocalState
removeReactionEmoji userId guildOrDmId threadRoute emoji local =
    case guildOrDmId of
        GuildOrDmId (GuildOrDmId_Guild { guildId, channelId }) ->
            { local
                | guilds =
                    SeqDict.updateIfExists
                        guildId
                        (LocalState.updateChannel
                            (LocalState.removeReactionEmojiFrontend emoji userId threadRoute)
                            channelId
                        )
                        local.guilds
            }

        GuildOrDmId (GuildOrDmId_Dm { otherUserId }) ->
            { local
                | dmChannels =
                    SeqDict.updateIfExists
                        otherUserId
                        (LocalState.removeReactionEmojiFrontend emoji userId threadRoute)
                        local.dmChannels
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Guild { currentUserId, guildId, channelId }) ->
            { local
                | discordGuilds =
                    SeqDict.updateIfExists
                        guildId
                        (LocalState.updateChannel
                            (LocalState.removeReactionEmojiFrontend emoji currentUserId threadRoute)
                            channelId
                        )
                        local.discordGuilds
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Dm { currentUserId, channelId }) ->
            case threadRoute of
                ViewThreadWithMessage _ _ ->
                    local

                NoThreadWithMessage messageId ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                channelId
                                (LocalState.removeReactionEmojiFrontendHelper emoji currentUserId messageId)
                                local.discordDmChannels
                    }

        SlackGuildOrDmId (SlackGuildOrDmId_Workspace { currentUserId, teamId, channelId }) ->
            { local
                | slackWorkspaces =
                    SeqDict.updateIfExists
                        teamId
                        (LocalState.updateChannel
                            (LocalState.removeReactionEmojiFrontend emoji currentUserId threadRoute)
                            channelId
                        )
                        local.slackWorkspaces
            }

        SlackGuildOrDmId (SlackGuildOrDmId_Dm { currentUserId, channelId }) ->
            { local
                | slackDmChannels =
                    SeqDict.updateIfExists
                        channelId
                        (LocalState.removeReactionEmojiFrontend emoji currentUserId threadRoute)
                        local.slackDmChannels
            }


memberEditTyping : Time.Posix -> Id UserId -> AnyGuildOrDmId -> ThreadRouteWithMessage -> LocalState -> LocalState
memberEditTyping time userId guildOrDmId threadRoute local =
    case guildOrDmId of
        GuildOrDmId (GuildOrDmId_Guild { guildId, channelId }) ->
            { local
                | guilds =
                    SeqDict.updateIfExists
                        guildId
                        (\guild ->
                            LocalState.memberIsEditTypingFrontend userId time channelId threadRoute guild
                                |> Result.withDefault guild
                        )
                        local.guilds
            }

        GuildOrDmId (GuildOrDmId_Dm { otherUserId }) ->
            { local
                | dmChannels =
                    SeqDict.updateIfExists
                        otherUserId
                        (\dmChannel ->
                            LocalState.dmMemberIsEditTypingFrontend time userId threadRoute dmChannel
                                |> Result.withDefault dmChannel
                        )
                        local.dmChannels
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Guild { currentUserId, guildId, channelId }) ->
            { local
                | discordGuilds =
                    SeqDict.updateIfExists
                        guildId
                        (\guild ->
                            LocalState.memberIsEditTypingFrontend currentUserId time channelId threadRoute guild
                                |> Result.withDefault guild
                        )
                        local.discordGuilds
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Dm { currentUserId, channelId }) ->
            case threadRoute of
                ViewThreadWithMessage _ _ ->
                    local

                NoThreadWithMessage messageId ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                channelId
                                (\dmChannel ->
                                    LocalState.discordDmMemberIsEditTypingFrontend
                                        time
                                        currentUserId
                                        messageId
                                        dmChannel
                                        |> Result.withDefault dmChannel
                                )
                                local.discordDmChannels
                    }

        SlackGuildOrDmId _ ->
            local


editMessage :
    Time.Posix
    -> Id UserId
    -> GuildOrDmId
    -> NonemptyString
    -> SeqDict (Id FileId) Attachment
    -> ThreadRouteWithMessage
    -> LocalState
    -> LocalState
editMessage time userId guildOrDmId newContent attachedFiles threadRoute local =
    case guildOrDmId of
        GuildOrDmId_Guild { guildId, channelId } ->
            { local
                | guilds =
                    SeqDict.updateIfExists
                        guildId
                        (\guild ->
                            LocalState.updateChannel
                                (\channel ->
                                    LocalState.editMessageFrontendHelper
                                        time
                                        userId
                                        (textToRichText
                                            newContent
                                            (MembersAndOwner.membersAndOwner guild.membersAndOwner)
                                            (LocalState.guildChannelMentions local.localUser guild.channels)
                                            local
                                        )
                                        (ChangeAttachments attachedFiles)
                                        threadRoute
                                        channel
                                        |> Result.withDefault channel
                                )
                                channelId
                                guild
                        )
                        local.guilds
            }

        GuildOrDmId_Dm { otherUserId } ->
            { local
                | dmChannels =
                    SeqDict.updateIfExists
                        otherUserId
                        (\dmChannel ->
                            LocalState.editMessageFrontendHelper
                                time
                                userId
                                (textToRichText
                                    newContent
                                    [ local.localUser.session.userId, otherUserId ]
                                    SeqDict.empty
                                    local
                                )
                                (ChangeAttachments attachedFiles)
                                threadRoute
                                dmChannel
                                |> Result.withDefault dmChannel
                        )
                        local.dmChannels
            }


deleteMessage : AnyGuildOrDmId -> ThreadRouteWithMessage -> LocalState -> LocalState
deleteMessage guildOrDmId threadRoute local =
    case guildOrDmId of
        GuildOrDmId (GuildOrDmId_Guild { guildId, channelId }) ->
            { local
                | guilds =
                    SeqDict.updateIfExists
                        guildId
                        (LocalState.deleteMessageFrontend channelId threadRoute)
                        local.guilds
            }

        GuildOrDmId (GuildOrDmId_Dm { otherUserId }) ->
            { local
                | dmChannels =
                    SeqDict.updateIfExists
                        otherUserId
                        (LocalState.deleteMessageFrontendHelper threadRoute)
                        local.dmChannels
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Guild { guildId, channelId }) ->
            { local
                | discordGuilds =
                    SeqDict.updateIfExists
                        guildId
                        (LocalState.deleteMessageFrontend channelId threadRoute)
                        local.discordGuilds
            }

        DiscordGuildOrDmId (DiscordGuildOrDmId_Dm data) ->
            case threadRoute of
                NoThreadWithMessage messageId ->
                    { local
                        | discordDmChannels =
                            SeqDict.updateIfExists
                                data.channelId
                                (LocalState.deleteMessageFrontendNoThread messageId)
                                local.discordDmChannels
                    }

                ViewThreadWithMessage _ _ ->
                    local

        SlackGuildOrDmId (SlackGuildOrDmId_Workspace { teamId, channelId }) ->
            { local
                | slackWorkspaces =
                    SeqDict.updateIfExists
                        teamId
                        (LocalState.updateChannel (LocalState.deleteMessageFrontendHelper threadRoute) channelId)
                        local.slackWorkspaces
            }

        SlackGuildOrDmId (SlackGuildOrDmId_Dm { channelId }) ->
            { local
                | slackDmChannels =
                    SeqDict.updateIfExists
                        channelId
                        (LocalState.deleteMessageFrontendHelper threadRoute)
                        local.slackDmChannels
            }


addEncryptedDmMessage :
    Time.Posix
    -> Id UserId
    -> Id UserId
    -> SeqSet FileHash
    -> EncryptedData (MessageContent (Id UserId) (Id ChannelId))
    -> ThreadRouteWithRepliedTo
    -> LocalState
    -> LocalState
addEncryptedDmMessage createdAt createdBy otherUserId fileHashes contentAndEmbeds threadRouteWithRepliedTo local =
    let
        dmChannel : FrontendDmChannel
        dmChannel =
            SeqDict.get otherUserId local.dmChannels
                |> Maybe.withDefault DmChannel.frontendInit
                |> (\a -> { a | lastTypedAt = SeqDict.remove createdBy a.lastTypedAt })
    in
    { local
        | dmChannels =
            SeqDict.insert
                otherUserId
                (case threadRouteWithRepliedTo of
                    ViewThreadWithRepliedTo threadId maybeReplyTo ->
                        LocalState.createThreadMessageFrontend
                            threadId
                            (Message.encryptedUserTextMessageFrontend
                                createdAt
                                createdBy
                                fileHashes
                                contentAndEmbeds
                                (Message.maybeToReply maybeReplyTo)
                            )
                            dmChannel

                    NoThreadWithRepliedTo repliedTo ->
                        LocalState.createChannelMessageFrontend
                            (Message.encryptedUserTextMessageFrontend
                                createdAt
                                createdBy
                                fileHashes
                                contentAndEmbeds
                                repliedTo
                            )
                            dmChannel
                )
                local.dmChannels
    }


{-| Puts new ciphertext in place of a message's old ciphertext. An edit nobody is allowed
to make leaves the conversation as it was, the same way the server refuses it.
-}
editEncryptedDmMessage :
    Time.Posix
    -> Id UserId
    -> Id UserId
    -> ThreadRouteWithMessage
    -> SeqSet FileHash
    -> EncryptedData (MessageContent (Id UserId) (Id ChannelId))
    -> LocalState
    -> LocalState
editEncryptedDmMessage editedAt editedBy otherUserId threadRoute fileHashes content local =
    case SeqDict.get otherUserId local.dmChannels of
        Just dmChannel ->
            case
                LocalState.editEncryptedMessageFrontendHelper
                    editedAt
                    editedBy
                    fileHashes
                    content
                    threadRoute
                    dmChannel
            of
                Ok dmChannel2 ->
                    { local
                        | dmChannels =
                            SeqDict.insert
                                otherUserId
                                { dmChannel2
                                    | lastTypedAt =
                                        LocalState.dmForgetEditTyping
                                            editedBy
                                            threadRoute
                                            dmChannel2.lastTypedAt
                                }
                                local.dmChannels
                    }

                Err () ->
                    local

        Nothing ->
            local


decryptOldMessages :
    List ( ThreadRouteWithMessage, MessageContent (Id UserId) (Id ChannelId) )
    -> FrontendDmChannel
    -> FrontendDmChannel
decryptOldMessages messages dmChannel =
    List.foldl
        (\( threadRoute, content ) channel ->
            case threadRoute of
                NoThreadWithMessage messageId ->
                    { channel
                        | messages =
                            MessageArray.updateIfExists
                                messageId
                                (Message.toDecrypted content)
                                channel.messages
                    }

                ViewThreadWithMessage threadId messageId ->
                    { channel
                        | threads =
                            SeqDict.updateIfExists
                                threadId
                                (\thread ->
                                    { thread
                                        | messages =
                                            MessageArray.updateIfExists
                                                messageId
                                                (Message.toDecrypted content)
                                                thread.messages
                                    }
                                )
                                channel.threads
                    }
        )
        dmChannel
        messages


encryptOldMessages :
    List ( ThreadRouteWithMessage, SeqSet FileHash, EncryptedData (MessageContent (Id UserId) (Id ChannelId)) )
    -> FrontendDmChannel
    -> FrontendDmChannel
encryptOldMessages messages dmChannel =
    List.foldl
        (\( threadRoute, fileHashes, encryptedData ) channel ->
            case threadRoute of
                NoThreadWithMessage messageId ->
                    { channel
                        | messages =
                            MessageArray.updateIfExists
                                messageId
                                (Message.toEncrypted fileHashes encryptedData)
                                channel.messages
                    }

                ViewThreadWithMessage threadId messageId ->
                    { channel
                        | threads =
                            SeqDict.updateIfExists
                                threadId
                                (\thread ->
                                    { thread
                                        | messages =
                                            MessageArray.updateIfExists
                                                messageId
                                                (Message.toEncrypted fileHashes encryptedData)
                                                thread.messages
                                    }
                                )
                                channel.threads
                    }
        )
        dmChannel
        messages


frontendDmChannel : Viewing_DmId -> LocalState -> FrontendDmChannel
frontendDmChannel id local =
    SeqDict.get id.otherUserId local.dmChannels |> Maybe.withDefault DmChannel.frontendInit


{-| Loads what a new message replied to, so its reply preview can show even when that wasn't
loaded yet.
-}
addRepliedToData :
    ThreadRouteWithRepliedTo
    -> RepliedToData
    ->
        { a
            | messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
            , threads : SeqDict (Id ChannelMessageId) FrontendThread
            , games : SeqDict (Id ChannelMessageId) Game.MatchData
        }
    ->
        { a
            | messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
            , threads : SeqDict (Id ChannelMessageId) FrontendThread
            , games : SeqDict (Id ChannelMessageId) Game.MatchData
        }
addRepliedToData threadRoute repliedToData channel =
    case repliedToData of
        NoReplyData ->
            channel

        RepliedToMessage message ->
            case threadRoute of
                NoThreadWithRepliedTo (Message.RepliedToMessage messageId) ->
                    { channel | messages = loadIfMissing messageId message channel.messages }

                NoThreadWithRepliedTo (Message.RepliedToGame _ _) ->
                    channel

                NoThreadWithRepliedTo Message.NoReply ->
                    channel

                ViewThreadWithRepliedTo _ _ ->
                    channel

        RepliedToThreadMessage message ->
            case threadRoute of
                ViewThreadWithRepliedTo threadId (Just messageId) ->
                    { channel
                        | threads =
                            SeqDict.updateIfExists
                                threadId
                                (\thread -> { thread | messages = loadIfMissing messageId message thread.messages })
                                channel.threads
                    }

                ViewThreadWithRepliedTo _ Nothing ->
                    channel

                NoThreadWithRepliedTo _ ->
                    channel

        RepliedToGame match ->
            { channel
                | games =
                    DmChannel.addRepliedToMatches
                        (Message.threadRouteRepliedToMatches threadRoute
                            |> List.map (\matchId -> ( matchId, match ))
                            |> SeqDict.fromList
                        )
                        channel.games
            }


loadIfMissing :
    Id messageId
    -> Message messageId userId channelId
    -> MessageArray messageId userId channelId
    -> MessageArray messageId userId channelId
loadIfMissing messageId message messages =
    case MessageArray.get messageId messages of
        Just _ ->
            messages

        Nothing ->
            MessageArray.set messageId message messages


handleServerSendDmMessage :
    Viewing_DmId
    -> FrontendDmChannel
    -> Id UserId
    -> FrontendUser
    -> SeqDict (Id StickerId) StickerData
    -> (Message.RepliedTo ChannelMessageId -> Message ChannelMessageId (Id UserId) (Id ChannelId))
    -> (Maybe (Id ThreadMessageId) -> Message ThreadMessageId (Id UserId) (Id ChannelId))
    -> ThreadRouteWithRepliedTo
    -> LocalState
    -> LocalState
handleServerSendDmMessage id dmChannelBefore createdBy createdByUser stickers messageForChannel messageForThread threadRouteWithRepliedTo local =
    let
        localUser : LocalUser
        localUser =
            local.localUser

        user : FrontendCurrentUser
        user =
            localUser.user

        dmChannel : FrontendDmChannel
        dmChannel =
            { dmChannelBefore | lastTypedAt = SeqDict.remove createdBy dmChannelBefore.lastTypedAt }

        dmChannel2 : FrontendDmChannel
        dmChannel2 =
            case threadRouteWithRepliedTo of
                ViewThreadWithRepliedTo threadId maybeReplyTo ->
                    LocalState.createThreadMessageFrontend threadId (messageForThread maybeReplyTo) dmChannel

                NoThreadWithRepliedTo repliedTo ->
                    LocalState.createChannelMessageFrontend (messageForChannel repliedTo) dmChannel

        threadRouteNoReply : ThreadRoute
        threadRouteNoReply =
            Message.threadRouteWithoutRepliedTo threadRouteWithRepliedTo

        guildOrDmId =
            GuildOrDmId (GuildOrDmId_Dm id)

        ( currentlyViewing2, user2 ) =
            if createdBy == localUser.session.userId then
                LocalState.ownMessageIsReadFrontend
                    guildOrDmId
                    (latestMessageThreadRoute threadRouteNoReply dmChannel2)
                    ( localUser.currentlyViewing, user )

            else if isViewing guildOrDmId threadRouteNoReply local then
                LocalState.incrementLastViewedMessageFrontend
                    guildOrDmId
                    (latestMessageThreadRoute threadRouteNoReply dmChannel2)
                    ( localUser.currentlyViewing, user )

            else
                ( localUser.currentlyViewing, user )
    in
    { local
        | dmChannels = SeqDict.insert id.otherUserId dmChannel2 local.dmChannels
        , localUser =
            { localUser
                | user = user2
                , currentlyViewing = currentlyViewing2
                , otherUsers = addMessageSender createdBy createdByUser localUser
                , stickers = SeqDict.union stickers localUser.stickers
            }
    }


loginDataToLocalState : Time.Zone -> UserAgent.UserAgent -> LoginData -> LocalState
loginDataToLocalState timezone userAgent loginData =
    { adminData =
        case loginData.adminData of
            IsAdminLoginData adminData ->
                IsAdmin (initAdminData adminData)

            IsNotAdminLoginData ->
                IsNotAdmin

            IsAdminButNoData ->
                IsAdminButDataNotLoaded
    , guilds = loginData.guilds
    , discordGuilds = loginData.discordGuilds
    , dmChannels = loginData.dmChannels
    , discordDmChannels = loginData.discordDmChannels
    , slackWorkspaces = loginData.slackWorkspaces
    , slackDmChannels = loginData.slackDmChannels
    , joinGuildError = Nothing
    , localUser =
        { session = loginData.session
        , currentlyViewing = loginData.currentlyViewing
        , user = loginData.user
        , otherUsers = loginData.otherUsers
        , discordUsers = loginData.discordUsers
        , slackUsers = loginData.slackUsers
        , linkedSlackUsers = loginData.linkedSlackUsers
        , slackUsersNeedingAuth = loginData.slackUsersNeedingAuth
        , timezone = timezone
        , userAgent = userAgent
        , stickers = loginData.stickers
        , customEmojis = loginData.customEmojis
        }
    , otherSessions = loginData.otherSessions
    , publicVapidKey = loginData.publicVapidKey
    , textEditor = loginData.textEditor
    }


{-| Workspaces and DMs that none of the remaining linked Slack accounts are in are removed too.
-}
unlinkSlackUser : Slack.Id Slack.UserId -> LocalState -> LocalState
unlinkSlackUser slackUserId local =
    let
        localUser : LocalUser
        localUser =
            local.localUser

        linkedSlackUsers : SeqDict (Slack.Id Slack.UserId) (Slack.Id Slack.TeamId)
        linkedSlackUsers =
            SeqDict.remove slackUserId localUser.linkedSlackUsers

        linkedTeams : List (Slack.Id Slack.TeamId)
        linkedTeams =
            SeqDict.values linkedSlackUsers
    in
    { local
        | localUser = { localUser | linkedSlackUsers = linkedSlackUsers }
        , slackWorkspaces = SeqDict.filter (\teamId _ -> List.member teamId linkedTeams) local.slackWorkspaces
        , slackDmChannels =
            SeqDict.filter
                (\_ dmChannel ->
                    List.any
                        (\linkedId -> NonemptySet.member linkedId dmChannel.members)
                        (SeqDict.keys linkedSlackUsers)
                )
                local.slackDmChannels
    }


slackEditMessage :
    Time.Posix
    -> Slack.Id Slack.UserId
    -> SlackGuildOrDmId
    -> ThreadRouteWithMessage
    -> Nonempty (RichText (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId))
    -> LocalState
    -> LocalState
slackEditMessage editedAt editedBy guildOrDmId threadRoute content local =
    let
        edit :
            { a
                | messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)
                , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
            }
            ->
                { a
                    | messages : MessageArray ChannelMessageId (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)
                    , threads : SeqDict (Id ChannelMessageId) SlackFrontendThread
                }
        edit channel =
            LocalState.editMessageFrontendHelper editedAt editedBy content DoNotChangeAttachments threadRoute channel
                |> Result.withDefault channel
    in
    case guildOrDmId of
        SlackGuildOrDmId_Workspace { teamId, channelId } ->
            { local
                | slackWorkspaces =
                    SeqDict.updateIfExists
                        teamId
                        (LocalState.updateChannel edit channelId)
                        local.slackWorkspaces
            }

        SlackGuildOrDmId_Dm { channelId } ->
            { local | slackDmChannels = SeqDict.updateIfExists channelId edit local.slackDmChannels }
