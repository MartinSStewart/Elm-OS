module Evergreen.V50.VectorEditor exposing (..)

{-| A vector graphics editor: layers of closed shapes, each shape a loop of points joined
by cubic curves, drawn as flat triangles (VectorEditor.Fill).

Click on the canvas to add a point to the curve nearest to it, dragging to pull out its
handles. Click on a point or handle to select it (Shift adds to the selection) and drag it,
or Delete the selected points. While dragging a handle, hold Ctrl to move the point's other
handle the opposite way. The wheel zooms and the middle button drags the canvas.

Where a shape overlaps itself an even number of times it's empty (VectorEditor.Fill).

Positions on the canvas are in UI pixels from its top left corner; the points of the
drawing are in its own units, "world" coordinates, with y down like the screen.

-}

import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Image
import Evergreen.V29.Units exposing (UiPixels)
import Evergreen.V45.Sprite
import Evergreen.V46.Ui exposing (Element)
import Evergreen.V49.VectorEditor.Fill as Fill exposing (Point)
import Evergreen.V50.UiId exposing (UiId(..))
import Evergreen.V50.VectorEditor.Types as T


type alias Model =
    { isOpen : Bool

    -- The world point in the middle of the canvas, and UI pixels to a world unit.
    , camera : Point
    , zoom : Float
    , state : EditorState
    , undoable : List EditorState
    , redoable : List EditorState

    -- Where the mouse is on the canvas, if it is over it (or a button is down).
    , mouse : Maybe Point

    -- Where the left button went down, in world coordinates.
    , mouseDownAt : Maybe Point
    , panning : Bool

    -- A point being placed: it goes at `index` when the button comes up, with handles as
    -- dragged out.
    , placing : Maybe { index : NodeId, position : Point }
    , ctrl : Bool

    -- The icon preview's size, in pixels across.
    , iconSize : Int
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
    { position : Point

    -- The handles are where the curve leaves and arrives, from the position.
    , handlePrevious : Point
    , handleNext : Point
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
