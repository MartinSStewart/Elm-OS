module PaintColorTest exposing (suite)

import Color
import Expect
import Paint
import Paint.ColorSpace
import Paint.Types
import Sprite
import Test exposing (Test)
import TestEvent


suite : Test
suite =
    Test.describe "Paint colours"
        [ Test.test "every space gives the colour back"
            (\_ ->
                let
                    colors =
                        [ Color.rgb255 200 30 40
                        , Color.rgb255 10 200 90
                        , Color.rgb255 128 128 128
                        , Color.black
                        , Color.white
                        , Color.rgb255 40 80 200
                        ]

                    back space color =
                        Paint.ColorSpace.fromChannels space 255 (Paint.ColorSpace.toChannels space color)
                in
                Expect.equal
                    (List.map Color.toInt colors)
                    (List.map
                        (\color ->
                            List.foldl
                                (\space c -> back space c)
                                color
                                [ Paint.Types.Hsl, Paint.Types.Hsv, Paint.Types.Lab, Paint.Types.Rgb ]
                                |> Color.toInt
                        )
                        colors
                    )
            )
        , Test.test "red in HSL is 0 degrees, 100% and 50%, and white's CIELAB L is 100"
            (\_ ->
                let
                    ( h, s, l ) =
                        Paint.ColorSpace.toChannels Paint.Types.Hsl (Color.rgb255 255 0 0)

                    ( whiteL, _, _ ) =
                        Paint.ColorSpace.toChannels Paint.Types.Lab Color.white
                in
                Expect.equal [ "0°", "100%", "50%", "100" ]
                    [ Paint.ColorSpace.channelText Paint.Types.Hsl 0 h
                    , Paint.ColorSpace.channelText Paint.Types.Hsl 1 s
                    , Paint.ColorSpace.channelText Paint.Types.Hsl 2 l
                    , Paint.ColorSpace.channelText Paint.Types.Lab 0 whiteL
                    ]
            )
        , Test.test "a slider sets its channel of the colour"
            (\_ ->
                let
                    ( model, _ ) =
                        Paint.onSlide TestEvent.event (Paint.Types.ColorSlider 0) 0.6 Paint.init
                in
                Expect.equal (Color.toInt (Color.rgb255 153 0 0)) (Color.toInt model.color)
            )
        , Test.test "the colour under a point is the topmost flat triangle there"
            (\_ ->
                let
                    red =
                        Color.rgb255 200 30 40

                    triangles =
                        [ Sprite.triangle Color.white ( 0, 0 ) ( 100, 0 ) ( 0, 100 )
                        , Sprite.triangle red ( 0, 0 ) ( 50, 0 ) ( 0, 50 )
                        ]
                in
                Expect.equal
                    [ Just (Color.toInt red), Just (Color.toInt Color.white), Nothing ]
                    [ Sprite.colorAt 1 ( 10, 10 ) triangles |> Maybe.map Color.toInt
                    , Sprite.colorAt 1 ( 60, 20 ) triangles |> Maybe.map Color.toInt
                    , Sprite.colorAt 1 ( 90, 90 ) triangles |> Maybe.map Color.toInt
                    ]
            )
        ]
