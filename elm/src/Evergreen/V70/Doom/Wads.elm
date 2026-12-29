module Evergreen.V70.Doom.Wads exposing (..)

{-| The WADs (Doom's game data) the app offers, none of which come with Elm OS, and getting a WAD out of what was
downloaded.
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Evergreen.V70.ElmDoom.Wad
import LargeData exposing (LargeData)


{-| A file that was downloaded, a WAD or a zip file with one in it. `file` is as an Offer's, and `patches` the WAD it
patches.
-}
type alias Packed =
    { download : LargeData Bytes, file : String, patches : Maybe (LargeData Bytes) }
