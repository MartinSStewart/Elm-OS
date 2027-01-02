module VectorEditorSvgTest exposing (suite)

import Color
import Expect
import Test exposing (Test)
import VectorEditor.Shape


corner : Float -> Float -> VectorEditor.Shape.Node
corner x y =
    { position = { x = x, y = y }, handlePrevious = { x = 0, y = 0 }, handleNext = { x = 0, y = 0 } }


suite : Test
suite =
    Test.describe "VectorEditor.Shape.svg"
        [ Test.test "straight and curved edges, colour and see-through"
            (\_ ->
                Expect.equal
                    "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"512\" height=\"512\" viewBox=\"0 0 256 256\">\n<path fill=\"#ff8000\" fill-rule=\"evenodd\" d=\"M 0 0 L 10 0 C 10 5 0 10 0 10 L 0 0 Z\"/>\n</svg>\n"
                    (VectorEditor.Shape.svg 512
                        [ { color = Color.rgba255 255 128 0 255
                          , paths =
                                [ [ corner 0 0
                                  , { position = { x = 10, y = 0 }
                                    , handlePrevious = { x = 0, y = 0 }
                                    , handleNext = { x = 0, y = 5 }
                                    }
                                  , corner 0 10
                                  ]
                                ]
                          , modifiers = []
                          }
                        , { color = Color.rgba255 0 0 0 0, paths = [ [] ], modifiers = [] }
                        ]
                    )
            )
        ]
