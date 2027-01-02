module WeatherTest exposing (suite)

import Effect exposing (Effect)
import Expect
import HostMessage
import Main
import Network exposing (Network)
import Test exposing (Test)
import Time
import Weather


due : Int -> Int -> Bool
due before now =
    Weather.refreshDue (Just (Time.millisToPosix (before * 1000))) (Time.millisToPosix (now * 1000))


withForecast : Network.WiredState -> Main.Model
withForecast wired =
    let
        init : Main.Model
        init =
            Main.persistConfig.init

        network : Network
        network =
            init.network
    in
    { init
        | time = Just (Time.millisToPosix 1799000)
        , network = { network | wired = [ { name = "eth0", state = wired, ip = Nothing } ] }
        , weather =
            Weather.GotWeather
                { latitude = 1, longitude = 2, name = "Here" }
                { temperature = 1
                , humidity = 2
                , wind = 3
                , code = 0
                , time = "2026-12-21T18:15"
                , days = []
                , utcOffsetSeconds = Nothing
                , timeZone = Nothing
                }
    }


isForecastRequest : Effect -> Bool
isForecastRequest effect =
    case effect of
        Effect.Http request ->
            String.contains "latitude=1&longitude=2" request.url

        _ ->
            False


suite : Test
suite =
    Test.describe "Refreshing the weather"
        [ Test.test "is due on each half hour"
            (\_ -> List.map (\s -> due s (s + 1)) [ 1798, 1799, 1800 ] |> Expect.equal [ False, True, False ])
        , Test.test "is due after sleeping past one"
            (\_ -> due 1000 9000 |> Expect.equal True)
        , Test.test "isn't due before the time is known"
            (\_ -> Weather.refreshDue Nothing (Time.millisToPosix 1800000) |> Expect.equal False)
        , Test.test "asks for the forecast of the same place, keeping the last one, only while online"
            (\_ ->
                [ Network.WiredConnected, Network.WiredNoCable ]
                    |> List.map
                        (\wired ->
                            let
                                model : Main.Model
                                model =
                                    withForecast wired

                                ( after, effects ) =
                                    Main.persistConfig.update
                                        (Main.persistConfig.fromHost
                                            (Ok (HostMessage.Tick (Time.millisToPosix 1800000)))
                                        )
                                        model
                            in
                            ( after.weather == model.weather, List.length (List.filter isForecastRequest effects) )
                        )
                    |> Expect.equal [ ( True, 1 ), ( True, 0 ) ]
            )
        ]
