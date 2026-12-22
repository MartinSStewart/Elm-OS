module MainInputTest exposing (suite)

{-| Which app the mouse and the keys reach (Main.update).
-}

import Coord
import Editor.Types
import Expect
import HostMessage
import Lichess
import Lichess.Chess
import Lichess.Types
import Main
import SeqDict
import Test exposing (Test)
import TestEvent
import Time
import Ui
import UiId exposing (UiId)


send : List HostMessage.ToElm -> Main.Model -> Main.Model
send messages model =
    List.foldl
        (\message acc -> Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) acc |> Tuple.first)
        model
        messages


{-| These apps open, the oldest first, on a 1280x800 display.
-}
withApps : List UiId.App -> Main.Model
withApps apps =
    let
        started : Main.Model
        started =
            send
                [ HostMessage.Displays
                    [ { id = 33, name = "eDP-1", position = Coord.xy 0 0, size = Coord.xy 1280 800, sizeMm = ( 0, 0 ) } ]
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
            send [ HostMessage.Mouse 640 400 ] { opened | showAppList = showAppList, ctrl = True }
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


{-| The apps open after a right click at this place, with or without the app list shown.
-}
rightClick : Int -> Int -> Main.Model -> Bool -> List UiId.App
rightClick x y model showAppList =
    (send
        [ HostMessage.Mouse x y, HostMessage.Button 1 True, HostMessage.Button 1 False ]
        { model | showAppList = showAppList }
    ).appDisplays
        |> SeqDict.keys


suite : Test
suite =
    Test.describe "Which app input reaches"
        [ Test.test "the wheel reaches Paint's canvas"
            (\_ -> wheelZoomsPaint False |> Expect.equal True)
        , Test.test "the wheel doesn't go through the app list"
            (\_ -> wheelZoomsPaint True |> Expect.equal False)
        , Test.test "keys reach the text box with the focus"
            (\_ -> typedInEditor [] |> Expect.equal "a")
        , Test.test "keys don't reach an app there was no room for"
            (\_ ->
                typedInEditor [ UiId.CodeApp, UiId.PaintApp, UiId.HackerNewsApp, UiId.WebViewerApp, UiId.VectorEditorApp ]
                    |> Expect.equal ""
            )
        , Test.test "a chess move is heard at the next frame, not the next second"
            (\_ -> chessSoundsAfterMove |> Expect.equal 1)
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
        , Test.test "with the app list shown, a right click on a window closes that app only"
            (\_ ->
                -- The Debug app has the left half, and the calculator is right of it.
                rightClick 20 700 (withApps [ UiId.DebugApp, UiId.CalculatorApp ]) True
                    |> Expect.equal [ UiId.CalculatorApp ]
            )
        , Test.test "with the app list shown, a right click where there is no window closes nothing"
            (\_ ->
                rightClick 1260 780 (withApps [ UiId.DebugApp, UiId.CalculatorApp ]) True
                    |> Expect.equal [ UiId.DebugApp, UiId.CalculatorApp ]
            )
        , Test.test "without the app list, a right click closes nothing"
            (\_ -> rightClick 20 700 (withApps [ UiId.DebugApp ]) False |> Expect.equal [ UiId.DebugApp ])
        ]


{-| How many of the Lichess app's sounds play after a move is made on its board and the next
frame comes, well before the host's next Tick.
-}
chessSoundsAfterMove : Int
chessSoundsAfterMove =
    let
        frame : Int -> Main.Model -> Main.Model
        frame ms =
            send [ HostMessage.Frame (toFloat ms) (Time.millisToPosix (1800000000000 + ms)) ]

        clicked : Lichess.Types.UiId -> Lichess.Model -> Lichess.Model
        clicked id model =
            Lichess.onClick TestEvent.event id model |> Tuple.first

        opened : Main.Model
        opened =
            withApps [ UiId.LichessApp ]

        started : Main.Model
        started =
            { opened
                | lichess =
                    opened.lichess
                        |> clicked (Lichess.Types.Computer Lichess.Types.SetUp)
                        |> clicked (Lichess.Types.Computer (Lichess.Types.ChooseSide (Just Lichess.Chess.White)))
                        |> clicked (Lichess.Types.Computer Lichess.Types.StartGame)
            }
                |> frame 0
                -- The start's sound has ended.
                |> frame 5000
    in
    { started | lichess = started.lichess |> clicked (Lichess.Types.Square 12) |> clicked (Lichess.Types.Square 28) }
        |> frame 5016
        |> .lichess
        |> .sounds
        |> .playing
        |> List.length
