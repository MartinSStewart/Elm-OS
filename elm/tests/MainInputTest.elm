module MainInputTest exposing (suite)

{-| Which app the mouse and the keys reach (Main.update).
-}

import Coord
import Editor.Types
import Expect
import HostMessage
import Main
import SeqDict
import Test exposing (Test)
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
        ]
