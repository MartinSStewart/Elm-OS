module Evergreen.V71.ElmDoom.Render.Internal exposing (..)

{-| What `ElmDoom.Render.Data` builds and `ElmDoom.Render.View` draws from, shared by the
two: the WAD's tables (r\_data.c, r\_things.c), the view-size tables (r\_main.c's
R\_ExecuteSetViewSize), and what the original keeps from one frame to the next.

The original reads lumps and builds composite textures the first time it needs them
(W\_CacheLumpNum, R\_GenerateComposite); so does the renderer here, keeping them in
`Cache`, which every frame hands on to the next.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V70.ElmDoom.Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Fixed as Fixed
import Evergreen.V70.ElmDoom.Render.Mem as Mem exposing (Mem)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)


{-| The renderer's tables and its cache.
-}
type RenderData
    = RenderData Static Cache


{-| What never changes for a WAD.

  - `colormaps`: COLORMAP's 34 tables of 256 (32 light levels, invulnerability, black).
  - `textures`: by texture number.
  - `firstFlat`: the lump number of flat 0.
  - `spriteLumps`: by sprite lump number (counting from S\_START + 1).
  - `sprites`: by `ElmDoom.Info.Sprite` index, each sprite's frames.
  - `zlight`: zlight[16][128], as colormap numbers.
  - `border`: the flat R\_FillBackScreen tiles, then the bevel patches brdr\_t, b, l,
    r, tl, tr, bl, br (as lump numbers).

-}
type alias Static =
    { wad : Wad
    , gameMode : GameMode
    , colormaps : Array (Array Int)
    , textures : Array TexInfo
    , firstFlat : Int
    , spriteLumps : Array SpriteLump
    , sprites : Array (Array SpriteFrame)
    , zlight : Array (Array Int)
    , backFlat : Maybe Int
    , borderPatches : List ( String, Maybe Int )
    }


{-| A wall texture (texture\_t with r\_data.c's per-texture tables).
-}
type alias TexInfo =
    { width : Int
    , height : Int
    , widthMask : Int
    , patches : List TexPatch
    }


{-| texpatch\_t: a patch of a texture, by lump number (Nothing when PNAMES names a lump
the WAD doesn't have).
-}
type alias TexPatch =
    { originX : Int
    , originY : Int
    , lump : Maybe Int
    }


{-| A sprite lump: its lump number, and spritewidth, spriteoffset and
spritetopoffset (fixed-point).
-}
type alias SpriteLump =
    { lump : Int
    , width : Int
    , offset : Int
    , topoffset : Int
    }


{-| spriteframe\_t: one frame of a sprite, as eight rotations (all the same when
`rotate` is False): the sprite lump number of each, and whether it is drawn mirrored.
-}
type alias SpriteFrame =
    { rotate : Bool
    , lumps : Array Int
    , flips : Array Bool
    }


{-| What a frame leaves for the next one, and the memory read so far.

  - `lumps`: lumps read, by lump number.
  - `textures`: textures R\_GetColumn has been asked for: for every column it can
    return (`col & texturewidthmask`), the memory and offset it returns.
  - `flats`: flats, by lump number, 4096 bytes each.
  - `fuzzpos`: r\_draw.c's `fuzzpos`, where the next fuzz pixel reads its offset.
  - `cachedDistance`, `cachedXstep`, `cachedYstep`: r\_plane.c's row caches. R\_ClearPlanes
    only clears `cachedheight`, so a plane at the viewer's own height reuses what an
    earlier frame left in them.
  - `view`: the tables for the view size last drawn.

-}
type alias Cache =
    { lumps : Lumps
    , textures : Textures
    , flats : Flats
    , fuzzpos : Int
    , cachedDistance : Array Int
    , cachedXstep : Array Int
    , cachedYstep : Array Int
    , view : View
    }


{-| What is made from the WAD again when it is needed has names here, and what each is before that: Elm OS
doesn't save those types with the game (tools/wire).
-}
type alias Lumps =
    Dict Int Mem


noLumps : Lumps
noLumps =
    Dict.empty


type alias Textures =
    Dict Int (Array Source)


noTextures : Textures
noTextures =
    Dict.empty


type alias Flats =
    Dict Int (Array Int)


noFlats : Flats
noFlats =
    Dict.empty


type alias View =
    Maybe ViewSize


noView : View
noView =
    Nothing


noStatic : Static
noStatic =
    { wad = Wad.noWad
    , gameMode = Shareware
    , colormaps = Array.empty
    , textures = Array.empty
    , firstFlat = 0
    , spriteLumps = Array.empty
    , sprites = Array.empty
    , zlight = Array.empty
    , backFlat = Nothing
    , borderPatches = []
    }


{-| Where a column's bytes are: R\_GetColumn's pointer, as a block and an offset.
-}
type alias Source =
    { mem : Mem
    , offset : Int
    }



-- VIEW SIZE


{-| The globals R\_ExecuteSetViewSize, R\_InitBuffer and R\_InitTextureMapping set.
`scalelight` holds colormap numbers.
-}
type alias ViewSize =
    { blocks : Int
    , detailshift : Int
    , -- How wide the screen is: 320, or more for a wider picture.
      screenWidth : Int
    , scaledviewwidth : Int
    , viewwidth : Int
    , viewheight : Int
    , centerx : Int
    , centery : Int
    , centerxfrac : Int
    , centeryfrac : Int
    , projection : Int
    , viewwindowx : Int
    , viewwindowy : Int
    , viewangletox : Array Int
    , xtoviewangle : Array Int
    , clipangle : Int
    , pspritescale : Int
    , pspriteiscale : Int
    , yslope : Array Int
    , distscale : Array Int
    , scalelight : Array (Array Int)
    }



-- LAZY MEMORY
