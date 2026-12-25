module Evergreen.V64.Chess.Types exposing (..)

{-| The ids of the Chess app's elements: here rather than in Chess.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Evergreen.V59.Chess.Bot
import Evergreen.V59.Chess.Rules
import Evergreen.V63.Chess.GameId


type UiId
    = AppFrame
    | TokenBox
    | LogIn
    | LogOut
    | ChooseTime Int
    | ToggleRated
    | FindOpponent
    | ChallengeBox
    | SendChallenge
    | CancelWaiting
    | AcceptChallenge Evergreen.V63.Chess.GameId.GameId
    | DeclineChallenge Evergreen.V63.Chess.GameId.GameId
    | OpenGame Evergreen.V63.Chess.GameId.GameId
      -- A square of the board, 0 (a1) to 63 (h8).
    | Square Int
      -- The same square in the copy of the board on the left (-1) or right (1), where the sides
      -- wrap round.
    | SquareCopy Int Int
    | Promote Evergreen.V59.Chess.Rules.PieceKind
    | CancelPromotion
      -- Shows the board as it was after this many moves (Chess.History).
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


{-| The parts of the game against the computer (Chess.Computer) that the games on Lichess
don't have.
-}
type ComputerId
    = SetUp
    | ChooseLevel Evergreen.V59.Chess.Bot.Level
      -- Nothing is either, at random.
    | ChooseSide (Maybe Evergreen.V59.Chess.Rules.Side)
    | MinutesBox
    | IncrementBox
    | ToggleWraps
    | StartGame
    | ResignGame
    | CancelResignGame
    | TakeBack
    | NewGame
    | LeaveGame
