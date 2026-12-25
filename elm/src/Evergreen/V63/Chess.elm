module Evergreen.V63.Chess exposing (..)

{-| Play chess: against the computer (Chess.Computer), which needs no account or network, or
on lichess.org against other people, with Lichess's Board API
(https://lichess.org/api#tag/Board).

**Logging in.** There is no web browser to sign in with, so the user makes a personal
access token on another device and types it here. It is kept in the Model, as it is.

**Connections.** Single requests (a move, resigning) go through Effect.Http. What Lichess
streams (what happens to the account, what happens in the game, and a seek or challenge,
which lasts as long as its connection) is read from TLS connections of our own
(Chess.Stream). They are only open while the app's window is, and `tick` opens them
again when one is lost: Lichess sends something every few seconds, so a silent one is
lost, such as after the computer was restarted.

Lichess only lets the Board API seek a random opponent for rapid and classical games.
Blitz is for challenging someone by name.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Duration
import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V59.Chess.Board
import Evergreen.V59.Chess.Rules
import Evergreen.V59.Chess.Sounds
import Evergreen.V59.Chess.Stream
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Audio
import Evergreen.V63.Chess.Api
import Evergreen.V63.Chess.Computer
import Evergreen.V63.Chess.GameId
import Evergreen.V63.Chess.History
import Evergreen.V63.Chess.Types
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Email.Imap
import Evergreen.V63.TextInput
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Time


{-| A streamed request.
-}
type alias Connection =
    { id : Evergreen.V63.Effect.TlsId
    , -- Sent once the connection is open.
      request : String
    , response : Evergreen.V59.Chess.Stream.Stream
    , -- When something last came (ms). Nothing until the first tick after opening.
      heardAt : Maybe Int
    }


{-| A seek or a challenge that is waiting for the other player.
-}
type alias Waiting =
    { description : String, connection : Connection }


type alias Game =
    { id : Evergreen.V63.Chess.GameId.GameId
    , connection : Maybe Connection
    , full : Maybe Evergreen.V63.Chess.Api.GameFull
    , state : Maybe Evergreen.V63.Chess.Api.GameState
    , -- When `state` came (ms), for counting the clocks down.
      stateAt : Int
    , position : Evergreen.V59.Chess.Rules.Position
    , -- The moves in `state`.
      plays : List Evergreen.V63.Chess.History.Play
    , -- The square of the piece picked up.
      selected : Maybe Int
    , -- A pawn move waiting for the choice of the new piece.
      promoting : Maybe { from : Int, to : Int }
    , sounds : Evergreen.V59.Chess.Sounds.Model
    , -- A move sent that Lichess hasn't told back yet.
      pending : Maybe String
    , -- Our next move, chosen before it is our turn.
      premove : Maybe Evergreen.V59.Chess.Rules.Move
    , -- Since when the opponent has been gone (ms), and how long after that the win can
      -- be claimed (seconds).
      gone : Maybe { at : Int, claimAfter : Int }
    , confirmResign : Bool
    }


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- "" when logged out.
      token : String
    , tokenTyped : String
    , -- Who the token is for, once Lichess has said.
      account : Maybe Evergreen.V63.Chess.Api.Account
    , loggingIn : Bool
    , challengeName : String
    , timeControl : Int
    , rated : Bool
    , games : List Evergreen.V63.Chess.Api.GameSummary
    , challenges : List Evergreen.V63.Chess.Api.Challenge
    , events : Maybe Connection
    , waiting : Maybe Waiting
    , -- A game we asked for is to be shown when it starts.
      expecting : Bool
    , game : Maybe Game
    , -- The game against the computer, or what the next one will be like. A game on Lichess is
      -- shown over it, and its clock stops while it isn't shown.
      computer : Evergreen.V63.Chess.Computer.Model
    , -- The piece the mouse holds, in the game shown.
      drag : Maybe Evergreen.V59.Chess.Board.Drag
    , -- Going back through the moves of the game shown.
      browsing : Maybe Evergreen.V63.Chess.History.Browsing
    , error : Maybe String
    , connectionCount : Int
    , -- No connection is opened before this (ms).
      retryAt : Int
    }


init : Model
init =
    { token = ""
    , tokenTyped = ""
    , account = Nothing
    , loggingIn = False
    , challengeName = ""
    , timeControl = 2
    , rated = False
    , games = []
    , challenges = []
    , events = Nothing
    , waiting = Nothing
    , expecting = False
    , game = Nothing
    , computer = Evergreen.V63.Chess.Computer.init
    , drag = Nothing
    , browsing = Nothing
    , error = Nothing
    , connectionCount = 0
    , retryAt = 0
    }



-- CONNECTIONS
-- WHAT LICHESS SAYS
-- REQUESTS
-- GOING BACK THROUGH THE MOVES
-- DRAGGING A PIECE
-- EVENTS (see App.Handlers)
-- VIEW
