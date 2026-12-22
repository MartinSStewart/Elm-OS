module Evergreen.V56.Music exposing (..)

{-| The Music app: a library of MP3s, which it plays one after another, and songs to add to
it from the Internet Archive (Music/Archive.elm) or from an address.

A song's bytes are LargeData, so the library is on the disk and not in memory. While a song
plays, the whole rest of the library is queued in the audio, so it carries on to the next
song by itself: which song is heard now is worked out from the time (`current`).

-}

import Bytes exposing (Bytes)
import Duration exposing (Duration)
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V54.Units
import Evergreen.V56.Audio
import Evergreen.V56.AudioFile exposing (AudioFile)
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Music.Archive
import Evergreen.V56.Music.Types
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Json.Decode
import LargeData exposing (LargeData)
import Quantity
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- In the order they play: the order they were asked for, however long each took.
      songs : List Song
    , playback : Maybe Playback
    , screen : Screen
    , address : String
    , search : String
    , albums : List Evergreen.V56.Music.Archive.Album
    , album : Maybe { album : Evergreen.V56.Music.Archive.Album, tracks : List Evergreen.V56.Music.Archive.Track }
    , downloads : List Download
    , -- How many requests have been made, to tell their answers apart.
      requests : Int
    , -- The number of the search or album request waited for.
      loading : Maybe Int
    , error : String
    , -- The song whose Remove button was just pressed: pressing it again removes it.
      removing : Maybe Int
    }


type Screen
    = LibraryScreen
    | FindScreen


type alias Song =
    { id : Int
    , title : String
    , artist : String
    , -- Empty for a song added by its address.
      licence : String
    , url : String
    , file : AudioFile
    }


{-| From which song the audio is queued, and where in it: `position` as of `since`, or
where it is paused.
-}
type alias Playback =
    { from : Int, position : Duration, since : Maybe Time.Posix }


type alias Download =
    { number : Int, title : String, artist : String, licence : String, url : String }


init : Model
init =
    { songs = []
    , playback = Nothing
    , screen = LibraryScreen
    , address = ""
    , search = ""
    , albums = []
    , album = Nothing
    , downloads = []
    , requests = 0
    , loading = Nothing
    , error = ""
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)
-- FINDING MUSIC
-- PLAYING
-- VIEW
