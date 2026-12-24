module Evergreen.V62.TypeCheck.Saved exposing (..)

{-| What the type check keeps of the modules it checked: the Code app saves it with the Model
(TypeCheck.toSave), and `make` puts it in the build (tools/rules, CheckedCode.elm), so the Code
app starts with every module checked.
-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V34.Code.Annotate
import Evergreen.V60.Code.Fields
import Evergreen.V62.Rules.Run
import Evergreen.V62.TypeCheck.Run


{-| What the Code app saves. It only holds for the build it was saved by: `commit` is that build's.
-}
type alias Saved =
    { commit : String
    , modules : Modules
    , results : Dict String Check
    }


{-| The modules by name, each with a `stamp` higher than those it imports, and the highest of
those given out.
-}
type alias Modules =
    { version : Int, stamps : Int, modules : Dict String Module }


{-| The `hash` (TypeCheck.Run.textHash) and length of the text that was checked, the modules it
imports, and what was found: as in TypeCheck.Run.Checked.
-}
type alias Module =
    { hash : Int
    , length : Int
    , imports : List String
    , stamp : Int
    , interface : Bytes
    , aliases : List Evergreen.V60.Code.Fields.KnownAlias
    , collected : Maybe Evergreen.V62.Rules.Run.Collected
    , problems : List Evergreen.V62.TypeCheck.Run.Problem
    }


{-| The last check of a module shown (TypeCheck.Check), without its fields.
-}
type alias Check =
    { revision : Int
    , problems : List Evergreen.V62.TypeCheck.Run.Problem
    , inferred : Dict String Evergreen.V34.Code.Annotate.Inferred
    , rules : RulesCheck
    }


{-| How far the code rules are with a module that has no other problems: what they collected
from it, to find its errors with, or done, with its text with those fixed that can be. The
errors are then among its problems.
-}
type RulesCheck
    = RulesWaiting Evergreen.V62.Rules.Run.Collected
    | RulesDone (Maybe String)
