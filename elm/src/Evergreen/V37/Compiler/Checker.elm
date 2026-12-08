module Evergreen.V37.Compiler.Checker exposing (..)

import Array exposing (Array)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation as A
import Evergreen.V29.Compiler.Core.Name as Name
import Evergreen.V29.Compiler.Elm.ModuleName as ModuleName
import Evergreen.V29.Compiler.Elm.Package as Pkg
import Evergreen.V29.Compiler.IR.Canonical as Can
import Evergreen.V29.Compiler.IR.Canonical.Interface as I
import Evergreen.V29.Data.Map as DMap



-- RECORD FIELDS


{-| A record field named in a module's code: in `model.name`, `.name`, `{ model | name = x }`,
`{ name = x }` or the pattern `{ name }`. Where its name is, and the type of the record it
belongs to, as the type check worked it out.
-}
type alias FieldSite =
    { field : String
    , region : A.Region
    , record : RecordType
    }


{-| What the type check knows about a record: the type aliases that name it, the outermost
first, as (module, alias), its fields, and whether it is closed (an extensible record, such
as the argument of `getName : { a | name : String } -> String`, isn't: it can be any record
with those fields).
-}
type alias RecordType =
    { aliases : List ( String, String )
    , fields : List String
    , closed : Bool
    }
