module Evergreen.V59.Replay.Stepper exposing (..)

{-| Steps into the msg the Replay app shows: the interpreter's runs of `update` for it, and of the
calls opened inside that, one in the other.

It is part of the app's Model but never saved (tools/wire saves it as `empty`): `step` makes it
again from the msg and the places opened.

-}

import Dict exposing (Dict)
import Evergreen.V58.SourceCode
import Evergreen.V59.Generated.PackageSources
import Evergreen.V59.Inspect
import Evergreen.V59.Interpreter.Machine
import Evergreen.V59.Interpreter.Program
import Evergreen.V59.Interpreter.Shims
import Evergreen.V59.Interpreter.Types
import Evergreen.V59.MsgHistory
import Evergreen.V59.Replay.Types
import SeqDict


type Stepper
    = Stepper
        { -- The msg it is about, by its number (MsgHistory.Entry)
          msg : Maybe Int
        , program : Evergreen.V59.Interpreter.Program.Program

        -- The innermost call first.
        , levels : List Level
        }


{-| A call that is looked at.
-}
type alias Level =
    { -- How it was opened from the one around it; Nothing for `update`.
      place : Maybe Evergreen.V59.Replay.Types.Place
    , call : Evergreen.V59.Interpreter.Machine.Call
    , machine : Evergreen.V59.Interpreter.Machine.Machine

    -- For `update`, once it is done: how its Model differs from the real one.
    , differences : Maybe (List Evergreen.V59.Inspect.Change)
    }


empty : Stepper
empty =
    Stepper { msg = Nothing, program = Evergreen.V59.Interpreter.Program.program source, levels = [] }


{-| A module's text: this program's own as it is, packages' from elm/src/Generated/PackageSources.elm.
-}
source : String -> Maybe String
source name =
    case Evergreen.V59.Interpreter.Shims.source name of
        Just text ->
            Just text

        Nothing ->
            case SeqDict.get name Evergreen.V58.SourceCode.sourceCode of
                Just text ->
                    Just text

                Nothing ->
                    Evergreen.V59.Generated.PackageSources.source name



-- LOOKING AT IT
