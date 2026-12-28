module Evergreen.V70.ElmDoom.Data exposing (..)

{-| The WAD's wall textures and flats, by number (r\_data.c's tables): the game refers
to them by these numbers, and the renderer draws them.

  - `textures`: TEXTURE1 then TEXTURE2, in order; a texture's number is its position.
    Each is put together from patches (PNAMES).
  - `flats`: the lumps between F\_START and F\_END, in order; a flat's number is its
    position there.

@docs Data, Texture, TexturePatch, Anim
@docs textureNumForName, checkTextureNumForName, flatNumForName, textureHeight
@docs empty

-}

import Array exposing (Array)
import Dict exposing (Dict)
import Evergreen.V70.ElmDoom.Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Fixed as Fixed exposing (Fixed)


{-| What the WAD gives the game, besides maps. `skyFlatNum` is F\_SKY1's number.
`switchList` is p\_switch.c's `switchlist[]` after P\_InitSwitchList: texture numbers
in pairs (off, on), for the switches this game mode has. `anims` is P\_InitPicAnims'
list.
-}
type alias Data =
    { gameMode : GameMode
    , textures : Array Texture
    , textureNums : Dict String Int
    , flats : Array String
    , flatNums : Dict String Int
    , skyFlatNum : Int
    , switchList : Array Int
    , anims : List Anim
    }


{-| `Wad.noWad`'s: Elm OS doesn't save it with the game (tools/wire).
-}
empty : Data
empty =
    { gameMode = Shareware
    , textures = Array.empty
    , textureNums = Dict.empty
    , flats = Array.empty
    , flatNums = Dict.empty
    , skyFlatNum = 0
    , switchList = Array.empty
    , anims = []
    }


{-| anim\_t (p\_spec.c): an animated texture or flat, cycling through `numpics`
numbers from `basepic`, `speed` tics each. P\_InitPicAnims builds the list from the
animations whose first and last frames the WAD has.
-}
type alias Anim =
    { istexture : Bool
    , picnum : Int
    , basepic : Int
    , numpics : Int
    , speed : Int
    }


{-| A wall texture: its name, size in pixels and the patches drawn into it.
-}
type alias Texture =
    { name : String
    , width : Int
    , height : Int
    , patches : List TexturePatch
    }


{-| One patch of a texture: where it goes, and the patch lump's name (from PNAMES).
-}
type alias TexturePatch =
    { originX : Int
    , originY : Int
    , patch : String
    }
