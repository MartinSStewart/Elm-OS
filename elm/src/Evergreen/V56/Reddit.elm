module Evergreen.V56.Reddit exposing (..)

{-| The Reddit app: reads Reddit as the person logged in to it.

Reddit answers nothing without a login, and its login page is made for browsers only, so
the app is given the `reddit_session` cookie of a browser that is logged in: typed in, or
read from `reddit-cookie.txt` on a USB stick. It is kept in the Model as it is.

-}

import Array
import Bytes exposing (Bytes)
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V46.WebViewer.Picture
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Reddit.Api
import Evergreen.V56.Reddit.Types
import Evergreen.V56.SavedPictures
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Evergreen.V56.WebViewer
import Evergreen.V56.WebViewer.Types
import Json.Decode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The `reddit_session` cookie's value, once one has been given.
      cookie : Maybe String

    -- Who the cookie belongs to, once Reddit has said.
    , name : Maybe String
    , visit : Visit

    -- The screens Back goes to, the nearest first.
    , back : List Visit

    -- The pictures of these screens, by their addresses.
    , pictures : SeqDict String PictureEntry

    -- Counts the screens, requests and pictures, which tells them apart.
    , counter : Int

    -- Posts (by id) whose pictures are shown though marked NSFW or spoiler.
    , revealed : SeqSet String

    -- Waiting for the cookie from a USB stick.
    , readingUsb : Bool

    -- Why there is no login.
    , loginProblem : Maybe String
    }


{-| A screen and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , screen : Evergreen.V56.Reddit.Api.Screen

    -- A listing's posts, or the one post of a thread.
    , posts : List Evergreen.V56.Reddit.Api.Post
    , comments : List Evergreen.V56.Reddit.Api.CommentRow

    -- Comments (by id) whose text and replies are folded away.
    , folded : SeqSet String
    , after : Maybe String
    , waiting : Waiting
    , error : Maybe String
    }


type Waiting
    = NotWaiting
      -- For the screen's posts, to show in place of any there.
    | WaitingForPosts Int
      -- For the next page, to add.
    | WaitingForMore Int


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded (LargeData Evergreen.V46.WebViewer.Picture.Picture)
    | PictureFailed


init : Model
init =
    { cookie = Nothing
    , name = Nothing
    , visit = newVisit 0 homeScreen
    , back = []
    , pictures = SeqDict.empty
    , counter = 1
    , revealed = SeqSet.empty
    , readingUsb = False
    , loginProblem = Nothing
    }


homeScreen : Evergreen.V56.Reddit.Api.Screen
homeScreen =
    Evergreen.V56.Reddit.Api.ListingScreen Evergreen.V56.Reddit.Api.Home Evergreen.V56.Reddit.Api.Hot


newVisit : Int -> Evergreen.V56.Reddit.Api.Screen -> Visit
newVisit number screen =
    { number = number
    , screen = screen
    , posts = []
    , comments = []
    , folded = SeqSet.empty
    , after = Nothing
    , waiting = NotWaiting
    , error = Nothing
    }



-- EVENTS (see App.Handlers)
-- LOGGING IN
-- MOVING BETWEEN SCREENS
-- ANSWERS
-- PICTURES
-- VIEW
