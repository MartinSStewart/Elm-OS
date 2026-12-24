module Evergreen.V60.Code.Fields exposing (..)

{-| Record fields for the Code app's Ctrl+click, from what the type check found out about
each field's record (Compiler.Checker.fieldSites).

A field belongs to a type alias, such as `count` in `type alias Model = { count : Int }`.
Elm's records are structural, so a record only sometimes carries the alias's name; when it
doesn't, it is the alias with the same fields. An extensible record, such as the argument of
`getName : { a | name : String } -> String`, could be any record with those fields: its uses
are only "maybe" uses of an alias's field.

-}

import Dict
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V37.Compiler.Checker
import Evergreen.V60.Compiler.IR.Source
import Set exposing (Set)


{-| A type alias of a record type: its module and name, its fields, and whether it is closed
(not `{ a | ... }`).
-}
type alias KnownAlias =
    { module_ : String
    , alias : String
    , fields : List String
    , closed : Bool
    }


{-| A field of a type alias, whose uses are looked for.
-}
type alias Target =
    { module_ : String
    , alias : String
    , field : String
    }
