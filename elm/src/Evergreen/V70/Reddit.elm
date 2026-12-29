module Evergreen.V70.Reddit exposing (..)

{-| The Reddit app: reads Reddit as the person logged in to it, and their messages (see
Reddit.Messages).

Reddit answers nothing without a login, and its login page is made for browsers only, so
the app is given the `reddit_session` cookie of a browser that is logged in, typed or pasted
in. It is kept in the Model as it is.

-}

import Array
import Bytes exposing (Bytes)
import Date
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Effect
import Evergreen.V63.Reddit.CommentId
import Evergreen.V63.Reddit.PostId
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.SavedPictures
import Evergreen.V64.WebViewer.Picture
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V69.Reddit.Api
import Evergreen.V69.Reddit.Messages
import Evergreen.V69.WebViewer.Types
import Evergreen.V70.Reddit.Types
import Evergreen.V70.Ui
import Evergreen.V70.UiId exposing (UiId)
import Evergreen.V70.WebViewer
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
    , revealed : SeqSet Evergreen.V63.Reddit.PostId.PostId

    -- Why there is no login.
    , loginProblem : Maybe String

    -- The private messages of the old kind that have come, and how getting them stands.
    , oldMessages : SeqDict Evergreen.V69.Reddit.Messages.MessageId Evergreen.V69.Reddit.Messages.PrivateMessage
    , oldLoading : Loading

    -- The chat server's login, the chats, and how getting them stands.
    , chatLogin : Maybe Evergreen.V69.Reddit.Messages.ChatLogin
    , chats : SeqDict Evergreen.V69.Reddit.Messages.RoomId Evergreen.V69.Reddit.Messages.Room
    , chatLoading : Loading

    -- Older messages of one chat that were asked for.
    , older : Maybe OlderMessages
    }


type Loading
    = NotLoading
      -- The number of the request awaited.
    | Loading Int
    | LoadFailed String


type alias OlderMessages =
    { room : Evergreen.V69.Reddit.Messages.RoomId, loading : Loading }


{-| A screen and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , screen : Evergreen.V69.Reddit.Api.Screen

    -- A listing's posts, or the one post of a thread.
    , posts : List Evergreen.V69.Reddit.Api.Post
    , comments : List Evergreen.V69.Reddit.Api.CommentRow

    -- Comments (by id) whose text and replies are folded away.
    , folded : SeqSet Evergreen.V63.Reddit.CommentId.CommentId
    , after : Maybe String
    , waiting : Waiting
    , problem : Maybe Problem
    }


{-| Why a screen's posts didn't come.
-}
type Problem
    = Problem String
      -- This subreddit is for adults, and Reddit hasn't heard yet that the person is one.
    | AdultsOnly String


type Waiting
    = NotWaiting
      -- For the screen's posts, to show in place of any there, or for what has to come first.
    | WaitingForPosts Int
      -- For the next page, to add.
    | WaitingForMore Int


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded (LargeData Evergreen.V64.WebViewer.Picture.Picture)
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
    , loginProblem = Nothing
    , oldMessages = SeqDict.empty
    , oldLoading = NotLoading
    , chatLogin = Nothing
    , chats = SeqDict.empty
    , chatLoading = NotLoading
    , older = Nothing
    }


homeScreen : Evergreen.V69.Reddit.Api.Screen
homeScreen =
    Evergreen.V69.Reddit.Api.ListingScreen Evergreen.V69.Reddit.Api.Home Evergreen.V69.Reddit.Api.Hot


newVisit : Int -> Evergreen.V69.Reddit.Api.Screen -> Visit
newVisit number screen =
    { number = number
    , screen = screen
    , posts = []
    , comments = []
    , folded = SeqSet.empty
    , after = Nothing
    , waiting = NotWaiting
    , problem = Nothing
    }



-- EVENTS (see App.Handlers)
-- LOGGING IN
-- MOVING BETWEEN SCREENS
-- ANSWERS
-- PICTURES
-- VIEW
