module Evergreen.V60.Replay exposing (..)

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
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V60.Inspect
import Evergreen.V60.Interpreter.Machine
import Evergreen.V60.Interpreter.Types
import Evergreen.V60.MsgHistory exposing (MsgHistory)
import Evergreen.V60.Replay.Stepper
import Evergreen.V60.Replay.Types
import Evergreen.V60.Ui
import Evergreen.V60.UiId exposing (UiId)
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

    -- What is stepped into, if the code is shown, and the calls opened in it.
    , stepping : Maybe Evergreen.V60.Replay.Types.Root
    , places : List Evergreen.V60.Replay.Types.Place

    -- The lines whose values are shown.
    , openLines : Set Int

    -- The function whose calls are looked for, as typed.
    , wanted : String
    , stepper : Evergreen.V60.Replay.Stepper.Stepper
    }



-- EVENTS (see App.Handlers)
-- VIEW
-- STEPPING
