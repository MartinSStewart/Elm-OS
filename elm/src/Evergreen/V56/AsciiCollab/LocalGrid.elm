module Evergreen.V56.AsciiCollab.LocalGrid exposing (..)

{-| ascii-collab's LocalModel and LocalGrid: the grid as the server last said it was,
and the changes made here that the server hasn't sent back yet, applied on top. When
the server sends a change back it is dropped from the local ones, so each counts once.
-}

import Dict exposing (Dict)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V56.AsciiCollab.Types
import Evergreen.V56.Coord
import SeqSet exposing (SeqSet)


type alias LocalGrid =
    { grid : Evergreen.V56.AsciiCollab.Types.Grid
    , undoHistory : List (Dict ( Int, Int ) Int)
    , redoHistory : List (Dict ( Int, Int ) Int)
    , user : Evergreen.V56.AsciiCollab.Types.UserId
    , hiddenUsers : SeqSet Evergreen.V56.AsciiCollab.Types.UserId
    , adminHiddenUsers : SeqSet Evergreen.V56.AsciiCollab.Types.UserId
    , viewBounds : Evergreen.V56.AsciiCollab.Types.Bounds Evergreen.V56.AsciiCollab.Types.CellUnit
    , undoCurrent : Dict ( Int, Int ) Int
    }


{-| `model` is the server's grid; `localModel` is that with `localMsgs` applied.
-}
type alias LocalModel =
    { localMsgs : List Evergreen.V56.AsciiCollab.Types.Change
    , localModel : LocalGrid
    , model : LocalGrid
    }
