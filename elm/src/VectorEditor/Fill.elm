module VectorEditor.Fill exposing (Edge, Point, edges, fill, xAt)

{-| Filling closed shapes with flat triangles, which is all the renderer draws.

A point is inside the shape if a line from it to infinity crosses the outline an odd number
of times (even-odd), so where the outline overlaps itself an even number of times (or
loops round a hole) it's left empty.

The method: cut the plane into horizontal slabs at every y where the outline has a corner.
Inside one slab no two edges can cross (unless the outline crosses itself there, which
only misplaces some pixels of that slab), so the edges that span it, sorted from left to
right, alternate between entering and leaving the shape, and each entering and leaving
pair bounds a trapezoid of two triangles.

-}


type alias Point =
    { x : Float, y : Float }


{-| An edge that goes down the screen from (x0, y0) to (x1, y1), so y0 < y1.
-}
type alias Edge =
    { x0 : Float, y0 : Float, x1 : Float, y1 : Float }


type alias Crossing =
    { top : Float, bottom : Float, middle : Float }


{-| The triangles that fill the polygons. Each polygon is closed by an edge from its last
point to its first.
-}
fill : List (List Point) -> List ( Point, Point, Point )
fill polygons =
    let
        sorted : List Edge
        sorted =
            edges polygons
                |> List.sortBy .y0

        ys : List Float
        ys =
            List.concatMap (\edge -> [ edge.y0, edge.y1 ]) sorted
                |> List.sort
                |> dedupe
    in
    sweep ys sorted [] []


{-| The edges of closed polygons that aren't level, each pointing down.
-}
edges : List (List Point) -> List Edge
edges polygons =
    List.concatMap polygonEdges polygons


polygonEdges : List Point -> List Edge
polygonEdges polygon =
    case polygon of
        first :: rest ->
            List.map2 toEdge polygon (rest ++ [ first ])
                |> List.filterMap identity

        [] ->
            []


toEdge : Point -> Point -> Maybe Edge
toEdge a b =
    if a.y < b.y then
        Just { x0 = a.x, y0 = a.y, x1 = b.x, y1 = b.y }

    else if a.y > b.y then
        Just { x0 = b.x, y0 = b.y, x1 = a.x, y1 = a.y }

    else
        Nothing


dedupe : List Float -> List Float
dedupe sorted =
    List.foldr
        (\y soFar ->
            case soFar of
                next :: _ ->
                    if next == y then
                        soFar

                    else
                        y :: soFar

                [] ->
                    [ y ]
        )
        []
        sorted


{-| Goes down the slabs between consecutive ys. `pending` are the edges that start below
the slab (sorted by where they start), `active` the ones that have started and not yet
ended.
-}
sweep :
    List Float
    -> List Edge
    -> List Edge
    -> List ( Point, Point, Point )
    -> List ( Point, Point, Point )
sweep ys pending active triangles =
    case ys of
        top :: ((bottom :: _) as rest) ->
            let
                ( starting, later ) =
                    startedBy top pending []

                current : List Edge
                current =
                    List.filter (\edge -> edge.y1 > top) (starting ++ active)

                crossings : List Crossing
                crossings =
                    List.map
                        (\edge ->
                            let
                                a =
                                    xAt edge top

                                b =
                                    xAt edge bottom
                            in
                            { top = a, bottom = b, middle = (a + b) / 2 }
                        )
                        current
                        |> List.sortBy .middle
            in
            sweep rest later current (trapezoids top bottom crossings triangles)

        _ ->
            triangles


startedBy : Float -> List Edge -> List Edge -> ( List Edge, List Edge )
startedBy y pending started =
    case pending of
        edge :: rest ->
            if edge.y0 <= y then
                startedBy y rest (edge :: started)

            else
                ( started, pending )

        [] ->
            ( started, [] )


{-| Where the edge is at a y between its ends.
-}
xAt : Edge -> Float -> Float
xAt edge y =
    edge.x0 + (y - edge.y0) / (edge.y1 - edge.y0) * (edge.x1 - edge.x0)


trapezoids : Float -> Float -> List Crossing -> List ( Point, Point, Point ) -> List ( Point, Point, Point )
trapezoids top bottom crossings triangles =
    case crossings of
        left :: right :: rest ->
            let
                topLeft =
                    { x = left.top, y = top }

                topRight =
                    { x = right.top, y = top }

                bottomLeft =
                    { x = left.bottom, y = bottom }

                bottomRight =
                    { x = right.bottom, y = bottom }
            in
            trapezoids
                top
                bottom
                rest
                (( topLeft, topRight, bottomRight ) :: ( topLeft, bottomRight, bottomLeft ) :: triangles)

        _ ->
            triangles
