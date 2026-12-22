module VectorEditorFillTest exposing (suite)

import Expect
import Test exposing (Test)
import VectorEditor.Fill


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
        ]
