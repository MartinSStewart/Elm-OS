module Evergreen.V64.Wikipedia.Types exposing (..)

{-| The ids of the Wikipedia app's elements: here rather than in Wikipedia.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = AppFrame
    | SearchInput
    | SearchButton
    | BackButton
    | ForwardButton
    | RandomButton
      -- A search result, by its place in the list.
    | ResultButton Int
      -- A link in an article: which one is found from where the mouse is (Ui.linkAt).
    | Link
      -- By the number of the page shown, so that each keeps where it is scrolled to.
    | PageViewport Int
