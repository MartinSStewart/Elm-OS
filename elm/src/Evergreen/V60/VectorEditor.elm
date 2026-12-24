module Evergreen.V60.VectorEditor exposing (..)

{-| A vector graphics editor: layers of closed shapes, each shape a loop of points joined
by cubic curves, drawn as flat triangles (VectorEditor.Fill).

Click on the canvas to add a point to the curve nearest to it, dragging (from outside the
shapes) to pull out its handles. Drag from inside a shape to move the whole shape. Click on
a point or handle to select it (Shift adds to the selection) and drag it, or Delete the
selected points. While dragging a handle, hold Ctrl to move the point's other handle the
opposite way. While dragging a point, hold Ctrl to leave it where it is and pull out both of
its handles instead. The wheel zooms and the middle button drags the canvas.

Where a shape overlaps itself an even number of times it's empty (VectorEditor.Fill).

Positions on the canvas are in UI pixels from its top left corner; the points of the
drawing are in its own units, "world" coordinates, with y down like the screen.

-}

import Bytes
import Bytes.Decode
import Bytes.Encode
import Evergreen.V49.VectorEditor.Fill
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V60.Ui
import Evergreen.V60.UiId exposing (UiId)
import Evergreen.V60.VectorEditor.Types
import LargeData
import Quantity


type alias Model =
    { -- The world point in the middle of the canvas, and UI pixels to a world unit.
      camera : Evergreen.V49.VectorEditor.Fill.Point
    , zoom : Float
    , state : EditorState
    , undoable : List EditorState
    , redoable : List EditorState

    -- Where the mouse is on the canvas, if it is over it (or a button is down).
    , mouse : Maybe Evergreen.V49.VectorEditor.Fill.Point

    -- Where the left button went down, in world coordinates.
    , mouseDownAt : Maybe Evergreen.V49.VectorEditor.Fill.Point
    , panning : Bool

    -- A point being placed: it goes at `index` when the button comes up, with handles as
    -- dragged out.
    , placing : Maybe { index : NodeId, position : Evergreen.V49.VectorEditor.Fill.Point }
    , ctrl : Bool

    -- The size of the tiles in the preview, in UI pixels across.
    , iconSize : Int

    -- The drawings kept with Save (newest first), as files (VectorEditor.Shape), which code
    -- can draw (Drawing.elm).
    , saved : List Evergreen.V53.Drawing.Saved
    , -- The drawing whose delete button was pressed once: pressing it again deletes it.
      deleting : Maybe String
    }


type alias EditorState =
    { -- In the order they are drawn, the last one on top.
      layers : List ( Int, Layer )
    , currentLayer : Int
    , selectedNodes : List NodeId
    }


type alias Layer =
    { paths : List (List Node)
    , color : Color
    }


type alias Node =
    { position : Evergreen.V49.VectorEditor.Fill.Point

    -- The handles are where the curve leaves and arrives, from the position.
    , handlePrevious : Evergreen.V49.VectorEditor.Fill.Point
    , handleNext : Evergreen.V49.VectorEditor.Fill.Point
    }


type alias NodeId =
    { pathIndex : Int, nodeIndex : Int }



-- POINTS
-- LAYERS
-- CURVES
-- DRAGGING
-- MOUSE
-- EDITING
-- VIEW
