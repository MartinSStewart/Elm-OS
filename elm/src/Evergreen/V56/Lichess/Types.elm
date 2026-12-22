module Evergreen.V56.Lichess.Types exposing (..)

{-| The ids of the Lichess app's elements: here rather than in Lichess.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Evergreen.V56.Lichess.Bot
import Evergreen.V56.Lichess.Chess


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
    | Promote Evergreen.V56.Lichess.Chess.PieceKind
    | CancelPromotion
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
    | ChooseLevel Evergreen.V56.Lichess.Bot.Level
      -- Nothing is either, at random.
    | ChooseSide (Maybe Evergreen.V56.Lichess.Chess.Side)
    | MinutesBox
    | IncrementBox
    | ToggleWraps
    | StartGame
    | ResignGame
    | CancelResignGame
    | TakeBack
    | NewGame
    | LeaveGame
