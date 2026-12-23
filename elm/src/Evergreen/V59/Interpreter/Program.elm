module Evergreen.V59.Interpreter.Program exposing (..)

{-| The program the interpreter runs: the text of its modules, and what has been made of them so far.
A module is only parsed once something in it is used.
-}

import Dict exposing (Dict)
import Evergreen.V59.Inspect
import Evergreen.V59.Interpreter.Syntax
import Evergreen.V59.Interpreter.Types


type alias Program =
    { -- The text of a module by its name.
      source : String -> Maybe String
    , modules : Dict String Evergreen.V59.Interpreter.Syntax.Module

    -- Top-level values and functions by module and name, such as "Paint.onClick".
    , globals : Dict String Evergreen.V59.Interpreter.Types.Value
    }


program : (String -> Maybe String) -> Program
program source =
    { source = source, modules = Dict.empty, globals = Dict.empty }
