module UiCheckboxTest exposing (suite)

import Bounds
import Coord
import Expect
import Test exposing (Test)
import Ui


checkbox : Bool -> Ui.Element ()
checkbox isChecked =
    Ui.checkbox { id = (), pad = Ui.padXY 6 3, isChecked = isChecked } (Ui.text "Wrap around")


suite : Test
suite =
    Test.describe "Ui.checkbox"
        [ Test.test "it is found by its label, all of it"
            (\_ ->
                Ui.buttons Ui.init (checkbox True)
                    |> List.map (\found -> ( found.label, found.bounds ))
                    |> Expect.equal
                        [ ( "Wrap around", Bounds.fromTopLeftAndSize Coord.origin (Ui.size (checkbox True)) ) ]
            )
        , Test.test "the box and the label can both be clicked"
            (\_ ->
                List.map
                    (\x -> Ui.hoverIdOnly Ui.init (Coord.xy x 10) (checkbox False) |> List.map Tuple.first)
                    [ 8, 23, 50 ]
                    |> Expect.equal [ [ () ], [ () ], [ () ] ]
            )
        , Test.test "ticking it doesn't change its size"
            (\_ -> Ui.size (checkbox True) |> Expect.equal (Ui.size (checkbox False)))
        ]
