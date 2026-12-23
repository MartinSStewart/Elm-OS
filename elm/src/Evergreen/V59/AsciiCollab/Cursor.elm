module Evergreen.V59.AsciiCollab.Cursor exposing (..)

{-| Where typing goes and what is selected, as ascii-collab's Cursor.elm has it.
-}

import Evergreen.V59.AsciiCollab.Types
import Evergreen.V59.Coord exposing (Coord)


{-| `position` is the character the next one typed goes on, and `size` how far away the
other corner of the selection is (0, 0: one character). Enter goes to `startingColumn`.
-}
type alias Cursor =
    { position : Coord Evergreen.V59.AsciiCollab.Types.AsciiUnit
    , startingColumn : Int
    , size : Coord Evergreen.V59.AsciiCollab.Types.AsciiUnit
    }
