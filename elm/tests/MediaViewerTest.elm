module MediaViewerTest exposing (suite)

import Coord
import Expect
import Keyboard
import LargeData exposing (LargeData)
import MediaViewer
import MediaViewer.Types
import Quantity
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


click : MediaViewer.Types.UiId -> MediaViewer.Model -> ( MediaViewer.Model, MediaViewer.OutMsg )
click id model =
    MediaViewer.onClick scale (screenshots ()) TestEvent.event id model


suite : Test
suite =
    Test.describe "MediaViewer"
        [ Test.test "Delete asks first, then deletes and shows the next one, or the last one left"
            (\_ ->
                let
                    delete index =
                        click (MediaViewer.Types.Preview index) MediaViewer.init
                            |> Tuple.first
                            |> click MediaViewer.Types.DeleteButton
                            |> (\( asked, outMsg ) -> ( outMsg, click MediaViewer.Types.DeleteButton asked ))
                            |> Tuple.mapSecond (Tuple.mapFirst .selected)
                in
                Expect.equal
                    [ ( MediaViewer.NoOutMsg, ( Just 0, MediaViewer.DeleteScreenshot 0 ) )
                    , ( MediaViewer.NoOutMsg, ( Just 1, MediaViewer.DeleteScreenshot 2 ) )
                    ]
                    [ delete 0, delete 2 ]
            )
        , Test.test "opens on the newest, and the arrow keys go through the list and the 2 textures after it, no further than its ends"
            (\_ ->
                let
                    press key ( model, _ ) =
                        MediaViewer.onKey scale (screenshots ()) TestEvent.event { key = key, repeat = False } model

                    opened =
                        MediaViewer.onAppOpen scale (screenshots ()) TestEvent.event MediaViewer.init
                in
                [ opened
                , opened |> press Keyboard.ArrowUp
                , opened |> press Keyboard.ArrowDown
                , opened |> press Keyboard.End
                , opened |> press Keyboard.End |> press Keyboard.ArrowDown
                ]
                    |> List.map (\( model, _ ) -> model.selected)
                    |> Expect.equal [ Just 0, Just 0, Just 1, Just 4, Just 4 ]
            )
        , Test.test "two fingers move the picture both ways, and some of it stays in sight"
            (\_ ->
                let
                    ( opened, _ ) =
                        MediaViewer.onAppOpen scale (screenshots ()) TestEvent.event MediaViewer.init

                    move by =
                        (MediaViewer.scrolledBy Coord.origin by 1 opened).offset

                    kept =
                        MediaViewer.scrolledBy Coord.origin ( 1.0e6, 1.0e6 ) 1 opened
                            |> MediaViewer.keepInSight scale TestEvent.event.size (screenshots ())
                in
                ( move ( 5, 7 ), Tuple.mapBoth (\x -> x > -1.0e5) (\y -> y > -1.0e5) kept.offset )
                    |> Expect.equal ( Tuple.mapBoth (\x -> x - 5) (\y -> y - 7) opened.offset, ( True, True ) )
            )
        , Test.test "with no screenshots it opens on a texture, which Delete leaves alone"
            (\_ ->
                let
                    opened =
                        MediaViewer.onAppOpen scale [] TestEvent.event MediaViewer.init |> Tuple.first

                    press ( model, _ ) =
                        MediaViewer.onKey scale [] TestEvent.event { key = Keyboard.Delete, repeat = False } model
                in
                ( opened, MediaViewer.NoOutMsg )
                    |> press
                    |> press
                    |> Expect.equal ( { opened | selected = Just 0 }, MediaViewer.NoOutMsg )
            )
        , Test.test "a click on something else in between takes the first press of Delete back"
            (\_ ->
                click (MediaViewer.Types.Preview 0) MediaViewer.init
                    |> Tuple.first
                    |> click MediaViewer.Types.DeleteButton
                    |> Tuple.first
                    |> click MediaViewer.Types.ZoomInButton
                    |> Tuple.first
                    |> click MediaViewer.Types.DeleteButton
                    |> Tuple.second
                    |> Expect.equal MediaViewer.NoOutMsg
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
                        MediaViewer.onAppOpen scale recordings event MediaViewer.init
                            |> Tuple.first
                            |> MediaViewer.onClick scale recordings (at 5000) MediaViewer.Types.PlayButton
                            |> Tuple.first

                    ended =
                        MediaViewer.onFrame (Just (Time.millisToPosix 7500)) recordings playing
                in
                ( (MediaViewer.onFrame (Just (Time.millisToPosix 6000)) recordings playing).playingSince /= Nothing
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
                        MediaViewer.onAppOpen scale recordings TestEvent.event MediaViewer.init |> Tuple.first

                    windowWidth =
                        Coord.xRaw TestEvent.event.size

                    bar =
                        MediaViewer.seekBarLayout False 2000 windowWidth
                in
                Expect.all
                    [ \_ -> Expect.atLeast 100 bar.width
                    , \_ ->
                        MediaViewer.startSeeking Nothing recordings { windowWidth = windowWidth, x = bar.left + bar.width // 2 } opened
                            |> .position
                            |> toFloat
                            |> Expect.within (Expect.Absolute 10) 1000
                    ]
                    ()
            )
        ]
