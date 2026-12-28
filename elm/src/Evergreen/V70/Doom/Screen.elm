module Evergreen.V70.Doom.Screen exposing (..)

{-| Doom's screen as an Image (Image.elm) for the window to draw. A pixel of it is a number, which the WAD's
palettes give a colour.
-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Evergreen.V64.Image exposing (Image)
import Evergreen.V70.ElmDoom.Video
import Evergreen.V70.ElmDoom.Wad


{-| Of each number, 0xRRGGBBAA. `palette` and `gamma` are what they were made for.
-}
type alias Colors =
    { palette : Int, gamma : Int, table : Array Int }
