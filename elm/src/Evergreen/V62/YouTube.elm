module Evergreen.V62.YouTube exposing (..)

{-| The YouTube app: searches, plays videos, and subscribes to channels, without an account. The subscriptions and what was
watched are only kept here.

YouTube/Api.elm is how it talks to YouTube, and YouTube/Player.elm plays a video while it downloads.

-}

import Array
import Bytes exposing (Bytes)
import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V56.Effect
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V57.WebViewer.Picture
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.OneOrGreater
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V60.Ui
import Evergreen.V61.Audio
import Evergreen.V61.Streamed
import Evergreen.V61.VideoFile exposing (VideoFile)
import Evergreen.V61.YouTube.Api
import Evergreen.V61.YouTube.Player
import Evergreen.V62.UiId exposing (UiId)
import Evergreen.V62.YouTube.Subtitles
import Evergreen.V62.YouTube.Types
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
      player : Maybe Evergreen.V61.YouTube.Player.Player
    , subscriptions : List Evergreen.V61.YouTube.Api.Channel
    , -- The newest videos of the channels subscribed to, by the channels' ids.
      feeds : SeqDict String (List Evergreen.V61.YouTube.Api.Video)
    , -- The channels whose newest videos were asked for, by the numbers of the requests.
      feedRequests : SeqDict Int String
    , -- The last watched first.
      history : List Watched
    , -- The most lines a video's pictures should have (720 for 720p).
      quality : Int
    , -- The video takes the whole window.
      fillsWindow : Bool
    , showsSubtitles : Bool
    , -- Those of the player's video.
      subtitles : Subtitles
    , -- The videos' pictures, by the videos' ids.
      pictures : SeqDict String PictureEntry
    , -- Counts the pages, requests and pictures, which tells them apart.
      counter : Int
    }


{-| A page and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , page : Page
    , channel : Maybe Evergreen.V61.YouTube.Api.Channel
    , items : List Evergreen.V61.YouTube.Api.Item
    , more : Maybe String
    , waiting : Waiting
    , error : Maybe String
    }


type Page
    = SubscriptionsPage
    | HistoryPage
    | ResultsPage String
    | ChannelPage String
    | WatchPage Evergreen.V61.YouTube.Api.Video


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
    { video : Evergreen.V61.YouTube.Api.Video, position : Int }


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded (LargeData Evergreen.V57.WebViewer.Picture.Picture)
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
    , quality = 720
    , fillsWindow = False
    , showsSubtitles = False
    , subtitles = NotAsked
    , pictures = SeqDict.empty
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
-- PLAYING
-- ANSWERS
-- PICTURES
-- VIEW
-- VIEW: A VIDEO
