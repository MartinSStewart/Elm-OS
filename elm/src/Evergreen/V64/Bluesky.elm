module Evergreen.V64.Bluesky exposing (..)

{-| The Bluesky app: reads Bluesky without an account. It starts on the popular posts; a
post's author opens their profile, its counts its thread, and a handle typed in the box
goes to that profile.
-}

import Array
import Bytes exposing (Bytes)
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Bluesky.Api
import Evergreen.V63.Bluesky.Did
import Evergreen.V63.Bluesky.PostUri
import Evergreen.V63.Effect
import Evergreen.V64.Bluesky.Types
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.SavedPictures
import Evergreen.V64.Sprite
import Evergreen.V64.TextInput
import Evergreen.V64.Ui
import Evergreen.V64.UiId exposing (UiId)
import Evergreen.V64.WebViewer.Picture
import Json.Decode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { visit : Visit

    -- The screens Back goes to, the nearest first.
    , back : List Visit

    -- The screens Forward goes to again after Back, the nearest first.
    , forward : List Visit

    -- The pictures of these screens, by their addresses.
    , pictures : SeqDict String PictureEntry

    -- Counts the screens, requests and pictures, which tells them apart.
    , counter : Int

    -- Accounts (DID to handle) whose adult or graphic pictures are shown, and those
    -- shown though they ask not to be to people who aren't signed in.
    , adultAllowed : SeqDict Evergreen.V63.Bluesky.Did.Did String
    , signedOutShown : SeqDict Evergreen.V63.Bluesky.Did.Did String

    -- Whether the lists of those accounts are shown in place of the screen.
    , showOptions : Bool

    -- Whether posts an account passed on, rather than wrote, are left out of feeds.
    , hideReposts : Bool
    }


{-| A screen and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , screen : Evergreen.V63.Bluesky.Api.Screen
    , profile : Maybe Evergreen.V63.Bluesky.Api.Profile
    , entries : List Evergreen.V63.Bluesky.Api.Entry
    , cursor : Maybe String
    , waiting : Waiting
    , profileWaiting : Maybe Int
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
    | PictureLoaded (LargeData Evergreen.V64.WebViewer.Picture.Picture)
    | PictureFailed


init : Model
init =
    { visit = newVisit 0 Evergreen.V63.Bluesky.Api.PopularScreen
    , back = []
    , forward = []
    , pictures = SeqDict.empty
    , counter = 1
    , adultAllowed = SeqDict.empty
    , signedOutShown = SeqDict.empty
    , showOptions = False
    , hideReposts = False
    }


newVisit : Int -> Evergreen.V63.Bluesky.Api.Screen -> Visit
newVisit number screen =
    { number = number
    , screen = screen
    , profile = Nothing
    , entries = []
    , cursor = Nothing
    , waiting = NotWaiting
    , profileWaiting = Nothing
    , error = Nothing
    }



-- EVENTS (see App.Handlers)
-- MOVING BETWEEN SCREENS
-- ANSWERS
-- PICTURES
-- VIEW
