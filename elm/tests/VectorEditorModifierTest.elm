module VectorEditorModifierTest exposing (suite)

import Expect
import OneOrGreater
import Test exposing (Test)
import VectorEditor.Shape


corner : Float -> Float -> VectorEditor.Shape.Node
corner x y =
    { position = { x = x, y = y }, handlePrevious = { x = 0, y = 0 }, handleNext = { x = 0, y = 0 } }


{-| A mirror down x = 100, whose left side is kept.
-}
mirror : VectorEditor.Shape.Modifier
mirror =
    { enabled = True, kind = VectorEditor.Shape.Mirror { point = { x = 100, y = 0 }, degrees = 90 } }


copy : Int -> Float -> VectorEditor.Shape.Modifier
copy copies x =
    { enabled = True
    , kind = VectorEditor.Shape.Copy { copies = OneOrGreater.atLeastOne copies, offset = { x = x, y = 0 } }
    }


{-| The shape of one path, as its pieces' paths' node positions.
-}
shape : List VectorEditor.Shape.Modifier -> List VectorEditor.Shape.Node -> List (List (List ( Int, Int )))
shape modifiers path =
    VectorEditor.Shape.traced modifiers [ path ]
        |> List.map
            (List.map
                (List.map (\traced -> ( round traced.node.position.x, round traced.node.position.y )))
            )


suite : Test
suite =
    Test.describe "VectorEditor.Shape's modifiers"
        [ Test.test "a mirror leaves out the far side and mirrors the rest, which is joined to it"
            (\_ ->
                shape [ mirror ] [ corner 50 10, corner 130 20, corner 140 60, corner 60 70 ]
                    |> Expect.equal [ [ [ ( 60, 70 ), ( 50, 10 ), ( 150, 10 ), ( 140, 70 ) ] ] ]
            )
        , Test.test "points on the line are shared by the two halves"
            (\_ ->
                shape [ mirror ] [ corner 100 10, corner 50 40, corner 100 70 ]
                    |> Expect.equal [ [ [ ( 100, 10 ), ( 50, 40 ), ( 100, 70 ), ( 150, 40 ) ] ] ]
            )
        , Test.test "a path all on the near side is opened at the curve facing the line and joined to its image"
            (\_ ->
                shape [ mirror ] [ corner 10 10, corner 30 10, corner 20 30 ]
                    |> Expect.equal
                        [ [ [ ( 20, 30 ), ( 10, 10 ), ( 30, 10 ), ( 170, 10 ), ( 190, 10 ), ( 180, 30 ) ] ] ]
            )
        , Test.test "two mirrors of a corner make a shape that is the same on all sides"
            (\_ ->
                shape
                    [ mirror
                    , { enabled = True, kind = VectorEditor.Shape.Mirror { point = { x = 0, y = 100 }, degrees = 0 } }
                    ]
                    [ corner 10 10, corner 30 10, corner 30 30, corner 10 30 ]
                    |> Expect.equal
                        [ [ [ ( 30, 30 )
                            , ( 10, 30 )
                            , ( 10, 10 )
                            , ( 30, 10 )
                            , ( 170, 10 )
                            , ( 190, 10 )
                            , ( 190, 30 )
                            , ( 170, 30 )
                            , ( 170, 170 )
                            , ( 190, 170 )
                            , ( 190, 190 )
                            , ( 170, 190 )
                            , ( 30, 190 )
                            , ( 10, 190 )
                            , ( 10, 170 )
                            , ( 30, 170 )
                            ]
                          ]
                        ]
            )
        , Test.test "the handles are mirrored too"
            (\_ ->
                VectorEditor.Shape.traced
                    [ mirror ]
                    [ [ { position = { x = 50, y = 0 }
                        , handlePrevious = { x = -1, y = -2 }
                        , handleNext = { x = 3, y = 4 }
                        }
                      , corner 150 0
                      ]
                    ]
                    |> List.concatMap (List.concatMap (List.map .node))
                    |> List.map
                        (\node ->
                            List.map round
                                [ node.position.x
                                , node.handlePrevious.x
                                , node.handlePrevious.y
                                , node.handleNext.x
                                , node.handleNext.y
                                ]
                        )
                    |> Expect.equal [ [ 50, -1, -2, 3, 4 ], [ 150, -3, 4, 1, -2 ] ]
            )
        , Test.test "copies are each further on, drawn one over another"
            (\_ ->
                shape [ copy 2 40 ] [ corner 0 0, corner 10 0, corner 0 10 ]
                    |> Expect.equal
                        [ [ [ ( 0, 0 ), ( 10, 0 ), ( 0, 10 ) ] ]
                        , [ [ ( 40, 0 ), ( 50, 0 ), ( 40, 10 ) ] ]
                        , [ [ ( 80, 0 ), ( 90, 0 ), ( 80, 10 ) ] ]
                        ]
            )
        , Test.test "the order of the modifiers matters"
            (\_ ->
                let
                    triangle =
                        [ corner 60 0, corner 80 0, corner 60 10 ]
                in
                Expect.equal
                    -- The copy at 120 is all on the far side of the mirror.
                    ( [ 1, 1 ], [ 1 ] )
                    ( List.map List.length (shape [ mirror, copy 1 60 ] triangle)
                    , List.map List.length (shape [ copy 1 60, mirror ] triangle)
                    )
            )
        , Test.test "a modifier that is off does nothing"
            (\_ ->
                shape [ { mirror | enabled = False } ] [ corner 150 0, corner 160 0, corner 150 10 ]
                    |> Expect.equal [ [ [ ( 150, 0 ), ( 160, 0 ), ( 150, 10 ) ] ] ]
            )
        ]
