module Evergreen.V64.YouTube.Types exposing (..)

{-| The ids of the YouTube app's elements: here rather than in YouTube.elm, as UiId.elm imports them
and can't import a module that imports it.
-}

import Evergreen.V63.YouTube.ChannelId


{-| Which of YouTube's videos are listed: Shorts, the others, or both.
-}
type Filter
    = AllVideos
    | NormalVideos
    | ShortVideos


type UiId
    = AppFrame
    | SearchInput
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
    | FilterButton Filter
      -- By the place in the list of a video or channel of YouTube's search results.
    | HideChannelButton Int
    | UnhideChannelButton Evergreen.V63.YouTube.ChannelId.ChannelId
      -- Shows the hidden channels, in place of the page.
    | OptionsButton
    | OptionsViewport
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
