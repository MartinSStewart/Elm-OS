module UiRowTest exposing (suite)

import Coord
import Expect
import Test exposing (Test)
import Ui


type Id
    = Short
    | Tall


short : Ui.Element Id
short =
    Ui.button { id = Short, pad = Ui.padXY 5 0 } (Ui.text "short")


{-| 20 taller than `short`.
-}
tall : Ui.Element Id
tall =
    Ui.button { id = Tall, pad = Ui.padXY 5 10 } (Ui.text "tall")


{-| How far down each button is.
-}
places : Ui.Element Id -> List ( String, Int )
places element =
    Ui.buttons Ui.init element
        |> List.map (\button -> ( button.label, Coord.yRaw button.bounds.topLeft ))
        |> List.sort


suite : Test
suite =
    Test.describe "Rows"
        [ Test.test "a row centers shorter children vertically"
            (\_ -> Ui.row 4 [ short, tall ] |> places |> Expect.equal [ ( "short", 10 ), ( "tall", 0 ) ])
        , Test.test "rowTop starts them at the top"
            (\_ -> Ui.rowTop 4 [ short, tall ] |> places |> Expect.equal [ ( "short", 0 ), ( "tall", 0 ) ])
        , Test.test "centering leaves the size as it was, and leaves out empty children"
            (\_ ->
                Ui.row 4 [ short, Ui.empty, tall ]
                    |> Ui.size
                    |> Expect.equal (Ui.size (Ui.rowTop 4 [ short, tall ]))
            )
        ]
