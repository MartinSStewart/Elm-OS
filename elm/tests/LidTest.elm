module LidTest exposing (suite)

import Coord
import Display exposing (Display)
import Effect exposing (Effect)
import Expect
import HostMessage
import Main
import Test exposing (Test)


{-| The effects Main asks for after these messages from the host, in order.
-}
run : List HostMessage.ToElm -> List Effect
run messages =
    List.foldl
        (\message ( m, effects ) ->
            Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) m |> Tuple.mapSecond (\more -> effects ++ more)
        )
        ( Main.persistConfig.init, [] )
        messages
        |> Tuple.second


display : Int -> String -> Display
display id name =
    { id = id, name = name, position = Coord.xy (1920 * id) 0, size = Coord.xy 1920 1080, sizeMm = ( 0, 0 ) }


sleeps : List Effect -> Bool
sleeps effects =
    List.member (Effect.Power Effect.Sleep) effects


suite : Test
suite =
    Test.describe "Laptop lid"
        [ Test.test "closing it puts the laptop to sleep"
            (\_ -> run [ HostMessage.Displays [ display 0 "eDP-1" ], HostMessage.Lid True ] |> sleeps |> Expect.equal True)
        , Test.test "opening it does nothing more (the firmware woke the computer)"
            (\_ -> run [ HostMessage.Displays [ display 0 "eDP-1" ], HostMessage.Lid False ] |> sleeps |> Expect.equal False)
        , Test.test "closing it with another screen plugged in keeps the computer on"
            (\_ ->
                run [ HostMessage.Displays [ display 0 "eDP-1", display 1 "HDMI-A-1" ], HostMessage.Lid True ]
                    |> sleeps
                    |> Expect.equal False
            )
        , Test.test "unplugging that screen while closed doesn't sleep by itself"
            (\_ ->
                run
                    [ HostMessage.Displays [ display 0 "eDP-1", display 1 "HDMI-A-1" ]
                    , HostMessage.Lid True
                    , HostMessage.DisplaysChanged [ display 0 "eDP-1" ]
                    ]
                    |> sleeps
                    |> Expect.equal False
            )
        , Test.test "only the laptop's own screens count as built in"
            (\_ ->
                List.map (\name -> Display.builtIn (display 0 name)) [ "eDP-1", "LVDS-1", "DSI-1", "HDMI-A-1", "DP-2", "Virtual-1" ]
                    |> Expect.equal [ True, True, True, False, False, False ]
            )
        ]
