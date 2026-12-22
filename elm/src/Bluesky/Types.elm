module Bluesky.Types exposing (UiId(..))

{-| The ids of the Bluesky app's elements: here rather than in Bluesky.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = HandleInput
    | GoButton
    | BackButton
    | PopularButton
    | RefreshButton
    | MoreButton
      -- By the number of the screen shown, so that each keeps where it is scrolled to.
    | PostsViewport Int
      -- A post's author, its replies and the post it quotes, by the post's place in the list.
    | AuthorButton Int
    | ThreadButton Int
    | QuoteButton Int
      -- A link in a text: which one is found from where the mouse is (Ui.linkAt).
    | PostLink
