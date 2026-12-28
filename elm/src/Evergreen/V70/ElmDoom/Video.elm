module Evergreen.V70.ElmDoom.Video exposing (..)

{-| The screen and drawing on it (v\_video.c): a 320 × 200 framebuffer of palette
indices, patches (the WAD's picture format), and the primitives everything 2D is drawn
with: patches, tiled flats, rectangles, single pixels. The 3D view is drawn into the
same framebuffer by `ElmDoom.Render.View`.

Drawing clips to the screen where the original would stop with "Bad V\_DrawPatch"
(it never does in the game itself).

@docs Framebuffer, Patch, width, height
@docs blank, patch, patchSize
@docs drawPatch, drawPatchFlipped, drawPatchTranslated, tileFlat, fill, plot, copyRect
@docs pixel, toBytes, fromBytes, columns

-}

import Array exposing (Array)
import Bytes exposing (Bytes, Endianness(..))
import Bytes.Decode as D
import Bytes.Encode as E
import Evergreen.V70.ElmDoom.Video.Internal as Internal


{-| A 320 × 200 screen of palette indices. (It is kept as columns, the way the
original draws most things; `toBytes` gives it row by row.)
-}
type alias Framebuffer =
    Internal.Framebuffer


{-| A decoded patch (patch\_t): its header and, for each column, its posts (a run of
pixels starting `top` rows down, kept as an array so a post goes onto the screen as
one piece).
-}
type Patch
    = Patch
        { width : Int
        , height : Int
        , leftoffset : Int
        , topoffset : Int
        , columns : Array (List Post)
        }


type alias Post =
    { top : Int
    , pixels : Array Int
    }



-- PATCHES
-- DRAWING
