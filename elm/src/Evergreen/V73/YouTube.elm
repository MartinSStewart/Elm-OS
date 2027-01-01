module Evergreen.V73.YouTube exposing (..)

{-| The YouTube app: searches, plays videos, and subscribes to channels, without an account, on YouTube and also Vimeo and
bilibili. The subscriptions and what was watched are only kept here.

YouTube/Api.elm, YouTube/Vimeo.elm and YouTube/Bilibili.elm are how it talks to the sites, and YouTube/Player.elm plays a
video while it downloads. Vimeo can't be searched without an account, and bilibili's channels can't be listed.

-}

import Array
import Bytes exposing (Bytes)
import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V57.SoundVolume
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.OneOrGreater
import Evergreen.V62.YouTube.Subtitles
import Evergreen.V63.Effect
import Evergreen.V63.YouTube.Bilibili
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V70.Audio
import Evergreen.V70.Streamed
import Evergreen.V70.VideoFile exposing (VideoFile)
import Evergreen.V71.Ui
import Evergreen.V71.WebViewer.Picture
import Evergreen.V73.UiId exposing (UiId)
import Evergreen.V73.YouTube.Api
import Evergreen.V73.YouTube.Player
import Evergreen.V73.YouTube.Types
import Evergreen.V73.YouTube.Vimeo
import Json.Decode
import LargeData exposing (LargeData)
import Quantity
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { visit : Visit
    , -- The pages Back goes to, the nearest first.
      back : List Visit
    , -- The pages Forward goes to again after Back, the nearest first.
      forward : List Visit
    , -- The video of the page shown, if that has one.
      player : Maybe Evergreen.V73.YouTube.Player.Player
    , subscriptions : List Evergreen.V73.YouTube.Api.Channel
    , -- The newest videos of the channels subscribed to, by the channels' ids.
      feeds : SeqDict Evergreen.V73.YouTube.Types.ChannelId (List Evergreen.V73.YouTube.Api.Video)
    , -- The channels whose newest videos were asked for, by the numbers of the requests.
      feedRequests : SeqDict Int Evergreen.V73.YouTube.Types.ChannelId
    , -- The last watched first.
      history : List Watched
    , -- Which of YouTube's videos the subscriptions and its search results list.
      filter : Evergreen.V73.YouTube.Types.Filter
    , -- The channels whose videos YouTube's search results leave out, with their names; empty while one isn't known.
      hiddenChannels : SeqDict Evergreen.V73.YouTube.Types.ChannelId String
    , -- The hidden channels whose names were asked for, by the numbers of the requests.
      nameRequests : SeqDict Int Evergreen.V73.YouTube.Types.ChannelId
    , -- The channels whose videos show the channel's picture instead of their own, while subscribed to.
      hiddenThumbnails : SeqSet Evergreen.V73.YouTube.Types.ChannelId
    , -- The most lines a video's pictures should have (720 for 720p).
      quality : Int
    , -- The video takes the whole window.
      fillsWindow : Bool
    , showsSubtitles : Bool
    , -- Those of the player's video.
      subtitles : Subtitles
    , -- Whether "Copy link" was pressed since the page was opened, which its button then says.
      hasCopiedLink : Bool
    , -- The videos' and channels' pictures, by their addresses.
      pictures : SeqDict PictureAddress PictureEntry
    , -- The channels subscribed to whose pages were asked for to get their pictures, by the numbers of the requests.
      avatarRequests : SeqDict Int Evergreen.V73.YouTube.Types.ChannelId
    , -- Counts the pages, requests and pictures, which tells them apart.
      counter : Int
    }


{-| A page and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , page : Page
    , channel : Maybe Evergreen.V73.YouTube.Api.Channel
    , items : List Evergreen.V73.YouTube.Api.Item
    , more : Maybe String
    , waiting : Waiting
    , error : Maybe String
    }


type Page
    = SubscriptionsPage
    | HistoryPage
    | ResultsPage String
    | BilibiliResultsPage String
      -- What is watched most on bilibili now.
    | BilibiliPage
    | ChannelPage Evergreen.V73.YouTube.Types.ChannelId
    | WatchPage Evergreen.V73.YouTube.Api.Video
      -- The app's options: the hidden channels.
    | OptionsPage


type Waiting
    = NotWaiting
      -- For the page's list, to show in place of any there.
    | WaitingForList Int
      -- For more of it, to add.
    | WaitingForMore Int


type Subtitles
    = -- They are only asked for once they are to be shown.
      NotAsked
      -- By the number of the request.
    | WaitingForSubtitles Int
      -- None if the video has none.
    | GotSubtitles (List Evergreen.V62.YouTube.Subtitles.Subtitle)
    | SubtitlesFailed String


{-| A video and where it was left, in milliseconds from its start (0 if it was watched to the end).
-}
type alias Watched =
    { video : Evergreen.V73.YouTube.Api.Video, position : Int }


type PictureAddress
    = PictureAddress String


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded Evergreen.V71.WebViewer.Picture.Stored
    | PictureFailed


init : Model
init =
    { visit = newVisit 0 SubscriptionsPage
    , back = []
    , forward = []
    , player = Nothing
    , subscriptions = []
    , feeds = SeqDict.empty
    , feedRequests = SeqDict.empty
    , history = []
    , filter = Evergreen.V73.YouTube.Types.AllVideos
    , hiddenChannels = SeqDict.empty
    , nameRequests = SeqDict.empty
    , hiddenThumbnails = SeqSet.empty
    , quality = 720
    , fillsWindow = False
    , showsSubtitles = False
    , subtitles = NotAsked
    , hasCopiedLink = False
    , pictures = SeqDict.empty
    , avatarRequests = SeqDict.empty
    , counter = 1
    }


newVisit : Int -> Page -> Visit
newVisit number page =
    { number = number
    , page = page
    , channel = Nothing
    , items = []
    , more = Nothing
    , waiting = NotWaiting
    , error = Nothing
    }



-- EVENTS (see App.Handlers)
-- PAGES


{-| Vimeo's page here: the videos its staff likes, as searching it needs an account.
-}
vimeoPage : Page
vimeoPage =
    ChannelPage (Evergreen.V73.YouTube.Types.VimeoChannel "channels/staffpicks")



-- PLAYING
-- ANSWERS
-- PICTURES
-- VIEW
-- VIEW: A VIDEO
