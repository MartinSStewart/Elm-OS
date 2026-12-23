module ScreenRecordingTest exposing (suite)

import Coord
import Expect
import NonemptyArray
import Quantity exposing (Quantity(..))
import Test exposing (Test)
import Time
import Ui
import Units


{-| A screen whose content is this tall.
-}
screen : Int -> Ui.Element ()
screen height =
    Ui.triangles { size = Coord.xy 10 height, triangles = [] }


at : Int -> Time.Posix
at =
    Time.millisToPosix


scale : Units.UiScale
scale =
    Units.scaleFor (Quantity 1920)


recording : Ui.ScreenRecording
recording =
    Ui.startRecording (at 1000) scale Ui.init (screen 10)
        |> Ui.addFrame (at 1016) scale Ui.init (screen 10)
        |> Ui.addFrame (at 1033) scale Ui.init (screen 20)
        |> Ui.addFrame (at 1050) scale Ui.init (screen 20)
        |> Ui.addFrame (at 1066) scale Ui.init (screen 10)
        |> Ui.stopRecording (at 1500)


suite : Test
suite =
    Test.describe "screen recordings"
        [ Test.test "a frame that looks like the one before isn't kept, and stopping keeps the last one until then"
            (\_ ->
                NonemptyArray.toList recording.frames
                    |> List.map (\frame -> Time.posixToMillis frame.time)
                    |> Expect.equal [ 1000, 1033, 1066, 1500 ]
            )
        , Test.test "a screen seen again is the same node"
            (\_ -> Ui.frameAt 70 recording |> .frame |> .root |> Expect.equal (Ui.frameAt 0 recording).frame.root)
        , Test.test "it is 500 ms long"
            (\_ -> Ui.recordingLength recording |> Expect.equal 500)
        , Test.test "the frame shown is the last one taken at or before the time"
            (\_ ->
                [ 0, 32, 33, 50, 66, 499, 500, 9999 ]
                    |> List.map (\ms -> Ui.screenshotSize (Ui.frameAt ms recording) |> Coord.yRaw)
                    |> Expect.equal [ 10, 10, 20, 20, 10, 10, 10, 10 ]
            )
        ]
