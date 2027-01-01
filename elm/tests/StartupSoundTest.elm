module StartupSoundTest exposing (suite)

import Audio
import BootInfo
import Expect
import StartupSound
import Test exposing (Test)
import Time


thisBoot : BootInfo.BootTimes
thisBoot =
    { initMs = 900, elmMs = 1500, frameMs = 1900 }


lastBoot : BootInfo.BootTimes
lastBoot =
    { initMs = 910, elmMs = 1490, frameMs = 1950 }


after : Int -> StartupSound.Model -> StartupSound.Model
after ms =
    StartupSound.at (Time.millisToPosix (1800000000000 + ms))


voiceCount : StartupSound.Model -> Int
voiceCount model =
    StartupSound.audio model |> Audio.voices |> Tuple.first |> List.length


suite : Test
suite =
    Test.describe "StartupSound"
        [ Test.test "it plays when the computer is turned on, then stops"
            (\() ->
                let
                    started : StartupSound.Model
                    started =
                        StartupSound.init |> StartupSound.booted (Just lastBoot) (Just thisBoot) |> after 0
                in
                [ started, after 300 started, after 300 started |> after 5000 ]
                    |> List.map (\model -> voiceCount model > 0)
                    |> Expect.equal [ True, True, False ]
            )
        , Test.test "it plays the first time ever"
            (\() ->
                StartupSound.init
                    |> StartupSound.booted Nothing (Just thisBoot)
                    |> after 0
                    |> voiceCount
                    |> Expect.greaterThan 0
            )
        , Test.test "it doesn't play when only the program restarts"
            (\() ->
                StartupSound.init
                    |> StartupSound.booted (Just thisBoot) (Just thisBoot)
                    |> after 0
                    |> voiceCount
                    |> Expect.equal 0
            )
        , Test.test "it doesn't play again when the clock is set back"
            (\() ->
                StartupSound.init
                    |> StartupSound.booted Nothing (Just thisBoot)
                    |> after 0
                    |> after -60000
                    |> after 0
                    |> voiceCount
                    |> Expect.equal 0
            )
        ]
