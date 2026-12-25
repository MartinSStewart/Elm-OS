module Evergreen.V64.Bluesky.Types exposing (..)

{-| The ids of the Bluesky app's elements: here rather than in Bluesky.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Evergreen.V63.Bluesky.Did


type UiId
    = AppFrame
    | HandleInput
    | GoButton
    | BackButton
    | ForwardButton
      -- On the options screen: whether feeds leave out reposts.
    | HideRepostsButton
    | PopularButton
    | RefreshButton
    | MoreButton
      -- By the number of the screen shown, so that each keeps where it is scrolled to.
    | PostsViewport Int
      -- A post's author, its replies and the post it quotes, by the post's place in the list.
    | AuthorButton Int
    | ThreadButton Int
    | QuoteButton Int
    | OptionsButton
    | OptionsViewport
      -- Show this account's adult pictures, or an account that asks to be hidden from
      -- people who aren't signed in: from a post (by its place in the list), the post it
      -- quotes, or the profile box.
    | AllowAdultButton Int
    | ShowAccountButton Int
    | ShowQuotedButton Int
    | ProfileAllowAdultButton
    | ProfileShowButton
      -- Take an account (by its DID) off one of those lists again.
    | RemoveAdultButton Evergreen.V63.Bluesky.Did.Did
    | RemoveShownButton Evergreen.V63.Bluesky.Did.Did
      -- A link in a text: which one is found from where the mouse is (Ui.linkAt).
    | PostLink
