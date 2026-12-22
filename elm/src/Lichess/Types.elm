module Lichess.Types exposing (ComputerId(..), UiId(..))

{-| The ids of the Lichess app's elements: here rather than in Lichess.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Lichess.Bot
import Lichess.Chess


type UiId
    = Panel
    | TokenBox
    | LogIn
    | LogOut
    | ChooseTime Int
    | ToggleRated
    | FindOpponent
    | ChallengeBox
    | SendChallenge
    | CancelWaiting
    | AcceptChallenge String
    | DeclineChallenge String
    | OpenGame String
      -- A square of the board, 0 (a1) to 63 (h8).
    | Square Int
      -- The same square in the copy of the board on the left (-1) or right (1), where the sides
      -- wrap round.
    | SquareCopy Int Int
    | Promote Lichess.Chess.PieceKind
    | CancelPromotion
      -- Shows the board as it was after this many moves (Lichess.History).
    | ShowMove Int
      -- The list of moves.
    | MovesViewport
    | Resign
    | CancelResign
    | Abort
    | OfferDraw
    | DeclineDraw
    | AcceptTakeback
    | DeclineTakeback
    | ClaimWin
    | BackToLobby
    | Computer ComputerId


{-| The parts of the game against the computer (Lichess.Computer) that the games on Lichess
don't have.
-}
type ComputerId
    = SetUp
    | ChooseLevel Lichess.Bot.Level
      -- Nothing is either, at random.
    | ChooseSide (Maybe Lichess.Chess.Side)
    | MinutesBox
    | IncrementBox
    | ToggleWraps
    | StartGame
    | ResignGame
    | CancelResignGame
    | TakeBack
    | NewGame
    | LeaveGame
