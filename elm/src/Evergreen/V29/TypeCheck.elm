module Evergreen.V29.TypeCheck exposing (..)

{-| The Code app's type check of the module it shows, with Elm OS's copy of eco's
checker (Compiler.Checker, see tools/typecheck/README.md).

A module is checked against the interfaces of the modules it imports, so those are
checked first, one module a `step`, and kept in a `TypeCheckCache`: the packages' from
Generated/PackageInterfaces.elm, Elm OS's own from their text (as saved in the Code app,
or as built). A module is checked again only when its text changed or a module it
imports was checked again.

The cache is never saved with the Model (tools/wire saves it as empty): it is worked out
again from the text after a restart. So it is worked on in Main's `draw` (`frame`), which
isn't run again when the Model is restored from the log, and not in `update`.

A check waits for the text to stay the same for `pause`, and does one step a frame: a
module, however long it is, so a long one holds up its frame.

-}

import Bytes.Decode
import Dict exposing (Dict)
import Evergreen.V29.Code.Index
import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.IR.Canonical.Interface as I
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
    , results : Dict String { revision : Int, problems : List Problem }
    , working : Maybe { done : Int, total : Int }
    }


type alias Entry =
    { text : String
    , imports : List String
    , interface : Maybe I.Interface
    , stamp : Int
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
