module Evergreen.V64.AtChat.WordSpellingGame exposing (..)

import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Emoji as Emoji exposing (EmojiOrCustomEmoji)
import Evergreen.V59.AtChat.Go as Go exposing (TimeControl)
import Evergreen.V59.AtChat.Id as Id exposing (Id, UserId)
import Evergreen.V59.AtChat.IdArray as IdArray exposing (IdArray)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.NonemptyDict exposing (NonemptyDict)
import Evergreen.V59.NonemptySet exposing (NonemptySet)
import Evergreen.V59.OneOrGreater exposing (OneOrGreater)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.UserSession as UserSession exposing (ToBeFilledInByBackend(..))
import SeqDict exposing (SeqDict)
import Set exposing (Set)


type Language
    = English
    | Swedish


{-| Something in a match that can be reacted to or replied to: a row in the Moves log, named by
the move number shown next to it.
-}
type ReactionTarget
    = MoveReaction Int


type alias Reactions =
    SeqDict EmojiOrCustomEmoji (NonemptySet (Id UserId))


type alias ValidatedSetup =
    { timeControls : TimeControl
    , traySize : OneOrGreater
    , fullTrayBonus : Int
    , createdBy : Id UserId
    , seed : Int
    , letters : NonemptyDict LetterOrWildcard { count : OneOrGreater, value : Int }
    , language : Language
    , placeWordAttempts : OneOrGreater
    }


type Letter
    = LetterChar Char


type LocalChange
    = StartMatch Time.Posix ValidatedSetup
    | Action ActionWithTime


type Action
    = PlaceWord PlacedWord (ToBeFilledInByBackend IsValid)
    | ReplaceTrayOrPass
    | JoinGame
    | Premove PlacedWord (ToBeFilledInByBackend IsValid)
    | CancelPremove
    | AddedReaction ReactionTarget EmojiOrCustomEmoji
    | RemovedReaction ReactionTarget EmojiOrCustomEmoji


type IsValid
    = IsValid (Set String)
    | IsNotValid


type alias PlacedWord =
    { start : ( Int, Int )
    , isVertical : Bool
    , letters : Nonempty LetterOrWildcard
    }


type alias ActionWithTime =
    { userId : Id UserId, time : Time.Posix, change : Action }


type alias Shared =
    { board : SeqDict ( Int, Int ) LetterOrWildcard
    , players : Nonempty Player
    , turnCount : Int
    , passingStartedAt : Maybe Int
    , lastPlacement : Maybe AnimatedPlacement
    , attemptsLeft : OneOrGreater
    , reactions : SeqDict ReactionTarget Reactions
    }


{-| The most recent placement, kept so the freshly placed tiles can be animated sliding onto the
board. This is derived from the action list (the start time comes from the `ActionWithTime`), so
the animated tiles themselves aren't tracked in the model; their on-screen positions are computed
purely from the current time (see `animatedTilePlacement`).
-}
type alias AnimatedPlacement =
    { startTime : Time.Posix
    , cells : List ( ( Int, Int ), LetterOrWildcard )
    , isValid : ToBeFilledInByBackend IsValid
    }


type alias Player =
    { userId : Id UserId
    , tray : IdArray LetterId LetterOrWildcard
    , score : Int
    , premove : Maybe ( PlacedWord, PlacementResult, IsValid )
    }


type LetterId
    = LetterId Never


type LetterOrWildcard
    = Letter Letter
    | Wildcard


type alias PlacementResult =
    { words : List { letters : List LetterOrWildcard, placedCount : Int }
    , score : Int
    , placedCells : List ( ( Int, Int ), LetterOrWildcard )
    }
