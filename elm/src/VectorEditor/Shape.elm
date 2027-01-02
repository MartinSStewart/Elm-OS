module VectorEditor.Shape exposing
    ( Layer
    , MirrorLine
    , Modifier
    , ModifierKind(..)
    , Node
    , NodeId
    , Origin(..)
    , Traced
    , curvePoints
    , decode
    , encode
    , flattenPath
    , frame
    , isMirroredAway
    , maxCopies
    , middle
    , mirrorDirection
    , move
    , pieces
    , pixels
    , snapToMirrors
    , svg
    , traced
    , triangles
    )

{-| A vector drawing's layers, what their modifiers make of them, how their curves become points and triangles, and the file
a saved one is (for elm/assets, see Drawing.elm): JSON text, so a commit's diff can be
read.

    { "layers":
        [ { "color": "ff8000ff"
          , "paths": [ [ [ x, y, previousX, previousY, nextX, nextY ], ... ], ... ]
          , "modifiers":
                [ { "type": "mirror", "enabled": true, "point": [ x, y ], "degrees": 90 }
                , { "type": "copy", "enabled": true, "copies": 2, "offset": [ x, y ] }
                ]
          }
        ]
    }

`color` is 0xRRGGBBAA in hex; each node is its position and its two handles (from the
position), in the drawing's own units. "modifiers" is left out of a layer without any. The
file also has "version": 2. Files without it
were saved when the frame's top left corner was at (-28, -128) rather than at the origin,
and `decode` moves them to match.

-}

import Array exposing (Array)
import Color exposing (Color)
import Hex
import Json.Decode
import Json.Encode
import OneOrGreater exposing (OneOrGreater)
import VectorEditor.Fill
import VectorEditor.Raster


type alias Layer =
    { paths : List (List Node)
    , color : Color

    -- What makes the shape out of the paths, applied in this order (`traced`).
    , modifiers : List Modifier
    }


{-| Like a modifier in Blender: it changes the shape, not the points that are edited. One that
isn't enabled does nothing.
-}
type alias Modifier =
    { enabled : Bool, kind : ModifierKind }


type ModifierKind
    = Mirror MirrorLine
      -- This many more of the shape, each `offset` on from the one before.
    | Copy { copies : OneOrGreater, offset : VectorEditor.Fill.Point }


{-| A line through `point`, turned `degrees` anticlockwise from level. What is on its far side
(the right of it at 90 degrees, under it at 0) is left out, and what is on the near side is
mirrored across it.
-}
type alias MirrorLine =
    { point : VectorEditor.Fill.Point, degrees : Int }


{-| A node of a layer: which of its paths, and where in it.
-}
type alias NodeId =
    { pathIndex : Int, nodeIndex : Int }


{-| Where a node of a shape came from: one of the layer's own nodes (one on a mirror line is
merged with its image), or an image that a modifier made.
-}
type Origin
    = Original NodeId
    | OnMirrorLine NodeId
    | Image


type alias Traced =
    { node : Node, origin : Origin }


type alias Node =
    { position : VectorEditor.Fill.Point

    -- The handles are where the curve leaves and arrives, from the position.
    , handlePrevious : VectorEditor.Fill.Point
    , handleNext : VectorEditor.Fill.Point
    }


{-| The part of the drawing that is the picture (and the editor's icon), in its own units.
-}
frame : { left : Float, top : Float, size : Float }
frame =
    { left = 0, top = 0, size = 256 }


add : VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
add a b =
    { x = a.x + b.x, y = a.y + b.y }


sub : VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
sub a b =
    { x = a.x - b.x, y = a.y - b.y }


distance : VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> Float
distance a b =
    sqrt ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)


{-| The points along the curve from a node to the next, from its position up to (leaving
out) the next position. As many as it takes to look smooth at this zoom.
-}
curvePoints : Float -> Node -> Node -> List VectorEditor.Fill.Point
curvePoints zoom a b =
    if a.handleNext == { x = 0, y = 0 } && b.handlePrevious == { x = 0, y = 0 } then
        -- A straight line.
        [ a.position ]

    else
        bendPoints zoom a b


bendPoints : Float -> Node -> Node -> List VectorEditor.Fill.Point
bendPoints zoom a b =
    let
        start =
            a.position

        firstControl =
            add a.position a.handleNext

        secondControl =
            add b.position b.handlePrevious

        end =
            b.position

        length =
            distance start firstControl + distance firstControl secondControl + distance secondControl end

        steps =
            clamp 2 64 (ceiling (sqrt (length * zoom) * 1.5))

        at t =
            let
                s =
                    1 - t

                bezier p0 p1 p2 p3 =
                    s * s * s * p0 + 3 * s * s * t * p1 + 3 * s * t * t * p2 + t * t * t * p3
            in
            { x = bezier start.x firstControl.x secondControl.x end.x
            , y = bezier start.y firstControl.y secondControl.y end.y
            }
    in
    List.range 0 (steps - 1)
        |> List.map (\i -> at (toFloat i / toFloat steps))


{-| The closed outline of a path.
-}
flattenPath : Float -> List Node -> List VectorEditor.Fill.Point
flattenPath zoom nodes =
    case nodes of
        first :: rest ->
            List.map2 (curvePoints zoom) nodes (rest ++ [ first ])
                |> List.concat

        [] ->
            []



-- MODIFIERS


{-| The most copies one Copy modifier makes.
-}
maxCopies : Int
maxCopies =
    50


{-| A node this near a mirror line (in the drawing's units) is on it.
-}
onLine : Float
onLine =
    0.5


{-| The direction a mirror line runs in.
-}
mirrorDirection : Int -> VectorEditor.Fill.Point
mirrorDirection degrees =
    let
        angle =
            toFloat degrees * pi / 180
    in
    { x = cos angle, y = -(sin angle) }


{-| The direction across a mirror line to the side that is left out.
-}
mirrorNormal : Int -> VectorEditor.Fill.Point
mirrorNormal degrees =
    let
        angle =
            toFloat degrees * pi / 180
    in
    { x = sin angle, y = cos angle }


{-| How far a point is to the side of the line that is left out (negative on the other side).
-}
sideOf : MirrorLine -> VectorEditor.Fill.Point -> Float
sideOf line point =
    let
        normal =
            mirrorNormal line.degrees
    in
    (point.x - line.point.x) * normal.x + (point.y - line.point.y) * normal.y


{-| A direction and length, mirrored.
-}
reflectVector : Int -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
reflectVector degrees vector =
    let
        normal =
            mirrorNormal degrees

        across =
            vector.x * normal.x + vector.y * normal.y
    in
    { x = vector.x - 2 * across * normal.x, y = vector.y - 2 * across * normal.y }


reflect : MirrorLine -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
reflect line point =
    add line.point (reflectVector line.degrees (sub point line.point))


{-| The nearest point of the line.
-}
projectOnto : MirrorLine -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
projectOnto line point =
    let
        normal =
            mirrorNormal line.degrees

        side =
            sideOf line point
    in
    { x = point.x - side * normal.x, y = point.y - side * normal.y }


mirrorLines : List Modifier -> List MirrorLine
mirrorLines modifiers =
    List.filterMap
        (\modifier ->
            if modifier.enabled then
                case modifier.kind of
                    Mirror line ->
                        Just line

                    Copy _ ->
                        Nothing

            else
                Nothing
        )
        modifiers


{-| Whether a node here is left out by one of the mirrors.
-}
isMirroredAway : List Modifier -> VectorEditor.Fill.Point -> Bool
isMirroredAway modifiers point =
    List.any (\line -> sideOf line point > onLine) (mirrorLines modifiers)


{-| The point, moved onto a mirror line if it is within `reach` of it.
-}
snapToMirrors : Float -> List Modifier -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
snapToMirrors reach modifiers point =
    List.foldl
        (\line snapped ->
            if abs (sideOf line snapped) <= reach then
                projectOnto line snapped

            else
                snapped
        )
        point
        (mirrorLines modifiers)


{-| The list starting `count` items on, with those before that at the end.
-}
rotate : Int -> List a -> List a
rotate count list =
    List.drop count list ++ List.take count list


{-| The place of the first that is wanted.
-}
indexWhere : (a -> Bool) -> List a -> Maybe Int
indexWhere isWanted list =
    List.indexedMap Tuple.pair list
        |> List.filter (\( _, item ) -> isWanted item)
        |> List.head
        |> Maybe.map Tuple.first


{-| The other side of a mirrored path: the same curves, so it runs the other way.
-}
images : MirrorLine -> List Traced -> List Traced
images line path =
    List.foldl
        (\{ node } after ->
            { origin = Image
            , node =
                { position = reflect line node.position
                , handlePrevious = reflectVector line.degrees node.handleNext
                , handleNext = reflectVector line.degrees node.handlePrevious
                }
            }
                :: after
        )
        []
        path


{-| A run of nodes kept by a mirror, closed with its image: one path. An end of the run that is
on the line is shared with the image.
-}
joined : MirrorLine -> List Traced -> List Traced
joined line run =
    let
        last : Int
        last =
            List.length run - 1

        isShared : Int -> Traced -> Bool
        isShared index traced_ =
            (index == 0 || index == last) && abs (sideOf line traced_.node.position) <= onLine

        share : Int -> Traced -> Traced
        share index traced_ =
            if isShared index traced_ then
                let
                    node =
                        traced_.node
                in
                { origin =
                    case traced_.origin of
                        Original id ->
                            OnMirrorLine id

                        OnMirrorLine id ->
                            OnMirrorLine id

                        Image ->
                            Image
                , node =
                    { position = projectOnto line node.position
                    , handlePrevious =
                        if index == 0 then
                            reflectVector line.degrees node.handleNext

                        else
                            node.handlePrevious
                    , handleNext =
                        if index == 0 then
                            node.handleNext

                        else
                            reflectVector line.degrees node.handlePrevious
                    }
                }

            else
                traced_

        mirrored : List Traced
        mirrored =
            List.indexedMap Tuple.pair run
                |> List.filter (\( index, traced_ ) -> not (isShared index traced_))
                |> List.map Tuple.second
    in
    List.indexedMap share run ++ images line mirrored


{-| The curve (given by the place of the node it starts at) where a mirror opens a path that is
all on its near side. One with an end on the line comes first, then the one nearest to the line
as a whole. Of several equally good ones in a row it is the middle one, so that a shape made by
a mirror stays symmetrical when it is mirrored again.
-}
facingCurve : MirrorLine -> List Traced -> Int
facingCurve line path =
    let
        endsOnLine : Node -> Int
        endsOnLine node =
            if abs (sideOf line node.position) <= onLine then
                1

            else
                0

        -- The ends on the line, and how far over the curve's four points are, added up.
        scores : List ( Int, Float )
        scores =
            List.map2
                (\a b ->
                    ( endsOnLine a.node + endsOnLine b.node
                    , sideOf line a.node.position
                        + sideOf line (add a.node.position a.node.handleNext)
                        + sideOf line (add b.node.position b.node.handlePrevious)
                        + sideOf line b.node.position
                    )
                )
                path
                (rotate 1 path)

        isBest : List Bool
        isBest =
            case List.maximum scores of
                Just ( mostEnds, furthest ) ->
                    List.map (\( ends, over ) -> ends == mostEnds && over > furthest - 0.01) scores

                Nothing ->
                    []

        count : Int
        count =
            List.length path

        firstOfRun : Maybe Int
        firstOfRun =
            List.map2 (\best before -> best && not before) isBest (rotate (count - 1) isBest)
                |> indexWhere identity
    in
    case firstOfRun of
        Just first ->
            let
                length =
                    rotate first isBest |> indexWhere not |> Maybe.withDefault 1
            in
            modBy count (first + (length - 1) // 2)

        Nothing ->
            0


{-| What a mirror makes of a closed path: one closed path, of the nodes on the near side and
their images. The two halves join where the nodes on the far side were left out, or with none
there, in place of the curve facing the line (`facingCurve`).
-}
mirrorPath : MirrorLine -> List Traced -> List (List Traced)
mirrorPath line path =
    let
        isAway : Traced -> Bool
        isAway traced_ =
            sideOf line traced_.node.position > onLine

        opening : Int
        opening =
            case indexWhere isAway path of
                Just away ->
                    away

                Nothing ->
                    facingCurve line path
    in
    case List.filter (\traced_ -> not (isAway traced_)) (rotate (opening + 1) path) of
        [] ->
            []

        run ->
            [ joined line run ]


{-| A piece of the shape and its copies.
-}
copiesOf :
    { copies : OneOrGreater, offset : VectorEditor.Fill.Point }
    -> List (List Traced)
    -> List (List (List Traced))
copiesOf { copies, offset } piece =
    piece
        :: List.map
            (\i ->
                let
                    by =
                        { x = toFloat i * offset.x, y = toFloat i * offset.y }

                    moved traced_ =
                        let
                            node =
                                traced_.node
                        in
                        { origin = Image, node = { node | position = add node.position by } }
                in
                List.map (List.map moved) piece
            )
            (List.range 1 (OneOrGreater.toInt copies))


applyModifier : Modifier -> List (List (List Traced)) -> List (List (List Traced))
applyModifier modifier shape =
    if modifier.enabled then
        case modifier.kind of
            Mirror line ->
                List.map (List.concatMap (mirrorPath line)) shape

            Copy copy ->
                List.concatMap (copiesOf copy) shape

    else
        shape


{-| The shape the modifiers make of the paths, as pieces drawn one over another, each of closed
paths filled even-odd. The first piece is the one made from the nodes themselves (if any of
them are left).
-}
traced : List Modifier -> List (List Node) -> List (List (List Traced))
traced modifiers paths =
    List.foldl
        applyModifier
        [ List.indexedMap
            (\pathIndex path ->
                List.indexedMap
                    (\nodeIndex node ->
                        { node = node, origin = Original { pathIndex = pathIndex, nodeIndex = nodeIndex } }
                    )
                    path
            )
            paths
        ]
        modifiers
        |> List.map (List.filter (\path -> not (List.isEmpty path)))
        |> List.filter (\piece -> not (List.isEmpty piece))


{-| `traced` without where the nodes came from.
-}
pieces : Layer -> List (List (List Node))
pieces layer =
    traced layer.modifiers layer.paths |> List.map (List.map (List.map .node))


{-| The middle of the box around the points, or of the frame if there are none.
-}
middle : List VectorEditor.Fill.Point -> VectorEditor.Fill.Point
middle points =
    case points of
        first :: rest ->
            let
                ( low, high ) =
                    List.foldl
                        (\point ( lowest, highest ) ->
                            ( { x = min lowest.x point.x, y = min lowest.y point.y }
                            , { x = max highest.x point.x, y = max highest.y point.y }
                            )
                        )
                        ( first, first )
                        rest
            in
            { x = (low.x + high.x) / 2, y = (low.y + high.y) / 2 }

        [] ->
            { x = frame.left + frame.size / 2, y = frame.top + frame.size / 2 }


{-| Moves the layer's shape: its nodes and the lines it is mirrored across.
-}
move : VectorEditor.Fill.Point -> Layer -> Layer
move offset layer =
    { layer
        | paths = List.map (List.map (\node -> { node | position = add node.position offset })) layer.paths
        , modifiers =
            List.map
                (\modifier ->
                    case modifier.kind of
                        Mirror line ->
                            { modifier | kind = Mirror { line | point = add line.point offset } }

                        Copy _ ->
                            modifier
                )
                layer.modifiers
    }


{-| The layers filled, in order, as triangles (corners and colour) with the frame's top
left corner at (0, 0) and `scale` pixels to a unit, the curves smooth enough for that size.
-}
triangles :
    Float
    -> List Layer
    -> List ( Color, ( VectorEditor.Fill.Point, VectorEditor.Fill.Point, VectorEditor.Fill.Point ) )
triangles scale layers =
    List.concatMap
        (\layer ->
            List.concatMap
                (\piece ->
                    outlines scale piece
                        |> VectorEditor.Fill.fill
                        |> List.map (Tuple.pair layer.color)
                )
                (pieces layer)
        )
        layers


{-| The picture (what is in the frame) as `size` x `size` pixels with smooth edges, as
Image.Pixels takes them.
-}
pixels : Int -> List Layer -> Array Int
pixels size layers =
    VectorEditor.Raster.raster size
        (List.concatMap
            (\layer ->
                List.map
                    (\piece -> { color = layer.color, outlines = outlines (toFloat size / frame.size) piece })
                    (pieces layer)
            )
            layers
        )


{-| A piece's outlines with the frame's top left corner at (0, 0) and `scale` pixels to a unit.
-}
outlines : Float -> List (List Node) -> List (List VectorEditor.Fill.Point)
outlines scale piece =
    let
        toPixels point =
            { x = (point.x - frame.left) * scale, y = (point.y - frame.top) * scale }
    in
    List.map (\path -> flattenPath (scale * 4) path |> List.map toPixels) piece



-- SVG


{-| The picture (what is in the frame) as an SVG file, `size` pixels across and down, with
the curves as curves.
-}
svg : Int -> List Layer -> String
svg size layers =
    let
        side =
            String.fromInt size

        viewBox =
            String.join " " (List.map String.fromFloat [ frame.left, frame.top, frame.size, frame.size ])
    in
    "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\""
        ++ side
        ++ "\" height=\""
        ++ side
        ++ "\" viewBox=\""
        ++ viewBox
        ++ "\">\n"
        ++ String.concat
            (List.concatMap (\layer -> List.map (svgPath layer.color) (pieces layer)) layers)
        ++ "</svg>\n"


{-| A piece of a layer as one path, filled even-odd as `VectorEditor.Fill` does it.
-}
svgPath : Color -> List (List Node) -> String
svgPath color piece =
    let
        rgba =
            Color.toInt color

        outlinesData =
            String.join " " (List.filterMap svgOutline piece)

        opacity =
            if modBy 256 rgba == 255 then
                ""

            else
                " fill-opacity=\"" ++ String.fromFloat (toFloat (modBy 256 rgba) / 255) ++ "\""
    in
    if String.isEmpty outlinesData then
        ""

    else
        "<path fill=\"#"
            ++ String.padLeft 6 '0' (Hex.toString (rgba // 256))
            ++ "\""
            ++ opacity
            ++ " fill-rule=\"evenodd\" d=\""
            ++ outlinesData
            ++ "\"/>\n"


svgOutline : List Node -> Maybe String
svgOutline nodes =
    case nodes of
        first :: rest ->
            let
                point p =
                    String.fromFloat p.x ++ " " ++ String.fromFloat p.y

                segment a b =
                    if a.handleNext == { x = 0, y = 0 } && b.handlePrevious == { x = 0, y = 0 } then
                        "L " ++ point b.position

                    else
                        "C "
                            ++ point (add a.position a.handleNext)
                            ++ " "
                            ++ point (add b.position b.handlePrevious)
                            ++ " "
                            ++ point b.position
            in
            Just
                ("M "
                    ++ point first.position
                    ++ " "
                    ++ String.join " " (List.map2 segment nodes (rest ++ [ first ]))
                    ++ " Z"
                )

        [] ->
            Nothing



-- FILE


encode : List Layer -> String
encode layers =
    let
        node n =
            Json.Encode.list
                Json.Encode.float
                [ n.position.x, n.position.y, n.handlePrevious.x, n.handlePrevious.y, n.handleNext.x, n.handleNext.y ]

        layer l =
            Json.Encode.object
                ([ ( "color", Json.Encode.string (String.padLeft 8 '0' (Hex.toString (Color.toInt l.color))) )
                 , ( "paths", Json.Encode.list (Json.Encode.list node) l.paths )
                 ]
                    ++ (if List.isEmpty l.modifiers then
                            []

                        else
                            [ ( "modifiers", Json.Encode.list encodeModifier l.modifiers ) ]
                       )
                )
    in
    Json.Encode.encode
        0
        (Json.Encode.object [ ( "version", Json.Encode.int 2 ), ( "layers", Json.Encode.list layer layers ) ])
        ++ "\n"


encodeModifier : Modifier -> Json.Encode.Value
encodeModifier modifier =
    let
        point p =
            Json.Encode.list Json.Encode.float [ p.x, p.y ]

        enabled =
            ( "enabled", Json.Encode.bool modifier.enabled )
    in
    case modifier.kind of
        Mirror line ->
            Json.Encode.object
                [ ( "type", Json.Encode.string "mirror" )
                , enabled
                , ( "point", point line.point )
                , ( "degrees", Json.Encode.int line.degrees )
                ]

        Copy copy ->
            Json.Encode.object
                [ ( "type", Json.Encode.string "copy" )
                , enabled
                , ( "copies", Json.Encode.int (OneOrGreater.toInt copy.copies) )
                , ( "offset", point copy.offset )
                ]


decodeModifier : Json.Decode.Decoder Modifier
decodeModifier =
    let
        point =
            Json.Decode.list Json.Decode.float
                |> Json.Decode.andThen
                    (\numbers ->
                        case numbers of
                            [ x, y ] ->
                                Json.Decode.succeed { x = x, y = y }

                            _ ->
                                Json.Decode.fail "a point is 2 numbers"
                    )

        kind =
            Json.Decode.field "type" Json.Decode.string
                |> Json.Decode.andThen
                    (\name ->
                        case name of
                            "mirror" ->
                                Json.Decode.map2
                                    (\at degrees -> Mirror { point = at, degrees = degrees })
                                    (Json.Decode.field "point" point)
                                    (Json.Decode.field "degrees" Json.Decode.int)

                            "copy" ->
                                Json.Decode.map2
                                    (\copies offset ->
                                        Copy
                                            { copies = OneOrGreater.atLeastOne (min maxCopies copies)
                                            , offset = offset
                                            }
                                    )
                                    (Json.Decode.field "copies" Json.Decode.int)
                                    (Json.Decode.field "offset" point)

                            _ ->
                                Json.Decode.fail "not a modifier"
                    )
    in
    Json.Decode.map2
        (\enabled found -> { enabled = enabled, kind = found })
        (Json.Decode.field "enabled" Json.Decode.bool)
        kind


decode : String -> Maybe (List Layer)
decode text =
    let
        node =
            Json.Decode.list Json.Decode.float
                |> Json.Decode.andThen
                    (\numbers ->
                        case numbers of
                            [ x, y, px, py, nx, ny ] ->
                                Json.Decode.succeed
                                    { position = { x = x, y = y }
                                    , handlePrevious = { x = px, y = py }
                                    , handleNext = { x = nx, y = ny }
                                    }

                            _ ->
                                Json.Decode.fail "a node is 6 numbers"
                    )

        color =
            Json.Decode.string
                |> Json.Decode.andThen
                    (\hex ->
                        case Hex.fromString (String.toLower hex) of
                            Ok n ->
                                Json.Decode.succeed
                                    (Color.rgba255
                                        (n // 16777216)
                                        (modBy 256 (n // 65536))
                                        (modBy 256 (n // 256))
                                        (modBy 256 n)
                                    )

                            Err _ ->
                                Json.Decode.fail "not a colour"
                    )

        modifiers =
            Json.Decode.maybe (Json.Decode.field "modifiers" Json.Decode.value)
                |> Json.Decode.andThen
                    (\found ->
                        case found of
                            Just _ ->
                                Json.Decode.field "modifiers" (Json.Decode.list decodeModifier)

                            Nothing ->
                                Json.Decode.succeed []
                    )

        layer =
            Json.Decode.map3
                Layer
                (Json.Decode.field "paths" (Json.Decode.list (Json.Decode.list node)))
                (Json.Decode.field "color" color)
                modifiers

        layers =
            Json.Decode.field "layers" (Json.Decode.list layer)

        file =
            Json.Decode.oneOf
                [ Json.Decode.field "version" Json.Decode.int
                    |> Json.Decode.andThen (\_ -> layers)
                , Json.Decode.map (List.map (move { x = 28, y = 128 })) layers
                ]
    in
    Json.Decode.decodeString file text |> Result.toMaybe
