module Evergreen.V68.Interpreter.Program exposing (..)

{-| The program the interpreter runs: the text of its modules, and what has been made of them so far.
A module is only parsed once something in it is used.
-}

import Dict exposing (Dict)
import Evergreen.V60.Interpreter.Syntax
import Evergreen.V68.Inspect
import Evergreen.V68.Interpreter.Types


type alias Program =
    { -- The text of a module by its name.
      source : String -> Maybe String
    , modules : Dict String Evergreen.V60.Interpreter.Syntax.Module

    -- Top-level values and functions by module and name, such as "Paint.onClick".
    , globals : Dict String Evergreen.V68.Interpreter.Types.Value

    -- The functions it calls in the running program, rather than going through their code.
    , calls : Evergreen.V68.Inspect.Calls
    }


program : (String -> Maybe String) -> Program
program source =
    { source = source, modules = Dict.empty, globals = Dict.empty, calls = Evergreen.V68.Inspect.noCalls }
