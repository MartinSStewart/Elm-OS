module Evergreen.V66.Rules.Local exposing (..)

{-| Rules that only need one declaration at a time to find what is wrong in it (StaleReferences,
Simplify...). What they collect is the problems themselves, so they all collect the same type.
-}

import Evergreen.V60.Rules.Ast


type alias Problem =
    { region : Evergreen.V60.Rules.Ast.Region, message : String, details : List String, fixable : Bool }
