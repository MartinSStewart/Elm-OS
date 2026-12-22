module ScreenshotViewerTest exposing (suite)

import Coord
import Expect
import Keyboard
import LargeData exposing (LargeData)
import Quantity
import ScreenshotViewer
import ScreenshotViewer.Types
import Test exposing (Test)
import TestEvent
import Time
import Ui
import Units


{-| Screenshots of a word each, newest first. A function, so that each test makes its own: a test that
takes a snapshot drops the large data made before it.
-}
screenshots : () -> List (LargeData Ui.ScreenRecording)
screenshots () =
    List.map
        (\word -> LargeData.set (Ui.startRecording (Time.millisToPosix 0) scale Ui.init (Ui.text word)))
        [ "three", "two", "one" ]


{-| A recording 2 seconds long: a word, then another.
-}
recording : () -> List (LargeData Ui.ScreenRecording)
recording () =
    [ Ui.startRecording (Time.millisToPosix 0) scale Ui.init (Ui.text "first")
        |> Ui.addFrame (Time.millisToPosix 1000) scale Ui.init (Ui.text "second, longer")
        |> Ui.stopRecording (Time.millisToPosix 2000)
        |> LargeData.set
    ]


scale : Units.UiScale
scale =
    Units.scaleFor (Quantity.unsafe 1000)


click : ScreenshotViewer.Types.UiId -> ScreenshotViewer.Model -> ( ScreenshotViewer.Model, ScreenshotViewer.OutMsg )
click id model =
    ScreenshotViewer.onClick scale (screenshots ()) TestEvent.event id model


suite : Test
suite =
    Test.describe "ScreenshotViewer"
        [ Test.test "Delete asks first, then deletes and shows the next one, or the last one left"
            (\_ ->
                let
                    delete index =
                        click (ScreenshotViewer.Types.Preview index) ScreenshotViewer.init
                            |> Tuple.first
                            |> click ScreenshotViewer.Types.DeleteButton
                            |> (\( asked, outMsg ) -> ( outMsg, click ScreenshotViewer.Types.DeleteButton asked ))
                            |> Tuple.mapSecond (Tuple.mapFirst .selected)
                in
                Expect.equal
                    [ ( ScreenshotViewer.NoOutMsg, ( Just 0, ScreenshotViewer.DeleteScreenshot 0 ) )
                    , ( ScreenshotViewer.NoOutMsg, ( Just 1, ScreenshotViewer.DeleteScreenshot 2 ) )
                    ]
                    [ delete 0, delete 2 ]
            )
        , Test.test "opens on the newest, and the arrow keys go through the list, no further than its ends"
            (\_ ->
                let
                    press key ( model, _ ) =
                        ScreenshotViewer.onKey scale (screenshots ()) TestEvent.event { key = key, repeat = False } model

                    opened =
                        ScreenshotViewer.onAppOpen scale (screenshots ()) TestEvent.event ScreenshotViewer.init
                in
                [ opened
                , opened |> press Keyboard.ArrowUp
                , opened |> press Keyboard.ArrowDown
                , opened |> press Keyboard.End
                , opened |> press Keyboard.End |> press Keyboard.ArrowDown
                ]
                    |> List.map (\( model, _ ) -> model.selected)
                    |> Expect.equal [ Just 0, Just 0, Just 1, Just 2, Just 2 ]
            )
        , Test.test "two fingers move the picture both ways, and some of it stays in sight"
            (\_ ->
                let
                    ( opened, _ ) =
                        ScreenshotViewer.onAppOpen scale (screenshots ()) TestEvent.event ScreenshotViewer.init

                    move by =
                        (ScreenshotViewer.scrolledBy Coord.origin by 1 opened).offset

                    kept =
                        ScreenshotViewer.scrolledBy Coord.origin ( 1.0e6, 1.0e6 ) 1 opened
                            |> ScreenshotViewer.keepInSight scale TestEvent.event.size (screenshots ())
                in
                ( move ( 5, 7 ), Tuple.mapBoth (\x -> x > -1.0e5) (\y -> y > -1.0e5) kept.offset )
                    |> Expect.equal ( Tuple.mapBoth (\x -> x - 5) (\y -> y - 7) opened.offset, ( True, True ) )
            )
        , Test.test "a click on something else in between takes the first press of Delete back"
            (\_ ->
                click (ScreenshotViewer.Types.Preview 0) ScreenshotViewer.init
                    |> Tuple.first
                    |> click ScreenshotViewer.Types.DeleteButton
                    |> Tuple.first
                    |> click ScreenshotViewer.Types.ZoomInButton
                    |> Tuple.first
                    |> click ScreenshotViewer.Types.DeleteButton
                    |> Tuple.second
                    |> Expect.equal ScreenshotViewer.NoOutMsg
            )
        , Test.test "a recording plays from where it is, and stops at its end"
            (\_ ->
                let
                    recordings =
                        recording ()

                    at ms =
                        { event | time = Just (Time.millisToPosix ms) }

                    event =
                        TestEvent.event

                    playing =
                        ScreenshotViewer.onAppOpen scale recordings event ScreenshotViewer.init
                            |> Tuple.first
                            |> ScreenshotViewer.onClick scale recordings (at 5000) ScreenshotViewer.Types.PlayButton
                            |> Tuple.first

                    ended =
                        ScreenshotViewer.onFrame (Just (Time.millisToPosix 7500)) recordings playing
                in
                ( (ScreenshotViewer.onFrame (Just (Time.millisToPosix 6000)) recordings playing).playingSince /= Nothing
                , ( ended.playingSince, ended.position )
                )
                    |> Expect.equal ( True, ( Nothing, 2000 ) )
            )
        , Test.test "seeking halfway along the bar goes halfway into the recording"
            (\_ ->
                let
                    recordings =
                        recording ()

                    opened =
                        ScreenshotViewer.onAppOpen scale recordings TestEvent.event ScreenshotViewer.init |> Tuple.first

                    windowWidth =
                        Coord.xRaw TestEvent.event.size

                    bar =
                        ScreenshotViewer.seekBarLayout False 2000 windowWidth
                in
                Expect.all
                    [ \_ -> Expect.atLeast 100 bar.width
                    , \_ ->
                        ScreenshotViewer.startSeeking Nothing recordings { windowWidth = windowWidth, x = bar.left + bar.width // 2 } opened
                            |> .position
                            |> toFloat
                            |> Expect.within (Expect.Absolute 10) 1000
                    ]
                    ()
            )
        ]
