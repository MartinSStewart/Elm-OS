module Evergreen.V37.TypeCheck exposing (..)

{-| The Code app's type check of the module it shows, with Elm OS's copy of eco's
checker (Compiler.Checker, see tools/typecheck/README.md).

A module is checked against the interfaces of the modules it imports, so those are
checked first, one module a `step`, and kept in a `TypeCheckCache`: the packages' from
Generated/PackageInterfaces.elm, Elm OS's own from their text (as saved in the Code app,
or as built). A module is checked again only when its text changed or a module it
imports was checked again.

The cache itself isn't saved with the Model (tools/wire saves it as empty), so it is
worked on in Main's `draw` (`frame`), which isn't run again when the Model is restored
from the log, and not in `update`. What it found is saved instead, as Bytes in the Model
(`toSave`, `restore`): each module's interface in the checker's own encoding (as in
Generated/PackageInterfaces.elm) with a hash of the text it was checked from, so a
restart or a switch to another build doesn't check everything again, and a change to
the checker doesn't change the Model's types. Saved by another Elm OS commit (or another
`savedVersion`), or unreadable, it is ignored.

A check waits for the text to stay the same for `pause`, and does one step a frame: a
module, however long it is, so a long one holds up its frame.

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V29.Code.Index
import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.IR.Canonical.Interface as I
import Evergreen.V34.Code.Annotate
import Evergreen.V37.Code.Fields
import Evergreen.V37.Compiler.Checker as Checker
import Set exposing (Set)


{-| The interfaces worked out so far: the packages' (once they are read), and those of
Elm OS's modules, each with the text it was checked from, its imports, and when it was
checked (`stamp`, counting up), to tell whether a module it imports was checked again
since.
-}
type TypeCheckCache
    = TypeCheckCache Data


type alias Data =
    { packages : Maybe (Dict String I.Interface)
    , modules : Dict String Entry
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
    }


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
    , interface : Maybe I.Interface
    , stamp : Int

    -- The interface encoded (Checker.encodeInterface; empty without one) and the text's
    -- `textHash`, for `toSave`.
    , encoded : Bytes
    , hash : Int
    }


emptyCache : TypeCheckCache
emptyCache =
    TypeCheckCache
        { packages = Nothing
        , modules = Dict.empty
        , stamps = 0
        , waiting = Nothing
        , results = Dict.empty
        , working = Nothing
        , unsaved = False
        , restored = False
        , search = Nothing
        }


{-| One of eco's error reports: its title, where it is (lines and columns from 1, the end
column just past the last character) and its message, as eco words it.
-}
type alias Problem =
    { title : String
    , startLine : Int
    , startColumn : Int
    , endLine : Int
    , endColumn : Int
    , message : String
    }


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
    , fields : Maybe (List Checker.FieldSite)
    }



-- SAVING
-- RECORD FIELDS
