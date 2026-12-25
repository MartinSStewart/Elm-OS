module Evergreen.V64.WorldMap.Types exposing (..)

{-| The ids of the World map app's elements: here rather than in WorldMap.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = AppFrame
    | SearchInput
    | SearchButton
    | ZoomInButton
    | ZoomOutButton
    | Canvas
    | ResultButton Int
    | ResultsCloseButton
