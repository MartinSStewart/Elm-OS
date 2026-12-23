module AtChat.Message exposing
    ( CallRecording
    , CallRecordingFile
    , CallRecordingZip
    , CallStartedData
    , ChangeAttachments(..)
    , EncryptedUserTextMessageData
    , GameStartedData
    , GameType(..)
    , Message(..)
    , MessageContent
    , RepliedTo(..)
    , RepliedToGame(..)
    , ThreadRouteWithRepliedTo(..)
    , UserTextMessageData
    , UserTextMessageDrawings
    , addEmbed
    , addReactionEmoji
    , addReactionEmojiHelper
    , createdAt
    , editUserTextMessage
    , encryptedUserTextMessageFrontend
    , maxEmbeds
    , maxReactionEmojis
    , maybeToReply
    , removeReactionEmoji
    , removeReactionEmojiHelper
    , repliedToMatch
    , repliedToMatchHelper
    , repliedToMessage
    , repliedToMessageHelper
    , replyToMaybe
    , threadRouteRepliedToMatches
    , threadRouteWithoutRepliedTo
    , toThreadRouteWithMaybeMessage
    , userJoined
    , userTextMessageFrontend
    )

import Array exposing (Array)
import AtChat.Drawing as Drawing exposing (Drawing)
import AtChat.Effect.Time as Time
import AtChat.Embed as Embed exposing (Embed(..), EmbedData)
import AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji)
import AtChat.Encryption as Encryption exposing (EncryptedData)
import AtChat.FileStatus as FileStatus exposing (Attachment, FileHash, FileId)
import AtChat.Id as Id exposing (ChannelId, ChannelMessageId, Id, QuestionId, ThreadMessageId, ThreadRoute(..), ThreadRouteWithMaybeMessage(..), UserId)
import AtChat.List.Nonempty exposing (Nonempty)
import AtChat.NonemptySet as NonemptySet exposing (NonemptySet)
import AtChat.RichText as RichText exposing (RichText)
import AtChat.SeqDictHelper as SeqDictHelper
import AtChat.Url as Url exposing (Url)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)


type Message messageId userId channelId
    = UserTextMessage (UserTextMessageData messageId userId channelId)
    | EncryptedUserTextMessage (EncryptedUserTextMessageData messageId userId)
    | UserJoinedMessage Time.Posix userId (SeqDict EmojiOrCustomEmoji (NonemptySet userId)) (Drawing userId)
    | DeletedMessage Time.Posix
    | CallStarted (CallStartedData userId)
    | GameStarted (GameStartedData userId)


type alias CallStartedData userId =
    { startedAt : Time.Posix
    , endedAt : Maybe Time.Posix
    , startedBy : userId
    , joinedBy : SeqSet userId
    , reactions : SeqDict EmojiOrCustomEmoji (NonemptySet userId)
    , timestampDrawings : Drawing userId
    , cardDrawings : Drawing userId
    , recordings : Maybe (CallRecording userId)
    }


{-| Kept on the call's message so there's a record of who agreed to be recorded after the
call is over. Everyone who joined while it was recording agreed by joining.
-}
type alias CallRecording userId =
    { startedAt : Time.Posix
    , participants : NonemptySet userId
    , files : List (CallRecordingFile userId)
    , finishedUploading : SeqSet userId
    , zip : Maybe CallRecordingZip
    }


{-| Every file that had finished uploading when it was made, stored with the other uploaded
files. It's made again each time someone finishes uploading their part of the recording.
-}
type alias CallRecordingZip =
    { fileHash : FileHash
    , size : Int
    , fileCount : Int
    }


{-| A file someone recorded on their own device. `uploaded` reaches `size` once all of it
is on the server.
-}
type alias CallRecordingFile userId =
    { recordedBy : userId
    , name : String
    , startedAt : Time.Posix
    , endedAt : Time.Posix
    , size : Int
    , uploaded : Int
    }


type alias GameStartedData userId =
    { startedAt : Time.Posix
    , startedBy : userId
    , reactions : SeqDict EmojiOrCustomEmoji (NonemptySet userId)
    , gameType : GameType
    , timestampDrawings : Drawing userId
    , cardDrawings : Drawing userId
    }


type GameType
    = GameType_Go
    | GameType_WordSpellingGame
    | GameType_SheepGame


maxEmbeds : number
maxEmbeds =
    10


{-| An encrypted message, as both people in the conversation hold it. There are no embeds
because working them out means reading the message, which nothing outside the two of them
can do.
-}
encryptedUserTextMessageFrontend :
    Time.Posix
    -> Id UserId
    -> SeqSet FileHash
    -> EncryptedData (MessageContent (Id UserId) (Id ChannelId))
    -> RepliedTo messageId
    -> Message messageId (Id UserId) channelId
encryptedUserTextMessageFrontend createdAt2 createdBy fileHashes contentAndEmbeds repliedTo2 =
    EncryptedUserTextMessage
        { content = contentAndEmbeds
        , fileHashes = fileHashes
        , createdAt = createdAt2
        , createdBy = createdBy
        , reactions = SeqDict.empty
        , editedAt = Nothing
        , repliedTo = repliedTo2
        , drawings = Nothing
        }


userTextMessageFrontend :
    Time.Posix
    -> userId
    -> Nonempty (RichText userId channelId)
    -> RepliedTo messageId
    -> SeqDict (Id FileId) Attachment
    -> Message messageId userId channelId
userTextMessageFrontend createdAt2 createdBy content repliedTo2 attachedFiles =
    let
        hyperlinks : List Url
        hyperlinks =
            RichText.hyperlinks content |> List.take maxEmbeds
    in
    { createdAt = createdAt2
    , createdBy = createdBy
    , content =
        { content = content
        , attachedFiles = attachedFiles
        , embeds = Array.initialize (List.length hyperlinks) (\_ -> EmbedLoading)
        }
    , reactions = SeqDict.empty
    , editedAt = Nothing
    , repliedTo = repliedTo2
    , drawings = Nothing
    }
        |> UserTextMessage


type ChangeAttachments
    = ChangeAttachments (SeqDict (Id FileId) Attachment)
    | DoNotChangeAttachments


editUserTextMessage :
    Time.Posix
    -> Nonempty (RichText userId channelId)
    -> ChangeAttachments
    -> UserTextMessageData messageId userId channelId
    -> UserTextMessageData messageId userId channelId
editUserTextMessage time newContent attachedFiles data =
    let
        oldUrls : SeqDict Url EmbedData
        oldUrls =
            List.indexedMap
                (\index link ->
                    case Array.get index data.content.embeds of
                        Just (EmbedLoaded embed) ->
                            ( link, embed )

                        Just EmbedLoading ->
                            ( link, Embed.empty )

                        Nothing ->
                            ( link, Embed.empty )
                )
                (RichText.hyperlinks data.content.content)
                |> SeqDict.fromList
    in
    { data
        | editedAt = Just time
        , content =
            { content = newContent
            , attachedFiles =
                case attachedFiles of
                    ChangeAttachments attachedFiles2 ->
                        attachedFiles2

                    DoNotChangeAttachments ->
                        data.content.attachedFiles
            , embeds =
                RichText.hyperlinks newContent
                    |> List.map
                        (\url ->
                            SeqDict.get url oldUrls
                                |> Maybe.withDefault Embed.empty
                                |> EmbedLoaded
                        )
                    |> Array.fromList
            }
    }


addEmbed : ( Url, Result e EmbedData ) -> Message messageId userId channelId -> Message messageId userId channelId
addEmbed ( url, result ) message =
    case message of
        UserTextMessage message2 ->
            let
                contentAndEmbeds : MessageContent userId channelId
                contentAndEmbeds =
                    message2.content
            in
            UserTextMessage
                { message2
                    | content =
                        { contentAndEmbeds
                            | embeds =
                                RichText.hyperlinks contentAndEmbeds.content
                                    |> List.indexedMap Tuple.pair
                                    |> List.foldl
                                        (\( index, hyperlink ) array ->
                                            if hyperlink == url then
                                                Array.set
                                                    index
                                                    (case result of
                                                        Ok embed ->
                                                            EmbedLoaded embed

                                                        Err _ ->
                                                            EmbedLoaded Embed.empty
                                                    )
                                                    array

                                            else
                                                array
                                        )
                                        contentAndEmbeds.embeds
                        }
                }

        EncryptedUserTextMessage _ ->
            message

        UserJoinedMessage _ _ _ _ ->
            message

        DeletedMessage _ ->
            message

        CallStarted _ ->
            message

        GameStarted _ ->
            message


type alias UserTextMessageData messageId userId channelId =
    { createdAt : Time.Posix
    , createdBy : userId
    , content : MessageContent userId channelId
    , reactions : SeqDict EmojiOrCustomEmoji (NonemptySet userId)
    , editedAt : Maybe Time.Posix
    , repliedTo : RepliedTo messageId
    , drawings :
        {- This introduces redundancy since Nothing and Just with no drawings inside mean the same thing.
           Hopefully it also reduces how much memory this record uses for typical messages.
        -}
        Maybe (UserTextMessageDrawings userId)
    }


type RepliedTo messageId
    = NoReply
    | RepliedToMessage (Id messageId)
    | RepliedToGame (Id ChannelMessageId) RepliedToGame


{-| Something inside a game that a message can reply to. `Message` can't see the games
themselves, so it names their targets itself: a move in a word spelling game by the number the
Moves log shows next to it, and in a sheep game one player's answer to a question or the host's
notes on it.
-}
type RepliedToGame
    = RepliedTo_WordSpellingGameMove Int
    | RepliedTo_SheepGameAnswer (Id UserId) (Id QuestionId)
    | RepliedTo_SheepGameNotes (Id QuestionId)


type ThreadRouteWithRepliedTo
    = NoThreadWithRepliedTo (RepliedTo ChannelMessageId)
    | ViewThreadWithRepliedTo (Id ChannelMessageId) (Maybe (Id ThreadMessageId))


{-| Which thread a message is going into, with the reply dropped.
-}
threadRouteWithoutRepliedTo : ThreadRouteWithRepliedTo -> ThreadRoute
threadRouteWithoutRepliedTo threadRoute =
    case threadRoute of
        NoThreadWithRepliedTo _ ->
            NoThread

        ViewThreadWithRepliedTo threadId _ ->
            ViewThread threadId


{-| For the code that only cares about a reply to another message, such as working out who to
notify. A reply to a move in a game has no message behind it, so it comes out as no reply at all.
-}
toThreadRouteWithMaybeMessage : ThreadRouteWithRepliedTo -> ThreadRouteWithMaybeMessage
toThreadRouteWithMaybeMessage threadRoute =
    case threadRoute of
        NoThreadWithRepliedTo repliedTo2 ->
            NoThreadWithMaybeMessage (replyToMaybe repliedTo2)

        ViewThreadWithRepliedTo threadId maybeRepliedTo ->
            ViewThreadWithMaybeMessage threadId maybeRepliedTo


maybeToReply : Maybe (Id messageId) -> RepliedTo messageId
maybeToReply maybeRepliedTo =
    case maybeRepliedTo of
        Nothing ->
            NoReply

        Just messageId ->
            RepliedToMessage messageId


{-| The match a message replies to something inside of.
-}
repliedToMatch : Message messageId userId channelId -> Maybe (Id ChannelMessageId)
repliedToMatch message =
    case message of
        UserTextMessage data ->
            repliedToMatchHelper data.repliedTo

        EncryptedUserTextMessage data ->
            repliedToMatchHelper data.repliedTo

        UserJoinedMessage _ _ _ _ ->
            Nothing

        DeletedMessage _ ->
            Nothing

        CallStarted _ ->
            Nothing

        GameStarted _ ->
            Nothing


repliedToMessage : Message messageId userId channelId -> Maybe (Id messageId)
repliedToMessage message =
    case message of
        UserTextMessage data ->
            repliedToMessageHelper data.repliedTo

        EncryptedUserTextMessage data ->
            repliedToMessageHelper data.repliedTo

        UserJoinedMessage _ _ _ _ ->
            Nothing

        DeletedMessage _ ->
            Nothing

        CallStarted _ ->
            Nothing

        GameStarted _ ->
            Nothing


repliedToMessageHelper : RepliedTo messageId -> Maybe (Id messageId)
repliedToMessageHelper repliedTo =
    case repliedTo of
        RepliedToMessage messageId ->
            Just messageId

        RepliedToGame _ _ ->
            Nothing

        NoReply ->
            Nothing


repliedToMatchHelper : RepliedTo messageId -> Maybe (Id ChannelMessageId)
repliedToMatchHelper repliedTo =
    case repliedTo of
        RepliedToGame matchId _ ->
            Just matchId

        RepliedToMessage _ ->
            Nothing

        NoReply ->
            Nothing


threadRouteRepliedToMatches : ThreadRouteWithRepliedTo -> List (Id ChannelMessageId)
threadRouteRepliedToMatches threadRoute =
    case threadRoute of
        NoThreadWithRepliedTo (RepliedToGame matchId _) ->
            [ matchId ]

        NoThreadWithRepliedTo (RepliedToMessage _) ->
            []

        NoThreadWithRepliedTo NoReply ->
            []

        ViewThreadWithRepliedTo _ _ ->
            []


replyToMaybe : RepliedTo messageId -> Maybe (Id messageId)
replyToMaybe repliedTo2 =
    case repliedTo2 of
        RepliedToMessage messageId2 ->
            Just messageId2

        NoReply ->
            Nothing

        RepliedToGame _ _ ->
            Nothing


type alias MessageContent userId channelId =
    { content : Nonempty (RichText userId channelId), embeds : Array Embed, attachedFiles : SeqDict (Id FileId) Attachment }


type alias EncryptedUserTextMessageData messageId userId =
    { createdAt : Time.Posix
    , createdBy : userId
    , content : EncryptedData (MessageContent userId (Id ChannelId))
    , fileHashes : SeqSet FileHash
    , reactions : SeqDict EmojiOrCustomEmoji (NonemptySet userId)
    , editedAt : Maybe Time.Posix
    , repliedTo : RepliedTo messageId
    , drawings : Maybe (UserTextMessageDrawings userId)
    }


type alias UserTextMessageDrawings userId =
    { timestampDrawings : Drawing userId
    , userIconDrawings : Drawing userId
    , imageAttachmentDrawings : SeqDict (Id FileId) (Drawing userId)
    , -- Keyed by the index of the embed the drawing is attached to
      embedDrawings : SeqDict Int (Drawing userId)
    }


userJoined : Time.Posix -> userId -> Message messageId userId channelId
userJoined time userId =
    UserJoinedMessage time userId SeqDict.empty Drawing.emptyDrawing


createdAt : Message messageId userId channelId -> Time.Posix
createdAt message =
    case message of
        UserTextMessage data ->
            data.createdAt

        EncryptedUserTextMessage data ->
            data.createdAt

        UserJoinedMessage time _ _ _ ->
            time

        DeletedMessage time ->
            time

        CallStarted callStarted ->
            callStarted.startedAt

        GameStarted gameStarted ->
            gameStarted.startedAt


addReactionEmoji : userId -> EmojiOrCustomEmoji -> Message messageId userId channelId -> Message messageId userId channelId
addReactionEmoji userId emoji message =
    case message of
        UserTextMessage message2 ->
            UserTextMessage { message2 | reactions = addReactionEmojiHelper userId emoji message2.reactions }

        EncryptedUserTextMessage message2 ->
            EncryptedUserTextMessage { message2 | reactions = addReactionEmojiHelper userId emoji message2.reactions }

        UserJoinedMessage time userJoinedId reactions drawings ->
            UserJoinedMessage time userJoinedId (addReactionEmojiHelper userId emoji reactions) drawings

        DeletedMessage _ ->
            message

        CallStarted callStarted ->
            CallStarted { callStarted | reactions = addReactionEmojiHelper userId emoji callStarted.reactions }

        GameStarted gameStarted ->
            GameStarted { gameStarted | reactions = addReactionEmojiHelper userId emoji gameStarted.reactions }


addReactionEmojiHelper : userId -> EmojiOrCustomEmoji -> SeqDict EmojiOrCustomEmoji (NonemptySet userId) -> SeqDict EmojiOrCustomEmoji (NonemptySet userId)
addReactionEmojiHelper userId emoji reactions =
    if SeqDict.size reactions > maxReactionEmojis then
        reactions

    else
        SeqDictHelper.addToSet emoji userId reactions


maxReactionEmojis : number
maxReactionEmojis =
    100


removeReactionEmoji : userId -> EmojiOrCustomEmoji -> Message messageId userId channelId -> Message messageId userId channelId
removeReactionEmoji userId emoji message =
    case message of
        UserTextMessage message2 ->
            UserTextMessage { message2 | reactions = removeReactionEmojiHelper userId emoji message2.reactions }

        EncryptedUserTextMessage message2 ->
            EncryptedUserTextMessage { message2 | reactions = removeReactionEmojiHelper userId emoji message2.reactions }

        UserJoinedMessage time userJoinedId reactions drawings ->
            UserJoinedMessage time userJoinedId (removeReactionEmojiHelper userId emoji reactions) drawings

        DeletedMessage _ ->
            message

        CallStarted callStarted ->
            CallStarted { callStarted | reactions = removeReactionEmojiHelper userId emoji callStarted.reactions }

        GameStarted gameStarted ->
            GameStarted { gameStarted | reactions = removeReactionEmojiHelper userId emoji gameStarted.reactions }


removeReactionEmojiHelper :
    userId
    -> EmojiOrCustomEmoji
    -> SeqDict EmojiOrCustomEmoji (NonemptySet userId)
    -> SeqDict EmojiOrCustomEmoji (NonemptySet userId)
removeReactionEmojiHelper userId emoji reactions =
    SeqDict.update
        emoji
        (\maybeSet ->
            case maybeSet of
                Just nonempty ->
                    NonemptySet.toSeqSet nonempty
                        |> SeqSet.remove userId
                        |> NonemptySet.fromSeqSet

                Nothing ->
                    Nothing
        )
        reactions
