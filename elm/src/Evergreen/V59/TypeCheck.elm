module Evergreen.V59.TypeCheck exposing (..)

{-| The Code app's type check of the module it shows, with Elm OS's copy of eco's
checker (Compiler.Checker, see tools/typecheck/README.md).

A module is checked against the interfaces of the modules it imports, so those are
checked first, and kept in a `TypeCheckCache`: Elm OS's own from their text (as saved in
the Code app, or as built); the packages' come from Generated/PackageInterfaces.elm. A
module is checked again only when its text changed or a module it imports was checked
again.

The checks themselves run in worker processes (TypeCheck.Run, Workers.elm), several at
once, so they don't hold up frames: `frame` and `searchFrame` give the jobs to start
(Async.run), and `answer` takes in what each one found. A module is sent once every module
it imports has its interface; a check whose imports were checked again meanwhile is
thrown away, and sent again.

The cache itself isn't saved with the Model (tools/wire saves it as empty), so the jobs
are started from Main's `draw` (`frame`), which isn't run again when the Model is restored
from the log, and not in `update`: a restart starts them again by itself. The answers come
in `update`, and are taken only for jobs this cache is waiting for. What it found is saved instead, as Bytes in the Model
(`toSave`, `restore`): each module's interface in the checker's own encoding (as in
Generated/PackageInterfaces.elm) with a hash of the text it was checked from, so a
restart or a switch to another build doesn't check everything again, and a change to
the checker doesn't change the Model's types. Saved by another Elm OS commit (or another
`savedVersion`), or unreadable, it is ignored.

A check waits for the text to stay the same for `pause`.

The code rules (Rules.Config) run here too. Each module's check also gives what they need to
know about it (`collected`), kept beside its interface. Once the module shown has no problems,
a job finds its rule errors from what was collected from it and the modules it imports. Before
a build, `buildFrame` checks every module the same way, and `buildVerdict` says how that went.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V29.Code.Index
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V34.Code.Annotate
import Evergreen.V37.Code.Fields
import Evergreen.V37.Compiler.Checker
import Evergreen.V54.Compiler.IR.Canonical.Interface
import Evergreen.V59.TypeCheck.Run
import Evergreen.V59.Workers
import Set exposing (Set)


{-| The interfaces worked out so far: the packages' (once they are read), and those of
Elm OS's modules, each with the text it was checked from, its imports, and when it was
checked (`stamp`, counting up), to tell whether a module it imports was checked again
since.
-}
type TypeCheckCache
    = TypeCheckCache Data


type alias Data =
    { modules : Dict String Entry
    , stamps : Int

    -- The version of the shown module's text being waited on, and for how long (in
    -- milliseconds) it has stayed that way.
    , waiting : Maybe { module_ : String, revision : Int, quiet : Float }

    -- The last check of each module shown, and how far the check under way is.
    , results : Dict String Check
    , working : Maybe { done : Int, total : Int }

    -- Whether there is more to save than was (`toSave`), and whether the saved Bytes
    -- were read (`restore`).
    , unsaved : Bool
    , restored : Bool

    -- The uses of a type alias's field being looked for (`searchFrame`).
    , search : Maybe Search

    -- The jobs sent to workers whose answer hasn't come, by id, and the number for the
    -- next one's id.
    , inFlight : Dict String Pending
    , nextJob : Int

    -- The check of every module before a build (`buildFrame`).
    , build : Maybe Build
    }


{-| The check of every module before the build `tree` (Code.treeId): how many are checked, and
the problems found, once they all are, by module, with the modules they were found in.
-}
type alias Build =
    { tree : String
    , progress : { done : Int, total : Int }
    , found : Maybe { modules : Dict String Int, problems : List ( String, Problem ) }
    }


{-| A job sent to a worker: the module it checks, the text it was sent (as `moduleText`
gave it, or the text box's), the `stamp` of each Elm OS module it imports whose interface
it was sent, and what it is for.
-}
type alias Pending =
    { module_ : String
    , text : String
    , importStamps : List ( String, Int )
    , purpose : Purpose
    }


type Purpose
    = -- A module the one shown imports, for its interface.
      Dependency
      -- The module shown, its text at this `revision`.
    | ShownModule Int
      -- A module looked in for a field's uses.
    | Searching Evergreen.V37.Code.Fields.Target
      -- The code rules' errors in the module shown, its text at this `revision`.
    | ShownRules Int
      -- The code rules' errors in every module, before the build with this id: the modules'
      -- `stamp`s.
    | BuildRules String (Dict String Int)


{-| A look for the uses of a type alias's field in every module: the modules left to look
in, how many were looked in (and couldn't be, because they or a module they import doesn't
check) of how many, and the uses found so far, those in extensible records marked "maybe".
-}
type alias Search =
    { target : Evergreen.V37.Code.Fields.Target
    , fields : List String
    , pending : List String
    , done : Int
    , skipped : Int
    , total : Int
    , found : List Evergreen.V29.Code.Index.Usage
    }


type alias Entry =
    { text : String
    , imports : List String
    , interface : Maybe Evergreen.V54.Compiler.IR.Canonical.Interface.Interface
    , stamp : Int

    -- The interface encoded (Checker.encodeInterface; empty without one) and the text's
    -- `textHash`, for `toSave`.
    , encoded : Bytes
    , hash : Int

    -- What the code rules need to know about it (empty when it has problems), and its
    -- problems.
    , collected : Bytes
    , problems : List Problem
    }


emptyCache : TypeCheckCache
emptyCache =
    TypeCheckCache
        { modules = Dict.empty
        , stamps = 0
        , waiting = Nothing
        , results = Dict.empty
        , working = Nothing
        , unsaved = False
        , restored = False
        , search = Nothing
        , inFlight = Dict.empty
        , nextJob = 0
        , build = Nothing
        }


{-| One of eco's error reports: its title, where it is (lines and columns from 1, the end
column just past the last character) and its message, as eco words it.
-}
type alias Problem =
    Evergreen.V59.TypeCheck.Run.Problem


{-| A check of a module shown: the version of its text it checked (CodeEditor's
`revision`), what it found wrong, the annotations its top level values without one
would get (Code.Annotate; none while it has type errors) and the record fields it names,
with their records' types (Checker.fieldSites; `Nothing` when restored, as they aren't
saved).
-}
type alias Check =
    { revision : Int
    , problems : List Problem
    , inferred : Dict String Evergreen.V34.Code.Annotate.Inferred
    , fields : Maybe (List Evergreen.V37.Compiler.Checker.FieldSite)
    , rules : RulesCheck
    }


{-| How far the code rules are with a module that has no other problems: what they collected
from it, to find its errors with, or done, with its text with those fixed that can be. The
errors are then among its problems.
-}
type RulesCheck
    = RulesWaiting Bytes
    | RulesDone (Maybe String)



-- BEFORE A BUILD
-- SAVING
-- RECORD FIELDS
