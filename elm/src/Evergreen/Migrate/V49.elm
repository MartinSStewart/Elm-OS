module Evergreen.Migrate.V49 exposing (model)

{-| How a Model saved by version 48 becomes one of version 49 (changed: Main.App, Main.Model, UiId.UiId; new: VectorEditor.EditorState, VectorEditor.Fill.Point, VectorEditor.Layer, VectorEditor.Model, VectorEditor.Node, VectorEditor.NodeId, VectorEditor.Types.UiId).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 49 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V48.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V41.Code.Types, Evergreen.V45.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V47.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V43.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V43.MidiViewer.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V45.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V45.TextInput, Evergreen.V45.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V46.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V46.WebViewer, Evergreen.V46.WebViewer.Picture, Evergreen.V29.WebViewer.Types, Evergreen.V46.Workers.
A function of version 49 can still be called as `Evergreen.V49.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V29.Color
import Evergreen.V46.Ui
import Evergreen.V48.Main
import Evergreen.V48.UiId
import Evergreen.V49.Main
import Evergreen.V49.UiId
import Quantity
import SeqDict


model : Evergreen.V48.Main.Model -> Evergreen.V49.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V48.Main.Model -> Evergreen.V49.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_Main_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , mouse = old.mouse
    , colorIndex = old.colorIndex
    , pressed = old.pressed
    , renderer = old.renderer
    , stats = old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = old.frameTimings
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = old.typeCheck
    , typeCheckSaved = old.typeCheckSaved
    , shift = old.shift
    , ctrl = old.ctrl
    , alt = old.alt
    , capsLock = old.capsLock
    , lastPressedKeys = old.lastPressedKeys
    , clipboard = old.clipboard
    , selectingText = old.selectingText
    , network = old.network
    , weather = old.weather
    , lastSnapshot = old.lastSnapshot
    , time = old.time
    , utcOffsetMinutes = old.utcOffsetMinutes
    , geoUrl = old.geoUrl
    , weatherUrl = old.weatherUrl
    , system = old.system
    , sleeps = old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , aboutOpen = old.aboutOpen
    , newsOpen = old.newsOpen
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , calculatorOpen = old.calculatorOpen
    , ticTacToe = old.ticTacToe
    , ticTacToeOpen = old.ticTacToeOpen
    , paint = old.paint
    , vectorEditor =
        { isOpen = False
        , camera = { x = 100, y = 0 }
        , zoom = 0.4
        , state =
            { layers =
                [ ( 0
                  , { paths =
                        [ [ { position = { x = 0, y = 0 }
                            , handlePrevious = { x = 0, y = -100 }
                            , handleNext = { x = 0, y = 100 }
                            }
                          , { position = { x = 200, y = 0 }
                            , handlePrevious = { x = 0, y = 100 }
                            , handleNext = { x = 0, y = -100 }
                            }
                          ]
                        ]
                    , color = rgb255 255 0 100
                    }
                  )
                ]
            , currentLayer = 0
            , selectedNodes = []
            }
        , undoable = []
        , redoable = []
        , mouse = Nothing
        , mouseDownAt = Nothing
        , panning = False
        , placing = Nothing
        , ctrl = False
        }

    {- vectorEditor is new in version 49 -}
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , editorOpen = old.editorOpen
    , code = old.code
    , debugOpen = old.debugOpen
    , networkOpen = old.networkOpen
    , weatherOpen = old.weatherOpen
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap = old.uiSourceMap
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    }


rgb255 : Int -> Int -> Int -> Evergreen.V29.Color.Color
rgb255 r g b =
    Evergreen.V29.Color.Color (clamp 0 255 r * 16777216 + clamp 0 255 g * 65536 + clamp 0 255 b * 256 + clamp 0 255 255)


migrate_Main_App : Evergreen.V48.Main.App -> Evergreen.V49.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V48.Main.AboutApp ->
            Evergreen.V49.Main.AboutApp

        Evergreen.V48.Main.NewsApp ->
            Evergreen.V49.Main.NewsApp

        Evergreen.V48.Main.HackerNewsApp ->
            Evergreen.V49.Main.HackerNewsApp

        Evergreen.V48.Main.EmailApp ->
            Evergreen.V49.Main.EmailApp

        Evergreen.V48.Main.WebViewerApp ->
            Evergreen.V49.Main.WebViewerApp

        Evergreen.V48.Main.AsciiCollabApp ->
            Evergreen.V49.Main.AsciiCollabApp

        Evergreen.V48.Main.CalculatorApp ->
            Evergreen.V49.Main.CalculatorApp

        Evergreen.V48.Main.TicTacToeApp ->
            Evergreen.V49.Main.TicTacToeApp

        Evergreen.V48.Main.PaintApp ->
            Evergreen.V49.Main.PaintApp

        Evergreen.V48.Main.EditorApp ->
            Evergreen.V49.Main.EditorApp

        Evergreen.V48.Main.CodeApp ->
            Evergreen.V49.Main.CodeApp

        Evergreen.V48.Main.ScreenshotViewerApp ->
            Evergreen.V49.Main.ScreenshotViewerApp

        Evergreen.V48.Main.InstallApp ->
            Evergreen.V49.Main.InstallApp

        Evergreen.V48.Main.HistoryApp ->
            Evergreen.V49.Main.HistoryApp

        Evergreen.V48.Main.ModelViewerApp ->
            Evergreen.V49.Main.ModelViewerApp

        Evergreen.V48.Main.MidiViewerApp ->
            Evergreen.V49.Main.MidiViewerApp

        Evergreen.V48.Main.DebugApp ->
            Evergreen.V49.Main.DebugApp

        Evergreen.V48.Main.NetworkApp ->
            Evergreen.V49.Main.NetworkApp

        Evergreen.V48.Main.WeatherApp ->
            Evergreen.V49.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V48.Main.PowerAction -> Evergreen.V49.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V48.Main.PowerOff ->
            Evergreen.V49.Main.PowerOff

        Evergreen.V48.Main.Restart ->
            Evergreen.V49.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V48.Main.ScreenshotPreview -> Evergreen.V49.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Ui_LazyCache : Evergreen.V46.Ui.LazyCache old_id -> Evergreen.V46.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V46.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V46.Ui.Model old_id -> Evergreen.V46.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList old.uiState))
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_UiId : Evergreen.V48.UiId.UiId -> Evergreen.V49.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V48.UiId.About w3_x0 ->
            Evergreen.V49.UiId.About w3_x0

        Evergreen.V48.UiId.DebugInfo w3_x0 ->
            Evergreen.V49.UiId.DebugInfo w3_x0

        Evergreen.V48.UiId.Editor w3_x0 ->
            Evergreen.V49.UiId.Editor w3_x0

        Evergreen.V48.UiId.Weather w3_x0 ->
            Evergreen.V49.UiId.Weather w3_x0

        Evergreen.V48.UiId.NewsButton ->
            Evergreen.V49.UiId.NewsButton

        Evergreen.V48.UiId.CalculatorButton ->
            Evergreen.V49.UiId.CalculatorButton

        Evergreen.V48.UiId.TicTacToeButton ->
            Evergreen.V49.UiId.TicTacToeButton

        Evergreen.V48.UiId.PowerOffButton ->
            Evergreen.V49.UiId.PowerOffButton

        Evergreen.V48.UiId.RestartButton ->
            Evergreen.V49.UiId.RestartButton

        Evergreen.V48.UiId.ConfirmPowerButton ->
            Evergreen.V49.UiId.ConfirmPowerButton

        Evergreen.V48.UiId.CancelPowerButton ->
            Evergreen.V49.UiId.CancelPowerButton

        Evergreen.V48.UiId.RetryJobButton w3_x0 ->
            Evergreen.V49.UiId.RetryJobButton w3_x0

        Evergreen.V48.UiId.StopJobButton w3_x0 ->
            Evergreen.V49.UiId.StopJobButton w3_x0

        Evergreen.V48.UiId.BrightnessDownButton ->
            Evergreen.V49.UiId.BrightnessDownButton

        Evergreen.V48.UiId.BrightnessUpButton ->
            Evergreen.V49.UiId.BrightnessUpButton

        Evergreen.V48.UiId.VolumeDownButton ->
            Evergreen.V49.UiId.VolumeDownButton

        Evergreen.V48.UiId.VolumeUpButton ->
            Evergreen.V49.UiId.VolumeUpButton

        Evergreen.V48.UiId.MuteButton ->
            Evergreen.V49.UiId.MuteButton

        Evergreen.V48.UiId.TestSoundButton ->
            Evergreen.V49.UiId.TestSoundButton

        Evergreen.V48.UiId.Network w3_x0 ->
            Evergreen.V49.UiId.Network w3_x0

        Evergreen.V48.UiId.Calculator w3_x0 ->
            Evergreen.V49.UiId.Calculator w3_x0

        Evergreen.V48.UiId.TicTacToe w3_x0 ->
            Evergreen.V49.UiId.TicTacToe w3_x0

        Evergreen.V48.UiId.Paint w3_x0 ->
            Evergreen.V49.UiId.Paint w3_x0

        Evergreen.V48.UiId.Code w3_x0 ->
            Evergreen.V49.UiId.Code w3_x0

        Evergreen.V48.UiId.News w3_x0 ->
            Evergreen.V49.UiId.News w3_x0

        Evergreen.V48.UiId.HackerNews w3_x0 ->
            Evergreen.V49.UiId.HackerNews w3_x0

        Evergreen.V48.UiId.AsciiCollab w3_x0 ->
            Evergreen.V49.UiId.AsciiCollab w3_x0

        Evergreen.V48.UiId.Email w3_x0 ->
            Evergreen.V49.UiId.Email w3_x0

        Evergreen.V48.UiId.WebViewer w3_x0 ->
            Evergreen.V49.UiId.WebViewer w3_x0

        Evergreen.V48.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V49.UiId.ScreenshotViewer w3_x0

        Evergreen.V48.UiId.Install w3_x0 ->
            Evergreen.V49.UiId.Install w3_x0

        Evergreen.V48.UiId.History w3_x0 ->
            Evergreen.V49.UiId.History w3_x0

        Evergreen.V48.UiId.ModelViewer w3_x0 ->
            Evergreen.V49.UiId.ModelViewer w3_x0

        Evergreen.V48.UiId.MidiViewer w3_x0 ->
            Evergreen.V49.UiId.MidiViewer w3_x0

        Evergreen.V48.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V49.UiId.UiSourceMapLine w3_x0

        Evergreen.V48.UiId.Lazy w3_x0 ->
            Evergreen.V49.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V48.UiId.AppListOverlay ->
            Evergreen.V49.UiId.AppListOverlay


migrate_UiId_LazyKey : Evergreen.V48.UiId.LazyKey -> Evergreen.V49.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V48.UiId.Restored ->
            Evergreen.V49.UiId.Restored
