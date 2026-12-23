module Evergreen.V59.NonemptyString exposing (..)

{-| A string with at least one character.
-}


type NonemptyString
    = NonemptyString Char String
