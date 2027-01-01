module Evergreen.V73.Replay.Stepper exposing (..)

{-| Steps into the msg the Code app shows (Replay.elm): the interpreter's runs of `update` for it, and
of the calls opened inside that, one in the other. And finds the calls of a function in all the msgs.

It is part of the Model but never saved (tools/wire saves it as `empty`): `step` makes it
again from the msg and the places opened.

-}

import Dict exposing (Dict)
import Evergreen.V58.SourceCode
import Evergreen.V59.Generated.PackageSources
import Evergreen.V66.ElmSyntax
import Evergreen.V68.Inspect
import Evergreen.V68.Interpreter.Machine
import Evergreen.V68.Interpreter.Program
import Evergreen.V68.Interpreter.Types
import Evergreen.V68.MsgHistory
import Evergreen.V70.Replay.Types
import Evergreen.V72.Interpreter.Shims
import Evergreen.V72.Replay.Stepper exposing (About, FoundCall, Job, Level, Line, Piece, Search, SearchFor, Spots, Stepper(..), Stepping, nothingAbout)
import Evergreen.V73.Interpreter.Shims
import SeqDict
import Set


empty : Stepper
empty =
    Stepper
        { shown = Nothing
        , about = nothingAbout
        , program = Evergreen.V68.Interpreter.Program.program source
        , levels = []
        , search = Nothing
        }


{-| A module's text: this program's own as it is, packages' from elm/src/Generated/PackageSources.elm.
-}
source : String -> Maybe String
source name =
    case Evergreen.V73.Interpreter.Shims.source name of
        Just text ->
            Just text

        Nothing ->
            case SeqDict.get name Evergreen.V58.SourceCode.sourceCode of
                Just text ->
                    Just text

                Nothing ->
                    Evergreen.V59.Generated.PackageSources.source name



-- LOOKING AT IT
