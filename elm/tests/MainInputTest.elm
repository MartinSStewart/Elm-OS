module MainInputTest exposing (suite)

{-| Which app the mouse and the keys reach (Main.update).
-}

import Code
import Coord
import Editor.Types
import Expect
import HostMessage
import Main
import SeqDict
import SeqSet
import Test exposing (Test)
import Ui
import UiId exposing (UiId)


send : List HostMessage.ToElm -> Main.Model -> Main.Model
send messages model =
    List.foldl
        (\message acc -> Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) acc |> Tuple.first)
        model
        messages


{-| These apps open, the oldest first, on a 1920x1080 display.
-}
withApps : List UiId.App -> Main.Model
withApps apps =
    let
        started : Main.Model
        started =
            send
                [ HostMessage.Displays
                    [ { id = 33, name = "eDP-1", position = Coord.xy 0 0, size = Coord.xy 1920 1080, sizeMm = ( 0, 0 ) } ]
                ]
                Main.persistConfig.init
    in
    { started
        | appDisplays = SeqDict.fromList (List.map (\app -> ( app, "eDP-1" )) apps)
        , showAppList = False
    }


{-| Whether the wheel, with the mouse in the middle of the Paint app, zooms its canvas.
-}
wheelZoomsPaint : Bool -> Bool
wheelZoomsPaint showAppList =
    let
        opened : Main.Model
        opened =
            withApps [ UiId.PaintApp ]

        before : Main.Model
        before =
            send [ HostMessage.Mouse 960 540 ] { opened | showAppList = showAppList, ctrl = True }
    in
    (send [ HostMessage.Wheel 1 ] before).paint.zoom /= before.paint.zoom


{-| The text editor's text after the A key, with the focus in it.
-}
typedInEditor : List UiId.App -> String
typedInEditor newerApps =
    let
        model : Main.Model
        model =
            withApps (UiId.EditorApp :: newerApps)

        input : UiId
        input =
            UiId.Editor Editor.Types.Input
    in
    send [ HostMessage.Key 30 True False ] { model | uiState = Ui.setFocus (Just input) model.uiState }
        |> .uiState
        |> Ui.getTextInputMultiline input
        |> .input
        |> .current
        |> .text


{-| Opens Paint from the app list: P, A, I, N, T, Enter.
-}
openPaint : Main.Model -> Main.Model
openPaint model =
    send
        (List.concatMap
            (\key -> [ HostMessage.Key key True False, HostMessage.Key key False False ])
            [ 25, 30, 23, 49, 20, 28 ]
        )
        { model | showAppList = True }


{-| After pressing the left mouse button at this place and letting go, with the app list shown.
-}
clickInList : Int -> Int -> Main.Model -> Main.Model
clickInList x y model =
    send
        [ HostMessage.Mouse x y, HostMessage.Button 0 True, HostMessage.Button 0 False ]
        { model | showAppList = True }


{-| Whether pressing Shift twice shows the Code app's search over its modules, with the focus
nowhere (as after the Modules button is pressed) and the list of modules asked for or not.
-}
doubleShiftSearches : Bool -> Bool
doubleShiftSearches showModules =
    let
        opened : Main.Model
        opened =
            withApps [ UiId.CodeApp, UiId.PaintApp ]

        code : Code.Model
        code =
            opened.code

        -- Left Shift, down and up, twice.
        pressed : Main.Model
        pressed =
            send
                (List.map (\down -> HostMessage.Key 42 down False) [ True, False, True, False ])
                { opened | code = { code | showModules = showModules } }
    in
    pressed.code.moduleSearch /= Nothing


suite : Test
suite =
    Test.describe "Which app input reaches"
        [ Test.test "the wheel reaches Paint's canvas"
            (\_ -> wheelZoomsPaint False |> Expect.equal True)
        , Test.test "the wheel doesn't go through the app list"
            (\_ -> wheelZoomsPaint True |> Expect.equal False)
        , Test.test "keys reach the text box with the focus"
            (\_ -> typedInEditor [] |> Expect.equal "a")
        , Test.test "a double Shift searches the list of modules shown over the code"
            (\_ -> doubleShiftSearches True |> Expect.equal True)
        , Test.test "a double Shift with the focus and the mouse elsewhere doesn't search"
            (\_ -> doubleShiftSearches False |> Expect.equal False)
        , Test.test "keys don't reach an app there was no room for"
            (\_ ->
                typedInEditor [ UiId.CodeApp, UiId.PaintApp, UiId.HackerNewsApp, UiId.WebViewerApp, UiId.VectorEditorApp ]
                    |> Expect.equal ""
            )
        , Test.test "opening an app closes the oldest one when they can't all have a window"
            (\_ ->
                (withApps [ UiId.DebugApp, UiId.VectorEditorApp ] |> openPaint).appDisplays
                    |> SeqDict.keys
                    |> Expect.equal [ UiId.VectorEditorApp, UiId.PaintApp ]
            )
        , Test.test "an app that can be smaller makes room for a new one, and isn't closed"
            (\_ ->
                (withApps [ UiId.HackerNewsApp, UiId.CalculatorApp ] |> openPaint).appDisplays
                    |> SeqDict.keys
                    |> Expect.equal [ UiId.HackerNewsApp, UiId.CalculatorApp, UiId.PaintApp ]
            )
        , Test.test "the Close button on a window closes that app only, and the app list stays"
            (\_ ->
                -- The Debug app has the left half, 956 wide.
                clickInList 920 17 (withApps [ UiId.DebugApp, UiId.CalculatorApp ])
                    |> (\model -> ( SeqDict.keys model.appDisplays, model.showAppList ))
                    |> Expect.equal ( [ UiId.CalculatorApp ], True )
            )
        , Test.test "every window's Close button can be reached, also with a window in every eighth"
            (\_ ->
                let
                    apps : List UiId.App
                    apps =
                        [ UiId.AboutApp
                        , UiId.NetworkApp
                        , UiId.CalculatorApp
                        , UiId.WeatherApp
                        , UiId.MusicApp
                        , UiId.MidiViewerApp
                        , UiId.BlogsApp
                        , UiId.NewsApp
                        ]

                    closedAt : ( Int, Int ) -> List UiId.App
                    closedAt ( x, y ) =
                        let
                            left : Main.Model
                            left =
                                clickInList (x - 36) (y + 17) (withApps apps)
                        in
                        List.filter (\app -> not (SeqDict.member app left.appDisplays)) apps
                in
                List.concatMap (\y -> List.map (\x -> ( x, y )) [ 474, 956, 1438, 1920 ]) [ 0, 544 ]
                    |> List.concatMap closedAt
                    |> SeqSet.fromList
                    |> SeqSet.size
                    |> Expect.equal 8
            )
        , Test.test "a window's volume slider sets the volume of its app only"
            (\_ ->
                (clickInList (1920 - 230) 17 (withApps [ UiId.GameBoyApp ])).appVolumes
                    |> SeqDict.toList
                    |> List.map (\( app, volume ) -> ( app, volume.level > 0.1 && volume.level < 0.9 ))
                    |> Expect.equal [ ( UiId.GameBoyApp, True ) ]
            )
        , Test.test "a click beside a window's controls hides the app list"
            (\_ -> (clickInList 300 17 (withApps [ UiId.DebugApp ])).showAppList |> Expect.equal False)
        ]
