module MidiViewer.Songs exposing (Song, builtIn)

{-| Songs built into the MIDI app. Their .mid files are in elm/assets/files, made into assets
(elm/assets/MidiSongs.elm), so they stay on disk until a song is opened.

Not under Elm OS's MIT license: see THIRD\_PARTY.md.

-}

import Assets.MidiSongs
import Bytes exposing (Bytes)
import LargeData exposing (LargeData)


type alias Song =
    { name : String
    , author : String
    , file : LargeData Bytes
    }


builtIn : List Song
builtIn =
    [ { name = "Cave Story (piano)"
      , author = "chj200202"
      , file = Assets.MidiSongs.caveStory
      }
    , { name = "Cave Story (piano easy)"
      , author = "touchstone"
      , file = Assets.MidiSongs.caveStoryEasy
      }
    ]
