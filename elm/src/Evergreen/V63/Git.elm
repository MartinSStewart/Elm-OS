module Evergreen.V63.Git exposing (..)

{-| The Git app: Elm OS's commits drawn as a graph, like a git GUI does, to see which
version this computer runs and whether newer ones are waiting.

The computer has no git history, only the commit its build was made from
(BuildInfo.commit). The commits come from GitHub's API (the repository is public, so no
token), for each branch that matters: `main`, `deployed` (the newest build CI has tested
and published, which computers follow, see host/init/src/update.rs), `dev` and
`claude/shared` (where Claude's work waits to be merged), and the branch the Code app
pushed its edits to, if any. The edits it has saved but not pushed
are drawn as a commit on top, "Uncommitted changes".

Git.Graph lays the commits out in lanes.

-}

import Date
import Duration
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V60.Code.Module
import Evergreen.V63.Code.StashId
import Evergreen.V63.Code.Types
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Git.CommitHash
import Evergreen.V63.Git.Types
import Evergreen.V63.Sprite
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Json.Decode
import Json.Encode
import Quantity
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time



-- GOING TO A COMMIT
-- WHAT THE COMMITS SAY
-- VIEW


{-| The commits at the top of the list: uncommitted changes, as a commit nothing is on
top of.
-}
uncommittedSha : Evergreen.V63.Git.CommitHash.CommitHash
uncommittedSha =
    Evergreen.V63.Git.CommitHash.fromString "uncommitted"



-- WHAT A COMMIT CHANGED
