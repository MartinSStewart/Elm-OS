module VectorEditor exposing
    ( EditorState
    , Layer
    , Model
    , Modifiers
    , NodeId
    , OutMsg(..)
    , Pictures
    , Screen
    , audio
    , chooseColor
    , colorAt
    , endPan
    , init
    , mouseDown
    , mouseMoved
    , mouseUp
    , nameStyle
    , onAppClose
    , onAppOpen
    , onCanvas
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , panelWidth
    , scrolledBy
    , setCtrl
    , startPan
    , view
    , wheel
    , windowSizes
    )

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

import App
import Bytes exposing (Bytes)
import Bytes.Encode
import Color exposing (Color)
import ColorPicker
import Coord exposing (Coord)
import Drawing
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import OneOrGreater
import Paint.ColorSpace
import Paint.Types
import Quantity
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import VectorEditor.Fill
import VectorEditor.Shape
import VectorEditor.Types


type alias Model =
    { -- The world point in the middle of the canvas, and UI pixels to a world unit.
      camera : VectorEditor.Fill.Point
    , zoom : Float
    , state : EditorState
    , undoable : List EditorState
    , redoable : List EditorState

    -- Where the mouse is on the canvas, if it is over it (or a button is down).
    , mouse : Maybe VectorEditor.Fill.Point

    -- Where the left button went down, in world coordinates.
    , mouseDownAt : Maybe VectorEditor.Fill.Point
    , panning : Bool

    -- A point being placed: it goes at `index` when the button comes up, with handles as
    -- dragged out.
    , placing : Maybe { index : NodeId, position : VectorEditor.Fill.Point }
    , ctrl : Bool

    -- The size of the tiles in the preview, in UI pixels across.
    , iconSize : Int

    -- What shows under the tabs of the sidebar.
    , panel : VectorEditor.Types.Panel

    -- The drawings kept with Save (newest first), as files (VectorEditor.Shape), which code
    -- can draw (Drawing.elm).
    , saved : List Drawing.Saved
    , -- The drawing whose delete button was pressed once: pressing it again deletes it.
      deleting : Maybe String

    -- Load is on: the saved drawings are shown in the canvas' place.
    , picking : Bool

    -- What the colour sliders show, of the current layer's colour (ColorPicker.Picked).
    , space : Paint.Types.Space
    , channels : ( Float, Float, Float )

    -- The next click, anywhere, chooses the current layer's colour (Main does it).
    , pickingColor : Bool

    -- A slider is being dragged, and what it was before is already there to undo.
    , sliding : Bool
    }


{-| What drawing small pictures takes: last frame's `Ui.lazy` elements, and the display's scale.
-}
type alias Screen =
    { lazyCache : Ui.LazyCache UiId, uiScale : Units.UiScale }


type alias EditorState =
    { -- In the order they are drawn, the last one on top.
      layers : List ( Int, Layer )
    , currentLayer : Int
    , selectedNodes : List NodeId
    }


type alias Layer =
    VectorEditor.Shape.Layer


type alias Node =
    VectorEditor.Shape.Node


type alias NodeId =
    VectorEditor.Shape.NodeId


type DragType
    = CenterPoint
    | NextHandle
    | PreviousHandle
      -- The whole of the current layer's shape, from inside it.
    | WholeShape
      -- A modifier's point (`modifierHandles`).
    | ModifierPoint VectorEditor.Types.ModifierIndex


type alias Dragging =
    { offset : VectorEditor.Fill.Point, dragType : DragType }


{-| What a press would grab: a node's point or one of its handles, or a modifier's point
(which has no node).
-}
type alias Target =
    { dragType : DragType, node : Maybe NodeId }


type alias Modifiers =
    { ctrl : Bool, shift : Bool }


sidebarWidth : Int
sidebarWidth =
    240


{-| How wide the inside of the section under the sidebar's tabs is.
-}
panelWidth : Int
panelWidth =
    sidebarWidth - 2 * (panelPad + 2)


{-| Between that section's border (2 wide) and what is in it.
-}
panelPad : Int
panelPad =
    4


gap : Int
gap =
    6


{-| How near (UI pixels) the mouse must be to a point, a handle or a modifier's point to
take it.
-}
grabReach : Float
grabReach =
    14


{-| How near (UI pixels) to a mirror line a point being placed or dragged goes onto it.
-}
snapReach : Float
snapReach =
    8


{-| How far (UI pixels) the mouse moves from where it went down inside a shape before that
drags the shape, rather than being a click that adds a point.
-}
shapeDragStart : Float
shapeDragStart =
    4


minZoom : Float
minZoom =
    0.01


maxZoom : Float
maxZoom =
    50


zoomStep : Float
zoomStep =
    1.2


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
    , panel = VectorEditor.Types.PreviewPanel
    , saved = []
    , deleting = Nothing
    , picking = False
    , space = Paint.Types.Rgb
    , channels = Paint.ColorSpace.toChannels Paint.Types.Rgb initLayer.color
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
    , color = Color.rgb255 255 0 100
    , modifiers = []
    }



-- POINTS


add : VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
add a b =
    { x = a.x + b.x, y = a.y + b.y }


sub : VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
sub a b =
    { x = a.x - b.x, y = a.y - b.y }


neg : VectorEditor.Fill.Point -> VectorEditor.Fill.Point
neg a =
    { x = -a.x, y = -a.y }


distance : VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> Float
distance a b =
    sqrt ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)


toPoint : Coord Units.UiPixels -> VectorEditor.Fill.Point
toPoint coord =
    { x = toFloat (Coord.xRaw coord), y = toFloat (Coord.yRaw coord) }


canvasWidthAndHeight : Coord Units.UiPixels -> ( Float, Float )
canvasWidthAndHeight windowSize =
    let
        box =
            boxSize windowSize
    in
    ( toFloat (Coord.xRaw box), toFloat (Coord.yRaw box) )


screenToWorld : Coord Units.UiPixels -> Model -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
screenToWorld windowSize model screen =
    let
        ( width, height ) =
            canvasWidthAndHeight windowSize
    in
    { x = model.camera.x + (screen.x - width / 2) / model.zoom
    , y = model.camera.y + (screen.y - height / 2) / model.zoom
    }


worldToScreen : ( Float, Float ) -> Model -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
worldToScreen ( width, height ) model world =
    { x = (world.x - model.camera.x) * model.zoom + width / 2
    , y = (world.y - model.camera.y) * model.zoom + height / 2
    }



-- LAYERS


{-| The current layer, or the first if the current one is gone.
-}
getLayer : EditorState -> ( Int, Layer )
getLayer state =
    case List.filter (\( id, _ ) -> id == state.currentLayer) state.layers of
        found :: _ ->
            found

        [] ->
            List.head state.layers |> Maybe.withDefault ( 0, initLayer )


setLayer : Layer -> EditorState -> EditorState
setLayer layer state =
    let
        ( id, _ ) =
            getLayer state
    in
    if List.any (\( other, _ ) -> other == id) state.layers then
        { state
            | layers =
                List.map
                    (\( other, old ) ->
                        if other == id then
                            ( id, layer )

                        else
                            ( other, old )
                    )
                    state.layers
        }

    else
        { state | layers = [ ( id, layer ) ] }


addState : EditorState -> Model -> Model
addState state model =
    { model
        | state = state
        , undoable = model.state :: model.undoable |> List.take 50
        , redoable = []
    }


{-| Keeps the drawing under a name (or "Drawing 1" and so on with none), in place of the
drawing with that name if there is one.
-}
save : String -> Model -> Model
save typedName model =
    let
        name : String
        name =
            if String.isEmpty (String.trim typedName) then
                nextName 1 model.saved

            else
                String.trim typedName

        saved : Drawing.Saved
        saved =
            Drawing.save name
                { width = round VectorEditor.Shape.frame.size, height = round VectorEditor.Shape.frame.size }
                (Bytes.Encode.encode
                    (Bytes.Encode.string (VectorEditor.Shape.encode (List.map Tuple.second model.state.layers)))
                )
    in
    { model | saved = saved :: List.filter (\other -> other.name /= name) model.saved }


nextName : Int -> List Drawing.Saved -> String
nextName n saved =
    if n <= List.length saved && List.any (\other -> other.name == "Drawing " ++ String.fromInt n) saved then
        nextName (n + 1) saved

    else
        "Drawing " ++ String.fromInt n


{-| Makes a saved drawing, or one of elm/assets, the one being edited, which can be undone.
-}
openSaved : String -> Model -> Model
openSaved name model =
    case Drawing.fileNamed Drawing.Vector name model.saved |> Maybe.andThen Drawing.vectorLayers of
        Just (first :: rest) ->
            addState
                { layers = List.indexedMap Tuple.pair (first :: rest)
                , currentLayer = 0
                , selectedNodes = []
                }
                { model | picking = False }

        _ ->
            model


addLayer : Layer -> Model -> Model
addLayer layer model =
    let
        state =
            model.state

        id =
            List.foldl (\( other, _ ) highest -> max other highest) 0 state.layers + 1
    in
    addState
        { state | layers = state.layers ++ [ ( id, layer ) ], currentLayer = id, selectedNodes = [] }
        model


{-| Swaps the layer with the one above it (later in the list) or below it.
-}
moveLayer : Bool -> Int -> Model -> Model
moveLayer up id model =
    let
        state =
            model.state

        swap layers =
            case layers of
                a :: b :: rest ->
                    if up && Tuple.first a == id then
                        b :: a :: rest

                    else if not up && Tuple.first b == id then
                        b :: a :: rest

                    else
                        a :: swap (b :: rest)

                _ ->
                    layers
    in
    addState { state | layers = swap state.layers } model



-- CURVES


type alias Nearest =
    { pathIndex : Int, nodeIndex : Int, position : VectorEditor.Fill.Point, distance : Float }


{-| Where a node added in the curve between two nodes of a shape goes (before the node at
this place in its path), if either of them is a node that is edited. Nothing for a curve
that a modifier made.
-}
insertion : VectorEditor.Shape.Origin -> VectorEditor.Shape.Origin -> Maybe NodeId
insertion a b =
    let
        after id =
            { id | nodeIndex = id.nodeIndex + 1 }
    in
    case a of
        VectorEditor.Shape.Original id ->
            Just (after id)

        VectorEditor.Shape.OnMirrorLine id ->
            -- The curve from a point on a mirror line to its image is a mirrored one.
            case b of
                VectorEditor.Shape.Original other ->
                    Just other

                VectorEditor.Shape.OnMirrorLine _ ->
                    Just (after id)

                VectorEditor.Shape.Image ->
                    Nothing

        VectorEditor.Shape.Image ->
            case b of
                VectorEditor.Shape.Original other ->
                    Just other

                VectorEditor.Shape.OnMirrorLine _ ->
                    Nothing

                VectorEditor.Shape.Image ->
                    Nothing


{-| The curves of the paths that a node could be added in, each with where it would go.
-}
curves : Float -> List (List VectorEditor.Shape.Traced) -> List ( NodeId, List VectorEditor.Fill.Point )
curves zoom paths =
    List.concatMap
        (\path ->
            List.map2
                (\a b ->
                    insertion a.origin b.origin
                        |> Maybe.map
                            (\at ->
                                ( at, VectorEditor.Shape.curvePoints zoom a.node b.node ++ [ b.node.position ] )
                            )
                )
                path
                (List.drop 1 path ++ List.take 1 path)
                |> List.filterMap identity
        )
        paths


{-| The point of the current layer's curves nearest to a point, and where a node added there
goes. It looks at the curves of the shape as the mirrors make it, or of the nodes' own paths
if the mirrors leave none of those.
-}
nearest : Float -> VectorEditor.Fill.Point -> Layer -> Maybe Nearest
nearest zoom point layer =
    let
        shown =
            VectorEditor.Shape.traced layer.modifiers layer.paths
                |> List.take 1
                |> List.concatMap (curves zoom)

        candidates =
            if List.isEmpty shown then
                VectorEditor.Shape.traced [] layer.paths |> List.concatMap (curves zoom)

            else
                shown
    in
    List.filterMap
        (\( at, polyline ) ->
            nearestOnPolyline point polyline
                |> Maybe.map
                    (\found ->
                        { pathIndex = at.pathIndex
                        , nodeIndex = at.nodeIndex
                        , position = found.position
                        , distance = found.distance
                        }
                    )
        )
        candidates
        |> List.foldl
            (\found best ->
                case best of
                    Just b ->
                        if found.distance < b.distance then
                            Just found

                        else
                            best

                    Nothing ->
                        Just found
            )
            Nothing


nearestOnPolyline :
    VectorEditor.Fill.Point
    -> List VectorEditor.Fill.Point
    -> Maybe { position : VectorEditor.Fill.Point, distance : Float }
nearestOnPolyline point polyline =
    case polyline of
        first :: ((second :: _) as rest) ->
            let
                here =
                    nearestOnSegment point first second
            in
            case nearestOnPolyline point rest of
                Just later ->
                    if later.distance < here.distance then
                        Just later

                    else
                        Just here

                Nothing ->
                    Just here

        [ only ] ->
            Just { position = only, distance = distance point only }

        [] ->
            Nothing


nearestOnSegment :
    VectorEditor.Fill.Point
    -> VectorEditor.Fill.Point
    -> VectorEditor.Fill.Point
    -> { position : VectorEditor.Fill.Point, distance : Float }
nearestOnSegment point a b =
    let
        along =
            sub b a

        lengthSquared =
            along.x * along.x + along.y * along.y

        t =
            if lengthSquared == 0 then
                0

            else
                clamp 0 1 (((point.x - a.x) * along.x + (point.y - a.y) * along.y) / lengthSquared)

        position =
            { x = a.x + t * along.x, y = a.y + t * along.y }
    in
    { position = position, distance = distance point position }



-- MODIFIERS' POINTS


{-| The point of an enabled modifier that is dragged, and what it is drawn from: a Mirror's
line goes through `at`, and a Copy's offset runs from `from`, the middle of what it copies,
to `at`.
-}
type alias ModifierHandle =
    { index : VectorEditor.Types.ModifierIndex
    , from : VectorEditor.Fill.Point
    , at : VectorEditor.Fill.Point
    , kind : VectorEditor.Shape.ModifierKind
    }


{-| The middle of the shape that the modifiers before the one at this place make.
-}
middleBefore : Int -> Layer -> VectorEditor.Fill.Point
middleBefore index layer =
    VectorEditor.Shape.traced (List.take index layer.modifiers) layer.paths
        |> List.concat
        |> List.concat
        |> List.map (\traced -> traced.node.position)
        |> VectorEditor.Shape.middle


modifierHandles : Layer -> List ModifierHandle
modifierHandles layer =
    List.indexedMap
        (\index modifier ->
            if modifier.enabled then
                Just
                    (case modifier.kind of
                        VectorEditor.Shape.Mirror mirrorLine ->
                            { index = VectorEditor.Types.ModifierIndex index
                            , from = mirrorLine.point
                            , at = mirrorLine.point
                            , kind = modifier.kind
                            }

                        VectorEditor.Shape.Copy copy ->
                            let
                                from =
                                    middleBefore index layer
                            in
                            { index = VectorEditor.Types.ModifierIndex index
                            , from = from
                            , at = add from copy.offset
                            , kind = modifier.kind
                            }
                    )

            else
                Nothing
        )
        layer.modifiers
        |> List.filterMap identity



-- DRAGGING


isSelected : EditorState -> NodeId -> Bool
isSelected state index =
    List.member index state.selectedNodes


{-| One of the selected nodes as it is while its point or a handle is dragged. `place` puts
a dragged point where it goes (onto a mirror line it is near).
-}
dragNode : Bool -> (VectorEditor.Fill.Point -> VectorEditor.Fill.Point) -> Dragging -> Node -> Node
dragNode ctrl place dragging node =
    case dragging.dragType of
        CenterPoint ->
            if ctrl && dragging.offset /= { x = 0, y = 0 } then
                -- Like placing a point: the handle it arrives by follows the mouse.
                { node | handlePrevious = dragging.offset, handleNext = neg dragging.offset }

            else
                { node | position = place (add node.position dragging.offset) }

        NextHandle ->
            let
                handleNext =
                    add node.handleNext dragging.offset
            in
            { node
                | handleNext = handleNext
                , handlePrevious =
                    if ctrl then
                        neg handleNext

                    else
                        node.handlePrevious
            }

        PreviousHandle ->
            let
                handlePrevious =
                    add node.handlePrevious dragging.offset
            in
            { node
                | handlePrevious = handlePrevious
                , handleNext =
                    if ctrl then
                        neg handlePrevious

                    else
                        node.handleNext
            }

        WholeShape ->
            node

        ModifierPoint _ ->
            node


dragModifier : VectorEditor.Fill.Point -> VectorEditor.Shape.Modifier -> VectorEditor.Shape.Modifier
dragModifier offset modifier =
    case modifier.kind of
        VectorEditor.Shape.Mirror mirrorLine ->
            { modifier | kind = VectorEditor.Shape.Mirror { mirrorLine | point = add mirrorLine.point offset } }

        VectorEditor.Shape.Copy copy ->
            { modifier | kind = VectorEditor.Shape.Copy { copy | offset = add copy.offset offset } }


{-| The current layer as it is while something of it is dragged.
-}
dragLayer : Bool -> Float -> EditorState -> Dragging -> Layer -> Layer
dragLayer ctrl zoom state dragging layer =
    let
        -- One point dragged alone goes onto a mirror line it is near.
        place : VectorEditor.Fill.Point -> VectorEditor.Fill.Point
        place point =
            case state.selectedNodes of
                [ _ ] ->
                    VectorEditor.Shape.snapToMirrors (snapReach / zoom) layer.modifiers point

                _ ->
                    point

        dragNodes : () -> Layer
        dragNodes () =
            { layer
                | paths =
                    List.indexedMap
                        (\pathIndex path ->
                            List.indexedMap
                                (\nodeIndex node ->
                                    if isSelected state { pathIndex = pathIndex, nodeIndex = nodeIndex } then
                                        dragNode ctrl place dragging node

                                    else
                                        node
                                )
                                path
                        )
                        layer.paths
            }
    in
    case dragging.dragType of
        WholeShape ->
            VectorEditor.Shape.move dragging.offset layer

        ModifierPoint (VectorEditor.Types.ModifierIndex index) ->
            { layer
                | modifiers =
                    List.indexedMap
                        (\i modifier ->
                            if i == index then
                                dragModifier dragging.offset modifier

                            else
                                modifier
                        )
                        layer.modifiers
            }

        CenterPoint ->
            dragNodes ()

        NextHandle ->
            dragNodes ()

        PreviousHandle ->
            dragNodes ()


{-| What pressing the button here would grab: a modifier's point, or a node of the current
layer by its point or a handle, whichever is nearest, if close enough. Where two are as
near, a modifier's point goes before a node's, and a point before its handles.
-}
target : VectorEditor.Fill.Point -> Model -> Maybe Target
target point model =
    let
        ( _, layer ) =
            getLayer model.state

        reach =
            grabReach / model.zoom

        modifierPoints : List ( Float, Target )
        modifierPoints =
            List.map
                (\handle ->
                    ( distance point handle.at, { dragType = ModifierPoint handle.index, node = Nothing } )
                )
                (modifierHandles layer)

        nodePoints : List ( Float, Target )
        nodePoints =
            List.indexedMap
                (\pathIndex path ->
                    List.indexedMap
                        (\nodeIndex node ->
                            let
                                id =
                                    Just { pathIndex = pathIndex, nodeIndex = nodeIndex }
                            in
                            [ ( distance point node.position, { dragType = CenterPoint, node = id } )
                            , ( distance point (add node.position node.handleNext)
                              , { dragType = NextHandle, node = id }
                              )
                            , ( distance point (add node.position node.handlePrevious)
                              , { dragType = PreviousHandle, node = id }
                              )
                            ]
                        )
                        path
                )
                layer.paths
                |> List.concat
                |> List.concat
    in
    (modifierPoints ++ nodePoints)
        |> List.filter (\( d, _ ) -> d < reach)
        |> List.sortBy Tuple.first
        |> List.head
        |> Maybe.map Tuple.second


{-| What the mouse is dragging: what was where the button went down (`target`), or else the
current layer's shape if it went down inside it, by how far the mouse has moved since.
-}
currentDrag : Coord Units.UiPixels -> Model -> Maybe Dragging
currentDrag windowSize model =
    case ( model.mouseDownAt, model.mouse ) of
        ( Just downAt, Just mouse ) ->
            let
                ( _, layer ) =
                    getLayer model.state

                offset =
                    sub (screenToWorld windowSize model mouse) downAt
            in
            case target downAt model of
                Just found ->
                    Just { offset = offset, dragType = found.dragType }

                Nothing ->
                    -- `placing` is let go once the mouse has moved far enough (mouseMoved).
                    if model.placing == Nothing && insideLayer model.zoom downAt layer then
                        Just { offset = offset, dragType = WholeShape }

                    else
                        Nothing

        _ ->
            Nothing


{-| Whether a point is in the filled part of a layer's shape (VectorEditor.Fill's even-odd).
-}
insideLayer : Float -> VectorEditor.Fill.Point -> Layer -> Bool
insideLayer zoom point layer =
    List.any
        (\piece ->
            List.map (VectorEditor.Shape.flattenPath zoom) piece
                |> VectorEditor.Fill.edges
                |> List.filter
                    (\edge ->
                        edge.y0 <= point.y && point.y < edge.y1 && VectorEditor.Fill.xAt edge point.y > point.x
                    )
                |> List.length
                |> modBy 2
                |> (==) 1
        )
        (VectorEditor.Shape.pieces layer)


{-| The layer whose shape is at a point: the current one, or else the top one there.
-}
layerAt : Float -> VectorEditor.Fill.Point -> EditorState -> Maybe Int
layerAt zoom point state =
    (getLayer state :: List.reverse state.layers)
        |> List.filter (\( _, layer ) -> insideLayer zoom point layer)
        |> List.head
        |> Maybe.map Tuple.first


{-| Turns a press inside a shape into dragging that shape, once the mouse has moved.
-}
startShapeDrag : Coord Units.UiPixels -> Model -> Model
startShapeDrag windowSize model =
    case ( model.placing, model.mouse, model.mouseDownAt ) of
        ( Just _, Just mouse, Just downAt ) ->
            if distance downAt (screenToWorld windowSize model mouse) * model.zoom < shapeDragStart then
                model

            else
                case layerAt model.zoom downAt model.state of
                    Just layerId ->
                        let
                            state =
                                model.state
                        in
                        { model | placing = Nothing, state = { state | currentLayer = layerId, selectedNodes = [] } }

                    Nothing ->
                        model

        _ ->
            model



-- MOUSE


{-| The left button went down on the canvas at this position (in UI pixels from its top
left corner).
-}
mouseDown : Coord Units.UiPixels -> Modifiers -> Coord Units.UiPixels -> Model -> Model
mouseDown windowSize modifiers position model =
    let
        screen =
            toPoint position

        world =
            screenToWorld windowSize model screen

        pressed =
            { model | mouse = Just screen, mouseDownAt = Just world, ctrl = modifiers.ctrl }
    in
    case target world pressed of
        Just found ->
            case found.node of
                Just index ->
                    let
                        state =
                            pressed.state
                    in
                    { pressed
                        | state =
                            { state
                                | selectedNodes =
                                    if modifiers.shift then
                                        if isSelected state index then
                                            List.filter (\other -> other /= index) state.selectedNodes

                                        else
                                            index :: state.selectedNodes

                                    else
                                        [ index ]
                            }
                    }

                Nothing ->
                    -- A modifier's point: it is only dragged.
                    pressed

        Nothing ->
            let
                ( _, layer ) =
                    getLayer pressed.state

                insertAt =
                    case nearest pressed.zoom world layer of
                        Just found ->
                            { pathIndex = found.pathIndex, nodeIndex = found.nodeIndex }

                        Nothing ->
                            { pathIndex = 0, nodeIndex = 0 }
            in
            { pressed
                | placing =
                    Just
                        { index = insertAt
                        , position =
                            VectorEditor.Shape.snapToMirrors (snapReach / pressed.zoom) layer.modifiers world
                        }
            }


{-| The left button came up.
-}
mouseUp : Coord Units.UiPixels -> Modifiers -> Model -> Model
mouseUp windowSize modifiers model =
    case model.mouseDownAt of
        Nothing ->
            { model | sliding = False }

        Just downAt ->
            let
                released =
                    { model | mouseDownAt = Nothing, placing = Nothing, ctrl = modifiers.ctrl, sliding = False }

                ( _, layer ) =
                    getLayer model.state
            in
            case currentDrag windowSize model of
                Just drag ->
                    if drag.offset == { x = 0, y = 0 } then
                        released

                    else
                        addState
                            (setLayer (dragLayer modifiers.ctrl model.zoom model.state drag layer) model.state)
                            released

                Nothing ->
                    case ( model.placing, model.mouse ) of
                        ( Just { index, position }, Just mouse ) ->
                            let
                                pulled =
                                    sub downAt (screenToWorld windowSize model mouse)

                                node =
                                    { position = position
                                    , handlePrevious = neg pulled
                                    , handleNext = pulled
                                    }

                                paths =
                                    insertNode index node layer.paths
                            in
                            addState (setLayer { layer | paths = paths } model.state) released

                        _ ->
                            released


{-| The paths with a node put in at this place.
-}
insertNode : NodeId -> Node -> List (List Node) -> List (List Node)
insertNode index node paths =
    if List.isEmpty paths then
        [ [ node ] ]

    else
        List.indexedMap
            (\pathIndex path ->
                if pathIndex == index.pathIndex then
                    List.take index.nodeIndex path ++ [ node ] ++ List.drop index.nodeIndex path

                else
                    path
            )
            paths


{-| The mouse moved. `over` is where, if it is over the canvas; `by` how far it moved in UI
pixels, which keeps track of it while a button is down and it has gone off the canvas.
-}
mouseMoved :
    Coord Units.UiPixels
    -> Modifiers
    -> { over : Maybe (Coord Units.UiPixels), by : Coord Units.UiPixels }
    -> Model
    -> Model
mouseMoved windowSize modifiers { over, by } model =
    let
        delta =
            toPoint by

        held =
            model.mouseDownAt /= Nothing || model.panning
    in
    startShapeDrag windowSize
        { model
            | ctrl = modifiers.ctrl
            , mouse =
                case over of
                    Just position ->
                        Just (toPoint position)

                    Nothing ->
                        if held then
                            Maybe.map (add delta) model.mouse

                        else
                            Nothing
            , camera =
                if model.panning then
                    sub model.camera { x = delta.x / model.zoom, y = delta.y / model.zoom }

                else
                    model.camera
        }


{-| Ctrl went down or came up, which changes what a drag does even with the mouse still.
-}
setCtrl : Bool -> Model -> Model
setCtrl ctrl model =
    { model | ctrl = ctrl }


startPan : Model -> Model
startPan model =
    { model | panning = True }


endPan : Model -> Model
endPan model =
    { model | panning = False }


{-| Zooms in by a factor, keeping the world point under the mouse where it is.
-}
zoomBy : Coord Units.UiPixels -> Coord Units.UiPixels -> Float -> Model -> Model
zoomBy windowSize mouse factor model =
    let
        screen =
            toPoint mouse

        before =
            screenToWorld windowSize model screen

        zoom =
            clamp minZoom maxZoom (model.zoom * factor)

        ( width, height ) =
            canvasWidthAndHeight windowSize
    in
    { model
        | zoom = zoom
        , camera =
            { x = before.x - (screen.x - width / 2) / zoom
            , y = before.y - (screen.y - height / 2) / zoom
            }
    }


{-| The wheel turned over the canvas at this position: zooms (down is out).
-}
wheel : Coord Units.UiPixels -> Coord Units.UiPixels -> Int -> Model -> Model
wheel windowSize mouse clicks model =
    zoomBy windowSize mouse (zoomStep ^ toFloat clicks) model


{-| Two fingers on the touchpad moved over the canvas: it follows them, or with Ctrl they
zoom, or they pinched by this factor.
-}
scrolledBy : Coord Units.UiPixels -> Coord Units.UiPixels -> Bool -> ( Float, Float ) -> Float -> Model -> Model
scrolledBy windowSize mouse ctrl ( dx, dy ) pinch model =
    if pinch /= 1 then
        zoomBy windowSize mouse pinch model

    else if ctrl then
        zoomBy windowSize mouse (e ^ (dy / 100)) model

    else
        { model | camera = sub model.camera { x = dx / model.zoom, y = dy / model.zoom } }



-- EDITING


{-| Removes the selected points.
-}
deleteSelected : Model -> Model
deleteSelected model =
    case model.placing of
        Just _ ->
            { model | placing = Nothing }

        Nothing ->
            if List.isEmpty model.state.selectedNodes then
                model

            else
                let
                    ( _, layer ) =
                        getLayer model.state

                    paths =
                        List.indexedMap
                            (\pathIndex path ->
                                List.indexedMap Tuple.pair path
                                    |> List.filter
                                        (\( nodeIndex, _ ) ->
                                            not
                                                (isSelected
                                                    model.state
                                                    { pathIndex = pathIndex, nodeIndex = nodeIndex }
                                                )
                                        )
                                    |> List.map Tuple.second
                            )
                            layer.paths
                            |> List.filter (\path -> not (List.isEmpty path))

                    state =
                        setLayer { layer | paths = paths } model.state
                in
                addState { state | selectedNodes = [] } model


undo : Model -> Model
undo model =
    case model.undoable of
        previous :: rest ->
            { model | state = previous, undoable = rest, redoable = model.state :: model.redoable }

        [] ->
            model


redo : Model -> Model
redo model =
    case model.redoable of
        next :: rest ->
            { model | state = next, redoable = rest, undoable = model.state :: model.undoable }

        [] ->
            model


undoOrRedo : Bool -> Model -> Model
undoOrRedo isRedo model =
    if isRedo then
        redo model

    else
        undo model



-- COLOUR


{-| The current layer's colour, as ColorPicker takes it.
-}
pickedColor : Model -> ColorPicker.Picked
pickedColor model =
    let
        ( _, layer ) =
            getLayer model.state
    in
    { color = layer.color
    , space = model.space
    , channels = ColorPicker.channelsFor model.space model.channels layer.color
    , pickingColor = model.pickingColor
    }


{-| Makes this the current layer's colour, and ends the colour picking.
-}
chooseColor : Color -> Model -> Model
chooseColor color model =
    let
        ( _, layer ) =
            getLayer model.state

        chosen =
            { model | pickingColor = False, channels = Paint.ColorSpace.toChannels model.space color }
    in
    if layer.color == color then
        chosen

    else
        addState (setLayer { layer | color = color } model.state) chosen


{-| Changes the drawing as a slider is dragged: all of one drag is one change to undo.
-}
slideTo : EditorState -> Model -> Model
slideTo state model =
    if state == model.state then
        model

    else if model.sliding then
        { model | state = state, redoable = [] }

    else
        let
            added =
                addState state model
        in
        { added | sliding = True }


setChannel : Int -> Float -> Model -> Model
setChannel channel level model =
    let
        ( _, layer ) =
            getLayer model.state

        channels =
            ColorPicker.withChannel channel level (pickedColor model).channels

        color =
            Paint.ColorSpace.fromChannels model.space 255 channels
    in
    slideTo (setLayer { layer | color = color } model.state) { model | channels = channels }


{-| The colour of the top layer's shape at this place of the canvas (in UI pixels from its
top left corner), if there is one.
-}
colorAt : Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Maybe Color
colorAt windowSize position model =
    let
        world =
            screenToWorld windowSize model (toPoint position)
    in
    List.reverse model.state.layers
        |> List.filter (\( _, layer ) -> insideLayer model.zoom world layer)
        |> List.head
        |> Maybe.map (\( _, layer ) -> layer.color)



-- MODIFIERS


{-| The current layer's modifiers changed, which can be undone.
-}
changeModifiers : (List VectorEditor.Shape.Modifier -> List VectorEditor.Shape.Modifier) -> Model -> Model
changeModifiers change model =
    let
        ( _, layer ) =
            getLayer model.state

        modifiers =
            change layer.modifiers
    in
    if modifiers == layer.modifiers then
        model

    else
        addState (setLayer { layer | modifiers = modifiers } model.state) model


changeModifier :
    VectorEditor.Types.ModifierIndex
    -> (VectorEditor.Shape.Modifier -> VectorEditor.Shape.Modifier)
    -> List VectorEditor.Shape.Modifier
    -> List VectorEditor.Shape.Modifier
changeModifier (VectorEditor.Types.ModifierIndex index) change modifiers =
    List.indexedMap
        (\i modifier ->
            if i == index then
                change modifier

            else
                modifier
        )
        modifiers


{-| Puts a modifier at the bottom of the stack.
-}
addModifier : VectorEditor.Shape.ModifierKind -> Model -> Model
addModifier kind model =
    changeModifiers (\modifiers -> modifiers ++ [ { enabled = True, kind = kind } ]) model


{-| A mirror down the middle of what the layer's shape is now.
-}
newMirror : Model -> VectorEditor.Shape.ModifierKind
newMirror model =
    let
        ( _, layer ) =
            getLayer model.state
    in
    VectorEditor.Shape.Mirror
        { point = middleBefore (List.length layer.modifiers) layer, degrees = 90 }


newCopy : VectorEditor.Shape.ModifierKind
newCopy =
    VectorEditor.Shape.Copy { copies = OneOrGreater.one, offset = { x = 60, y = 60 } }


{-| Swaps the modifier with the one applied before it, or after it.
-}
moveModifier : Bool -> VectorEditor.Types.ModifierIndex -> Model -> Model
moveModifier earlier (VectorEditor.Types.ModifierIndex index) model =
    let
        first =
            if earlier then
                index - 1

            else
                index
    in
    changeModifiers
        (\modifiers ->
            if first < 0 || first + 1 >= List.length modifiers then
                modifiers

            else
                List.take first modifiers
                    ++ List.reverse (List.take 2 (List.drop first modifiers))
                    ++ List.drop (first + 2) modifiers
        )
        model


{-| One more or one fewer copy.
-}
addCopies : Int -> VectorEditor.Types.ModifierIndex -> Model -> Model
addCopies more index model =
    changeModifiers
        (changeModifier index
            (\modifier ->
                case modifier.kind of
                    VectorEditor.Shape.Copy copy ->
                        { modifier
                            | kind =
                                VectorEditor.Shape.Copy
                                    { copy
                                        | copies =
                                            OneOrGreater.atLeastOne
                                                (min VectorEditor.Shape.maxCopies
                                                    (OneOrGreater.toInt copy.copies + more)
                                                )
                                    }
                        }

                    VectorEditor.Shape.Mirror _ ->
                        modifier
            )
        )
        model


{-| The angle of a mirror line from its slider (0 to 1 for a whole turn), in whole degrees,
sticking at every 45.
-}
sliderDegrees : Float -> Int
sliderDegrees level =
    let
        degrees =
            round (level * 360)

        eighth =
            45 * round (toFloat degrees / 45)
    in
    if abs (degrees - eighth) <= 4 then
        eighth

    else
        degrees


setMirrorAngle : VectorEditor.Types.ModifierIndex -> Float -> Model -> Model
setMirrorAngle index level model =
    let
        ( _, layer ) =
            getLayer model.state

        modifiers =
            changeModifier index
                (\modifier ->
                    case modifier.kind of
                        VectorEditor.Shape.Mirror mirrorLine ->
                            { modifier
                                | kind = VectorEditor.Shape.Mirror { mirrorLine | degrees = sliderDegrees level }
                            }

                        VectorEditor.Shape.Copy _ ->
                            modifier
                )
                layer.modifiers
    in
    slideTo (setLayer { layer | modifiers = modifiers } model.state) model


{-| Flips the selected points left to right, about their middle.
-}
mirror : Model -> Model
mirror model =
    let
        ( _, layer ) =
            getLayer model.state

        selected : List Node
        selected =
            List.indexedMap
                (\pathIndex path ->
                    List.indexedMap Tuple.pair path
                        |> List.filter
                            (\( nodeIndex, _ ) ->
                                isSelected model.state { pathIndex = pathIndex, nodeIndex = nodeIndex }
                            )
                        |> List.map Tuple.second
                )
                layer.paths
                |> List.concat

        middle =
            List.sum (List.map (\node -> node.position.x) selected) / toFloat (List.length selected)

        flip node =
            { position = { x = 2 * middle - node.position.x, y = node.position.y }
            , handlePrevious = { x = -node.handlePrevious.x, y = node.handlePrevious.y }
            , handleNext = { x = -node.handleNext.x, y = node.handleNext.y }
            }
    in
    if List.isEmpty selected then
        model

    else
        addState
            (setLayer
                { layer
                    | paths =
                        List.indexedMap
                            (\pathIndex path ->
                                List.indexedMap
                                    (\nodeIndex node ->
                                        if isSelected model.state { pathIndex = pathIndex, nodeIndex = nodeIndex } then
                                            flip node

                                        else
                                            node
                                    )
                                    path
                            )
                            layer.paths
                }
                model.state
            )
            model


{-| What VectorEditor asks of the OS.
-}
type OutMsg
    = NoOutMsg
      -- Delete was confirmed for the drawing with this name.
    | Deleted String
      -- Back to the last commit's version of the drawing with this name.
    | Revert String
    | -- Show the place the open picture is used at (in its list of them) in the Code app.
      OpenUsage Int
    | -- The name box says this name (of the picture just opened).
      ShowName String
    | -- The name box lets go of the keys.
      LeaveName


onAppOpen : App.Event VectorEditor.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( { model | mouseDownAt = Nothing, placing = Nothing, panning = False, sliding = False }, NoOutMsg )


onAppClose : App.Event VectorEditor.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | mouseDownAt = Nothing, placing = Nothing, panning = False, sliding = False, pickingColor = False }
    , NoOutMsg
    )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| A click on one of the app's elements. Save saves the picture with the name typed in
the name box, which Ui keeps.
-}
onClick : App.Event VectorEditor.Types.UiId -> VectorEditor.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id modelBefore =
    let
        -- A click on anything else takes back the first press of a delete button.
        model =
            if Maybe.map VectorEditor.Types.DeleteSavedButton modelBefore.deleting == Just id then
                modelBefore

            else
                { modelBefore | deleting = Nothing }
    in
    case id of
        VectorEditor.Types.DeleteSavedButton name ->
            ( click id model
            , if model.deleting == Just name then
                Deleted name

              else
                NoOutMsg
            )

        VectorEditor.Types.RevertButton name ->
            ( model, Revert name )

        VectorEditor.Types.SaveButton ->
            ( save (Ui.getTextInput nameId event |> .current |> .text) model, NoOutMsg )

        VectorEditor.Types.SavedButton name ->
            ( click id model, ShowName name )

        VectorEditor.Types.UsageButton index ->
            ( model, OpenUsage index )

        _ ->
            ( click id model, NoOutMsg )


{-| A key: in the name box, Enter saves, and the rest type in it; otherwise Ctrl+Z undoes
and Ctrl+Y (or Ctrl+Shift+Z) redoes, Delete deletes what is selected, L is Load, K picks a
colour, and Escape goes back to the canvas from the saved drawings.
-}
onKey : App.Event VectorEditor.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if event.focus == Just VectorEditor.Types.NameInput then
        if press.key == Keyboard.Enter && not event.ctrl then
            ( Tuple.first (onClick event VectorEditor.Types.SaveButton model), LeaveName )

        else
            ( model, NoOutMsg )

    else if event.ctrl && (press.key == Keyboard.Character "z" || press.key == Keyboard.Character "Z") then
        ( undoOrRedo event.shift model, NoOutMsg )

    else if event.ctrl && (press.key == Keyboard.Character "y" || press.key == Keyboard.Character "Y") then
        ( redo model, NoOutMsg )

    else if event.ctrl || event.alt then
        ( model, NoOutMsg )

    else if press.key == Keyboard.Delete && not model.picking then
        ( deleteSelected model, NoOutMsg )

    else if
        (press.key == Keyboard.Character "l" && not press.repeat)
            || (press.key == Keyboard.Escape && model.picking)
    then
        -- (Held down, L would switch back and forth.)
        onClick event VectorEditor.Types.LoadButton model

    else if press.key == Keyboard.Character "k" && not press.repeat then
        onClick event VectorEditor.Types.PickButton model

    else
        ( model, NoOutMsg )


{-| A slider was moved: a channel of the layer's colour, or the angle of a mirror.
-}
onSlide : App.Event VectorEditor.Types.UiId -> VectorEditor.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ id level model =
    case id of
        VectorEditor.Types.ColorSlider channel ->
            ( setChannel channel level model, NoOutMsg )

        VectorEditor.Types.MirrorAngleSlider index ->
            ( setMirrorAngle index level model, NoOutMsg )

        _ ->
            ( model, NoOutMsg )


onTextInput : App.Event VectorEditor.Types.UiId -> VectorEditor.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


nameId : UiId
nameId =
    UiId.VectorEditor VectorEditor.Types.NameInput


click : VectorEditor.Types.UiId -> Model -> Model
click id model =
    case id of
        VectorEditor.Types.Canvas ->
            model

        VectorEditor.Types.UndoButton ->
            undo model

        VectorEditor.Types.RedoButton ->
            redo model

        VectorEditor.Types.AddLayerButton ->
            addLayer initLayer model

        VectorEditor.Types.DuplicateButton ->
            addLayer (getLayer model.state |> Tuple.second) model

        VectorEditor.Types.MirrorButton ->
            mirror model

        VectorEditor.Types.LayersViewport ->
            model

        VectorEditor.Types.IconSizeButton size ->
            { model | iconSize = size }

        VectorEditor.Types.NameInput ->
            model

        VectorEditor.Types.SaveButton ->
            -- Main saves, with the name typed in NameInput.
            model

        VectorEditor.Types.LoadButton ->
            { model | picking = not model.picking, mouseDownAt = Nothing, placing = Nothing, panning = False }

        VectorEditor.Types.SavedViewport ->
            model

        VectorEditor.Types.PanelButton panel ->
            { model | panel = panel }

        VectorEditor.Types.PanelViewport _ ->
            model

        VectorEditor.Types.UsageButton _ ->
            -- Main shows the place in Code.
            model

        VectorEditor.Types.SavedButton name ->
            openSaved name model

        VectorEditor.Types.DeleteSavedButton name ->
            if model.deleting == Just name then
                { model | saved = List.filter (\saved -> saved.name /= name) model.saved, deleting = Nothing }

            else
                { model | deleting = Just name }

        VectorEditor.Types.RevertButton _ ->
            -- Main goes back.
            model

        VectorEditor.Types.LayerButton layerId ->
            let
                state =
                    model.state
            in
            { model | state = { state | currentLayer = layerId, selectedNodes = [] } }

        VectorEditor.Types.MoveLayerUpButton layerId ->
            moveLayer True layerId model

        VectorEditor.Types.MoveLayerDownButton layerId ->
            moveLayer False layerId model

        VectorEditor.Types.RemoveLayerButton layerId ->
            let
                state =
                    model.state
            in
            if List.length state.layers <= 1 then
                model

            else
                addState
                    { state
                        | layers = List.filter (\( id2, _ ) -> id2 /= layerId) state.layers
                        , selectedNodes = []
                    }
                    model

        VectorEditor.Types.ColorButton index ->
            case List.drop index Color.paintPalette of
                color :: _ ->
                    chooseColor color model

                [] ->
                    model

        VectorEditor.Types.ColorSlider _ ->
            model

        VectorEditor.Types.SpaceButton space ->
            let
                ( _, layer ) =
                    getLayer model.state
            in
            { model | space = space, channels = Paint.ColorSpace.toChannels space layer.color }

        VectorEditor.Types.PickButton ->
            { model | pickingColor = not model.pickingColor }

        VectorEditor.Types.AddMirrorButton ->
            addModifier (newMirror model) model

        VectorEditor.Types.AddCopiesButton ->
            addModifier newCopy model

        VectorEditor.Types.ModifierCheckbox index ->
            changeModifiers
                (changeModifier index (\modifier -> { modifier | enabled = not modifier.enabled }))
                model

        VectorEditor.Types.MoveModifierUpButton index ->
            moveModifier True index model

        VectorEditor.Types.MoveModifierDownButton index ->
            moveModifier False index model

        VectorEditor.Types.RemoveModifierButton (VectorEditor.Types.ModifierIndex index) ->
            changeModifiers (\modifiers -> List.take index modifiers ++ List.drop (index + 1) modifiers) model

        VectorEditor.Types.MirrorAngleSlider _ ->
            model

        VectorEditor.Types.FewerCopiesButton index ->
            addCopies -1 index model

        VectorEditor.Types.MoreCopiesButton index ->
            addCopies 1 index model



-- VIEW


{-| The box for the name to Save under (Main reads it to handle typing and the mouse).
-}
nameStyle : TextInput.Style
nameStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 160, masked = False }


title : Model -> Int -> Ui.Element UiId
title model width =
    Ui.leftAndRight (Units.ui width)
        (Ui.text "Vector editor")
        (Ui.row 4
            [ Ui.textInput { id = UiId.VectorEditor VectorEditor.Types.NameInput, style = nameStyle, isValid = True }
            , Ui.button { id = UiId.VectorEditor VectorEditor.Types.SaveButton, pad = Ui.padXY 8 0 } (Ui.text "Save")
            , Ui.checkbox
                { id = UiId.VectorEditor VectorEditor.Types.LoadButton, pad = Ui.padXY 8 0, isChecked = model.picking }
                (App.hotkeyLabel "" "L" "oad")
            , Ui.button { id = UiId.VectorEditor VectorEditor.Types.UndoButton, pad = Ui.padXY 8 0 } (Ui.text "Undo")
            , Ui.button { id = UiId.VectorEditor VectorEditor.Types.RedoButton, pad = Ui.padXY 8 0 } (Ui.text "Redo")
            ]
        )


{-| The size of the canvas, from the window's: what's left beside the sidebar, under
the title.
-}
boxSize : Coord Units.UiPixels -> Coord Units.UiPixels
boxSize windowSize =
    Coord.xy
        (max 1 (Coord.xRaw windowSize - 16 - sidebarWidth - gap))
        (max 1 (Coord.yRaw windowSize - 16 - Coord.yRaw (Ui.size (title init 1000)) - gap))


{-| Where the canvas is in the window.
-}
canvasTopLeft : Coord Units.UiPixels
canvasTopLeft =
    Coord.xy (8 + sidebarWidth + gap) (8 + Coord.yRaw (Ui.size (title init 1000)) + gap)


{-| Where on the canvas a place in the window (from its top left corner) is, if it is over it.
Main could find it as it finds other elements, but that takes building every window's view, and
it is needed each time the mouse moves.
-}
onCanvas : Coord Units.UiPixels -> Model -> Coord Units.UiPixels -> Maybe (Coord Units.UiPixels)
onCanvas windowSize model inWindow =
    let
        ( x, y ) =
            Coord.toTuple (Coord.minus canvasTopLeft inWindow)

        ( width, height ) =
            Coord.toTuple (boxSize windowSize)
    in
    if not model.picking && x >= 0 && y >= 0 && x < width && y < height then
        Just (Coord.xy x y)

    else
        Nothing


view : Screen -> Coord Units.UiPixels -> Maybe (Ui.Element UiId) -> Pictures -> Model -> Ui.Element UiId
view screen windowSize usages pictures model =
    Ui.el
        { pad = Ui.padXY 8 8, style = Ui.NoBorderOrFill }
        (Ui.column gap
            [ title model (Coord.xRaw windowSize - 16)
            , Ui.rowTop gap
                [ sidebar screen windowSize usages model
                , if model.picking then
                    picker screen (boxSize windowSize) pictures model

                  else
                    canvasView windowSize model
                ]
            ]
        )


layersHeight : Int
layersHeight =
    120


sidebar : Screen -> Coord Units.UiPixels -> Maybe (Ui.Element UiId) -> Model -> Ui.Element UiId
sidebar screen windowSize usages model =
    let
        ( currentId, _ ) =
            getLayer model.state

        layerRow ( id, _ ) =
            Ui.row 4
                [ Ui.selectableButton
                    { id = UiId.VectorEditor (VectorEditor.Types.LayerButton id), pad = Ui.padXY 8 3 }
                    (id == currentId)
                    (Ui.text ("Layer " ++ String.fromInt id))
                , Ui.button
                    { id = UiId.VectorEditor (VectorEditor.Types.MoveLayerUpButton id), pad = Ui.padXY 6 3 }
                    (Ui.text "Up")
                , Ui.button
                    { id = UiId.VectorEditor (VectorEditor.Types.MoveLayerDownButton id), pad = Ui.padXY 6 3 }
                    (Ui.text "Down")
                , Ui.button
                    { id = UiId.VectorEditor (VectorEditor.Types.RemoveLayerButton id), pad = Ui.padXY 6 3 }
                    (Ui.text "×")
                ]

        colors : List (Ui.Element UiId)
        colors =
            ColorPicker.view
                { ids =
                    { space = \space -> UiId.VectorEditor (VectorEditor.Types.SpaceButton space)
                    , slider = \channel -> UiId.VectorEditor (VectorEditor.Types.ColorSlider channel)
                    , swatch = \index -> UiId.VectorEditor (VectorEditor.Types.ColorButton index)
                    , pick = UiId.VectorEditor VectorEditor.Types.PickButton
                    }
                , width = sidebarWidth
                , sliderWidth = 160
                , perRow = OneOrGreater.atLeastOne 7
                , extra = []
                }
                (pickedColor model)

        above : List (Ui.Element UiId)
        above =
            [ Ui.text "Layers"
            , Ui.viewport
                { id = UiId.VectorEditor VectorEditor.Types.LayersViewport, viewportHeight = Units.ui layersHeight }
                (Ui.column 4 (List.map layerRow (List.reverse model.state.layers)))
            , Ui.row 4
                [ Ui.button
                    { id = UiId.VectorEditor VectorEditor.Types.AddLayerButton, pad = Ui.padXY 8 3 }
                    (Ui.text "Add layer")
                , Ui.button
                    { id = UiId.VectorEditor VectorEditor.Types.DuplicateButton, pad = Ui.padXY 8 3 }
                    (Ui.text "Duplicate")
                ]
            , Ui.text "Colour of the layer"
            ]
                ++ colors
                ++ [ Ui.button
                        { id = UiId.VectorEditor VectorEditor.Types.MirrorButton, pad = Ui.padXY 8 3 }
                        (Ui.text "Flip selected points")
                   ]

        tab : VectorEditor.Types.Panel -> String -> Ui.RadioOption UiId
        tab panel label =
            { id = UiId.VectorEditor (VectorEditor.Types.PanelButton panel)
            , isSelected = model.panel == panel
            , label = Ui.text label
            }

        panelView : Ui.Element UiId
        panelView =
            case model.panel of
                VectorEditor.Types.UsagesPanel ->
                    Maybe.withDefault
                        (Ui.column 0
                            [ Ui.colorText Color.dimTextColor "Save the drawing to use it in"
                            , Ui.colorText Color.dimTextColor "code."
                            ]
                        )
                        usages

                VectorEditor.Types.PreviewPanel ->
                    Ui.lazy3 screen.lazyCache previews screen.uiScale model.iconSize (shownLayers windowSize model)

                VectorEditor.Types.ModifiersPanel ->
                    modifiersPanel model
    in
    Ui.columnFromTop
        gap
        (List.map Ui.fixed2 above
            ++ [ Ui.columnFromTop
                    0
                    [ Ui.fixed2
                        (Ui.tabRow (Ui.padXY 8 3)
                            [ tab VectorEditor.Types.UsagesPanel "Usages"
                            , tab VectorEditor.Types.PreviewPanel "Preview"
                            , tab VectorEditor.Types.ModifiersPanel "Modifiers"
                            ]
                        )
                    , Ui.tabViewport
                        (Ui.padXY panelPad panelPad)
                        (UiId.VectorEditor (VectorEditor.Types.PanelViewport model.panel))
                        (Ui.fixed2 panelView)
                    ]
               ]
        )
        { width = Just sidebarWidth, height = Just (Coord.yRaw (boxSize windowSize)) }


{-| The current layer's modifiers, in the order they are applied, and buttons to add more.
-}
modifiersPanel : Model -> Ui.Element UiId
modifiersPanel model =
    let
        ( _, layer ) =
            getLayer model.state
    in
    Ui.column
        gap
        (Ui.row 4
            [ Ui.button
                { id = UiId.VectorEditor VectorEditor.Types.AddMirrorButton, pad = Ui.padXY 8 3 }
                (Ui.text "Add mirror")
            , Ui.button
                { id = UiId.VectorEditor VectorEditor.Types.AddCopiesButton, pad = Ui.padXY 8 3 }
                (Ui.text "Add copies")
            ]
            :: (if List.isEmpty layer.modifiers then
                    [ Ui.colorText Color.dimTextColor "Mirror or copy the layer's shape."
                    , Ui.colorText Color.dimTextColor "Applied from the top down."
                    ]

                else
                    List.indexedMap modifierView layer.modifiers
               )
        )


modifierView : Int -> VectorEditor.Shape.Modifier -> Ui.Element UiId
modifierView place modifier =
    let
        index =
            VectorEditor.Types.ModifierIndex place

        button : VectorEditor.Types.UiId -> String -> Ui.Element UiId
        button id label =
            Ui.button { id = UiId.VectorEditor id, pad = Ui.padXY 6 3 } (Ui.text label)

        ( name, color, body ) =
            case modifier.kind of
                VectorEditor.Shape.Mirror mirrorLine ->
                    ( "Mirror"
                    , Color.mirrorLineColor
                    , Ui.row 6
                        [ Ui.text "Angle"
                        , Ui.slider
                            { id = UiId.VectorEditor (VectorEditor.Types.MirrorAngleSlider index)
                            , width = Units.ui 120
                            , level = toFloat mirrorLine.degrees / 360
                            }
                        , Ui.text (String.fromInt mirrorLine.degrees ++ "°")
                        ]
                    )

                VectorEditor.Shape.Copy copy ->
                    ( "Copy"
                    , Color.copyOffsetColor
                    , Ui.row 6
                        [ Ui.text "Copies"
                        , button (VectorEditor.Types.FewerCopiesButton index) "-"
                        , Ui.text (String.fromInt (OneOrGreater.toInt copy.copies))
                        , button (VectorEditor.Types.MoreCopiesButton index) "+"
                        , Ui.colorText Color.dimTextColor
                            ("by "
                                ++ String.fromInt (round copy.offset.x)
                                ++ ", "
                                ++ String.fromInt (round copy.offset.y)
                            )
                        ]
                    )
    in
    Ui.el
        { pad = Ui.padXY 4 4, style = Ui.defaultElBorderAndFill }
        (Ui.column 4
            [ Ui.leftAndRight (Units.ui (panelWidth - 12))
                (Ui.checkbox
                    { id = UiId.VectorEditor (VectorEditor.Types.ModifierCheckbox index)
                    , pad = Ui.padXY 6 3
                    , isChecked = modifier.enabled
                    }
                    (Ui.colorText color name)
                )
                (Ui.row 4
                    [ button (VectorEditor.Types.MoveModifierUpButton index) "Up"
                    , button (VectorEditor.Types.MoveModifierDownButton index) "Down"
                    , button (VectorEditor.Types.RemoveModifierButton index) "×"
                    ]
                )
            , body
            ]
        )


{-| The pictures to list (Drawing.listed), and whether code uses the one whose Delete button
was pressed once.
-}
type alias Pictures =
    { listed : List Drawing.Listed, deletingUsed : Bool }


{-| What Load shows in the canvas' place, as big: the saved drawings and those of elm/assets.
A click opens one.
-}
picker : Screen -> Coord Units.UiPixels -> Pictures -> Model -> Ui.Element UiId
picker screen box pictures model =
    let
        row : Drawing.Listed -> Ui.Element UiId
        row picture =
            Ui.leftAndRight (Units.ui (Coord.xRaw box))
                (Ui.button
                    { id = UiId.VectorEditor (VectorEditor.Types.SavedButton picture.name), pad = Ui.padXY 8 3 }
                    (Ui.row 8
                        [ Ui.lazy2 screen.lazyCache thumbnail thumbnailSize picture.file
                        , Ui.column 0
                            [ Ui.text picture.name
                            , Ui.colorText Color.dimTextColor (Drawing.statusText picture.status)
                            ]
                        ]
                    )
                )
                (Ui.row 8
                    [ case picture.status of
                        Drawing.Changed { canRevert } ->
                            if canRevert then
                                Ui.button
                                    { id = UiId.VectorEditor (VectorEditor.Types.RevertButton picture.name)
                                    , pad = Ui.padXY 8 3
                                    }
                                    (Ui.text "Revert")

                            else
                                Ui.empty

                        Drawing.Unchanged ->
                            Ui.empty

                        Drawing.New ->
                            Ui.empty
                    , Ui.button
                        { id = UiId.VectorEditor (VectorEditor.Types.DeleteSavedButton picture.name)
                        , pad = Ui.padXY 8 3
                        }
                        (if model.deleting == Just picture.name then
                            Ui.colorText Color.errorColor
                                (if pictures.deletingUsed then
                                    "Used in code: click again to delete"

                                 else
                                    "Click again to delete"
                                )

                         else
                            Ui.text "Delete"
                        )
                    ]
                )
    in
    Ui.viewport
        { id = UiId.VectorEditor VectorEditor.Types.SavedViewport, viewportHeight = Units.ui (Coord.yRaw box) }
        (Ui.column 4
            (Ui.text "Saved drawings"
                :: (if List.isEmpty pictures.listed then
                        [ Ui.colorText
                            Color.dimTextColor
                            "None yet: Save keeps the drawing here, and code can draw it (Assets.Drawings)"
                        ]

                    else
                        List.map row pictures.listed
                   )
            )
        )


{-| How big a small picture is, in UI pixels.
-}
thumbnailSize : Coord Units.UiPixels
thumbnailSize =
    Coord.xy 60 60


thumbnail : Coord Units.UiPixels -> LargeData Bytes -> Ui.Element UiId
thumbnail box file =
    Drawing.vectorThumbnail box file


iconSizes : List Int
iconSizes =
    [ 16, 32, 64 ]


iconSizeOption : Int -> Int -> Ui.RadioOption UiId
iconSizeOption picked size =
    { id = UiId.VectorEditor (VectorEditor.Types.IconSizeButton size)
    , isSelected = size == picked
    , label = Ui.text (String.fromInt size)
    }


{-| The part of the drawing that is the picture, in world coordinates.
-}
iconFrame : { left : Float, top : Float, size : Float }
iconFrame =
    VectorEditor.Shape.frame


{-| The layers as they are now, with what is being dragged or placed.
-}
shownLayers : Coord Units.UiPixels -> Model -> List Layer
shownLayers windowSize model =
    let
        ( currentId, current ) =
            getLayer model.state

        shown =
            shownLayer windowSize model current
    in
    List.map
        (\( id, layer ) ->
            if id == currentId then
                shown

            else
                layer
        )
        model.state.layers


{-| The picture as code draws it (Drawing.smooth): beside text, and repeated in tiles of the
size picked. Slow to make, so it goes through Ui.lazy3.
-}
previews : Units.UiScale -> Int -> List VectorEditor.Shape.Layer -> Ui.Element UiId
previews uiScale iconSize layers =
    let
        picture : Int -> Ui.Element UiId
        picture width =
            Drawing.smoothLayers { width = width, tint = Color.white, uiScale = uiScale } layers

        -- Between two words, as tall as a line of the text.
        between : Sprite.FontSize -> Ui.Element UiId -> Ui.Element UiId -> Ui.Element UiId
        between fontSize before after =
            Ui.row 4 [ before, picture (Quantity.unwrap (Sprite.lineHeight fontSize)), after ]
    in
    Ui.column gap
        [ between Sprite.Small (Ui.text "Small") (Ui.text "text")
        , between Sprite.Big (Ui.bigText "Big") (Ui.bigText "text")
        , Ui.row 4 [ Ui.text "Tiled", Ui.radioRow (Ui.padXY 8 3) (List.map (iconSizeOption iconSize) iconSizes) ]
        , tiled iconSize (picture iconSize)
        ]


tiledHeight : Int
tiledHeight =
    128


{-| A picture this many UI pixels across, repeated edge to edge.
-}
tiled : Int -> Ui.Element UiId -> Ui.Element UiId
tiled size picture =
    let
        columns =
            panelWidth // size

        rows =
            tiledHeight // size

        background =
            Ui.triangles
                { size = Coord.xy (columns * size) (rows * size)
                , triangles = rectangle Color.fillColor3 (toFloat (columns * size)) (toFloat (rows * size))
                }
    in
    Ui.inFront
        [ ( Coord.origin, background )
        , ( Coord.origin, Ui.column 0 (List.repeat rows (Ui.row 0 (List.repeat columns picture))) )
        ]


canvasView : Coord Units.UiPixels -> Model -> Ui.Element UiId
canvasView windowSize model =
    let
        box =
            boxSize windowSize
    in
    Ui.elWithId (UiId.VectorEditor VectorEditor.Types.Canvas)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles
            { size = box
            , triangles =
                rectangle Color.fillColor3 (toFloat (Coord.xRaw box)) (toFloat (Coord.yRaw box))
                    ++ (canvasTriangles windowSize model
                            |> Sprite.clipTo
                                { left = 0
                                , top = 0
                                , right = toFloat (Coord.xRaw box)
                                , bottom = toFloat (Coord.yRaw box)
                                }
                       )
            }
        )


{-| The current layer as it is now: dragged, with the point being placed in.
-}
shownLayer : Coord Units.UiPixels -> Model -> Layer -> Layer
shownLayer windowSize model layer =
    let
        dragged =
            case currentDrag windowSize model of
                Just drag ->
                    dragLayer model.ctrl model.zoom model.state drag layer

                Nothing ->
                    layer
    in
    case ( model.placing, model.mouse, model.mouseDownAt ) of
        ( Just { index, position }, Just mouse, Just downAt ) ->
            let
                pulled =
                    sub downAt (screenToWorld windowSize model mouse)

                node =
                    { position = position, handleNext = pulled, handlePrevious = neg pulled }
            in
            { dragged | paths = insertNode index node dragged.paths }

        _ ->
            dragged


layerTriangles :
    Float
    -> (VectorEditor.Fill.Point -> VectorEditor.Fill.Point)
    -> Color
    -> List (List (List Node))
    -> List (Sprite.Triangle units)
layerTriangles zoom toScreen color shape =
    List.concatMap
        (\piece ->
            List.map (\path -> VectorEditor.Shape.flattenPath zoom path |> List.map toScreen) piece
                |> VectorEditor.Fill.fill
                |> List.map (\( a, b, c ) -> Sprite.triangle color ( a.x, a.y ) ( b.x, b.y ) ( c.x, c.y ))
        )
        shape


canvasTriangles : Coord Units.UiPixels -> Model -> List (Sprite.Triangle Units.UiPixels)
canvasTriangles windowSize model =
    let
        size =
            canvasWidthAndHeight windowSize

        toScreen =
            worldToScreen size model

        ( currentId, currentLayer ) =
            getLayer model.state

        shown =
            shownLayer windowSize model currentLayer

        shape =
            VectorEditor.Shape.pieces shown

        -- What a press would grab, or while dragging, what it grabbed.
        grabbed : Maybe Target
        grabbed =
            case model.mouseDownAt of
                Just downAt ->
                    target downAt model

                Nothing ->
                    case model.mouse of
                        Just mouse ->
                            target (screenToWorld windowSize model mouse) model

                        Nothing ->
                            Nothing

        indicator =
            case ( model.mouse, model.mouseDownAt ) of
                ( Just mouse, Nothing ) ->
                    if grabbed == Nothing then
                        nearest model.zoom (screenToWorld windowSize model mouse) currentLayer
                            |> Maybe.map (\found -> square Color.successColor 3 (toScreen found.position))
                            |> Maybe.withDefault []

                    else
                        -- A press here drags what is there instead of adding a point.
                        []

                _ ->
                    []

        nodes =
            List.concat
                (List.indexedMap
                    (\pathIndex path ->
                        List.concat
                            (List.indexedMap
                                (\nodeIndex node ->
                                    let
                                        id =
                                            { pathIndex = pathIndex, nodeIndex = nodeIndex }
                                    in
                                    nodeTriangles
                                        toScreen
                                        (nodeColor
                                            (VectorEditor.Shape.isMirroredAway shown.modifiers node.position)
                                            (isSelected model.state id)
                                        )
                                        (grabbedPart id grabbed)
                                        node
                                )
                                path
                            )
                    )
                    shown.paths
                )
    in
    grid size model
        ++ List.concatMap
            (\( id, layer ) ->
                layerTriangles
                    model.zoom
                    toScreen
                    layer.color
                    (if id == currentId then
                        shape

                     else
                        VectorEditor.Shape.pieces layer
                    )
            )
            model.state.layers
        ++ frameOutline toScreen
        ++ leftOutCurves model.zoom toScreen shown
        ++ List.concatMap (List.concatMap (outline model.zoom toScreen)) shape
        ++ nodes
        ++ List.concatMap (modifierHandleTriangles size toScreen grabbed) (modifierHandles shown)
        ++ indicator


{-| The curves of the nodes' own paths that a mirror leaves out, faintly, to see what the
faint points are joined to.
-}
leftOutCurves :
    Float
    -> (VectorEditor.Fill.Point -> VectorEditor.Fill.Point)
    -> Layer
    -> List (Sprite.Triangle Units.UiPixels)
leftOutCurves zoom toScreen layer =
    let
        isLeftOut : Node -> Bool
        isLeftOut node =
            VectorEditor.Shape.isMirroredAway layer.modifiers node.position
    in
    List.concatMap
        (\path ->
            List.map2
                (\a b ->
                    if isLeftOut a || isLeftOut b then
                        polylineTriangles
                            Color.faintNodeColor
                            (List.map toScreen (VectorEditor.Shape.curvePoints zoom a b ++ [ b.position ]))

                    else
                        []
                )
                path
                (List.drop 1 path ++ List.take 1 path)
                |> List.concat
        )
        layer.paths


polylineTriangles : Color -> List VectorEditor.Fill.Point -> List (Sprite.Triangle Units.UiPixels)
polylineTriangles color points =
    List.map2 (line color 1) points (List.drop 1 points) |> List.concat


{-| A mirror's line and point, or a copy's offset, in their colours.
-}
modifierHandleTriangles :
    ( Float, Float )
    -> (VectorEditor.Fill.Point -> VectorEditor.Fill.Point)
    -> Maybe Target
    -> ModifierHandle
    -> List (Sprite.Triangle Units.UiPixels)
modifierHandleTriangles ( width, height ) toScreen grabbed handle =
    let
        at =
            toScreen handle.at

        radius : Float
        radius =
            if grabbed == Just { dragType = ModifierPoint handle.index, node = Nothing } then
                10

            else
                6

        ring color =
            square color radius at ++ square Color.fillColor3 (radius - 3) at
    in
    case handle.kind of
        VectorEditor.Shape.Mirror mirrorLine ->
            let
                direction =
                    VectorEditor.Shape.mirrorDirection mirrorLine.degrees

                -- Past the edges of the canvas, wherever the point is.
                far =
                    abs at.x + abs at.y + width + height

                end sign =
                    { x = at.x + sign * far * direction.x, y = at.y + sign * far * direction.y }
            in
            line Color.mirrorLineColor 1 (end -1) (end 1) ++ ring Color.mirrorLineColor

        VectorEditor.Shape.Copy _ ->
            line Color.copyOffsetColor 1 (toScreen handle.from) at
                ++ square Color.copyOffsetColor 2 (toScreen handle.from)
                ++ ring Color.copyOffsetColor


{-| The edge of the icon's frame.
-}
frameOutline : (VectorEditor.Fill.Point -> VectorEditor.Fill.Point) -> List (Sprite.Triangle Units.UiPixels)
frameOutline toScreen =
    let
        corner dx dy =
            toScreen { x = iconFrame.left + dx * iconFrame.size, y = iconFrame.top + dy * iconFrame.size }

        topLeft =
            corner 0 0

        topRight =
            corner 1 0

        bottomRight =
            corner 1 1

        bottomLeft =
            corner 0 1
    in
    line Color.linkColor 1 topLeft topRight
        ++ line Color.linkColor 1 topRight bottomRight
        ++ line Color.linkColor 1 bottomRight bottomLeft
        ++ line Color.linkColor 1 bottomLeft topLeft


outline :
    Float
    -> (VectorEditor.Fill.Point -> VectorEditor.Fill.Point)
    -> List Node
    -> List (Sprite.Triangle Units.UiPixels)
outline zoom toScreen path =
    let
        points =
            VectorEditor.Shape.flattenPath zoom path |> List.map toScreen
    in
    case points of
        first :: rest ->
            List.map2 (line Color.dimTextColor 1) points (rest ++ [ first ])
                |> List.concat

        [] ->
            []


{-| Green while selected, and faint where a mirror leaves the node out.
-}
nodeColor : Bool -> Bool -> Color
nodeColor isLeftOut selected =
    if isLeftOut then
        if selected then
            Color.faintSelectedNodeColor

        else
            Color.faintNodeColor

    else if selected then
        Color.rgb255 0 204 26

    else
        Color.textColor


{-| Which of this node's points the mouse has.
-}
grabbedPart : NodeId -> Maybe Target -> Maybe DragType
grabbedPart id grabbed =
    case grabbed of
        Just found ->
            if found.node == Just id then
                Just found.dragType

            else
                Nothing

        Nothing ->
            Nothing


nodeTriangles :
    (VectorEditor.Fill.Point -> VectorEditor.Fill.Point)
    -> Color
    -> Maybe DragType
    -> Node
    -> List (Sprite.Triangle Units.UiPixels)
nodeTriangles toScreen color highlighted node =
    let
        center =
            toScreen node.position

        next =
            toScreen (add node.position node.handleNext)

        previous =
            toScreen (add node.position node.handlePrevious)

        mark : DragType -> VectorEditor.Fill.Point -> List (Sprite.Triangle Units.UiPixels)
        mark part point =
            if highlighted == Just part then
                square Color.nodeHighlightColor 9 point ++ square color 5 point

            else
                square color 3 point
    in
    line color 1 center next
        ++ line color 1 center previous
        ++ mark NextHandle next
        ++ mark PreviousHandle previous
        ++ mark CenterPoint center


square : Color -> Float -> VectorEditor.Fill.Point -> List (Sprite.Triangle Units.UiPixels)
square color radius center =
    [ Sprite.triangle
        color
        ( center.x - radius, center.y - radius )
        ( center.x + radius, center.y - radius )
        ( center.x + radius, center.y + radius )
    , Sprite.triangle
        color
        ( center.x - radius, center.y - radius )
        ( center.x + radius, center.y + radius )
        ( center.x - radius, center.y + radius )
    ]


{-| A straight line of this thickness.
-}
line : Color -> Float -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> List (Sprite.Triangle Units.UiPixels)
line color thickness a b =
    let
        length =
            distance a b
    in
    if length == 0 then
        []

    else
        let
            nx =
                -(b.y - a.y) / length * thickness / 2

            ny =
                (b.x - a.x) / length * thickness / 2
        in
        [ Sprite.triangle color ( a.x + nx, a.y + ny ) ( b.x + nx, b.y + ny ) ( b.x - nx, b.y - ny )
        , Sprite.triangle color ( a.x + nx, a.y + ny ) ( b.x - nx, b.y - ny ) ( a.x - nx, a.y - ny )
        ]


rectangle : Color -> Float -> Float -> List (Sprite.Triangle Units.UiPixels)
rectangle color width height =
    [ Sprite.triangle color ( 0, 0 ) ( width, 0 ) ( width, height )
    , Sprite.triangle color ( 0, 0 ) ( width, height ) ( 0, height )
    ]


{-| Lines every so often in the world, at 1, 2 or 5 times a power of ten, far enough apart
to be told apart. The ones through the origin are brighter.
-}
grid : ( Float, Float ) -> Model -> List (Sprite.Triangle Units.UiPixels)
grid ( width, height ) model =
    let
        wanted =
            24 / model.zoom

        magnitude =
            10 ^ toFloat (floor (logBase 10 wanted))

        step =
            [ 1, 2, 5, 10 ]
                |> List.map (\factor -> factor * magnitude)
                |> List.filter (\candidate -> candidate >= wanted)
                |> List.head
                |> Maybe.withDefault (10 * magnitude)

        toScreen =
            worldToScreen ( width, height ) model

        lines from to screenLength isVertical =
            List.range (ceiling (from / step)) (floor (to / step))
                |> List.concatMap
                    (\i ->
                        let
                            world =
                                toFloat i * step

                            color =
                                if i == 0 then
                                    Color.dimTextColor

                                else
                                    Color.fillColor2
                        in
                        if isVertical then
                            let
                                x =
                                    (toScreen { x = world, y = 0 }).x
                            in
                            line color 1 { x = x, y = 0 } { x = x, y = screenLength }

                        else
                            let
                                y =
                                    (toScreen { x = 0, y = world }).y
                            in
                            line color 1 { x = 0, y = y } { x = screenLength, y = y }
                    )

        topLeft =
            { x = model.camera.x - width / 2 / model.zoom, y = model.camera.y - height / 2 / model.zoom }

        bottomRight =
            { x = model.camera.x + width / 2 / model.zoom, y = model.camera.y + height / 2 / model.zoom }
    in
    lines topLeft.x bottomRight.x height True
        ++ lines topLeft.y bottomRight.y width False


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen ]
