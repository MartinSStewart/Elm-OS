module Evergreen.V66.Rules.AllConstructors exposing (..)

{-| A list named `allThings` has to have every constructor of its type:

    type Color
        = Red
        | Green
        | Blue

    allColors : List Color
    allColors =
        [ Red, Green ]

A `case` doesn't compile without a new constructor, but a list like this does.

-}

import Dict exposing (Dict)
import Evergreen.V60.Rules.Ast


type alias FromDeclaration =
    { constructors : List String, listed : Maybe Listed }


{-| A list of the values of a custom type, by its module and name.
-}
type alias Listed =
    { region : Evergreen.V60.Rules.Ast.Region, moduleName : String, typeName : String, constructors : List String }
