module Evergreen.V57.Lichess exposing (..)

{-| Play chess: against the computer (Lichess.Computer), which needs no account or network, or
on lichess.org against other people, with Lichess's Board API
(https://lichess.org/api#tag/Board).

**Logging in.** There is no web browser to sign in with, so the user makes a personal
access token on another device and types it here. It is kept in the Model, as it is.

**Connections.** Single requests (a move, resigning) go through Effect.Http. What Lichess
streams (what happens to the account, what happens in the game, and a seek or challenge,
which lasts as long as its connection) is read from TLS connections of our own
(Lichess.Stream). They are only open while the app's window is, and `tick` opens them
again when one is lost: Lichess sends something every few seconds, so a silent one is
lost, such as after the computer was restarted.

Lichess only lets the Board API seek a random opponent for rapid and classical games.
Blitz is for challenging someone by name.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Duration
import Evergreen.V29.Email.Imap
import Evergreen.V54.Units
import Evergreen.V56.Audio
import Evergreen.V56.Effect
import Evergreen.V56.Lichess.Api
import Evergreen.V56.Lichess.Chess
import Evergreen.V56.Lichess.Sounds
import Evergreen.V56.Lichess.Stream
import Evergreen.V57.Color
import Evergreen.V57.Coord exposing (Coord)
import Evergreen.V57.Layout
import Evergreen.V57.Lichess.Board
import Evergreen.V57.Lichess.Computer
import Evergreen.V57.Lichess.History
import Evergreen.V57.Lichess.Types
import Evergreen.V57.TextInput
import Evergreen.V57.Ui
import Evergreen.V57.UiId exposing (UiId)
import Time


{-| A streamed request.
-}
type alias Connection =
    { id : String
    , -- Sent once the connection is open.
      request : String
    , response : Evergreen.V56.Lichess.Stream.Stream
    , -- When something last came (ms). Nothing until the first tick after opening.
      heardAt : Maybe Int
    }


{-| A seek or a challenge that is waiting for the other player.
-}
type alias Waiting =
    { description : String, connection : Connection }


type alias Game =
    { id : String
    , connection : Maybe Connection
    , full : Maybe Evergreen.V56.Lichess.Api.GameFull
    , state : Maybe Evergreen.V56.Lichess.Api.GameState
    , -- When `state` came (ms), for counting the clocks down.
      stateAt : Int
    , position : Evergreen.V56.Lichess.Chess.Position
    , -- The moves in `state`.
      plays : List Evergreen.V57.Lichess.History.Play
    , -- The square of the piece picked up.
      selected : Maybe Int
    , -- A pawn move waiting for the choice of the new piece.
      promoting : Maybe { from : Int, to : Int }
    , -- A move sent that Lichess hasn't told back yet.
      pending : Maybe String
    , -- Our next move, chosen before it is our turn.
      premove : Maybe Evergreen.V56.Lichess.Chess.Move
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
      account : Maybe Evergreen.V56.Lichess.Api.Account
    , loggingIn : Bool
    , challengeName : String
    , timeControl : Int
    , rated : Bool
    , games : List Evergreen.V56.Lichess.Api.GameSummary
    , challenges : List Evergreen.V56.Lichess.Api.Challenge
    , events : Maybe Connection
    , waiting : Maybe Waiting
    , -- A game we asked for is to be shown when it starts.
      expecting : Bool
    , game : Maybe Game
    , -- The game against the computer, or what the next one will be like. A game on Lichess is
      -- shown over it, and its clock stops while it isn't shown.
      computer : Evergreen.V57.Lichess.Computer.Model
    , sounds : Evergreen.V56.Lichess.Sounds.Model
    , -- The piece the mouse holds, in the game shown.
      drag : Maybe Evergreen.V57.Lichess.Board.Drag
    , -- Going back through the moves of the game shown.
      browsing : Maybe Evergreen.V57.Lichess.History.Browsing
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
    , computer = Evergreen.V57.Lichess.Computer.init
    , sounds = Evergreen.V56.Lichess.Sounds.init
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
