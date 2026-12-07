module SoundVolumeTest exposing (suite)

import Expect
import SoundVolume
import Test exposing (Test)
import Time


at : Int -> Maybe Time.Posix
at ms =
    Just (Time.millisToPosix ms)


suite : Test
suite =
    Test.describe "SoundVolume"
        [ Test.test "steps by 5% and stops at 0 and 100%"
            (\_ ->
                [ SoundVolume.init |> SoundVolume.step (at 0) 1
                , List.foldl (\i -> SoundVolume.step (at i) 1) SoundVolume.init (List.range 1 30)
                , List.foldl (\i -> SoundVolume.step (at i) -1) SoundVolume.init (List.range 1 30)
                ]
                    |> List.map SoundVolume.percentText
                    |> Expect.equal [ "65%", "100%", "0%" ]
            )
        , Test.test "mute keeps the level, and a volume key unmutes"
            (\_ ->
                let
                    muted =
                        SoundVolume.toggleMute (at 0) SoundVolume.init
                in
                [ SoundVolume.percentText muted
                , SoundVolume.percentText (SoundVolume.toggleMute (at 1000) muted)
                , SoundVolume.percentText (SoundVolume.step (at 1000) -1 muted)
                ]
                    |> Expect.equal [ "Muted", "60%", "55%" ]
            )
        ]
