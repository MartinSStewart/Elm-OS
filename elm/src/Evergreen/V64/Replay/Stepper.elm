module Evergreen.V64.Replay.Stepper exposing (..)

{-| Steps into the msg the Code app shows (Replay.elm): the interpreter's runs of `update` for it, and
of the calls opened inside that, one in the other. And finds the calls of a function in all the msgs.

It is part of the Model but never saved (tools/wire saves it as `empty`): `step` makes it
again from the msg and the places opened.

-}

import Dict exposing (Dict)
import Evergreen.V58.SourceCode
import Evergreen.V59.Generated.PackageSources
import Evergreen.V60.Inspect
import Evergreen.V60.Interpreter.Machine
import Evergreen.V60.Interpreter.Program
import Evergreen.V60.Interpreter.Types
import Evergreen.V61.MsgHistory
import Evergreen.V63.Interpreter.Shims
import Evergreen.V64.Interpreter.Shims
import Evergreen.V64.Replay.Types
import SeqDict


type Stepper
    = Stepper Stepping


type alias Stepping =
    { -- The msg it is about, by its number (MsgHistory.Entry), and what of it.
      shown : Maybe ( Int, Evergreen.V64.Replay.Types.Start )
    , program : Evergreen.V60.Interpreter.Program.Program

    -- The innermost call first.
    , levels : List Level
    , search : Maybe Search
    }


{-| What to look for: the calls of the function with this name, such as "Paint.onClick", in all that
the msgs up to `newest` ran, or only in those that aren't routine.
-}
type alias SearchFor =
    { function : String, withRoutine : Bool, newest : Int }


{-| Something the program ran, to look for calls in.
-}
type alias Job =
    { entry : Evergreen.V61.MsgHistory.Entry, root : Evergreen.V64.Replay.Types.Root }


type alias Search =
    { for : SearchFor
    , jobCount : Int
    , jobsLeft : List Job

    -- The job that is run now.
    , running : Maybe { job : Job, machine : Evergreen.V60.Interpreter.Machine.Machine }

    -- From the jobs that are done, in the order they were found.
    , found : List FoundCall

    -- Why some jobs couldn't be run to the end, or none at all.
    , problem : Maybe String
    }


type alias FoundCall =
    { job : Job, call : Evergreen.V60.Interpreter.Machine.Call, result : Maybe Evergreen.V60.Interpreter.Types.Value }


{-| A call that is looked at.
-}
type alias Level =
    { -- How it was opened from the one around it; Nothing for the first.
      place : Maybe Evergreen.V64.Replay.Types.Place
    , call : Evergreen.V60.Interpreter.Machine.Call
    , machine : Evergreen.V60.Interpreter.Machine.Machine

    -- For `update`, once it is done: how its Model differs from the real one.
    , differences : Maybe (List Evergreen.V60.Inspect.Change)
    }


empty : Stepper
empty =
    Stepper
        { shown = Nothing, program = Evergreen.V60.Interpreter.Program.program source, levels = [], search = Nothing }


{-| A module's text: this program's own as it is, packages' from elm/src/Generated/PackageSources.elm.
-}
source : String -> Maybe String
source name =
    case Evergreen.V64.Interpreter.Shims.source name of
        Just text ->
            Just text

        Nothing ->
            case SeqDict.get name Evergreen.V58.SourceCode.sourceCode of
                Just text ->
                    Just text

                Nothing ->
                    Evergreen.V59.Generated.PackageSources.source name



-- LOOKING AT IT
