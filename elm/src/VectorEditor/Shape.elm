module VectorEditor.Shape exposing
    ( Layer
    , Node
    , curvePoints
    , decode
    , encode
    , flattenPath
    , frame
    , pixels
    , svg
    , triangles
    )

{-| A vector drawing's layers, how their curves become points and triangles, and the file
a saved one is (for elm/assets, see Drawing.elm): JSON text, so a commit's diff can be
read.

    { "layers":
        [ { "color": "ff8000ff"
          , "paths": [ [ [ x, y, previousX, previousY, nextX, nextY ], ... ], ... ]
          }
        ]
    }

`color` is 0xRRGGBBAA in hex; each node is its position and its two handles (from the
position), in the drawing's own units. The file also has "version": 2. Files without it
were saved when the frame's top left corner was at (-28, -128) rather than at the origin,
and `decode` moves them to match.

-}

import Array exposing (Array)
import Color exposing (Color)
import Hex
import Json.Decode
import Json.Encode
import VectorEditor.Fill
import VectorEditor.Raster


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


{-| The part of the drawing that is the picture (and the editor's icon), in its own units.
-}
frame : { left : Float, top : Float, size : Float }
frame =
    { left = 0, top = 0, size = 256 }


add : VectorEditor.Fill.Point -> VectorEditor.Fill.Point -> VectorEditor.Fill.Point
add a b =
    { x = a.x + b.x, y = a.y + b.y }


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
            outlines scale layer
                |> VectorEditor.Fill.fill
                |> List.map (Tuple.pair layer.color)
        )
        layers


{-| The picture (what is in the frame) as `size` x `size` pixels with smooth edges, as
Image.Pixels takes them.
-}
pixels : Int -> List Layer -> Array Int
pixels size layers =
    VectorEditor.Raster.raster size
        (List.map (\layer -> { color = layer.color, outlines = outlines (toFloat size / frame.size) layer }) layers)


{-| A layer's outlines with the frame's top left corner at (0, 0) and `scale` pixels to a unit.
-}
outlines : Float -> Layer -> List (List VectorEditor.Fill.Point)
outlines scale layer =
    let
        toPixels point =
            { x = (point.x - frame.left) * scale, y = (point.y - frame.top) * scale }
    in
    List.map (\path -> flattenPath (scale * 4) path |> List.map toPixels) layer.paths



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
        ++ String.concat (List.map svgPath layers)
        ++ "</svg>\n"


{-| A layer as one path, filled even-odd as `VectorEditor.Fill` does it.
-}
svgPath : Layer -> String
svgPath layer =
    let
        rgba =
            Color.toInt layer.color

        outlinesData =
            String.join " " (List.filterMap svgOutline layer.paths)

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
                [ ( "color", Json.Encode.string (String.padLeft 8 '0' (Hex.toString (Color.toInt l.color))) )
                , ( "paths", Json.Encode.list (Json.Encode.list node) l.paths )
                ]
    in
    Json.Encode.encode
        0
        (Json.Encode.object [ ( "version", Json.Encode.int 2 ), ( "layers", Json.Encode.list layer layers ) ])
        ++ "\n"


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

        layer =
            Json.Decode.map2
                Layer
                (Json.Decode.field "paths" (Json.Decode.list (Json.Decode.list node)))
                (Json.Decode.field "color" color)

        layers =
            Json.Decode.field "layers" (Json.Decode.list layer)

        file =
            Json.Decode.oneOf
                [ Json.Decode.field "version" Json.Decode.int
                    |> Json.Decode.andThen (\_ -> layers)
                , Json.Decode.map (List.map (moveLayer { x = 28, y = 128 })) layers
                ]
    in
    Json.Decode.decodeString file text |> Result.toMaybe


moveLayer : VectorEditor.Fill.Point -> Layer -> Layer
moveLayer offset layer =
    { layer | paths = List.map (List.map (\node -> { node | position = add node.position offset })) layer.paths }
