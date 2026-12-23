module Evergreen.V58.AsciiCollab.Cursor exposing (..)

{-| Where typing goes and what is selected, as ascii-collab's Cursor.elm has it.
-}

import Evergreen.V57.Coord exposing (Coord)
import Evergreen.V58.AsciiCollab.Types
import Evergreen.V58.Coord


{-| `position` is the character the next one typed goes on, and `size` how far away the
other corner of the selection is (0, 0: one character). Enter goes to `startingColumn`.
-}
type alias Cursor =
    { position : Coord Evergreen.V58.AsciiCollab.Types.AsciiUnit
    , startingColumn : Int
    , size : Coord Evergreen.V58.AsciiCollab.Types.AsciiUnit
    }


setCursor : Coord Evergreen.V58.AsciiCollab.Types.AsciiUnit -> Cursor
setCursor position =
    { position = position, startingColumn = Evergreen.V57.Coord.xRaw position, size = Evergreen.V57.Coord.origin }
