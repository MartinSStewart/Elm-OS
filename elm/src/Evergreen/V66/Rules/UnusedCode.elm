module Evergreen.V66.Rules.UnusedCode exposing (..)

{-| Reports what a module gives a name and doesn't use: imports, top level values and types it
doesn't expose, definitions in a `let`, arguments and names in patterns. Also patterns that say
nothing, such as `( _, _ )`.

A function that only calls itself is unused, and so is an argument that is only passed on in such
a call. Rules.UnusedExports has what modules expose.

In Elm a name can't be given again where it is in scope, so a name has one meaning in each place.

-}

import Dict exposing (Dict)
import Evergreen.V60.Rules.Ast
import Set exposing (Set)


{-| `names` are those that uses of an import start with: `Dict`, or its alias. An import that
exposes everything or an operator has none, as it can't be told whether that is used.
-}
type alias Header =
    { exposesAll : Bool
    , exposes : List String
    , imports : List { region : Evergreen.V60.Rules.Ast.Region, moduleName : String, names : List String }
    }


{-| The top level name a declaration gives is `region`, and a custom type gives `constructors` too.
`values` are the names it uses without a module, in expressions and patterns, but its own;
`types` those of types, and `modules` the ones names are written with.
-}
type alias FromDeclaration =
    { region : Maybe Evergreen.V60.Rules.Ast.Region
    , constructors : List String
    , values : List String
    , types : List String
    , modules : List String
    , problems : List Problem
    }


type alias Problem =
    { region : Evergreen.V60.Rules.Ast.Region, name : String, kind : Kind }


type Kind
    = UnusedDefinition
    | UnusedArgument
    | OnlyPassedOn
    | UnusedInPattern
    | SaysNothing



-- COLLECTING
-- INSIDE A DECLARATION
-- CHECKING
