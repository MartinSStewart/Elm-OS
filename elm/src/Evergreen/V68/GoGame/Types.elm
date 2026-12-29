module Evergreen.V68.GoGame.Types exposing (..)

{-| The ids of the Go app's elements and jobs: here rather than in GoGame.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Evergreen.V68.GoGame.Bot
import Evergreen.V68.GoGame.Rules


{-| Which of the app's worker jobs an answer is for.
-}
type JobId
    = JobId Int


type UiId
    = -- The whole window: it gets the focus when a click in it gives it to nothing else.
      AppFrame
    | Intersection Evergreen.V68.GoGame.Rules.Point
    | ChooseLevel Evergreen.V68.GoGame.Bot.Level
    | ChooseSide (Maybe Evergreen.V68.GoGame.Rules.Side)
    | ChooseRules Evergreen.V68.GoGame.Rules.Ruleset
    | ChooseHandicap Int
    | StartGame
    | PassTurn
    | TakeBack
    | Hint
    | Estimate
    | Resign
    | CancelResign
    | PlayOn
    | NewGame
    | Earlier
    | Later
    | Present
