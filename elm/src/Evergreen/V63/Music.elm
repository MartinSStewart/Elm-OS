module Evergreen.V63.Music exposing (..)

{-| The Music app: a library of songs (AudioFile.elm has the kinds of files), which it plays one after another, and songs to add to
it from the Internet Archive (Music/Archive.elm) or from an address.

A song's bytes are LargeData, so the library is on the disk and not in memory. While a song
plays, the whole rest of the library is queued in the audio, so it carries on to the next
song by itself: which song is heard now is worked out from the time (`current`).

-}

import Bytes exposing (Bytes)
import Duration exposing (Duration)
import Evergreen.V54.Units
import Evergreen.V56.Music.Archive
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Audio
import Evergreen.V63.AudioFile exposing (AudioFile)
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Music.SongId
import Evergreen.V63.Music.Types
import Evergreen.V63.Sprite
import Evergreen.V63.TextInput
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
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
      removing : Maybe Evergreen.V63.Music.SongId.SongId
    }


type Screen
    = LibraryScreen
    | FindScreen


type alias Song =
    { id : Evergreen.V63.Music.SongId.SongId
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
    { from : Evergreen.V63.Music.SongId.SongId, position : Duration, since : Maybe Time.Posix }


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
