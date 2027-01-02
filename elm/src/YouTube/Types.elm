module YouTube.Types exposing (ChannelId(..), Filter(..), UiId(..), VideoId(..))

{-| The ids of the YouTube app's elements, videos and channels: here rather than in YouTube.elm, as UiId.elm imports them
and can't import a module that imports it.
-}


{-| Which of YouTube's videos are listed: Shorts, the others, or both.
-}
type Filter
    = AllVideos
    | NormalVideos
    | ShortVideos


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
    | ChannelButton ChannelId
    | SubscribeButton
      -- Under the video that plays: puts its address on the clipboard.
    | CopyLinkButton
    | ClearHistoryButton
    | FilterButton Filter
      -- By the place in the list of a video or channel of YouTube's search results.
    | HideChannelButton Int
    | UnhideChannelButton ChannelId
      -- Under a video or channel in the page's list whose channel is subscribed to, by its place in the list: whether
      -- that channel's videos show its picture instead of their own.
    | HideThumbnailsButton Int
      -- The same, on the channel's page.
    | ChannelThumbnailsButton
      -- The tab with the hidden channels.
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


{-| Vimeo's is what comes after vimeo.com/ in its address: "someone" or "channels/staffpicks". bilibili's can't be listed
without an account, so there are none.
-}
type ChannelId
    = YouTubeChannel String
    | VimeoChannel String


{-| YouTube's and bilibili's ids are as in their addresses, such as "dQw4w9WgXcQ" and "BV1GJ411x7h7". Vimeo's is its number,
with "/" and its key behind for one that is only for those who have the link.
-}
type VideoId
    = YouTubeVideo String
    | VimeoVideo String
    | BilibiliVideo String
