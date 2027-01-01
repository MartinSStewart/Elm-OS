module DisplayTest exposing (suite)

import Coord exposing (Coord)
import Display exposing (Display)
import Effect exposing (Effect)
import Expect
import HostMessage
import Main
import Quantity exposing (Quantity(..))
import SeqDict
import Test exposing (Test)


display : Int -> ( Int, Int ) -> ( Int, Int ) -> Display
display id ( x, y ) ( width, height ) =
    { id = id
    , name = String.fromInt id
    , position = Coord.xy x y
    , size = Coord.xy width height
    , sizeMm = ( 0, 0 )
    , refreshHz = 60
    , chosenScale = Nothing
    }


{-| As the host has them at first.
-}
laptopAndScreen : List Display
laptopAndScreen =
    [ display 1 ( 0, 0 ) ( 2560, 1600 ), display 2 ( 2560, 0 ) ( 1920, 1080 ) ]


threeInARow : List Display
threeInARow =
    [ display 1 ( 0, 0 ) ( 1920, 1080 ), display 2 ( 1920, 0 ) ( 1920, 1080 ), display 3 ( 3840, 0 ) ( 1920, 1080 ) ]


positions : List Display -> List ( Int, Int )
positions =
    List.map (\{ position } -> Coord.toTuple position)


{-| Where they are after one was let go of there.
-}
moved : Int -> ( Int, Int ) -> List Display -> List Display
moved id ( x, y ) displays =
    Display.arrange
        (Display.move (Display.Connector (String.fromInt id)) (Coord.xy x y) displays Display.noSettings)
        displays


suite : Test
suite =
    Test.describe "Display"
        [ Test.test "without settings they are as the host puts them"
            (\_ ->
                List.map (Display.arrange Display.noSettings) [ laptopAndScreen, threeInARow ]
                    |> Expect.equal [ laptopAndScreen, threeInARow ]
            )
        , Test.test "one let go of above the other goes on top of it, in line with its middle"
            (\_ ->
                moved 2 ( 300, -1200 ) laptopAndScreen
                    |> positions
                    |> Expect.equal [ ( 0, 1080 ), ( 320, 0 ) ]
            )
        , Test.test "one let go of on the left goes there, lower down if it was"
            (\_ ->
                moved 2 ( -1700, 900 ) laptopAndScreen
                    |> positions
                    |> Expect.equal [ ( 1920, 0 ), ( 0, 900 ) ]
            )
        , Test.test "one let go of off a corner still touches enough for the mouse"
            (\_ ->
                moved 2 ( 2600, 1700 ) laptopAndScreen
                    |> positions
                    |> Expect.equal [ ( 0, 0 ), ( 2360, 1600 ) ]
            )
        , Test.test "the others close the gap one leaves"
            (\_ ->
                moved 2 ( 6000, 0 ) threeInARow
                    |> positions
                    |> Expect.equal [ ( 0, 0 ), ( 3840, 0 ), ( 1920, 0 ) ]
            )
        , Test.test "arranging again changes nothing"
            (\_ ->
                let
                    settings : Display.Settings
                    settings =
                        Display.move (Display.Connector "3") (Coord.xy 1000 -900) threeInARow Display.noSettings

                    once : List Display
                    once =
                        Display.arrange settings threeInARow
                in
                Display.arrange settings once |> positions |> Expect.equal (positions once)
            )
        , Test.test "a display that wasn't placed goes to the right of those that were"
            (\_ ->
                Display.arrange
                    { positions =
                        SeqDict.fromList
                            [ ( Display.Connector "1", Coord.xy 0 1080 ), ( Display.Connector "2", Coord.xy 0 0 ) ]
                    , scales = SeqDict.empty
                    }
                    threeInARow
                    |> positions
                    |> Expect.equal [ ( 0, 1080 ), ( 0, 0 ), ( 1920, 1080 ) ]
            )
        , Test.test "the mouse goes through the edge they share"
            (\_ ->
                Display.crossings laptopAndScreen
                    |> Expect.equal [ { topLeft = Coord.xy 2560 0, bottomRight = Coord.xy 2560 1080 } ]
            )
        , Test.test "the host is told where they are, until it has them there"
            (\_ ->
                let
                    init : Main.Model
                    init =
                        Main.persistConfig.init

                    model : Main.Model
                    model =
                        { init
                            | displaySettings =
                                { positions = SeqDict.singleton (Display.Connector "2") (Coord.xy 0 0)
                                , scales = SeqDict.singleton (Display.Connector "2") (Quantity 2)
                                }
                        }

                    connected : List Display -> ( Main.Model, List Effect )
                    connected displays =
                        Main.persistConfig.update
                            (Main.persistConfig.fromHost (Ok (HostMessage.DisplaysChanged displays)))
                            model

                    wanted : List { display : Int, position : Coord units }
                    wanted =
                        [ { display = 1, position = Coord.xy 1920 0 }, { display = 2, position = Coord.xy 0 0 } ]
                in
                ( connected laptopAndScreen |> Tuple.second
                , connected
                    [ display 1 ( 1920, 0 ) ( 2560, 1600 ), display 2 ( 0, 0 ) ( 1920, 1080 ) ]
                    |> Tuple.mapFirst (\after -> List.map Display.uiScale after.displays)
                )
                    |> Expect.equal
                        ( [ Effect.ArrangeDisplays wanted ], ( [ Quantity 2, Quantity 2 ], [] ) )
            )
        ]
