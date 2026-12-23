module AtChat.Thread exposing
    ( BackendThread
    , DiscordFrontendThread
    , FrontendGenericThread
    , FrontendThread
    , LastTypedAt
    , SlackFrontendThread
    , frontendInit
    , loadMessages
    , toFrontend
    )

import Array exposing (Array)
import AtChat.Discord as Discord
import AtChat.Drawing as Drawing
import AtChat.Effect.Time as Time
import AtChat.Id as Id exposing (ChannelId, Id, ThreadMessageId, ThreadRouteWithMaybeMessage, UserId)
import AtChat.IdArray as IdArray exposing (IdArray)
import AtChat.Message as Message exposing (Message)
import AtChat.MessageArray as MessageArray exposing (MessageArray)
import AtChat.Slack as Slack
import AtChat.VisibleMessages as VisibleMessages exposing (VisibleMessages)
import Date exposing (Date)
import SeqDict exposing (SeqDict)


type alias BackendThread =
    { messages : IdArray ThreadMessageId (Message ThreadMessageId (Id UserId) (Id ChannelId))
    , dateDividerDrawings : SeqDict Date (Drawing.Drawing (Id UserId))
    }


type alias FrontendGenericThread userId channelId =
    { messages : MessageArray ThreadMessageId userId channelId
    , visibleMessages : VisibleMessages ThreadMessageId
    , dateDividerDrawings : SeqDict Date (Drawing.Drawing userId)
    }


type alias FrontendThread =
    { messages : MessageArray ThreadMessageId (Id UserId) (Id ChannelId)
    , visibleMessages : VisibleMessages ThreadMessageId
    , dateDividerDrawings : SeqDict Date (Drawing.Drawing (Id UserId))
    }


type alias DiscordFrontendThread =
    { messages : MessageArray ThreadMessageId (Discord.Id Discord.UserId) (Discord.Id Discord.ChannelId)
    , visibleMessages : VisibleMessages ThreadMessageId
    , dateDividerDrawings : SeqDict Date (Drawing.Drawing (Discord.Id Discord.UserId))
    }


type alias SlackFrontendThread =
    FrontendGenericThread (Slack.Id Slack.UserId) (Slack.Id Slack.ChannelId)


type alias LastTypedAt channelId =
    { channelId : channelId, threadRoute : ThreadRouteWithMaybeMessage, time : Time.Posix }


frontendInit : FrontendGenericThread userId channelId
frontendInit =
    { messages = MessageArray.empty
    , visibleMessages = VisibleMessages.empty
    , dateDividerDrawings = SeqDict.empty
    }


toFrontend : Bool -> BackendThread -> FrontendThread
toFrontend preloadMessages thread =
    { messages = loadMessages preloadMessages thread.messages
    , visibleMessages = VisibleMessages.init preloadMessages (IdArray.length thread.messages)
    , dateDividerDrawings = thread.dateDividerDrawings
    }


loadMessages : Bool -> IdArray messageId (Message messageId userId channelId) -> MessageArray messageId userId channelId
loadMessages preloadMessages messages =
    let
        messageCount : Int
        messageCount =
            IdArray.length messages

        oldestLoaded : Int
        oldestLoaded =
            if preloadMessages then
                messageCount - VisibleMessages.pageSize |> max 0

            else
                -- Load the latest message for each channel/thread in case it's needed for a preview somewhere
                messageCount - 1 |> max 0

        messagesToLoad : Array (Message messageId userId channelId)
        messagesToLoad =
            IdArray.toArray messages |> Array.slice oldestLoaded messageCount

        referencedMessages : List ( Id messageId, Message messageId userId channelId )
        referencedMessages =
            Array.foldl
                (\message list ->
                    case Message.repliedToMessage message of
                        Just repliedToId ->
                            case IdArray.get repliedToId messages of
                                Just repliedTo ->
                                    ( repliedToId, repliedTo ) :: list

                                Nothing ->
                                    list

                        Nothing ->
                            list
                )
                []
                messagesToLoad
    in
    MessageArray.fromArray messageCount (Id.fromInt oldestLoaded) messagesToLoad
        |> MessageArray.setMany referencedMessages
