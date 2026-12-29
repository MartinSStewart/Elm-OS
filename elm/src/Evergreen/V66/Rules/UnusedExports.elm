module Evergreen.V66.Rules.UnusedExports exposing (..)

{-| Reports what no other module uses of what a module exposes, constructors that nothing makes, and
modules nothing imports. What only the tests use counts as used. A type's only constructor
isn't reported, as a type such as Units.UiPixels is there for its name.

It needs every module there is, the tests too, so only `make rules` runs it: the Code app
doesn't have the tests, and in it a rule may be given only some of the modules.

-}

import Dict exposing (Dict)
import Evergreen.V60.Rules.Ast
import Set exposing (Set)


type alias Header =
    { exposes : List { region : Evergreen.V60.Rules.Ast.Region, name : String }, imports : List String }


{-| `uses`: what it uses of the project's modules, but from its own only the constructors it makes.
`shown`: the module's types named in what others can see of it. `isTest`: whether it
is a `Test`, which elm-test-rs runs.
-}
type alias FromDeclaration =
    { constructors : List { region : Evergreen.V60.Rules.Ast.Region, name : String }
    , uses : List Uses
    , shown : List String
    , isTest : Bool
    }


{-| The names used from a module: those in expressions, and those only in types and patterns.
-}
type alias Uses =
    { moduleName : String, values : List String, others : List String }



-- CHECKING
