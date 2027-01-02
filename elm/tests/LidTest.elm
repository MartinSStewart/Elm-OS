module LidTest exposing (suite)

import Calendar
import Coord
import Date
import Dict
import Display exposing (Display)
import Effect exposing (Effect)
import Expect
import HostMessage
import Main
import Test exposing (Test)
import Time


{-| The effects Main asks for after these messages from the host, in order.
-}
run : List HostMessage.ToElm -> List Effect
run messages =
    runFrom Main.persistConfig.init messages |> Tuple.second


runFrom : Main.Model -> List HostMessage.ToElm -> ( Main.Model, List Effect )
runFrom model messages =
    List.foldl
        (\message ( m, effects ) ->
            Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) m
                |> Tuple.mapSecond (\more -> effects ++ more)
        )
        ( model, [] )
        messages


{-| With an event at 15:00 UTC on 24 December 2026, on a laptop with no other screen.
-}
withEvent : Main.Model
withEvent =
    let
        init : Main.Model
        init =
            Main.persistConfig.init

        calendar : Calendar.Model
        calendar =
            init.calendar
    in
    { init
        | utcOffsetMinutes = Just 0
        , displays = [ display 0 "eDP-1" ]
        , calendar =
            { calendar
                | events = Dict.singleton (Date.toRataDie (Date.fromPosix Time.utc eventTime)) [ "15:00 Dentist" ]
            }
    }


eventTime : Time.Posix
eventTime =
    Time.millisToPosix 1798124400000


{-| So many seconds before its reminder, which is 10 minutes before it.
-}
beforeReminder : Int -> Time.Posix
beforeReminder seconds =
    Time.millisToPosix (Time.posixToMillis eventTime - 600000 - seconds * 1000)


wakeTimes : List Effect -> List (Maybe Time.Posix)
wakeTimes effects =
    List.filterMap
        (\effect ->
            case effect of
                Effect.Power (Effect.Sleep { wakeAt }) ->
                    Just wakeAt

                _ ->
                    Nothing
        )
        effects


display : Int -> String -> Display
display id name =
    { id = id
    , name = name
    , position = Coord.xy (1920 * id) 0
    , size = Coord.xy 1920 1080
    , sizeMm = ( 0, 0 )
    , refreshHz = 60
    , chosenScale = Nothing
    }


sleeps : List Effect -> Bool
sleeps effects =
    not (List.isEmpty (wakeTimes effects))


suite : Test
suite =
    Test.describe "Laptop lid"
        [ Test.test "closing it puts the laptop to sleep"
            (\_ ->
                run [ HostMessage.Displays [ display 0 "eDP-1" ], HostMessage.Lid True ] |> sleeps |> Expect.equal True
            )
        , Test.test "opening it does nothing more (the firmware woke the computer)"
            (\_ ->
                run [ HostMessage.Displays [ display 0 "eDP-1" ], HostMessage.Lid False ]
                    |> sleeps
                    |> Expect.equal False
            )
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
        , Test.test "it wakes for the next reminder, says so once with a sound, and sleeps again"
            (\_ ->
                let
                    ( asleep, first ) =
                        runFrom withEvent [ HostMessage.Tick (beforeReminder 3600), HostMessage.Lid True ]

                    ( _, justBefore ) =
                        runFrom asleep [ HostMessage.Tick (beforeReminder 1), HostMessage.Lid True ]

                    ( woken, second ) =
                        runFrom asleep [ HostMessage.Tick (beforeReminder 0), HostMessage.Lid True ]
                in
                Expect.equal
                    { wakeTimes = [ [ Just (beforeReminder 0) ], [ Just (beforeReminder 0) ], [ Nothing ] ]
                    , sound = ( False, True )
                    , notices = 1
                    }
                    { wakeTimes = [ wakeTimes first, wakeTimes justBefore, wakeTimes second ]
                    , sound = ( asleep.notificationSoundAt /= Nothing, woken.notificationSoundAt /= Nothing )
                    , notices = List.length woken.notifications
                    }
            )
        , Test.test "one due just as the lid closes isn't lost"
            (\_ ->
                let
                    ( model, _ ) =
                        runFrom withEvent [ HostMessage.Tick (beforeReminder 1) ]
                in
                runFrom { model | time = Just (beforeReminder 0) } [ HostMessage.Lid True ]
                    |> Tuple.second
                    |> wakeTimes
                    |> Expect.equal [ Just (beforeReminder 0) ]
            )
        , Test.test "with the lid open a reminder makes no sound"
            (\_ ->
                let
                    ( model, _ ) =
                        runFrom withEvent [ HostMessage.Tick (beforeReminder 1), HostMessage.Tick (beforeReminder 0) ]
                in
                Expect.equal ( 1, Nothing ) ( List.length model.notifications, model.notificationSoundAt )
            )
        , Test.test "only the laptop's own screens count as built in"
            (\_ ->
                List.map
                    (\name -> Display.builtIn (display 0 name))
                    [ "eDP-1", "LVDS-1", "DSI-1", "HDMI-A-1", "DP-2", "Virtual-1" ]
                    |> Expect.equal [ True, True, True, False, False, False ]
            )
        ]
