module AsciiCollab.Cursor exposing (Cursor, bounds, move, newLine, selection, setCursor)

{-| Where typing goes and what is selected, as ascii-collab's Cursor.elm has it.
-}

import AsciiCollab.Types
import Coord exposing (Coord)


{-| `position` is the character the next one typed goes on, and `size` how far away the
other corner of the selection is (0, 0: one character). Enter goes to `startingColumn`.
-}
type alias Cursor =
    { position : Coord AsciiCollab.Types.AsciiUnit
    , startingColumn : Int
    , size : Coord AsciiCollab.Types.AsciiUnit
    }


setCursor : Coord AsciiCollab.Types.AsciiUnit -> Cursor
setCursor position =
    { position = position, startingColumn = Coord.xRaw position, size = Coord.origin }


{-| The arrow keys: with shift, the other corner of the selection stays.
-}
move : Bool -> Coord AsciiCollab.Types.AsciiUnit -> Cursor -> Cursor
move isShiftDown offset cursor =
    { cursor
        | position = Coord.plus offset cursor.position
        , size =
            if isShiftDown then
                Coord.minus offset cursor.size

            else
                Coord.origin
    }


newLine : Cursor -> Cursor
newLine cursor =
    { cursor
        | position = Coord.xy cursor.startingColumn (Coord.yRaw cursor.position + 1)
        , size = Coord.origin
    }


{-| Everything between two corners, the cursor at the second.
-}
selection : Coord AsciiCollab.Types.AsciiUnit -> Coord AsciiCollab.Types.AsciiUnit -> Cursor
selection start end =
    { position = end
    , startingColumn = min (Coord.xRaw start) (Coord.xRaw end)
    , size = Coord.minus end start
    }


bounds : Cursor -> AsciiCollab.Types.Bounds AsciiCollab.Types.AsciiUnit
bounds cursor =
    let
        other : Coord AsciiCollab.Types.AsciiUnit
        other =
            Coord.plus cursor.size cursor.position
    in
    AsciiCollab.Types.Bounds
        { min = Coord.componentMin other cursor.position
        , max = Coord.componentMax other cursor.position
        }
