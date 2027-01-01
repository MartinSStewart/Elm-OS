module Evergreen.V59.Replay exposing (..)

{-| The Replay app: the msgs the program got in the last minute or so (MsgHistory.elm), and what
each one changed in the Model.

Picking a msg stops the recording, so that the list holds still and the msg isn't forgotten while
it is looked at. The rest of the OS goes on as usual.

"Step into it" runs `update` again for the msg, in an interpreter (Replay.Stepper), and shows the
code with the values it worked with. A function it called can be stepped into in the same way.

-}

import Dict exposing (Dict)
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Inspect
import Evergreen.V59.Interpreter.Machine
import Evergreen.V59.Interpreter.Types
import Evergreen.V59.MsgHistory exposing (MsgHistory)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.Replay.Stepper
import Evergreen.V59.Replay.Types
import Evergreen.V59.Sprite
import Evergreen.V59.Ui
import Evergreen.V59.UiId exposing (UiId)
import Set exposing (Set)
import Time


{-| What the app remembers, also after a restart (when the msgs are gone).
-}
type alias Model =
    { -- The msg shown, by its number, while nothing is recorded.
      selected : Maybe Int

    -- Whether the list has the frames, mouse moves and the like.
    , showRoutine : Bool

    -- The values shown open, by their paths.
    , expanded : Set (List Int)

    -- Whether the code that ran for the msg is shown, and the calls stepped into.
    , isStepping : Bool
    , places : List Evergreen.V59.Replay.Types.Place

    -- The lines whose values are shown.
    , openLines : Set Int
    , stepper : Evergreen.V59.Replay.Stepper.Stepper
    }


init : Model
init =
    { selected = Nothing
    , showRoutine = False
    , expanded = Set.empty
    , isStepping = False
    , places = []
    , openLines = Set.empty
    , stepper = Evergreen.V59.Replay.Stepper.empty
    }



-- EVENTS (see App.Handlers)
-- VIEW
-- STEPPING
