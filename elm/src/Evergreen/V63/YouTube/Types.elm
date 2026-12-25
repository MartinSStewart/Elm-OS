module Evergreen.V63.YouTube.Types exposing (..)

{-| The ids of the YouTube app's elements: here rather than in YouTube.elm, as UiId.elm imports them
and can't import a module that imports it.
-}

import Evergreen.V63.YouTube.ChannelId


type UiId
    = SearchInput
    | SearchButton
    | SearchBilibiliButton
    | BackButton
    | ForwardButton
    | SubscriptionsButton
    | HistoryButton
    | BilibiliButton
    | VimeoButton
    | RefreshButton
    | MoreButton
      -- By the number of the page shown, so that each keeps where it is scrolled to.
    | PageViewport Int
      -- The videos beside the one that plays.
    | RelatedViewport
      -- A video or channel in the page's list, and a video's channel, by its place in the list.
    | ItemButton Int
    | ItemChannelButton Int
      -- A channel by its id: in the list of subscriptions, or the one of the page or the video shown.
    | ChannelButton Evergreen.V63.YouTube.ChannelId.ChannelId
    | SubscribeButton
    | ClearHistoryButton
      -- The player's. Clicking the picture plays and pauses too.
    | Picture
    | PlayButton
    | SeekBar
    | MuteButton
    | VolumeSlider
    | WideButton
    | SubtitlesButton
    | QualityButton Int
    | TryAgainButton
      -- A link in a text: which one is found from where the mouse is (Ui.linkAt).
    | TextLink
