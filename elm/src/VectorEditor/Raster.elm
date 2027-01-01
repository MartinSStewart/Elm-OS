module VectorEditor.Raster exposing (Layer, raster)

{-| Drawing a vector picture's layers into a square of pixels with smooth edges, which the
renderer doesn't give triangles. Each layer is filled the way VectorEditor.Fill does
(even-odd). A pixel gets as much of the colour as the shape covers of it: the exact width in
each of a few rows of samples, averaged. The layers go over each other in order.
-}

import Array exposing (Array)
import Color exposing (Color)
import VectorEditor.Fill


type alias Layer =
    { color : Color, outlines : List (List VectorEditor.Fill.Point) }


{-| Rows of samples to a pixel.
-}
samples : Int
samples =
    4


{-| The `size` x `size` pixels, row by row, each 0xRRGGBBAA (as Image.Pixels takes them).
The outlines are in pixels, from the picture's top left corner.
-}
raster : Int -> List Layer -> Array Int
raster size layers =
    List.foldl
        (\{ color, outlines } pixels ->
            List.map2 (over (Color.toInt color)) (coverage size (VectorEditor.Fill.edges outlines)) pixels
        )
        (List.repeat (size * size) 0)
        layers
        |> Array.fromList


{-| A colour covering this much of a pixel (0 to 1), over what the pixel has.
-}
over : Int -> Float -> Int -> Int
over color covered below =
    let
        alphaOf pixel =
            toFloat (modBy 256 pixel) / 255

        sourceAlpha =
            covered * alphaOf color
    in
    if sourceAlpha <= 0 then
        below

    else if sourceAlpha >= 1 then
        color

    else
        let
            belowAlpha =
                alphaOf below * (1 - sourceAlpha)

            alpha =
                sourceAlpha + belowAlpha

            part unit =
                let
                    of_ pixel =
                        toFloat (modBy 256 (pixel // unit))
                in
                round ((of_ color * sourceAlpha + of_ below * belowAlpha) / alpha) * unit
        in
        part 16777216 + part 65536 + part 256 + round (alpha * 255)


{-| How much of each pixel the edges' inside covers, 0 to 1, row by row.
-}
coverage : Int -> List VectorEditor.Fill.Edge -> List Float
coverage size edges =
    List.range 0 (size - 1)
        |> List.concatMap
            (\row ->
                let
                    reaching =
                        List.filter (\edge -> edge.y0 < toFloat row + 1 && edge.y1 > toFloat row) edges
                in
                if List.isEmpty reaching then
                    List.repeat size 0

                else
                    List.range 0 (samples - 1)
                        |> List.concatMap
                            (\sample -> crossings (toFloat row + (toFloat sample + 0.5) / toFloat samples) reaching)
                        |> rowCoverage size
            )


{-| Where the edges that go over a row of samples cross it, from left to right: with a 1
where the shape starts, and a -1 where it ends.
-}
crossings : Float -> List VectorEditor.Fill.Edge -> List ( Float, Float )
crossings y edges =
    List.filter (\edge -> edge.y0 <= y && y < edge.y1) edges
        |> List.map (\edge -> VectorEditor.Fill.xAt edge y)
        |> List.sort
        |> List.indexedMap
            (\index x ->
                ( x
                , if modBy 2 index == 0 then
                    1

                  else
                    -1
                )
            )


{-| How much of each pixel of a row is covered, from the crossings of all its rows of samples.
-}
rowCoverage : Int -> List ( Float, Float ) -> List Float
rowCoverage size found =
    let
        -- `inside` is how many of the rows of samples are in the shape at the pixel's left.
        go x inside rest soFar =
            if x >= size then
                List.reverse soFar

            else
                let
                    taken =
                        take (toFloat x + 1) inside inside rest
                in
                go (x + 1) taken.inside taken.rest (taken.sum / toFloat samples :: soFar)

        -- Takes the crossings left of `right`, a pixel's right side.
        take right inside sum rest =
            case rest of
                ( x, change ) :: later ->
                    if x < right then
                        take right (inside + change) (sum + change * min 1 (right - x)) later

                    else
                        { inside = inside, sum = sum, rest = rest }

                [] ->
                    { inside = inside, sum = sum, rest = rest }
    in
    go 0 0 (List.sortBy Tuple.first found) []
