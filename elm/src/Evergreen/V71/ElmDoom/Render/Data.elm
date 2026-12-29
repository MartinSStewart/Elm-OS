module Evergreen.V71.ElmDoom.Render.Data exposing (..)

{-| What the 3D view is drawn from (r\_data.c, r\_sky.c, r\_things.c's R\_InitSprites, r\_draw.c's translation tables): composed wall textures and their column lookups, flats, COLORMAP, sprite definitions with their rotations, the fuzz table. Built once per WAD.

Like the original, the renderer reads a lump, and composes a texture made of several
patches, the first time a frame needs it; a `RenderData` carries what it has read so
far from frame to frame (`ElmDoom.Render.View.render` gives back the new one), with the
little the original keeps between frames (`fuzzpos`, the plane row caches).

@docs RenderData, load, prepareView, restore


# Reading ahead

@docs Precache, precacheLevel, precacheWeight, precache

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Endianness(..))
import Bytes.Decode as D
import Dict
import Evergreen.V70.ElmDoom.Data exposing (Data)
import Evergreen.V70.ElmDoom.Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Fixed as Fixed
import Evergreen.V70.ElmDoom.Info.Sprite as Sprite
import Evergreen.V70.ElmDoom.Render.Mem as Mem
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V70.ElmDoom.World exposing (World)
import Evergreen.V71.ElmDoom.Render.Internal as Internal exposing (SpriteFrame, SpriteLump)
import Set


{-| The renderer's tables.
-}
type alias RenderData =
    Internal.RenderData



-- PRECACHING


{-| Something to read ahead of the frames that need it, and roughly how much work
that is (a few thousand bytes read or composed is 1).
-}
type Precache
    = Precache Item Int


{-| A flat (by lump number), a wall texture (composed), or a sprite lump.
-}
type Item
    = Flat Int
    | Texture Int
    | Lump Int
