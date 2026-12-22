module Evergreen.V56.Map.Types exposing (..)

{-| The ids of the Map app's elements: here rather than in Map.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = SearchInput
    | SearchButton
    | ZoomInButton
    | ZoomOutButton
    | Canvas
    | ResultButton Int
    | ResultsCloseButton
