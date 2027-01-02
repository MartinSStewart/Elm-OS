module ActiveTimeTest exposing (suite)

{-| How long the user has been active in each app (ActiveTime.elm), alone and through Main.update.
-}

import ActiveTime exposing (ActiveTime)
import Coord
import Duration
import Expect
import HostMessage
import Main
import SeqDict
import SystemInfo
import SystemInfo.Types
import Test exposing (Test)
import Time
import UiId


{-| 2023-11-14 22:13:20 UTC.
-}
start : Int
start =
    1700000000000


{-| A tick at each of these many seconds, one after another, starting from `from` seconds after `start`, with these
apps playing a video. The user does nothing.
-}
idle : Int -> Int -> List String -> ActiveTime String -> ActiveTime String
idle from count playing time =
    List.foldl
        (\second acc ->
            ActiveTime.tick
                { now = Time.millisToPosix (start + second * 1000)
                , utcOffsetMinutes = Just 0
                , used = Nothing
                , playing = playing
                }
                acc
        )
        time
        (List.range from (from + count - 1))


{-| A tick at `second` after the user did something in this app (Nothing: beside every app).
-}
use : Int -> Maybe String -> List String -> ActiveTime String -> ActiveTime String
use second app playing time =
    ActiveTime.tick
        { now = Time.millisToPosix (start + second * 1000)
        , utcOffsetMinutes = Just 0
        , used = Just app
        , playing = playing
        }
        time


{-| The whole day's total, and each app's time, in seconds.
-}
seconds : ActiveTime app -> ( Int, List ( app, Int ) )
seconds time =
    let
        all : ActiveTime.HourUse app
        all =
            ActiveTime.sum
                (List.map Tuple.second
                    (ActiveTime.hoursOf (ActiveTime.dayAt (Just 0) (Time.millisToPosix start)) time)
                )
    in
    ( round (Duration.inSeconds all.total)
    , List.map (\( app, spent ) -> ( app, round (Duration.inSeconds spent) )) (SeqDict.toList all.apps)
    )


{-| A first tick, which starts the clock and counts nothing.
-}
started : ActiveTime String
started =
    idle 0 1 [] ActiveTime.empty


send : List HostMessage.ToElm -> Main.Model -> Main.Model
send messages model =
    List.foldl
        (\message acc -> Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) acc |> Tuple.first)
        model
        messages


ticks : Int -> Int -> List HostMessage.ToElm
ticks from count =
    List.map
        (\second -> HostMessage.Tick (Time.millisToPosix (start + second * 1000)))
        (List.range from (from + count - 1))


{-| System info in the left half of a 1920x1080 display and Calculator in the right.
-}
twoApps : Main.Model
twoApps =
    let
        model : Main.Model
        model =
            send
                [ HostMessage.Displays
                    [ { id = 33
                      , name = "eDP-1"
                      , position = Coord.xy 0 0
                      , size = Coord.xy 1920 1080
                      , sizeMm = ( 0, 0 )
                      , refreshHz = 60
                      , chosenScale = Nothing
                      }
                    ]
                ]
                Main.persistConfig.init
    in
    { model
        | appDisplays = SeqDict.fromList [ ( UiId.SystemInfoApp, "eDP-1" ), ( UiId.CalculatorApp, "eDP-1" ) ]
        , showAppList = False
    }


appSeconds : Main.Model -> ( Int, List ( UiId.App, Int ) )
appSeconds model =
    seconds model.activeTime


suite : Test
suite =
    Test.describe "Time in apps"
        [ Test.test "an app left alone counts nothing"
            (\_ ->
                idle 1 100 [] started
                    |> seconds
                    |> Expect.equal ( 0, [] )
            )
        , Test.test "an app counts for 2 minutes after the user last did something in it"
            (\_ ->
                use 1 (Just "Chess") [] started
                    |> idle 2 600 []
                    |> seconds
                    |> Expect.equal ( 121, [ ( "Chess", 121 ) ] )
            )
        , Test.test "doing something in another app moves on to it"
            (\_ ->
                use 1 (Just "Chess") [] started
                    |> idle 2 9 []
                    |> use 11 (Just "Paint") []
                    |> idle 12 9 []
                    |> seconds
                    |> Expect.equal ( 20, [ ( "Chess", 10 ), ( "Paint", 10 ) ] )
            )
        , Test.test "doing something beside the apps stops the count"
            (\_ ->
                use 1 (Just "Chess") [] started
                    |> use 2 Nothing []
                    |> idle 3 10 []
                    |> seconds
                    |> Expect.equal ( 1, [ ( "Chess", 1 ) ] )
            )
        , Test.test "a video that plays counts with nobody doing anything"
            (\_ ->
                idle 1 600 [ "YouTube" ] started
                    |> seconds
                    |> Expect.equal ( 600, [ ( "YouTube", 600 ) ] )
            )
        , Test.test "working beside a video counts for both, and once in the total"
            (\_ ->
                use 1 (Just "Code") [ "YouTube" ] started
                    |> idle 2 9 [ "YouTube" ]
                    |> seconds
                    |> Expect.equal ( 10, [ ( "Code", 10 ), ( "YouTube", 10 ) ] )
            )
        , Test.test "using the app whose video plays counts it once"
            (\_ ->
                use 1 (Just "YouTube") [ "YouTube" ] started
                    |> seconds
                    |> Expect.equal ( 1, [ ( "YouTube", 1 ) ] )
            )
        , Test.test "the time the computer slept doesn't count"
            (\_ ->
                idle 1 10 [ "YouTube" ] started
                    |> idle 3000 10 [ "YouTube" ]
                    |> seconds
                    |> Expect.equal ( 19, [ ( "YouTube", 19 ) ] )
            )
        , Test.test "days and hours are where the computer is"
            (\_ ->
                -- 22:13 UTC is 00:13 the next day two hours east.
                ActiveTime.dayAt (Just 120) (Time.millisToPosix start)
                    |> Expect.notEqual (ActiveTime.dayAt (Just 0) (Time.millisToPosix start))
            )
        , Test.test "the mouse moving over a window counts for its app, and a key for the focused one"
            (\_ ->
                twoApps
                    |> send (ticks 0 1)
                    |> send (HostMessage.Mouse 1400 500 :: ticks 1 10)
                    |> send [ HostMessage.Button 0 True, HostMessage.Button 0 False ]
                    |> send (HostMessage.Mouse 300 500 :: HostMessage.Key 2 True False :: ticks 11 5)
                    |> appSeconds
                    |> Expect.equal ( 15, [ ( UiId.CalculatorApp, 15 ) ] )
            )
        , Test.test "the left arrow in System info goes back a day, and no further than the first"
            (\_ ->
                let
                    -- Three days after something was first counted.
                    later : Main.Model
                    later =
                        twoApps
                            |> send (ticks 0 1)
                            |> send (HostMessage.Mouse 1400 500 :: ticks 1 5)
                            |> send (ticks (3 * 86400) 1)

                    systemInfo : SystemInfo.Model
                    systemInfo =
                        later.systemInfo

                    left : List HostMessage.ToElm
                    left =
                        [ HostMessage.Mouse 300 500, HostMessage.Key 105 True False, HostMessage.Key 105 False False ]

                    onTab : Main.Model
                    onTab =
                        { later | systemInfo = { systemInfo | tab = SystemInfo.Types.ActiveTimeTab } }

                    day : Int -> ActiveTime.Day
                    day after =
                        ActiveTime.dayAt Nothing (Time.millisToPosix (start + after * 86400000))
                in
                ( (send left onTab).systemInfo.lastDay
                , (send (left ++ left ++ left ++ left) onTab).systemInfo.lastDay
                )
                    |> Expect.equal ( Just (day 2), Just (day 0) )
            )
        , Test.test "a host's messages with nobody there count nothing"
            (\_ ->
                twoApps
                    |> send (ticks 0 300)
                    |> appSeconds
                    |> Expect.equal ( 0, [] )
            )
        ]
