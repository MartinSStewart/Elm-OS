module Evergreen.V70.ElmDoom.Gfx exposing (..)

{-| The 2D pictures the game shell draws (the menus, the title pages, the pause sign)
and the small font (hu\_font, the STCFN lumps), decoded once from the WAD, and
V\_DrawPatch as linuxdoom-1.10 calls it: with RANGECHECK on, a patch that would go
past an edge of the screen is not drawn at all ("Patch at ... exceeds LFB").

@docs Gfx, load, patch, draw, drawPatch
@docs fontStart, fontSize, fontChar, fontHeight, stringWidth, stringHeight, writeText
@docs empty

-}

import Array exposing (Array)
import Dict exposing (Dict)
import Evergreen.V70.ElmDoom.Video as Video exposing (Framebuffer, Patch)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)


{-| Decoded patches by lump name, and the font.
-}
type Gfx
    = Gfx
        { patches : Dict String Patch
        , font : Array (Maybe Patch)
        }


{-| None: Elm OS doesn't save them with the game (tools/wire).
-}
empty : Gfx
empty =
    Gfx { patches = Dict.empty, font = Array.empty }



-- THE FONT
