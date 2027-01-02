module Evergreen.V66.TypeCheck exposing (..)

{-| The Code app's type check of the module it shows, with Elm OS's copy of eco's
checker (Compiler.Checker, see tools/typecheck/README.md).

A module is checked against the interfaces of the modules it imports, so those are
checked first, and kept in a `TypeCheckCache`: Elm OS's own from their text (as saved in
the Code app, or as built); the packages' come from Generated/PackageInterfaces.elm. A
module is checked again only when its text changed or what a module it imports gives it
(its interface) did.

The checks themselves run in worker processes (TypeCheck.Run, Workers.elm), several at
once, so they don't hold up frames: `frame` and `searchFrame` give the jobs to start
(Async.run), and `answer` takes in what each one found. A module is sent once every module
it imports has its interface; a check whose imports were checked again meanwhile is
thrown away, and sent again.

The cache itself isn't saved with the Model (tools/wire saves it as empty), so the jobs
are started from Main's `draw` (`frame`), which isn't run again when the Model is restored
from the log, and not in `update`: a restart starts them again by itself. The answers come
in `update`, and are taken only for jobs this cache is waiting for. What it found is saved instead (TypeCheck.Saved, `toSave`, `restore`):
each module's interface in the checker's own encoding (as in
Generated/PackageInterfaces.elm) with a hash of the text it was checked from, so a
restart doesn't check everything again, and what the code rules collected from it. Saved by
another Elm OS commit (or another `TypeCheck.Saved.version`), it is ignored, and the checks start from what
the build came with (CheckedCode.elm): every module, checked when it was built.

A check waits for the text to stay the same for `pause`. Once the module shown was checked and had
no problems, only the declarations that changed are checked again, and those that may use one whose
type changed (TypeCheck.Changes): what was found in the others is kept, moved to where they
are now. So an edit takes about as long to check in a big module as in a small one.

The code rules (Rules.Config) run here too. Each module's check also gives what they need to
know about it (`collected`), kept beside its interface. Once the module shown has no problems,
a job finds its rule errors from what was collected from it and the modules it imports. Before
a build, `buildFrame` checks every module the same way, and `buildVerdict` says how that went.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V29.Code.Index
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V34.Code.Annotate
import Evergreen.V37.Compiler.Checker
import Evergreen.V60.Code.Fields
import Evergreen.V60.Compiler.Parse.Module
import Evergreen.V60.TypeCheck.Changes
import Evergreen.V66.Rules.Project
import Evergreen.V66.Rules.Run
import Evergreen.V66.TypeCheck.Run
import Evergreen.V66.TypeCheck.Saved
import Evergreen.V66.Workers
import LargeData exposing (LargeData)
import Set exposing (Set)
import Wire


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
    , waiting : Maybe Quiet

    -- The last check without problems of each module shown.
    , sound : Dict String Sound

    -- The last check of each module shown, and how far the check under way is.
    , results : Dict String Check
    , working : Maybe { done : Int, total : Int }

    -- Whether there is more to save than was (`toSave`), and whether what was
    -- saved was read (`restore`).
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


type alias Quiet =
    { module_ : String, revision : Int, quiet : Float }


{-| A module checked and without type errors: its text, the `stamp`s of the Elm OS modules it
imports, and what was found.
-}
type alias Sound =
    { source : Evergreen.V60.TypeCheck.Changes.Source
    , importStamps : List ( String, Int )
    , fields : List Evergreen.V37.Compiler.Checker.FieldSite
    , collected : Evergreen.V66.Rules.Run.Collected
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
      -- The module shown.
    | ShownModule ShownCheck
      -- A module looked in for a field's uses.
    | Searching Evergreen.V60.Code.Fields.Target
      -- The code rules' errors in the module shown, its text at this `revision`.
    | ShownRules Int
      -- The code rules' errors in every module, before the build with this id: the modules'
      -- `stamp`s.
    | BuildRules String (Dict String Int)


{-| A check of the module shown, its text at this `revision`: of all of it, or only of what changed
since it was last sound.
-}
type alias ShownCheck =
    { revision : Int
    , source : Evergreen.V60.TypeCheck.Changes.Source
    , changed : Maybe { names : Set String, since : Sound }
    }


{-| A look for the uses of a type alias's field in every module: the modules left to look
in, how many were looked in (and couldn't be, because they or a module they import doesn't
check) of how many, and the uses found so far, those in extensible records marked "maybe".
-}
type alias Search =
    { target : Evergreen.V60.Code.Fields.Target
    , fields : List String
    , pending : List String
    , done : Int
    , skipped : Int
    , total : Int
    , found : List Evergreen.V29.Code.Index.Usage
    }


type alias Entry =
    { -- "" when it was checked from another text than it has now (`restoredEntry`).
      text : String
    , imports : List String
    , stamp : Int

    -- Encoded (Checker.encodeInterface); empty when it has problems.
    , interface : Bytes

    -- The type aliases of records it has.
    , aliases : List Evergreen.V60.Code.Fields.KnownAlias

    -- The text's `textHash`, for `toSave`.
    , hash : Int

    -- What the code rules need to know about it (`Nothing` when it has problems),
    -- and its problems.
    , collected : Maybe Evergreen.V66.Rules.Run.Collected
    , problems : List Problem
    }


emptyCache : TypeCheckCache
emptyCache =
    TypeCheckCache
        { modules = Dict.empty
        , stamps = 0
        , waiting = Nothing
        , sound = Dict.empty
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
    Evergreen.V66.TypeCheck.Run.Problem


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
    , rules : Evergreen.V66.TypeCheck.Saved.RulesCheck
    }



-- BEFORE A BUILD
-- SAVING
-- RECORD FIELDS
