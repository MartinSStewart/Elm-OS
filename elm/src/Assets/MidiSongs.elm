module Assets.MidiSongs exposing (caveStory, caveStoryEasy)

{-| Written by tools/wire: the values of elm/assets' MidiSongs, made when the program was
built, each read from its file the first time it is used.
-}

import AssetKeys
import Bytes
import LargeData exposing (LargeData)
import Wire


{-| elm/assets' MidiSongs.caveStory (structure 2133968088).
-}
caveStory : LargeData Bytes.Bytes
caveStory =
    Wire.asset "Bytes.Bytes" Wire.fail AssetKeys.k_MidiSongs_caveStory


{-| elm/assets' MidiSongs.caveStoryEasy (structure 2133968088).
-}
caveStoryEasy : LargeData Bytes.Bytes
caveStoryEasy =
    Wire.asset "Bytes.Bytes" Wire.fail AssetKeys.k_MidiSongs_caveStoryEasy
