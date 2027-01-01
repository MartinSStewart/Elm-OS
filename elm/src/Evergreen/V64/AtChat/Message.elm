module Evergreen.V64.AtChat.Message exposing (..)

import Array exposing (Array)
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji)
import Evergreen.V59.AtChat.Encryption as Encryption exposing (EncryptedData)
import Evergreen.V59.AtChat.Id as Id exposing (ChannelId, ChannelMessageId, Id, QuestionId, ThreadMessageId, ThreadRoute(..), ThreadRouteWithMaybeMessage(..), UserId)
import Evergreen.V59.AtChat.Url as Url exposing (Url)
import Evergreen.V59.Nonempty exposing (Nonempty)
import Evergreen.V59.NonemptySet exposing (NonemptySet)
import Evergreen.V64.AtChat.Drawing as Drawing exposing (Drawing)
import Evergreen.V64.AtChat.Embed as Embed exposing (Embed(..), EmbedData, EmbedImageFormat(..))
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (Attachment, FileHash, FileId)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.RichText as RichText exposing (RichText)
import Quantity exposing (Quantity)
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


type ChangeAttachments
    = ChangeAttachments (SeqDict (Id FileId) Attachment)
    | DoNotChangeAttachments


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


type alias MessageContent userId channelId =
    { content : Nonempty (RichText userId channelId)
    , embeds : Array Embed
    , attachedFiles : SeqDict (Id FileId) Attachment
    }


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
