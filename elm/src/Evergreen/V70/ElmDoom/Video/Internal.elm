module Evergreen.V70.ElmDoom.Video.Internal exposing (..)

{-| The framebuffer's representation, shared by `ElmDoom.Video` (2D drawing) and
`ElmDoom.Render.View` (the 3D view): the 320 × 200 screen as 320 columns of 200 palette
indices each, top to bottom. The original draws walls, sprites and patches column by
column, so columns are what both mostly change; `ElmDoom.Video.toBytes` turns them into
rows.
-}

import Array exposing (Array)


{-| 320 columns, left to right, each 200 palette indices from the top.
-}
type Framebuffer
    = Framebuffer (Array (Array Int))
