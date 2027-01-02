module UiRadioTest exposing (suite)

import Color
import Coord exposing (Coord)
import Expect
import Sprite
import Test exposing (Test)
import Time
import Ui
import Units


{-| Options 0 to 6, in rows of 4 and 3.
-}
rows : Ui.Element Int
rows =
    Ui.radioRows (Ui.padXY 6 3) [ List.map (option 5) (List.range 0 3), List.map (option 5) (List.range 4 6) ]


option : Int -> Int -> Ui.RadioOption Int
option selected index =
    { id = index, isSelected = index == selected, label = Ui.text (String.repeat (index + 1) "a") }


row : Ui.Element Int
row =
    Ui.radioRow (Ui.padXY 6 3) (List.map (option 1) [ 0, 1, 2 ])


column : Ui.Element Int
column =
    Ui.radioColumn (Ui.padXY 6 3) (List.map (option 1) [ 0, 1, 2 ])


bounds : Ui.Element Int -> List { left : Int, top : Int, right : Int, bottom : Int }
bounds element =
    Ui.buttons Ui.init element
        |> List.map
            (\found ->
                { left = Coord.xRaw found.bounds.topLeft
                , top = Coord.yRaw found.bounds.topLeft
                , right = Coord.xRaw found.bounds.bottomRight
                , bottom = Coord.yRaw found.bounds.bottomRight
                }
            )


idAt : Coord Units.UiPixels -> Ui.Element Int -> Maybe Int
idAt point element =
    Ui.hoverIdOnly Ui.init point element |> List.head |> Maybe.map Tuple.first


suite : Test
suite =
    Test.describe "Ui.radioRow, Ui.radioColumn and Ui.radioRows"
        [ Test.test "a row's options touch"
            (\_ ->
                let
                    found : List { left : Int, top : Int, right : Int, bottom : Int }
                    found =
                        bounds row
                in
                List.map .left (List.drop 1 found)
                    |> Expect.equal (List.map .right (List.take 2 found))
            )
        , Test.test "a column's options touch and are equally wide"
            (\_ ->
                let
                    found : List { left : Int, top : Int, right : Int, bottom : Int }
                    found =
                        bounds column
                in
                ( List.map .top (List.drop 1 found), List.map .right found )
                    |> Expect.equal
                        ( List.map .bottom (List.take 2 found)
                        , List.repeat 3 (Coord.xRaw (Ui.size column))
                        )
            )
        , Test.test "rows with different numbers of options end at the same place"
            (\_ ->
                bounds rows
                    |> List.filter (\cell -> cell.right == Coord.xRaw (Ui.size rows))
                    |> List.length
                    |> Expect.equal 2
            )
        , Test.test "a click anywhere on an option finds it"
            (\_ ->
                Ui.buttons Ui.init rows
                    |> List.map
                        (\found ->
                            ( idAt found.bounds.topLeft rows
                            , idAt (Coord.minus (Coord.xy 1 1) found.bounds.bottomRight) rows
                            )
                        )
                    |> Expect.equal (List.map (\index -> ( Just index, Just index )) (List.range 0 6))
            )
        , Test.test "only the first and last options have rounded corners"
            (\_ ->
                let
                    screen : Coord Units.DevicePixels
                    screen =
                        Coord.xy 500 500

                    width : Float
                    width =
                        toFloat (Coord.xRaw (Ui.size row))

                    second : Float
                    second =
                        bounds row
                            |> List.drop 1
                            |> List.head
                            |> Maybe.map (\cell -> toFloat cell.left)
                            |> Maybe.withDefault 0

                    -- What is drawn in the pixel at this place, over black.
                    isOutline : ( Float, Float ) -> Bool
                    isOutline ( x, y ) =
                        Ui.view
                            Ui.init
                            (Time.millisToPosix 0)
                            (Units.scaleFor (Coord.x screen))
                            False
                            Nothing
                            screen
                            (Ui.el { pad = Ui.noPadding, style = Ui.FillOnly Color.black } row)
                            |> Sprite.colorAt 1 ( x, y )
                            |> (==) (Just Color.outlineColor)
                in
                List.map isOutline [ ( 0, 0 ), ( width - 1, 0 ), ( second, 0 ), ( second - 1, 0 ), ( 0, 10 ) ]
                    |> Expect.equal [ False, False, True, True, True ]
            )
        , Test.test "a tab row has a border on top and none below, so its tabs go on into the section"
            (\_ ->
                let
                    screen : Coord Units.DevicePixels
                    screen =
                        Coord.xy 500 500

                    tabs : Ui.Element Int
                    tabs =
                        Ui.tabRow (Ui.padXY 6 3) (List.map (option 1) [ 0, 1, 2 ])

                    bottom : Float
                    bottom =
                        toFloat (Coord.yRaw (Ui.size tabs)) - 1

                    -- Whether the border is drawn here in the first tab.
                    isOutline : Float -> Bool
                    isOutline y =
                        Ui.view
                            Ui.init
                            (Time.millisToPosix 0)
                            (Units.scaleFor (Coord.x screen))
                            False
                            Nothing
                            screen
                            (Ui.el { pad = Ui.noPadding, style = Ui.FillOnly Color.black } tabs)
                            |> Sprite.colorAt 1 ( 8, y )
                            |> (==) (Just Color.outlineColor)
                in
                List.map isOutline [ 0, bottom - 1, bottom ]
                    |> Expect.equal [ True, False, False ]
            )
        ]
