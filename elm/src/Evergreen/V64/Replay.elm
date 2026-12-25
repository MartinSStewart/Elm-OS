module Evergreen.V64.Replay exposing (..)

{-| The Msgs tab of the Code app: the msgs the program got in the last minute or so (MsgHistory.elm),
and the code that ran for each, with the values it worked with.

Picking a msg stops the recording, so that the list holds still and the msg isn't forgotten while
it is looked at. The rest of the OS goes on as usual. Then `update` runs again for the msg, in an
interpreter (Replay.Stepper), and a function it called can be stepped into in the same way.

The code is always the running program's, and can't be changed here: that is what ran for the msg.

It has its own Model, next to the Code app's, and Main shows this instead of the Code app's own view
while `isShown`.

-}

import Dict exposing (Dict)
import Evergreen.V29.ElmSyntax
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V60.Inspect
import Evergreen.V60.Interpreter.Machine
import Evergreen.V60.Interpreter.Types
import Evergreen.V61.MsgHistory exposing (MsgHistory)
import Evergreen.V64.Code
import Evergreen.V64.CodeEditor
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Replay.Stepper
import Evergreen.V64.Replay.Types
import Evergreen.V64.Sprite
import Evergreen.V64.Ui
import Evergreen.V64.UiId exposing (UiId)
import Set exposing (Set)
import Time


{-| What it remembers, also after a restart (when the msgs are gone).
-}
type alias Model =
    { isShown : Bool

    -- The msg looked at, by its number, while nothing is recorded, and the call of it that is shown
    -- first, with the calls opened in that.
    , selected : Maybe Int
    , start : Evergreen.V64.Replay.Types.Start
    , places : List Evergreen.V64.Replay.Types.Place

    -- The function whose calls are looked for in the msgs, such as "Paint.onClick".
    , wanted : Maybe String

    -- Whether the list has the frames, mouse moves and the like.
    , showRoutine : Bool

    -- Whether the list is there in a window that has no room for it beside the code.
    , showList : Bool

    -- The values shown open, by their paths, and the lines whose values are shown.
    , expanded : Set (List Int)
    , openLines : Set Int
    , stepper : Evergreen.V64.Replay.Stepper.Stepper
    }


init : Model
init =
    { isShown = False
    , selected = Nothing
    , start = Evergreen.V64.Replay.Types.AtRoot Evergreen.V64.Replay.Types.UpdateRoot
    , places = []
    , wanted = Nothing
    , showRoutine = False
    , showList = True
    , expanded = Set.empty
    , openLines = Set.empty
    , stepper = Evergreen.V64.Replay.Stepper.empty
    }



-- EVENTS (see App.Handlers)
-- RUNNING IT AGAIN
-- VIEW
