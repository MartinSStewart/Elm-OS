module MainInputTest exposing (suite)

{-| Which app the mouse and the keys reach (Main.update).
-}

import Code
import Coord
import Editor.Types
import Expect
import HostMessage
import Install
import Install.Types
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
                    [ { id = 33
                      , name = "eDP-1"
                      , position = Coord.xy 0 0
                      , size = Coord.xy 1920 1080
                      , sizeMm = ( 0, 0 )
                      , refreshHz = 60
                      , chosenScale = Nothing
                      }
                    ]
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


{-| Every app but the text editor, where a click beside the text goes to its text box.
-}
allButEditor : List UiId.App
allButEditor =
    [ UiId.AboutApp
    , UiId.SystemInfoApp
    , UiId.NetworkApp
    , UiId.WeatherApp
    , UiId.NewsApp
    , UiId.HackerNewsApp
    , UiId.EmailApp
    , UiId.WebViewerApp
    , UiId.CalculatorApp
    , UiId.TicTacToeApp
    , UiId.PaintApp
    , UiId.VectorEditorApp
    , UiId.CodeApp
    , UiId.MediaViewerApp
    , UiId.GitApp
    , UiId.ModelViewerApp
    , UiId.MidiViewerApp
    , UiId.ChessApp
    , UiId.BlueskyApp
    , UiId.BlogsApp
    , UiId.RedditApp
    , UiId.GameBoyApp
    , UiId.WorldMapApp
    , UiId.WikipediaApp
    , UiId.MusicApp
    , UiId.SpreadsheetApp
    , UiId.SyncthingApp
    , UiId.AtChatApp
    , UiId.CalendarApp
    , UiId.YouTubeApp
    , UiId.InstallApp
    ]


{-| The ways to show the app list and close it with a key: Escape, and the Windows key.
-}
closingWithKey : List (Main.Model -> Main.Model)
closingWithKey =
    [ \model -> send [ HostMessage.Key 1 True False ] { model | showAppList = True }
    , \model ->
        send [ HostMessage.Key 125 True False, HostMessage.Key 125 False False, HostMessage.Key 125 True False ] model
    ]


{-| Also with a click beside a window's controls.
-}
closingAppList : List (Main.Model -> Main.Model)
closingAppList =
    closingWithKey ++ [ clickInList 300 17 ]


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
                typedInEditor
                    [ UiId.CodeApp, UiId.PaintApp, UiId.HackerNewsApp, UiId.WebViewerApp, UiId.VectorEditorApp ]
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
        , Test.test "Close others closes the other apps on that screen, and the app list stays"
            (\_ ->
                -- Close others is left of Close, on the System info app's window in the left half.
                clickInList 786 25 (withApps [ UiId.SystemInfoApp, UiId.CalculatorApp ])
                    |> (\model -> ( SeqDict.keys model.appDisplays, model.showAppList ))
                    |> Expect.equal ( [ UiId.SystemInfoApp ], True )
            )
        , Test.test "Close others leaves the apps on another screen open"
            (\_ ->
                let
                    twoScreens : Main.Model
                    twoScreens =
                        send
                            [ HostMessage.Displays
                                [ { id = 33
                                  , name = "eDP-1"
                                  , position = Coord.xy 0 0
                                  , size = Coord.xy 1920 1080
                                  , sizeMm = ( 0, 0 )
                                  , refreshHz = 60
                                  , chosenScale = Nothing
                                  }
                                , { id = 34
                                  , name = "HDMI-A-1"
                                  , position = Coord.xy 1920 0
                                  , size = Coord.xy 1920 1080
                                  , sizeMm = ( 0, 0 )
                                  , refreshHz = 60
                                  , chosenScale = Nothing
                                  }
                                ]
                            ]
                            (withApps [ UiId.SystemInfoApp, UiId.CalculatorApp ])
                in
                clickInList
                    786
                    25
                    { twoScreens
                        | appDisplays = SeqDict.insert UiId.HackerNewsApp "HDMI-A-1" twoScreens.appDisplays
                    }
                    |> .appDisplays
                    |> SeqDict.keys
                    |> Expect.equal [ UiId.SystemInfoApp, UiId.HackerNewsApp ]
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
                                clickInList (x - 36) y (withApps apps)
                        in
                        List.filter (\app -> not (SeqDict.member app left.appDisplays)) apps
                in
                -- 57 down is where the button is when it is under a volume slider.
                List.concatMap (\y -> List.map (\x -> ( x, y )) [ 474, 956, 1438, 1920 ]) [ 17, 561, 57, 601 ]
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
                    (\app -> (clickAt 0 0 (withApps [ app ])).uiState.focus)
                    allButEditor
                    |> Expect.equal (List.map (\app -> Just (UiId.AppFrame app)) allButEditor)
            )
        , Test.test "a click in the text editor's window beside the text goes to its text box"
            (\_ ->
                (clickAt 3 3 (withApps [ UiId.EditorApp ])).uiState.focus
                    |> Expect.equal (Just (UiId.Editor Editor.Types.Input))
            )
        , Test.test "a click in another app's window moves the focus there"
            (\_ ->
                -- The System info app has the left half, 956 wide.
                withApps [ UiId.SystemInfoApp, UiId.HackerNewsApp ]
                    |> clickAt 3 3
                    |> clickAt 964 3
                    |> .uiState
                    |> .focus
                    |> Expect.equal (Just (UiId.AppFrame UiId.HackerNewsApp))
            )
        , Test.test "Escape in a text box leaves the focus in the app"
            (\_ ->
                (withApps [ UiId.EditorApp ] |> clickAt 3 3 |> send [ HostMessage.Key 1 True False ]).uiState.focus
                    |> Expect.equal (Just (UiId.AppFrame UiId.EditorApp))
            )
        , Test.test "an app opened from the app list gets the focus"
            (\_ ->
                (withApps [ UiId.CalculatorApp ] |> clickAt 3 3 |> openPaint).uiState.focus
                    |> Expect.equal (Just (UiId.AppFrame UiId.PaintApp))
            )
        , Test.test "closing the app list gives the focus to the only open app"
            (\_ ->
                List.map
                    (\close -> (close (withApps [ UiId.HackerNewsApp ])).uiState.focus)
                    closingAppList
                    |> Expect.equal (List.map (\_ -> Just (UiId.AppFrame UiId.HackerNewsApp)) closingAppList)
            )
        , Test.test "closing the app list with a key leaves the focus in the only open app's text box"
            (\_ ->
                List.map
                    (\close -> (withApps [ UiId.EditorApp ] |> clickAt 3 3 |> close).uiState.focus)
                    closingWithKey
                    |> Expect.equal (List.map (\_ -> Just (UiId.Editor Editor.Types.Input)) closingWithKey)
            )
        , Test.test "closing the app list with two apps open doesn't choose one"
            (\_ ->
                List.map
                    (\close -> (close (withApps [ UiId.SystemInfoApp, UiId.HackerNewsApp ])).uiState.focus)
                    closingAppList
                    |> Expect.equal (List.map (\_ -> Nothing) closingAppList)
            )
        , Test.test "the app left after closing the other one in the app list gets the focus"
            (\_ ->
                -- The Close button of the System info app, which has the left half.
                (withApps [ UiId.SystemInfoApp, UiId.CalculatorApp ]
                    |> clickAt 3 3
                    |> clickInList 920 17
                    |> send [ HostMessage.Key 1 True False ]
                ).uiState.focus
                    |> Expect.equal (Just (UiId.AppFrame UiId.CalculatorApp))
            )
        ]
