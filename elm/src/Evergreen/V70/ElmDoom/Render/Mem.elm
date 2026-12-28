module Evergreen.V70.ElmDoom.Render.Mem exposing (..)

{-| A block of bytes the renderer reads from as the C source reads memory: a patch
lump, a composed texture. The original's column drawers read wherever their
pointers lead, past the end of a column and into whatever follows it (the next
post's header, the next column of a texture), so the renderer keeps lumps whole and
reads them by offset.

Two bytes are packed into each `Int` (the low byte first), which keeps the arrays
small and every element a small integer under every backend. Reading outside the
block gives 0 (the original would read whatever memory lay there).

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes, Endianness(..))
import Bytes.Decode as D


{-| Packed bytes: element i holds bytes 2i (low) and 2i + 1 (high).
-}
type alias Mem =
    Array Int
