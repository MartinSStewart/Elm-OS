module Evergreen.V66.Rules.ModuleHeaders exposing (..)

{-| What a module gives others has to be clear from its text:

  - it lists what it exposes, not `exposing (..)`;
  - every top level value has a type annotation;
  - a custom type named in the annotation of something it exposes is exposed too, so that others
    can write that type;
  - if its comment lists names after `@docs`, those are the names it exposes.

-}

import Evergreen.V60.Rules.Ast
import Set exposing (Set)


type alias Header =
    { exposesAll : Maybe Evergreen.V60.Rules.Ast.Region
    , exposes : List { region : Evergreen.V60.Rules.Ast.Region, name : String, withConstructors : Bool }
    , documented : List String
    }


{-| `unannotated` is where a value's name is, if it has no annotation. `shown` are the types without a
module that are named where others can see them if the declaration is exposed, and `inConstructors`
those they see if its constructors are too.
-}
type alias FromDeclaration =
    { unannotated : Maybe Evergreen.V60.Rules.Ast.Region
    , isCustomType : Bool
    , shown : List { region : Evergreen.V60.Rules.Ast.Region, name : String }
    , inConstructors : List { region : Evergreen.V60.Rules.Ast.Region, name : String }
    }
