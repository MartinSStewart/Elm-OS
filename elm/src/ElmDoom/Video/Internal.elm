module ElmDoom.Video.Internal exposing (Framebuffer(..), columnCount, margin, rowCount, splice)

{-| The framebuffer's representation, shared by `ElmDoom.Video` (2D drawing) and
`ElmDoom.Render.View` (the 3D view): the screen as columns of 200 palette indices each,
top to bottom. The original draws walls, sprites and patches column by column, so columns
are what both mostly change; `ElmDoom.Video.toBytes` turns them into rows.

A screen has 320 columns, as in the original, or more for a wider picture (`margin`).

-}

import Array exposing (Array)


{-| The columns, left to right, each 200 palette indices from the top.
-}
type Framebuffer
    = Framebuffer (Array (Array Int))


{-| SCREENWIDTH: the width everything 2D is laid out in.
-}
columnCount : Int
columnCount =
    320


{-| How many columns a wider screen has to the left of the 320 in its middle (and as many to their right). The 2D
drawing counts x from the middle part's left edge, so the margin's columns have x under 0 or from 320.
-}
margin : Array a -> Int
margin columns =
    (Array.length columns - columnCount) // 2


{-| SCREENHEIGHT.
-}
rowCount : Int
rowCount =
    200


{-| Rows `top` to `bottom - 1` of a whole (200-row) column replaced by `rows`, which
has that many elements: the column cut around them and put back together, which
for more than a few rows is quicker than setting them one at a time.
-}
splice : Int -> Int -> Array Int -> Array Int -> Array Int
splice top bottom rows col =
    if top == 0 && bottom == rowCount then
        rows

    else if top == 0 then
        Array.append rows (Array.slice bottom rowCount col)

    else if bottom == rowCount then
        Array.append (Array.slice 0 top col) rows

    else
        Array.append (Array.append (Array.slice 0 top col) rows) (Array.slice bottom rowCount col)
