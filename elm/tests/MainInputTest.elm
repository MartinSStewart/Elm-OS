module MainInputTest exposing (suite)

{-| Which app the mouse and the keys reach (Main.update).
-}

import About.Types
import AtChat.Types
import Blogs.Types
import Bluesky.Types
import Calculator.Types
import Calendar.Types
import Chess.Types
import Code
import Code.Types
import Coord
import Editor.Types
import Email.Types
import Expect
import GameBoy.Types
import Git.Types
import HackerNews.Types
import HostMessage
import Install
import Install.Types
import Main
import MediaViewer.Types
import MidiViewer.Types
import ModelViewer.Types
import Music.Types
import Network.Types
import News.Types
import Paint.Types
import Reddit.Types
import SeqDict
import SeqSet
import Spreadsheet.Types
import Syncthing.Types
import SystemInfo.Types
import Test exposing (Test)
import TicTacToe.Types
import Ui
import UiId exposing (UiId)
import VectorEditor.Types
import Weather.Types
import WebViewer.Types
import Wikipedia.Types
import WorldMap.Types
import YouTube.Types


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


{-| The disk Elm OS started from, a USB stick or not.
-}
bootDisk : Bool -> Install.Types.Disk
bootDisk usb =
    { name = "sda"
    , model = "Disk"
    , bytes = 8000000000
    , usb = usb
    , booted = True
    , busy = True
    , installed = False
    , layout = ""
    , table = Install.Types.Gpt
    , regions = []
    }


{-| As Elm OS first starts, with its display known.
-}
newModel : () -> Main.Model
newModel () =
    let
        started : Main.Model
        started =
            withApps []
    in
    { started | showAppList = True }


{-| Whether the Install app and the app list show after these disks are listed.
-}
installAndList : List HostMessage.ToElm -> Main.Model -> ( Bool, Bool )
installAndList messages model =
    let
        after : Main.Model
        after =
            send messages model
    in
    ( SeqDict.member UiId.InstallApp after.appDisplays, after.showAppList )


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


{-| Presses the left mouse button at this place and lets go.
-}
clickAt : Int -> Int -> Main.Model -> Main.Model
clickAt x y model =
    send [ HostMessage.Mouse x y, HostMessage.Button 0 True, HostMessage.Button 0 False ] model


{-| Each app, and what has the focus after a click where nothing in it takes the click.
-}
appFrames : List ( UiId.App, UiId )
appFrames =
    [ ( UiId.AboutApp, UiId.About About.Types.AppFrame )
    , ( UiId.SystemInfoApp, UiId.SystemInfo SystemInfo.Types.AppFrame )
    , ( UiId.NetworkApp, UiId.Network Network.Types.AppFrame )
    , ( UiId.WeatherApp, UiId.Weather Weather.Types.AppFrame )
    , ( UiId.NewsApp, UiId.News News.Types.AppFrame )
    , ( UiId.HackerNewsApp, UiId.HackerNews HackerNews.Types.AppFrame )
    , ( UiId.EmailApp, UiId.Email Email.Types.AppFrame )
    , ( UiId.WebViewerApp, UiId.WebViewer WebViewer.Types.AppFrame )
    , ( UiId.CalculatorApp, UiId.Calculator Calculator.Types.AppFrame )
    , ( UiId.TicTacToeApp, UiId.TicTacToe TicTacToe.Types.AppFrame )
    , ( UiId.PaintApp, UiId.Paint Paint.Types.AppFrame )
    , ( UiId.VectorEditorApp, UiId.VectorEditor VectorEditor.Types.AppFrame )
    , ( UiId.CodeApp, UiId.Code Code.Types.AppFrame )
    , ( UiId.MediaViewerApp, UiId.MediaViewer MediaViewer.Types.AppFrame )
    , ( UiId.GitApp, UiId.Git Git.Types.AppFrame )
    , ( UiId.ModelViewerApp, UiId.ModelViewer ModelViewer.Types.AppFrame )
    , ( UiId.MidiViewerApp, UiId.MidiViewer MidiViewer.Types.AppFrame )
    , ( UiId.ChessApp, UiId.Chess Chess.Types.AppFrame )
    , ( UiId.BlueskyApp, UiId.Bluesky Bluesky.Types.AppFrame )
    , ( UiId.BlogsApp, UiId.Blogs Blogs.Types.AppFrame )
    , ( UiId.RedditApp, UiId.Reddit Reddit.Types.AppFrame )
    , ( UiId.GameBoyApp, UiId.GameBoy GameBoy.Types.AppFrame )
    , ( UiId.WorldMapApp, UiId.WorldMap WorldMap.Types.AppFrame )
    , ( UiId.WikipediaApp, UiId.Wikipedia Wikipedia.Types.AppFrame )
    , ( UiId.MusicApp, UiId.Music Music.Types.AppFrame )
    , ( UiId.SpreadsheetApp, UiId.Spreadsheet Spreadsheet.Types.AppFrame )
    , ( UiId.SyncthingApp, UiId.Syncthing Syncthing.Types.AppFrame )
    , ( UiId.AtChatApp, UiId.AtChat AtChat.Types.AppFrame )
    , ( UiId.CalendarApp, UiId.Calendar Calendar.Types.AppFrame )
    , ( UiId.YouTubeApp, UiId.YouTube YouTube.Types.AppFrame )
    , ( UiId.InstallApp, UiId.Install Install.Types.AppFrame )
    ]


suite : Test
suite =
    Test.describe "Which app input reaches"
        [ Test.test "a new Model on a USB stick opens Install, with the app list closed"
            (\_ ->
                installAndList [ HostMessage.Disks [ bootDisk True ] ] (newModel ())
                    |> Expect.equal ( True, False )
            )
        , Test.test "a new Model started from a disk doesn't open Install"
            (\_ ->
                installAndList [ HostMessage.Disks [ bootDisk False ] ] (newModel ())
                    |> Expect.equal ( False, True )
            )
        , Test.test "a Model from before a restart doesn't open Install"
            (\_ ->
                let
                    listed : Main.Model
                    listed =
                        send [ HostMessage.Disks [ bootDisk False ] ] (newModel ())
                in
                installAndList [ HostMessage.Disks [ bootDisk True ] ]
                    { listed | install = Install.programStarted listed.install }
                    |> Expect.equal ( False, True )
            )
        , Test.test "Install left open on a disk installed to closes, for the app list"
            (\_ ->
                let
                    onStick : Main.Model
                    onStick =
                        send [ HostMessage.Disks [ bootDisk True ] ] (newModel ())
                in
                installAndList [ HostMessage.Disks [ bootDisk False ] ] onStick
                    |> Expect.equal ( False, True )
            )
        , Test.test "the wheel reaches Paint's canvas"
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
                (withApps [ UiId.SystemInfoApp, UiId.VectorEditorApp ] |> openPaint).appDisplays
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
                -- The System info app has the left half, 956 wide.
                clickInList 920 17 (withApps [ UiId.SystemInfoApp, UiId.CalculatorApp ])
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
            (\_ -> (clickInList 300 17 (withApps [ UiId.SystemInfoApp ])).showAppList |> Expect.equal False)
        , Test.test "a click at the edge of any app's window gives the app the focus"
            (\_ ->
                List.map
                    (\( app, _ ) -> ( app, (clickAt 0 0 (withApps [ app ])).uiState.focus ))
                    appFrames
                    |> Expect.equal (List.map (\( app, frame ) -> ( app, Just frame )) appFrames)
            )
        , Test.test "a click in the text editor's window beside the text goes to its text box"
            (\_ -> (clickAt 3 3 (withApps [ UiId.EditorApp ])).uiState.focus |> Expect.equal (Just (UiId.Editor Editor.Types.Input)))
        , Test.test "a click in another app's window moves the focus there"
            (\_ ->
                -- The System info app has the left half, 956 wide.
                withApps [ UiId.SystemInfoApp, UiId.HackerNewsApp ]
                    |> clickAt 3 3
                    |> clickAt 964 3
                    |> .uiState
                    |> .focus
                    |> Expect.equal (Just (UiId.HackerNews HackerNews.Types.AppFrame))
            )
        , Test.test "Escape in a text box leaves the focus in the app"
            (\_ ->
                (withApps [ UiId.EditorApp ] |> clickAt 3 3 |> send [ HostMessage.Key 1 True False ]).uiState.focus
                    |> Expect.equal (Just (UiId.Editor Editor.Types.AppFrame))
            )
        , Test.test "an app opened from the app list gets the focus"
            (\_ ->
                (withApps [ UiId.CalculatorApp ] |> clickAt 3 3 |> openPaint).uiState.focus
                    |> Expect.equal (Just (UiId.Paint Paint.Types.AppFrame))
            )
        ]
