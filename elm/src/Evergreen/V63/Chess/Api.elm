module Evergreen.V63.Chess.Api exposing (..)

{-| What Lichess's API answers with (https://lichess.org/api): the parts of its JSON this
app reads.
-}

import Evergreen.V63.Chess.GameId
import Evergreen.V63.Chess.UserId
import Json.Decode


type alias Account =
    { id : Evergreen.V63.Chess.UserId.UserId, username : String }


{-| A game being played, as the event stream lists it.
-}
type alias GameSummary =
    { id : Evergreen.V63.Chess.GameId.GameId
    , opponent : String
    , isMyTurn : Bool
    , -- "bullet", "blitz", "rapid", "classical" or "correspondence".
      speed : String
    }


type alias Challenge =
    { id : Evergreen.V63.Chess.GameId.GameId
    , challengerId : Evergreen.V63.Chess.UserId.UserId
    , challenger : String
    , rating : Maybe Int
    , -- "10+0", "3 days" or "unlimited"
      time : String
    , rated : Bool
    , variant : String
    , -- Whether the API allows playing it.
      board : Bool
    }


type alias Player =
    { id : Evergreen.V63.Chess.UserId.UserId, name : String, rating : Maybe Int }


type alias GameFull =
    { id : Evergreen.V63.Chess.GameId.GameId
    , white : Player
    , black : Player
    , variant : String
    , initialFen : String
    , state : GameState
    }


type alias GameState =
    { -- UCI moves from the start, a space between each.
      moves : String
    , -- Milliseconds left on each clock, when this was sent.
      wtime : Int
    , btime : Int
    , status : String
    , winner : Maybe String
    , wdraw : Bool
    , bdraw : Bool
    , wtakeback : Bool
    , btakeback : Bool
    }
