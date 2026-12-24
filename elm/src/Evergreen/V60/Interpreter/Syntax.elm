module Evergreen.V60.Interpreter.Syntax exposing (..)

{-| Makes the code the interpreter runs out of a module's source text: names are looked up and
operators put in order. Nothing is type checked, as the source is that of the running program.
-}

import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V60.Compiler.IR.Source
import Evergreen.V60.Compiler.Parse.Module
import Evergreen.V60.Interpreter.Types
import Hex
import Set exposing (Set)


type alias Module =
    { name : String
    , values : Dict String Evergreen.V60.Compiler.IR.Source.ValueData
    , constructors : Dict String Constructor

    -- What the module's `exposing` names.
    , exposed : Set String

    -- The module each name without a module in front comes from.
    , names : Dict String String

    -- The modules by what they are called here.
    , imports : Dict String String
    }


type Constructor
    = VariantOf Int
    | RecordOf (List String)



-- MODULES
-- CODE
-- LET
-- OPERATORS
