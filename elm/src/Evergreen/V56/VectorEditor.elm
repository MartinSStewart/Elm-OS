module Evergreen.V56.VectorEditor exposing (..)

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
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V49.VectorEditor.Fill
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V54.VectorEditor exposing (EditorState, Layer, Model, Node, NodeId)
import Evergreen.V55.VectorEditor.Types
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import LargeData
import Quantity


init : Model
init =
    { camera = { x = 128, y = 128 }
    , zoom = 0.4
    , state = initEditorState
    , undoable = []
    , redoable = []
    , mouse = Nothing
    , mouseDownAt = Nothing
    , panning = False
    , placing = Nothing
    , ctrl = False
    , iconSize = 32
    , saved = []
    }


initEditorState : EditorState
initEditorState =
    { layers = [ ( 0, initLayer ) ]
    , currentLayer = 0
    , selectedNodes = []
    }


initLayer : Layer
initLayer =
    { paths =
        [ [ { position = { x = 28, y = 128 }
            , handlePrevious = { x = 0, y = -100 }
            , handleNext = { x = 0, y = 100 }
            }
          , { position = { x = 228, y = 128 }
            , handlePrevious = { x = 0, y = 100 }
            , handleNext = { x = 0, y = -100 }
            }
          ]
        ]
    , color = Evergreen.V56.Color.rgb255 255 0 100
    }



-- POINTS
-- LAYERS
-- CURVES
-- DRAGGING
-- MOUSE
-- EDITING
-- VIEW
