module VectorEditor exposing
    ( EditorState
    , Layer
    , Model
    , Modifiers
    , Node
    , NodeId
    , OutMsg(..)
    , Pictures
    , Screen
    , audio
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
    , scrolledBy
    , setCtrl
    , sidebarWidth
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
selected points. While dragging a handle, hold Ctrl to move the point's other handle the
opposite way. While dragging a point, hold Ctrl to leave it where it is and pull out both of
its handles instead. The wheel zooms and the middle button drags the canvas.

Where a shape overlaps itself an even number of times it's empty (VectorEditor.Fill).

Positions on the canvas are in UI pixels from its top left corner; the points of the
drawing are in its own units, "world" coordinates, with y down like the screen.

-}

import App
import Bytes exposing (Bytes)
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Drawing
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import OneOrGreater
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

    -- The drawings kept with Save (newest first), as files (VectorEditor.Shape), which code
    -- can draw (Drawing.elm).
    , saved : List Drawing.Saved
    , -- The drawing whose delete button was pressed once: pressing it again deletes it.
      deleting : Maybe String

    -- Load is on: the saved drawings are shown in the canvas' place.
    , picking : Bool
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
    { paths : List (List Node)
    , color : Color
    }


type alias Node =
    { position : VectorEditor.Fill.Point

    -- The handles are where the curve leaves and arrives, from the position.
    , handlePrevious : VectorEditor.Fill.Point
    , handleNext : VectorEditor.Fill.Point
    }


type alias NodeId =
    { pathIndex : Int, nodeIndex : Int }


type DragType
    = CenterPoint
    | NextHandle
    | PreviousHandle
      -- The whole of the current layer's shape, from inside it.
    | WholeShape


type alias Dragging =
    { offset : VectorEditor.Fill.Point, dragType : DragType }


type alias Modifiers =
    { ctrl : Bool, shift : Bool }


sidebarWidth : Int
sidebarWidth =
    240


gap : Int
gap =
    6


{-| How near (UI pixels) the mouse must be to a point or its handle to take it.
-}
pointReach : Float
pointReach =
    8


handleReach : Float
handleReach =
    10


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
    , saved = []
    , deleting = Nothing
    , picking = False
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


{-| The pieces of the outline, one for each curve, with the end of each.
-}
curves : Float -> List Node -> List (List VectorEditor.Fill.Point)
curves zoom nodes =
    case nodes of
        first :: rest ->
            List.map2
                (\a b -> VectorEditor.Shape.curvePoints zoom a b ++ [ b.position ])
                nodes
                (rest ++ [ first ])

        [] ->
            []


type alias Nearest =
    { pathIndex : Int, nodeIndex : Int, position : VectorEditor.Fill.Point, distance : Float }


{-| The point of the current layer's curves nearest to a point, and which curve it is on
(`nodeIndex` is the node the curve starts at).
-}
nearest : Float -> VectorEditor.Fill.Point -> Layer -> Maybe Nearest
nearest zoom point layer =
    List.indexedMap
        (\pathIndex path ->
            List.indexedMap
                (\nodeIndex polyline ->
                    nearestOnPolyline point polyline
                        |> Maybe.map
                            (\found ->
                                { pathIndex = pathIndex
                                , nodeIndex = nodeIndex
                                , position = found.position
                                , distance = found.distance
                                }
                            )
                )
                (curves zoom path)
                |> List.filterMap identity
        )
        layer.paths
        |> List.concat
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



-- DRAGGING


isSelected : EditorState -> NodeId -> Bool
isSelected state index =
    List.member index state.selectedNodes


{-| The node as it is while dragging, if it is one of the selected.
-}
dragNode : Bool -> EditorState -> NodeId -> Maybe Dragging -> Node -> Node
dragNode ctrl state index maybeDragging node =
    case maybeDragging of
        Just dragging ->
            if dragging.dragType == WholeShape then
                { node | position = add node.position dragging.offset }

            else if isSelected state index then
                case dragging.dragType of
                    CenterPoint ->
                        if ctrl && dragging.offset /= { x = 0, y = 0 } then
                            -- Like placing a point: the handle it arrives by follows the
                            -- mouse.
                            { node | handlePrevious = dragging.offset, handleNext = neg dragging.offset }

                        else
                            { node | position = add node.position dragging.offset }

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

            else
                node

        Nothing ->
            node


dragPaths : Bool -> EditorState -> Maybe Dragging -> List (List Node) -> List (List Node)
dragPaths ctrl state maybeDragging paths =
    List.indexedMap
        (\pathIndex path ->
            List.indexedMap
                (\nodeIndex node ->
                    dragNode ctrl state { pathIndex = pathIndex, nodeIndex = nodeIndex } maybeDragging node
                )
                path
        )
        paths


{-| What the mouse is dragging: the point or handle of the current layer nearest to where
the button went down, if it is close enough, or else the current layer's shape if it went
down inside it, by how far the mouse has moved since.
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

                candidates =
                    List.concatMap
                        (\path ->
                            List.concatMap
                                (\node ->
                                    [ { distance = distance downAt node.position
                                      , reach = pointReach / model.zoom
                                      , dragType = CenterPoint
                                      }
                                    , { distance = distance downAt (add node.position node.handleNext)
                                      , reach = handleReach / model.zoom
                                      , dragType = NextHandle
                                      }
                                    , { distance = distance downAt (add node.position node.handlePrevious)
                                      , reach = handleReach / model.zoom
                                      , dragType = PreviousHandle
                                      }
                                    ]
                                )
                                path
                        )
                        layer.paths
                        |> List.filter (\candidate -> candidate.distance < candidate.reach)
                        |> List.sortBy .distance
            in
            case candidates of
                best :: _ ->
                    Just { offset = offset, dragType = best.dragType }

                [] ->
                    -- `placing` is let go once the mouse has moved far enough (mouseMoved).
                    if model.placing == Nothing && insideLayer model.zoom downAt layer then
                        Just { offset = offset, dragType = WholeShape }

                    else
                        Nothing

        _ ->
            Nothing


{-| Whether a point is in the filled part of a layer (VectorEditor.Fill's even-odd).
-}
insideLayer : Float -> VectorEditor.Fill.Point -> Layer -> Bool
insideLayer zoom point layer =
    List.map (VectorEditor.Shape.flattenPath zoom) layer.paths
        |> VectorEditor.Fill.edges
        |> List.filter
            (\edge -> edge.y0 <= point.y && point.y < edge.y1 && VectorEditor.Fill.xAt edge point.y > point.x)
        |> List.length
        |> modBy 2
        |> (==) 1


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


{-| The node of the current layer that pressing the button here would drag: the one with
its point or a handle nearest, if close enough.
-}
nodeAt : VectorEditor.Fill.Point -> Model -> Maybe NodeId
nodeAt point model =
    let
        ( _, layer ) =
            getLayer model.state
    in
    List.indexedMap
        (\pathIndex path ->
            List.indexedMap
                (\nodeIndex node ->
                    [ ( distance point node.position, pointReach )
                    , ( distance point (add node.position node.handleNext), handleReach )
                    , ( distance point (add node.position node.handlePrevious), handleReach )
                    ]
                        |> List.filter (\( d, reach ) -> d < reach / model.zoom)
                        |> List.map (\( d, _ ) -> ( d, { pathIndex = pathIndex, nodeIndex = nodeIndex } ))
                )
                path
        )
        layer.paths
        |> List.concat
        |> List.concat
        |> List.sortBy Tuple.first
        |> List.head
        |> Maybe.map Tuple.second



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
    case nodeAt world pressed of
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
            let
                ( _, layer ) =
                    getLayer pressed.state

                insertAfter =
                    case nearest pressed.zoom world layer of
                        Just found ->
                            { pathIndex = found.pathIndex, nodeIndex = found.nodeIndex + 1 }

                        Nothing ->
                            { pathIndex = 0, nodeIndex = 0 }
            in
            { pressed | placing = Just { index = insertAfter, position = world } }


{-| The left button came up.
-}
mouseUp : Coord Units.UiPixels -> Modifiers -> Model -> Model
mouseUp windowSize modifiers model =
    case model.mouseDownAt of
        Nothing ->
            model

        Just _ ->
            let
                released =
                    { model | mouseDownAt = Nothing, placing = Nothing, ctrl = modifiers.ctrl }

                ( _, layer ) =
                    getLayer model.state
            in
            case currentDrag windowSize model of
                Just drag ->
                    if drag.offset == { x = 0, y = 0 } then
                        released

                    else
                        addState
                            (setLayer
                                { layer | paths = dragPaths modifiers.ctrl model.state (Just drag) layer.paths }
                                model.state
                            )
                            released

                Nothing ->
                    case ( model.placing, model.mouse ) of
                        ( Just { index, position }, Just mouse ) ->
                            let
                                up =
                                    screenToWorld windowSize model mouse

                                node =
                                    { position = position
                                    , handlePrevious = sub up position
                                    , handleNext = sub position up
                                    }

                                paths =
                                    if List.isEmpty layer.paths then
                                        [ [ node ] ]

                                    else
                                        List.indexedMap
                                            (\pathIndex path ->
                                                if pathIndex == index.pathIndex then
                                                    List.take index.nodeIndex path
                                                        ++ [ node ]
                                                        ++ List.drop index.nodeIndex path

                                                else
                                                    path
                                            )
                                            layer.paths
                            in
                            addState (setLayer { layer | paths = paths } model.state) released

                        _ ->
                            released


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
    ( { model | mouseDownAt = Nothing, placing = Nothing, panning = False }, NoOutMsg )


onAppClose : App.Event VectorEditor.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | mouseDownAt = Nothing, placing = Nothing, panning = False }, NoOutMsg )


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
and Ctrl+Y (or Ctrl+Shift+Z) redoes, Delete deletes what is selected, L is Load, and Escape
goes back to the canvas from the saved drawings.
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

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event VectorEditor.Types.UiId -> VectorEditor.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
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

        VectorEditor.Types.UsagesViewport ->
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
            case List.drop index Color.paintPalette |> List.head of
                Just color ->
                    let
                        ( _, layer ) =
                            getLayer model.state
                    in
                    addState (setLayer { layer | color = color } model.state) model

                Nothing ->
                    model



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


{-| The size of the canvas, from the window's: what's left beside the sidebar and under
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

        ( _, currentLayer ) =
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

        colorButton index color =
            Ui.selectableButton
                { id = UiId.VectorEditor (VectorEditor.Types.ColorButton index), pad = Ui.padXY 3 3 }
                (color == currentLayer.color)
                (Ui.triangles
                    { size = Coord.xy 20 20
                    , triangles = rectangle color 20 20
                    }
                )

        colorRows =
            Color.paintPalette
                |> List.indexedMap colorButton
                |> OneOrGreater.chunksOf (OneOrGreater.atLeastOne 7)
                |> List.map (Ui.row 4)
    in
    Ui.left
        (Units.ui sidebarWidth)
        (Ui.column
            gap
            ([ Ui.text "Layers"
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
                ++ colorRows
                ++ [ Ui.lazy3 screen.lazyCache previews screen.uiScale model.iconSize (shownLayers windowSize model)
                   , Ui.button
                        { id = UiId.VectorEditor VectorEditor.Types.MirrorButton, pad = Ui.padXY 8 3 }
                        (Ui.text "Mirror selected points")
                   ]
                ++ (case usages of
                        Just box ->
                            [ Ui.text "Used in code", box ]

                        Nothing ->
                            []
                   )
            )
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
        ( currentId, _ ) =
            getLayer model.state
    in
    List.map
        (\( id, layer ) ->
            if id == currentId then
                { layer | paths = shownPaths windowSize model layer }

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

        -- As tall as a line of the text.
        beside : Sprite.FontSize -> Ui.Element UiId -> Ui.Element UiId
        beside fontSize text =
            Ui.row 4 [ picture (Quantity.unwrap (Sprite.lineHeight fontSize)), text ]
    in
    Ui.column gap
        [ Ui.text "Preview"
        , beside Sprite.Small (Ui.text "Small text")
        , beside Sprite.Big (Ui.bigText "Big text")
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
            sidebarWidth // size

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


{-| The paths of the layer as they are now: dragged, with the point being placed in.
-}
shownPaths : Coord Units.UiPixels -> Model -> Layer -> List (List Node)
shownPaths windowSize model layer =
    let
        dragged =
            dragPaths model.ctrl model.state (currentDrag windowSize model) layer.paths
    in
    case ( model.placing, model.mouse, model.mouseDownAt ) of
        ( Just { index, position }, Just mouse, Just downAt ) ->
            let
                pulled =
                    sub downAt (screenToWorld windowSize model mouse)

                node =
                    { position = position, handleNext = pulled, handlePrevious = neg pulled }
            in
            if List.isEmpty dragged then
                [ [ node ] ]

            else
                List.indexedMap
                    (\pathIndex path ->
                        if pathIndex == index.pathIndex then
                            List.take index.nodeIndex path ++ [ node ] ++ List.drop index.nodeIndex path

                        else
                            path
                    )
                    dragged

        _ ->
            dragged


layerTriangles : a -> Coord Units.UiPixels -> Model -> ( a, Layer ) -> List (Sprite.Triangle units)
layerTriangles currentId windowSize model ( id, layer ) =
    let
        size =
            canvasWidthAndHeight windowSize

        drawn =
            if id == currentId then
                shownPaths windowSize model layer

            else
                layer.paths
    in
    List.map (\path -> VectorEditor.Shape.flattenPath model.zoom path |> List.map (worldToScreen size model)) drawn
        |> VectorEditor.Fill.fill
        |> List.map (\( a, b, c ) -> Sprite.triangle layer.color ( a.x, a.y ) ( b.x, b.y ) ( c.x, c.y ))


canvasTriangles : Coord Units.UiPixels -> Model -> List (Sprite.Triangle Units.UiPixels)
canvasTriangles windowSize model =
    let
        size =
            canvasWidthAndHeight windowSize

        toScreen =
            worldToScreen size model

        ( currentId, currentLayer ) =
            getLayer model.state

        paths =
            shownPaths windowSize model currentLayer

        indicator =
            case ( model.mouse, model.mouseDownAt ) of
                ( Just mouse, Nothing ) ->
                    let
                        world =
                            screenToWorld windowSize model mouse
                    in
                    if nodeAt world model == Nothing then
                        nearest model.zoom world currentLayer
                            |> Maybe.map (\found -> square Color.successColor 3 (toScreen found.position))
                            |> Maybe.withDefault []

                    else
                        -- A press here drags that point instead of adding one.
                        []

                _ ->
                    []
    in
    grid size model
        ++ List.concatMap (layerTriangles currentId windowSize model) model.state.layers
        ++ frameOutline toScreen
        ++ List.concatMap (outline model.zoom toScreen) paths
        ++ List.concat
            (List.indexedMap
                (\pathIndex path ->
                    List.concat
                        (List.indexedMap
                            (\nodeIndex node ->
                                nodeTriangles
                                    toScreen
                                    (isSelected model.state { pathIndex = pathIndex, nodeIndex = nodeIndex })
                                    node
                            )
                            path
                        )
                )
                paths
            )
        ++ indicator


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


nodeTriangles :
    (VectorEditor.Fill.Point -> VectorEditor.Fill.Point)
    -> Bool
    -> Node
    -> List (Sprite.Triangle Units.UiPixels)
nodeTriangles toScreen selected node =
    let
        color =
            if selected then
                Color.rgb255 0 204 26

            else
                Color.textColor

        center =
            toScreen node.position

        next =
            toScreen (add node.position node.handleNext)

        previous =
            toScreen (add node.position node.handlePrevious)
    in
    line color 1 center next
        ++ line color 1 center previous
        ++ square color 3 center
        ++ square color 3 next
        ++ square color 3 previous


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
