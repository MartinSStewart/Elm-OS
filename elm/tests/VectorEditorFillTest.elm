module VectorEditorFillTest exposing (suite)

import Array
import Expect
import Test exposing (Test)
import VectorEditor.Fill
import VectorEditor.Raster


area : List ( VectorEditor.Fill.Point, VectorEditor.Fill.Point, VectorEditor.Fill.Point ) -> Float
area triangles =
    List.sum
        (List.map
            (\( a, b, c ) -> abs ((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2)
            triangles
        )


square : Float -> Float -> Float -> List VectorEditor.Fill.Point
square left top size =
    [ { x = left, y = top }
    , { x = left + size, y = top }
    , { x = left + size, y = top + size }
    , { x = left, y = top + size }
    ]


suite : Test
suite =
    Test.describe "VectorEditor.Fill"
        [ Test.test "a square"
            (\_ -> VectorEditor.Fill.fill [ square 0 0 10 ] |> area |> Expect.within (Expect.Absolute 0.0001) 100)
        , Test.test "a triangle"
            (\_ ->
                VectorEditor.Fill.fill [ [ { x = 0, y = 0 }, { x = 10, y = 0 }, { x = 0, y = 10 } ] ]
                    |> area
                    |> Expect.within (Expect.Absolute 0.0001) 50
            )
        , Test.test "a square with a hole"
            (\_ ->
                VectorEditor.Fill.fill [ square 0 0 10, square 3 3 4 ]
                    |> area
                    |> Expect.within (Expect.Absolute 0.0001) 84
            )
        , Test.test "two squares that overlap leave the overlap empty"
            (\_ ->
                VectorEditor.Fill.fill [ square 0 0 10, square 5 5 10 ]
                    |> area
                    |> Expect.within (Expect.Absolute 0.0001) 150
            )
        , Test.test "an empty polygon"
            (\_ -> VectorEditor.Fill.fill [ [] ] |> Expect.equal [])
        , Test.test "a rasterized square covers whole pixels and half pixels"
            (\_ ->
                let
                    pixels =
                        VectorEditor.Raster.raster
                            { size = 4, samples = 4 }
                            [ { red = 255, green = 0, blue = 0, alpha = 255, polygons = [ square 1 1.5 2 ] } ]

                    alphaAt x y =
                        Array.get (y * 4 + x) pixels |> Maybe.withDefault -1 |> modBy 256
                in
                Expect.equal
                    [ alphaAt 0 0, alphaAt 1 2, alphaAt 1 1, alphaAt 3 3 ]
                    [ 0, 255, 128, 0 ]
            )
        ]
