module MidiSongs exposing (caveStory, caveStoryEasy)

{-| The .mid files of the songs built into the MIDI app (MidiViewer.Songs), from elm/assets/files.

Not under Elm OS's MIT license: see THIRD\_PARTY.md.

-}

import AssetFiles
import Bytes exposing (Bytes)


caveStory : Bytes
caveStory =
    AssetFiles.cave_story_piano_mid


caveStoryEasy : Bytes
caveStoryEasy =
    AssetFiles.cave_story_piano_easy_mid
