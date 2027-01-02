module TypeCheck.Saved exposing (Check, Module, Modules, RulesCheck(..), Saved, generated, version)

{-| What the type check keeps of the modules it checked: the Code app saves it with the Model
(TypeCheck.toSave), and `make` puts it in the build (tools/rules, CheckedCode.elm), so the Code
app starts with every module checked.
-}

import Bytes exposing (Bytes)
import Code.Annotate
import Code.Fields
import Dict exposing (Dict)
import Rules.Run
import TypeCheck.Run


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
    , aliases : List Code.Fields.KnownAlias
    , collected : Maybe Rules.Run.Collected
    , problems : List TypeCheck.Run.Problem
    }


{-| The last check of a module shown (TypeCheck.Check), without its fields.
-}
type alias Check =
    { revision : Int
    , problems : List TypeCheck.Run.Problem
    , inferred : Dict String Code.Annotate.Inferred
    , rules : RulesCheck
    }


{-| How far the code rules are with a module that has no other problems: what they collected
from it, to find its errors with, or done, with its text with those fixed that can be. The
errors are then among its problems.
-}
type RulesCheck
    = RulesWaiting Rules.Run.Collected
    | RulesDone (Maybe String)


{-| Bumped when the checker changes what an interface holds or how it is encoded, for
builds of uncommitted code.
-}
version : Int
version =
    6


{-| A stand-in for each module made while building (by tools/wire), which has no text of
its own to check: one with the same interface.
-}
generated : String -> Maybe String
generated module_ =
    if module_ == "BuildInfo" then
        Just
            "module BuildInfo exposing (base, branch, commit, tree)\n\n\ncommit : String\ncommit =\n    \"\"\n\n\nbranch : String\nbranch =\n    \"\"\n\n\ntree : String\ntree =\n    \"\"\n\n\nbase : List ( String, Maybe String )\nbase =\n    []\n"

    else if module_ == "SourceCode" then
        Just
            "module SourceCode exposing (sourceCode)\n\nimport SeqDict exposing (SeqDict)\n\n\nsourceCode : SeqDict String String\nsourceCode =\n    SeqDict.empty\n"

    else
        Nothing
