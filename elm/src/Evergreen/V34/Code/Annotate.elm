module Evergreen.V34.Code.Annotate exposing (..)

{-| Type annotations for the top level functions and values written without one, from the
types the Code app's type check (TypeCheck, Compiler.Checker) works out, for the Alt+Enter
menu's "Add type annotation".

A type is written as elm-format would write it, with each type named the way the module
can name it: bare when an import exposes it (or the module defines it), otherwise with the
module's alias or name (Compiler.Reporting.Render.Type.Localizer). A type from a module the
module doesn't import yet needs that import too.

-}

import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.Core.Name exposing (Name)
import Evergreen.V29.Compiler.Elm.ModuleName as ModuleName
import Evergreen.V29.Compiler.IR.Canonical as Can
import Set exposing (Set)


{-| The annotation a declaration without one gets: the line (from 0) of the module's text
that the declaration starts on, which the annotation goes above, the annotation itself
(`name : type`), the modules it names that the module doesn't import yet, and the line an
import of them goes on (the first `import` written, or the declaration's line when there's
none).
-}
type alias Inferred =
    { line : Int
    , annotation : String
    , imports : List String
    , importLine : Int
    }



-- WRITING A TYPE
