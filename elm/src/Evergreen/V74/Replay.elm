module Evergreen.V74.Replay exposing (..)

{-| The Msgs tab of the Code app: the msgs the program got in the last minute or so (MsgHistory.elm),
and the code that ran for each, with the values it worked with.

Picking a msg stops the recording, so that the list holds still and the msg isn't forgotten while
it is looked at. The rest of the OS goes on as usual. Then `update` runs again for the msg, in an
interpreter (Replay.Stepper), and a function it called can be stepped into in the same way.

The code is always the running program's, and can't be changed here: that is what ran for the msg.

Its other side is the log of months (AuditLog.elm): only a line of text for each msg and effect.

It has its own Model, next to the Code app's, and Main shows this instead of the Code app's own view
while `isShown`.

-}

import Date exposing (Date)
import Dict
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.CodeEditor
import Evergreen.V66.ElmSyntax
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V68.Inspect
import Evergreen.V68.Interpreter.Machine
import Evergreen.V68.Interpreter.Types
import Evergreen.V68.MsgHistory exposing (MsgHistory)
import Evergreen.V70.AuditLog exposing (AuditLog)
import Evergreen.V70.Replay.Types
import Evergreen.V71.Ui
import Evergreen.V73.Code
import Evergreen.V74.Replay.Stepper
import Evergreen.V74.UiId exposing (UiId)
import Set exposing (Set)
import Time


{-| What it remembers, also after a restart (when the msgs are gone).
-}
type alias Model =
    { isShown : Bool

    -- The msg looked at, by its number, while nothing is recorded, and the call of it that is shown
    -- first, with the calls opened in that.
    , selected : Maybe Int
    , start : Evergreen.V70.Replay.Types.Start
    , places : List Evergreen.V70.Replay.Types.Place

    -- The function whose calls are looked for in the msgs, such as "Paint.onClick".
    , wanted : Maybe String

    -- Whether the list has the frames, mouse moves and the like.
    , showRoutine : Bool

    -- Whether the list is there in a window that has no room for it beside the code.
    , showList : Bool

    -- The part of the code that was clicked, whose value is shown, and the one under the mouse.
    , picked : Maybe Evergreen.V70.Replay.Types.Spot
    , hovered : Maybe Evergreen.V70.Replay.Types.Spot

    -- The values shown open, by their paths.
    , expanded : Set (List Int)
    , stepper : Evergreen.V74.Replay.Stepper.Stepper

    -- The page of the log that is shown, instead of the msgs of the last minutes.
    , log : Maybe LogPage
    }


type alias LogPage =
    { reader : Evergreen.V70.AuditLog.Reader

    -- Where the newer pages start, the one after this first.
    , newer : List (Maybe Evergreen.V70.AuditLog.EntryId)
    , start : Maybe Evergreen.V70.AuditLog.EntryId
    }


init : Model
init =
    { isShown = False
    , selected = Nothing
    , start = Evergreen.V70.Replay.Types.AtRoot Evergreen.V70.Replay.Types.UpdateRoot
    , places = []
    , wanted = Nothing
    , showRoutine = False
    , showList = True
    , picked = Nothing
    , hovered = Nothing
    , expanded = Set.empty
    , stepper = Evergreen.V74.Replay.Stepper.empty
    , log = Nothing
    }



-- EVENTS (see App.Handlers)
-- RUNNING IT AGAIN
-- VIEW
