module Lichess.Types exposing (UiId(..))

{-| The ids of the Lichess app's elements: here rather than in Lichess.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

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
    | Promote Lichess.Chess.PieceKind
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
