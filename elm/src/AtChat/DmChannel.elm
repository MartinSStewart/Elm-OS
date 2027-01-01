module AtChat.DmChannel exposing
    ( DiscordFrontendDmChannel
    , E2eeEnabledData
    , E2eeStatus(..)
    , FrontendDmChannel
    , LoadedMessages
    , addRepliedToMatches
    , frontendInit
    , gamesToFrontend
    , latestFrontendMessageId
    , latestFrontendThreadMessageId
    , loadChannelMessages
    , loadChannelPage
    , loadMessages
    , loadPage
    , loadThreadStarters
    , loadUnreadMessages
    , toFrontendHelper
    )

import AtChat.Discord as Discord
import AtChat.DmChannelId as DmChannelId exposing (GuildOrFullDmId(..))
import AtChat.Drawing as Drawing exposing (Drawing)
import AtChat.Effect.Time as Time
import AtChat.Game as Game exposing (BackendGameData)
import AtChat.Id as Id exposing (ChannelId, ChannelMessageId, GamePublicId, Id, ThreadMessageId, ThreadRouteWithMaybeMessage, UserId)
import AtChat.IdArray as IdArray exposing (IdArray)
import AtChat.Message as Message exposing (Message)
import AtChat.MessageArray as MessageArray exposing (MessageArray)
import AtChat.SecretId as SecretId exposing (SecretId)
import AtChat.SessionIdHash as SessionIdHash exposing (SessionIdHash)
import AtChat.Thread as Thread exposing (BackendThread, FrontendThread)
import AtChat.UserSession as UserSession exposing (ChannelHeaderTab(..), ToBeFilledInByBackend(..))
import AtChat.VisibleMessages as VisibleMessages exposing (PageRequest(..), VisibleMessages)
import Date exposing (Date)
import NonemptyDict exposing (NonemptyDict)
import OneToOne exposing (OneToOne)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


type E2eeStatus
    = E2eeDisabled (Maybe ( Id UserId, Time.Posix ))
    | E2eeRequestedBy ( Id UserId, SessionIdHash )
    | E2eeDeclinedBy (Id UserId)
    | E2eeEnabled E2eeEnabledData


type alias E2eeEnabledData =
    { enabledAt : Time.Posix, requestedBy : ( Id UserId, SessionIdHash ) }


type alias DiscordFrontendDmChannel =
    { messages : MessageArray ChannelMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , lastTypedAt :
        SeqDict
            (Discord.Id Discord.UserId)
            { time : Time.Posix
            , messageIndex : Maybe (Id ChannelMessageId)
            }
    , members : NonemptyDict (Discord.Id Discord.UserId) { messagesSent : Int }
    , dateDividerDrawings : SeqDict Date (Drawing (Discord.Id Discord.UserId))
    }


type alias FrontendDmChannel =
    { messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
    , visibleMessages : VisibleMessages ChannelMessageId
    , lastTypedAt : SeqDict (Id UserId) { threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }
    , threads : SeqDict (Id ChannelMessageId) FrontendThread
    , games : SeqDict (Id ChannelMessageId) Game.MatchData
    , dateDividerDrawings : SeqDict Date (Drawing (Id UserId))
    , e2ee : E2eeStatus
    }


frontendInit : FrontendDmChannel
frontendInit =
    { messages = MessageArray.empty
    , visibleMessages = VisibleMessages.empty
    , lastTypedAt = SeqDict.empty
    , threads = SeqDict.empty
    , games = SeqDict.empty
    , dateDividerDrawings = SeqDict.empty
    , e2ee = E2eeDisabled Nothing
    }


{-| Only the match the route has open and any match a preloaded message replies to are sent
in full. The rest wait until the games tab opens them.
-}
gamesToFrontend :
    GuildOrFullDmId
    -> Maybe ( a, Maybe ChannelHeaderTab )
    -> OneToOne (SecretId GamePublicId) ( GuildOrFullDmId, Id ChannelMessageId )
    -> MessageArray ChannelMessageId userId channelId
    -> { b | games : SeqDict (Id ChannelMessageId) BackendGameData }
    -> SeqDict (Id ChannelMessageId) Game.MatchData
gamesToFrontend guildOrDmId threadRoute goMatchPublicIds messages channel =
    let
        repliedToMatches : SeqSet (Id ChannelMessageId)
        repliedToMatches =
            MessageArray.toList messages
                |> List.filterMap (\( _, message ) -> Message.repliedToMatch message)
                |> SeqSet.fromList

        openMatch : Maybe (Id ChannelMessageId)
        openMatch =
            case threadRoute of
                Just ( _, Just (ChannelHeaderTab_Games (Just matchId) _) ) ->
                    Just matchId

                _ ->
                    Nothing
    in
    SeqDict.map
        (\matchId gameData ->
            if Just matchId == openMatch || SeqSet.member matchId repliedToMatches then
                Game.initMatchData gameData (OneToOne.first ( guildOrDmId, matchId ) goMatchPublicIds)

            else
                Game.matchNotLoaded gameData
        )
        channel.games


{-| A page of a channel's messages, sent along with every match one of them replies to
something inside of. The line drawn above those replies needs the match to say what they
replied to.
-}
type alias LoadedMessages =
    { messages : SeqDict (Id ChannelMessageId) (Message ChannelMessageId (Id UserId) (Id ChannelId))
    , repliedToMatches : SeqDict (Id ChannelMessageId) Game.LoadedMatch
    }


latestFrontendMessageId : { a | messages : MessageArray ChannelMessageId b c } -> Id ChannelMessageId
latestFrontendMessageId channel =
    MessageArray.length channel.messages - 1 |> Id.fromInt


latestFrontendThreadMessageId : { a | messages : MessageArray ThreadMessageId b c } -> Id ThreadMessageId
latestFrontendThreadMessageId thread =
    MessageArray.length thread.messages - 1 |> Id.fromInt


toFrontendHelper :
    Bool
    ->
        { a
            | messages : IdArray messageId (Message messageId userId channelId)
            , threads : SeqDict (Id messageId) BackendThread
        }
    -> MessageArray messageId userId channelId
toFrontendHelper preloadMessages channel =
    loadThreadStarters channel.threads channel.messages (Thread.loadMessages preloadMessages channel.messages)


{-| The message a thread was started from is always loaded, even when the rest of
the channel isn't, so that the thread can be previewed.
-}
loadThreadStarters :
    SeqDict (Id messageId) thread
    -> IdArray messageId (Message messageId userId channelId)
    -> MessageArray messageId userId channelId
    -> MessageArray messageId userId channelId
loadThreadStarters threads backendMessages messages =
    SeqDict.foldl
        (\threadId _ list ->
            case IdArray.get threadId backendMessages of
                Just message ->
                    ( threadId, message ) :: list

                Nothing ->
                    list
        )
        []
        threads
        |> (\threadStarters -> MessageArray.setMany threadStarters messages)


loadPage :
    List (Id messageId)
    -> PageRequest messageId
    -> ToBeFilledInByBackend (SeqDict (Id messageId) (Message messageId userId channelId))
    -> { a | messages : MessageArray messageId userId channelId, visibleMessages : VisibleMessages messageId }
    -> { a | messages : MessageArray messageId userId channelId, visibleMessages : VisibleMessages messageId }
loadPage keep pageRequest messagesLoaded channel =
    case messagesLoaded of
        FilledInByBackend messagesLoaded2 ->
            let
                messages : MessageArray messageId userId channelId
                messages =
                    MessageArray.setMany (SeqDict.toList messagesLoaded2) channel.messages
            in
            { channel
                | messages = messages
                , visibleMessages =
                    case pageRequest of
                        PageBefore previousOldestVisibleMessage ->
                            VisibleMessages.loadOlder previousOldestVisibleMessage channel.visibleMessages

                        PageFrom firstNewMessage ->
                            VisibleMessages.loadNewer
                                (MessageArray.length messages)
                                firstNewMessage
                                channel.visibleMessages
            }
                |> VisibleMessages.unloadHidden keep

        EmptyPlaceholder ->
            { channel | visibleMessages = VisibleMessages.isLoading channel.visibleMessages }


loadChannelPage :
    PageRequest ChannelMessageId
    -> ToBeFilledInByBackend LoadedMessages
    ->
        { a
            | messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
            , visibleMessages : VisibleMessages ChannelMessageId
            , games : SeqDict (Id ChannelMessageId) Game.MatchData
            , threads : SeqDict (Id ChannelMessageId) thread
        }
    ->
        { a
            | messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
            , visibleMessages : VisibleMessages ChannelMessageId
            , games : SeqDict (Id ChannelMessageId) Game.MatchData
            , threads : SeqDict (Id ChannelMessageId) thread
        }
loadChannelPage pageRequest messagesLoaded channel =
    case messagesLoaded of
        FilledInByBackend messagesLoaded2 ->
            loadPage
                (SeqDict.keys channel.threads)
                pageRequest
                (FilledInByBackend messagesLoaded2.messages)
                { channel | games = addRepliedToMatches messagesLoaded2.repliedToMatches channel.games }

        EmptyPlaceholder ->
            loadPage [] pageRequest EmptyPlaceholder channel


addRepliedToMatches :
    SeqDict (Id ChannelMessageId) Game.LoadedMatch
    -> SeqDict (Id ChannelMessageId) Game.MatchData
    -> SeqDict (Id ChannelMessageId) Game.MatchData
addRepliedToMatches repliedToMatches games =
    SeqDict.foldl
        (\matchId loaded games2 ->
            SeqDict.updateIfExists matchId (\_ -> Game.initMatchData loaded.gameData loaded.publicLink) games2
        )
        games
        repliedToMatches


{-| Loads the messages the unread overview shows. Unlike `loadMessages` this leaves
`visibleMessages` alone: these are messages of channels the user hasn't opened, so they
aren't the page of messages the channel view would scroll through.
-}
loadUnreadMessages :
    SeqDict (Id messageId) (Message messageId userId channelId)
    -> { a | messages : MessageArray messageId userId channelId }
    -> { a | messages : MessageArray messageId userId channelId }
loadUnreadMessages messages channel =
    { channel | messages = MessageArray.setMany (SeqDict.toList messages) channel.messages }


loadMessages :
    ToBeFilledInByBackend (SeqDict (Id messageId) (Message messageId userId channelId))
    -> { a | messages : MessageArray messageId userId channelId, visibleMessages : VisibleMessages messageId }
    -> { a | messages : MessageArray messageId userId channelId, visibleMessages : VisibleMessages messageId }
loadMessages messagesLoaded channel =
    case messagesLoaded of
        FilledInByBackend messagesLoaded2 ->
            { channel
                | messages = MessageArray.setMany (SeqDict.toList messagesLoaded2) channel.messages
                , visibleMessages =
                    if channel.visibleMessages.count == 0 then
                        VisibleMessages.firstLoad (MessageArray.length channel.messages)

                    else
                        VisibleMessages.doneLoading channel.visibleMessages
            }

        EmptyPlaceholder ->
            { channel | visibleMessages = VisibleMessages.isLoading channel.visibleMessages }


loadChannelMessages :
    ToBeFilledInByBackend LoadedMessages
    ->
        { a
            | messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
            , visibleMessages : VisibleMessages ChannelMessageId
            , games : SeqDict (Id ChannelMessageId) Game.MatchData
        }
    ->
        { a
            | messages : MessageArray ChannelMessageId (Id UserId) (Id ChannelId)
            , visibleMessages : VisibleMessages ChannelMessageId
            , games : SeqDict (Id ChannelMessageId) Game.MatchData
        }
loadChannelMessages messagesLoaded channel =
    case messagesLoaded of
        FilledInByBackend messagesLoaded2 ->
            loadMessages
                (FilledInByBackend messagesLoaded2.messages)
                { channel | games = addRepliedToMatches messagesLoaded2.repliedToMatches channel.games }

        EmptyPlaceholder ->
            loadMessages EmptyPlaceholder channel
