module VectorEditor.Raster exposing (Layer, raster)

{-| Drawing the layers into a small square picture of coloured pixels, such as an icon.
Each layer is filled the way VectorEditor.Fill does (even-odd), and the edges are smoothed
by averaging several rows of samples a pixel and the exact width of each span in a row, so
a pixel half covered gets half the colour's alpha. The layers go over each other in order.
-}

import Array
import VectorEditor.Fill


type alias Layer =
    { red : Int
    , green : Int
    , blue : Int
    , alpha : Int
    , polygons : List (List VectorEditor.Fill.Point)
    }


{-| A pixel's colour and opacity, each 0 to 1, not premultiplied.
-}
type alias Pixel =
    { red : Float, green : Float, blue : Float, alpha : Float }


clear : Pixel
clear =
    { red = 0, green = 0, blue = 0, alpha = 0 }


{-| The `size` x `size` pixels, row by row, each 0xRRGGBBAA (as Image.Pixels takes them).
The polygons are in pixels, from the picture's top left corner. `samples` rows of samples a
pixel.
-}
raster : { size : Int, samples : Int } -> List Layer -> Array.Array Int
raster { size, samples } layers =
    List.foldl
        (\layer pixels ->
            let
                covered =
                    coverage size samples (VectorEditor.Fill.edges layer.polygons)
            in
            Array.indexedMap (\i pixel -> over layer (Array.get i covered |> Maybe.withDefault 0) pixel) pixels
        )
        (Array.repeat (size * size) clear)
        layers
        |> Array.map pack


over : Layer -> Float -> Pixel -> Pixel
over layer covered below =
    let
        sourceAlpha =
            covered * toFloat layer.alpha / 255

        alpha =
            sourceAlpha + below.alpha * (1 - sourceAlpha)

        channel source under =
            if alpha == 0 then
                0

            else
                (source * sourceAlpha + under * below.alpha * (1 - sourceAlpha)) / alpha
    in
    { red = channel (toFloat layer.red / 255) below.red
    , green = channel (toFloat layer.green / 255) below.green
    , blue = channel (toFloat layer.blue / 255) below.blue
    , alpha = alpha
    }


pack : Pixel -> Int
pack pixel =
    let
        byte value =
            clamp 0 255 (round (value * 255))
    in
    byte pixel.red * 16777216 + byte pixel.green * 65536 + byte pixel.blue * 256 + byte pixel.alpha


{-| How much of each pixel the edges' inside covers, 0 to 1, row by row.
-}
coverage : Int -> Int -> List VectorEditor.Fill.Edge -> Array.Array Float
coverage size samples edges =
    List.range 0 (size - 1)
        |> List.concatMap
            (\row ->
                let
                    top =
                        toFloat row

                    reaching =
                        List.filter (\edge -> edge.y0 < top + 1 && edge.y1 > top) edges
                in
                List.range 0 (samples - 1)
                    |> List.foldl
                        (\sample sums ->
                            addSpans
                                size
                                (crossings (top + (toFloat sample + 0.5) / toFloat samples) reaching)
                                sums
                        )
                        (Array.repeat size 0)
                    |> Array.toList
                    |> List.map (\sum -> sum / toFloat samples)
            )
        |> Array.fromList


{-| Where the edges that go over a row of samples cross it, from left to right.
-}
crossings : Float -> List VectorEditor.Fill.Edge -> List Float
crossings y edges =
    List.filter (\edge -> edge.y0 <= y && y < edge.y1) edges
        |> List.map (\edge -> VectorEditor.Fill.xAt edge y)
        |> List.sort


{-| Adds how much of each pixel of a row the spans between the crossings (first to second,
third to fourth...) cover.
-}
addSpans : Int -> List Float -> Array.Array Float -> Array.Array Float
addSpans size xs sums =
    case xs of
        left :: right :: rest ->
            addSpans size rest (addSpan size left right sums)

        _ ->
            sums


addSpan : Int -> Float -> Float -> Array.Array Float -> Array.Array Float
addSpan size left right sums =
    List.range (max 0 (floor left)) (min (size - 1) (ceiling right - 1))
        |> List.foldl
            (\x row ->
                let
                    covered =
                        max 0 (min right (toFloat x + 1) - max left (toFloat x))
                in
                Array.set x (Maybe.withDefault 0 (Array.get x row) + covered) row
            )
            sums
