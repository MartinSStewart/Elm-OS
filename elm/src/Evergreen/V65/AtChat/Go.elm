module Evergreen.V65.AtChat.Go exposing (..)

import Array exposing (Array)
import Dict exposing (Dict)
import Duration exposing (Duration)
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V65.AtChat.Id as Id exposing (Id, UserId)
import Evergreen.V65.AtChat.User as User exposing (FrontendUser)
import Quantity
import Set exposing (Set)


type Stone
    = Black
    | White


{-| OpaqueVariants
-}
type Phase
    = Playing { previousPlayerPassed : Bool }
    | Marking
    | Confirming
    | Scored { blackScore : Float, whiteScore : Float }


type alias Snapshot =
    { board : Dict ( Int, Int ) Stone
    , currentPlayer : Stone
    , blackCaptures : Int
    , whiteCaptures : Int
    }


type alias TimeControl =
    { mainTime : Duration
    , increment : Duration
    }


type alias Shared =
    { board : Dict ( Int, Int ) Stone
    , lastMove : Maybe ( Int, Int )
    , blackCaptures : Int
    , whiteCaptures : Int
    , territoryMarks : Dict ( Int, Int ) Stone
    , currentPlayer : Stone
    , phase : Phase
    , lastAction : Maybe Time.Posix
    , timeLeft : Maybe { white : Duration, black : Duration }
    , history : List Snapshot
    , joinedUserId : Maybe (Id UserId)

    -- How many turn-consuming actions (stone placements and passes) have happened. The clocks
    -- only start counting down once both players have moved, i.e. turnCount reaches 2.
    , turnCount : Int
    }


{-| OpaqueVariants
-}
type BoardSize
    = BoardSize Int


type alias ValidatedSetup =
    { width : BoardSize
    , height : BoardSize
    , handicap : Int
    , komiHalfPoints : KomiHalfPoints
    , timeControl : Maybe TimeControl
    , createdBy : Id UserId
    , gameCreatorPlayingAs : Stone
    }


type KomiHalfPoints
    = KomiHalfPoints Int


type Action
    = PlaceStone Int Int
    | PassTurn
    | MarkTerritory Int Int
    | FinishedMarking
    | AcceptTerritory
    | RejectTerritory
    | Joined (Id UserId)


type alias ActionWithTime =
    { time : Time.Posix, change : Action }


type LocalChange
    = StartMatch Time.Posix ValidatedSetup
    | Action ActionWithTime
