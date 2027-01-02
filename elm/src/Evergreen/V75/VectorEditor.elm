module Evergreen.V75.VectorEditor exposing (..)

{-| A vector graphics editor: layers of closed shapes, each shape a loop of points joined
by cubic curves, drawn as flat triangles (VectorEditor.Fill).

Click on the canvas to add a point to the curve nearest to it, dragging (from outside the
shapes) to pull out its handles. Drag from inside a shape to move the whole shape. Click on
a point or handle to select it (Shift adds to the selection) and drag it, or Delete the
selected points. The one a press would take is highlighted. While dragging a handle, hold
Ctrl to move the point's other handle the opposite way. While dragging a point, hold Ctrl to
leave it where it is and pull out both of its handles instead. The wheel zooms and the
middle button drags the canvas.

A layer's colour is picked as in Paint (ColorPicker), and the right button picks the colour
of the shape under the mouse.

A layer has a stack of modifiers (VectorEditor.Shape), applied from the top, which make its
shape without changing its points. A Mirror leaves out what is on the far side of its line
(those points are faint) and joins the rest to its mirror image in one outline (with no point
to leave out, in place of the curve facing the line), and Copy repeats the shape with an
offset. Each has a point to drag on the canvas: the line's, and the end of the offset. A
point placed or dragged near a mirror line goes onto it, where the two halves join.

Where a shape overlaps itself an even number of times it's empty (VectorEditor.Fill).

Positions on the canvas are in UI pixels from its top left corner; the points of the
drawing are in its own units, "world" coordinates, with y down like the screen.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Evergreen.V49.VectorEditor.Fill
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V71.Ui
import Evergreen.V74.Paint.ColorSpace
import Evergreen.V74.Paint.Types
import Evergreen.V75.OneOrGreater
import Evergreen.V75.Paint.ColorSpace
import Evergreen.V75.UiId exposing (UiId)
import Evergreen.V75.VectorEditor.Shape
import Evergreen.V75.VectorEditor.Types
import LargeData exposing (LargeData)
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

    -- What shows under the tabs of the sidebar.
    , panel : Evergreen.V75.VectorEditor.Types.Panel

    -- The drawings kept with Save (newest first), as files (VectorEditor.Shape), which code
    -- can draw (Drawing.elm).
    , saved : List Evergreen.V53.Drawing.Saved
    , -- The drawing whose delete button was pressed once: pressing it again deletes it.
      deleting : Maybe String

    -- Load is on: the saved drawings are shown in the canvas' place.
    , picking : Bool

    -- What the colour sliders show, of the current layer's colour (ColorPicker.Picked).
    , space : Evergreen.V74.Paint.Types.Space
    , channels : ( Float, Float, Float )

    -- The next click, anywhere, chooses the current layer's colour (Main does it).
    , pickingColor : Bool

    -- A slider is being dragged, and what it was before is already there to undo.
    , sliding : Bool
    }


type alias EditorState =
    { -- In the order they are drawn, the last one on top.
      layers : List ( Int, Layer )
    , currentLayer : Int
    , selectedNodes : List NodeId
    }


type alias Layer =
    Evergreen.V75.VectorEditor.Shape.Layer


type alias NodeId =
    Evergreen.V75.VectorEditor.Shape.NodeId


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
    , panel = Evergreen.V75.VectorEditor.Types.PreviewPanel
    , saved = []
    , deleting = Nothing
    , picking = False
    , space = Evergreen.V74.Paint.Types.Rgb
    , channels = Evergreen.V75.Paint.ColorSpace.toChannels Evergreen.V74.Paint.Types.Rgb initLayer.color
    , pickingColor = False
    , sliding = False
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
    , color = Evergreen.V57.Color.rgb255 255 0 100
    , modifiers = []
    }



-- POINTS
-- LAYERS
-- CURVES
-- MODIFIERS' POINTS
-- DRAGGING
-- MOUSE
-- EDITING
-- COLOUR
-- MODIFIERS


newCopy : Evergreen.V75.VectorEditor.Shape.ModifierKind
newCopy =
    Evergreen.V75.VectorEditor.Shape.Copy { copies = Evergreen.V75.OneOrGreater.one, offset = { x = 60, y = 60 } }



-- VIEW
