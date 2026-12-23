module Evergreen.V59.TypeCheck.Run exposing (..)

{-| One module's type check, as a worker process runs it (Workers.elm): the job carries
the module's text and the interfaces of the Elm OS modules it imports, encoded, and the
packages' come from Generated/PackageInterfaces.elm, read once by each worker. TypeCheck.elm
decides what to check, and when.
-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V34.Code.Annotate
import Evergreen.V37.Compiler.Checker
import Evergreen.V54.Compiler.IR.Canonical.Interface


{-| A module to check: its text, and each Elm OS module it imports with its interface
(Checker.encodeInterface). `fields`: also find the record fields it names, with their
records' types (Checker.checkWithTypes), and the annotations its top level values without
one would get.
-}
type alias Job =
    { text : String
    , imports : List ( String, Bytes )
    , fields : Bool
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


{-| The code rules (Rules.Config), over what they `collected` from modules: the errors in
the module `shown`, with its text and the interfaces of the modules it imports as in a `Job`,
or in all of them.
-}
type alias RulesJob =
    { collected : List ( String, Bytes )
    , shown : Maybe { module_ : String, text : String, imports : List ( String, Bytes ) }
    }
