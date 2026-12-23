module AtChat.SheepGame exposing
    ( Action(..)
    , ActionWithTime
    , LocalChange(..)
    , Phase(..)
    , ReactionTarget(..)
    , Reactions
    , Shared
    , ValidatedInput
    , ValidatedSetup
    )

import AtChat.Effect.Time as Time
import AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji)
import AtChat.FileStatus as FileStatus exposing (FileData, FileId)
import AtChat.Id as Id exposing (ChannelId, Id, QuestionId, UserId)
import AtChat.IdArray as IdArray exposing (IdArray)
import AtChat.List.Nonempty exposing (Nonempty)
import AtChat.NonemptySet as NonemptySet exposing (NonemptySet)
import AtChat.RichText as RichText exposing (RichText)
import SeqDict exposing (SeqDict)


type alias ValidatedSetup =
    { questions : Nonempty ValidatedInput
    , createdBy : Id UserId
    }


{-| Which stage the match has reached. The host drives every transition.
-}
type Phase
    = Answering
    | Grouping
    | Revealing


{-| Answers people wrote, and how the host decided to group them.

`groups` gives each answer a label, and answers sharing a label for a question count as
the same answer when scoring. It's filled in automatically when the host locks the
answers and then corrected by hand, because "a dog" and "dogs" should score together but
no amount of string comparison is going to work that out.

-}
type alias Shared =
    { phase : Phase
    , answers : SeqDict (Id UserId) (IdArray QuestionId (Maybe ValidatedInput))
    , groups : SeqDict ( Id UserId, Id QuestionId ) String
    , notes : SeqDict (Id QuestionId) (Maybe ValidatedInput)
    , questionsRevealed : Int
    }


type alias ValidatedInput =
    { text : Nonempty (RichText (Id UserId) (Id ChannelId))
    , attachedFiles : SeqDict (Id FileId) FileData
    , reactions : Reactions
    }


type alias Reactions =
    SeqDict EmojiOrCustomEmoji (NonemptySet (Id UserId))


{-| Something on the results screen that can be reacted to: what one player answered to one
question, or what the host wrote about that question.
-}
type ReactionTarget
    = AnswerReaction (Id UserId) (Id QuestionId)
    | NotesReaction (Id QuestionId)


type Action
    = SubmittedAnswer (Id QuestionId) (Maybe ValidatedInput)
    | LockedAnswers
    | UnlockedAnswers
    | ChangedGroup (Id UserId) (Id QuestionId) String
    | ChangedNotes (Id QuestionId) (Maybe ValidatedInput)
    | FinishedGrouping
    | ChangedQuestionsRevealed (Id QuestionId)
    | AddedReaction ReactionTarget EmojiOrCustomEmoji
    | RemovedReaction ReactionTarget EmojiOrCustomEmoji


type alias ActionWithTime =
    { userId : Id UserId, time : Time.Posix, change : Action }


type LocalChange
    = StartMatch Time.Posix ValidatedSetup
    | Action ActionWithTime
