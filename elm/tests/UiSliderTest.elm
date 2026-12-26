module UiSliderTest exposing (suite)

import Coord exposing (Coord)
import Expect
import Test exposing (Test)
import Time
import Ui
import Units


{-| A slider 110 UI pixels wide, 20 to the right of the corner: its mark goes 100 pixels, from
25 to 125.
-}
ui : Ui.Element ()
ui =
    Ui.inFront [ ( Coord.xy 20 10, Ui.slider { id = (), width = Units.ui 110, level = 0.25 } ) ]


levelAt : Coord Units.UiPixels -> Maybe Float
levelAt mouse =
    case Ui.findInput Ui.init () ui of
        Just (Ui.SliderType found) ->
            Just (Ui.sliderLevel found mouse)

        Just (Ui.ButtonType _) ->
            Nothing

        Just (Ui.TextInputType _) ->
            Nothing

        Just (Ui.TextInputMultilineType _) ->
            Nothing

        Just (Ui.ViewportType _) ->
            Nothing

        Nothing ->
            Nothing


suite : Test
suite =
    Test.describe "Ui.slider"
        [ Test.test "the mark goes where the mouse is, and stays at an end the mouse is past"
            (\_ ->
                List.map (\x -> levelAt (Coord.xy x 15)) [ -500, 20, 25, 75, 125, 130, 900 ]
                    |> Expect.equal (List.map Just [ 0, 0, 0, 0.5, 1, 1, 1 ])
            )
        , Test.test "the mouse holds it by giving it the focus"
            (\_ ->
                let
                    mouse : Coord Units.UiPixels
                    mouse =
                        Coord.xy 60 15
                in
                case Ui.hoverIdOnly Ui.init mouse ui of
                    ( id, found ) :: _ ->
                        Ui.onMouseDown (Time.millisToPosix 0) False found.relativePositionToUi mouse id found.ui Ui.init
                            |> .focus
                            |> Expect.equal (Just ())

                    [] ->
                        Expect.fail "The mouse is over nothing"
            )
        ]
