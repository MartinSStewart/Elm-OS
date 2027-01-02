module Evergreen.Migrate.V50 exposing (model)

{-| How a Model saved by version 49 becomes one of version 50 (changed: Main.Model, UiId.UiId, VectorEditor.Model, VectorEditor.Types.UiId; new: UiId.App; gone: Main.App).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 50 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V48.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V41.Code.Types, Evergreen.V45.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V47.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V43.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V43.MidiViewer.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V45.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V45.TextInput, Evergreen.V45.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V46.Ui, Evergreen.V29.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V46.WebViewer, Evergreen.V46.WebViewer.Picture, Evergreen.V29.WebViewer.Types, Evergreen.V46.Workers.
A function of version 50 can still be called as `Evergreen.V50.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V46.Ui
import Evergreen.V49.Main
import Evergreen.V49.UiId
import Evergreen.V49.VectorEditor
import Evergreen.V49.VectorEditor.Types
import Evergreen.V50.Main
import Evergreen.V50.UiId
import Evergreen.V50.VectorEditor
import Evergreen.V50.VectorEditor.Types
import Quantity
import SeqDict


model : Evergreen.V49.Main.Model -> Evergreen.V50.Main.Model
model old =
    migrate_Main_Model old


migrateApp app =
    case app of
        Evergreen.V49.Main.AboutApp ->
            Evergreen.V50.UiId.AboutApp

        Evergreen.V49.Main.NewsApp ->
            Evergreen.V50.UiId.NewsApp

        Evergreen.V49.Main.HackerNewsApp ->
            Evergreen.V50.UiId.HackerNewsApp

        Evergreen.V49.Main.EmailApp ->
            Evergreen.V50.UiId.EmailApp

        Evergreen.V49.Main.WebViewerApp ->
            Evergreen.V50.UiId.WebViewerApp

        Evergreen.V49.Main.AsciiCollabApp ->
            Evergreen.V50.UiId.AsciiCollabApp

        Evergreen.V49.Main.CalculatorApp ->
            Evergreen.V50.UiId.CalculatorApp

        Evergreen.V49.Main.TicTacToeApp ->
            Evergreen.V50.UiId.TicTacToeApp

        Evergreen.V49.Main.PaintApp ->
            Evergreen.V50.UiId.PaintApp

        Evergreen.V49.Main.VectorEditorApp ->
            Evergreen.V50.UiId.VectorEditorApp

        Evergreen.V49.Main.EditorApp ->
            Evergreen.V50.UiId.EditorApp

        Evergreen.V49.Main.CodeApp ->
            Evergreen.V50.UiId.CodeApp

        Evergreen.V49.Main.ScreenshotViewerApp ->
            Evergreen.V50.UiId.ScreenshotViewerApp

        Evergreen.V49.Main.InstallApp ->
            Evergreen.V50.UiId.InstallApp

        Evergreen.V49.Main.HistoryApp ->
            Evergreen.V50.UiId.HistoryApp

        Evergreen.V49.Main.ModelViewerApp ->
            Evergreen.V50.UiId.ModelViewerApp

        Evergreen.V49.Main.MidiViewerApp ->
            Evergreen.V50.UiId.MidiViewerApp

        Evergreen.V49.Main.DebugApp ->
            Evergreen.V50.UiId.DebugApp

        Evergreen.V49.Main.NetworkApp ->
            Evergreen.V50.UiId.NetworkApp

        Evergreen.V49.Main.WeatherApp ->
            Evergreen.V50.UiId.WeatherApp


migrate_Main_Model : Evergreen.V49.Main.Model -> Evergreen.V50.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrateApp w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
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
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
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


migrate_Main_PowerAction : Evergreen.V49.Main.PowerAction -> Evergreen.V50.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V49.Main.PowerOff ->
            Evergreen.V50.Main.PowerOff

        Evergreen.V49.Main.Restart ->
            Evergreen.V50.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V49.Main.ScreenshotPreview -> Evergreen.V50.Main.ScreenshotPreview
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


migrate_UiId_UiId : Evergreen.V49.UiId.UiId -> Evergreen.V50.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V49.UiId.About w3_x0 ->
            Evergreen.V50.UiId.About w3_x0

        Evergreen.V49.UiId.DebugInfo w3_x0 ->
            Evergreen.V50.UiId.DebugInfo w3_x0

        Evergreen.V49.UiId.Editor w3_x0 ->
            Evergreen.V50.UiId.Editor w3_x0

        Evergreen.V49.UiId.Weather w3_x0 ->
            Evergreen.V50.UiId.Weather w3_x0

        Evergreen.V49.UiId.NewsButton ->
            Evergreen.V50.UiId.NewsButton

        Evergreen.V49.UiId.CalculatorButton ->
            Evergreen.V50.UiId.CalculatorButton

        Evergreen.V49.UiId.TicTacToeButton ->
            Evergreen.V50.UiId.TicTacToeButton

        Evergreen.V49.UiId.PowerOffButton ->
            Evergreen.V50.UiId.PowerOffButton

        Evergreen.V49.UiId.RestartButton ->
            Evergreen.V50.UiId.RestartButton

        Evergreen.V49.UiId.ConfirmPowerButton ->
            Evergreen.V50.UiId.ConfirmPowerButton

        Evergreen.V49.UiId.CancelPowerButton ->
            Evergreen.V50.UiId.CancelPowerButton

        Evergreen.V49.UiId.RetryJobButton w3_x0 ->
            Evergreen.V50.UiId.RetryJobButton w3_x0

        Evergreen.V49.UiId.StopJobButton w3_x0 ->
            Evergreen.V50.UiId.StopJobButton w3_x0

        Evergreen.V49.UiId.BrightnessDownButton ->
            Evergreen.V50.UiId.BrightnessDownButton

        Evergreen.V49.UiId.BrightnessUpButton ->
            Evergreen.V50.UiId.BrightnessUpButton

        Evergreen.V49.UiId.VolumeDownButton ->
            Evergreen.V50.UiId.VolumeDownButton

        Evergreen.V49.UiId.VolumeUpButton ->
            Evergreen.V50.UiId.VolumeUpButton

        Evergreen.V49.UiId.MuteButton ->
            Evergreen.V50.UiId.MuteButton

        Evergreen.V49.UiId.TestSoundButton ->
            Evergreen.V50.UiId.TestSoundButton

        Evergreen.V49.UiId.Network w3_x0 ->
            Evergreen.V50.UiId.Network w3_x0

        Evergreen.V49.UiId.Calculator w3_x0 ->
            Evergreen.V50.UiId.Calculator w3_x0

        Evergreen.V49.UiId.TicTacToe w3_x0 ->
            Evergreen.V50.UiId.TicTacToe w3_x0

        Evergreen.V49.UiId.Paint w3_x0 ->
            Evergreen.V50.UiId.Paint w3_x0

        Evergreen.V49.UiId.Code w3_x0 ->
            Evergreen.V50.UiId.Code w3_x0

        Evergreen.V49.UiId.News w3_x0 ->
            Evergreen.V50.UiId.News w3_x0

        Evergreen.V49.UiId.HackerNews w3_x0 ->
            Evergreen.V50.UiId.HackerNews w3_x0

        Evergreen.V49.UiId.AsciiCollab w3_x0 ->
            Evergreen.V50.UiId.AsciiCollab w3_x0

        Evergreen.V49.UiId.Email w3_x0 ->
            Evergreen.V50.UiId.Email w3_x0

        Evergreen.V49.UiId.WebViewer w3_x0 ->
            Evergreen.V50.UiId.WebViewer w3_x0

        Evergreen.V49.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V50.UiId.ScreenshotViewer w3_x0

        Evergreen.V49.UiId.Install w3_x0 ->
            Evergreen.V50.UiId.Install w3_x0

        Evergreen.V49.UiId.History w3_x0 ->
            Evergreen.V50.UiId.History w3_x0

        Evergreen.V49.UiId.ModelViewer w3_x0 ->
            Evergreen.V50.UiId.ModelViewer w3_x0

        Evergreen.V49.UiId.MidiViewer w3_x0 ->
            Evergreen.V50.UiId.MidiViewer w3_x0

        Evergreen.V49.UiId.VectorEditor w3_x0 ->
            Evergreen.V50.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V49.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V50.UiId.UiSourceMapLine w3_x0

        Evergreen.V49.UiId.Lazy w3_x0 ->
            Evergreen.V50.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V49.UiId.AppListOverlay ->
            Evergreen.V50.UiId.AppListOverlay


migrate_VectorEditor_Model : Evergreen.V49.VectorEditor.Model -> Evergreen.V50.VectorEditor.Model
migrate_VectorEditor_Model old =
    { isOpen = old.isOpen
    , camera = old.camera
    , zoom = old.zoom
    , state = migrate_VectorEditor_EditorState old.state
    , undoable = List.map migrate_VectorEditor_EditorState old.undoable
    , redoable = List.map migrate_VectorEditor_EditorState old.redoable
    , mouse = old.mouse
    , mouseDownAt = old.mouseDownAt
    , panning = old.panning
    , placing =
        Maybe.map
            (\w3_r2 -> { index = migrate_VectorEditor_NodeId w3_r2.index, position = w3_r2.position })
            old.placing
    , ctrl = old.ctrl
    , iconSize = 16
    }


migrate_UiId_LazyKey : Evergreen.V49.UiId.LazyKey -> Evergreen.V50.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V49.UiId.Restored ->
            Evergreen.V50.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V49.VectorEditor.Types.UiId -> Evergreen.V50.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V49.VectorEditor.Types.OpenButton ->
            Evergreen.V50.VectorEditor.Types.OpenButton

        Evergreen.V49.VectorEditor.Types.CloseButton ->
            Evergreen.V50.VectorEditor.Types.CloseButton

        Evergreen.V49.VectorEditor.Types.Canvas ->
            Evergreen.V50.VectorEditor.Types.Canvas

        Evergreen.V49.VectorEditor.Types.UndoButton ->
            Evergreen.V50.VectorEditor.Types.UndoButton

        Evergreen.V49.VectorEditor.Types.RedoButton ->
            Evergreen.V50.VectorEditor.Types.RedoButton

        Evergreen.V49.VectorEditor.Types.AddLayerButton ->
            Evergreen.V50.VectorEditor.Types.AddLayerButton

        Evergreen.V49.VectorEditor.Types.DuplicateButton ->
            Evergreen.V50.VectorEditor.Types.DuplicateButton

        Evergreen.V49.VectorEditor.Types.MirrorButton ->
            Evergreen.V50.VectorEditor.Types.MirrorButton

        Evergreen.V49.VectorEditor.Types.LayersViewport ->
            Evergreen.V50.VectorEditor.Types.LayersViewport

        Evergreen.V49.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V50.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V49.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V50.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V49.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V50.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V49.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V50.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V49.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V50.VectorEditor.Types.ColorButton w3_x0


migrate_VectorEditor_EditorState : Evergreen.V49.VectorEditor.EditorState -> Evergreen.V50.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V49.VectorEditor.NodeId -> Evergreen.V50.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_VectorEditor_Layer : Evergreen.V49.VectorEditor.Layer -> Evergreen.V50.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = old.color
    }


migrate_VectorEditor_Node : Evergreen.V49.VectorEditor.Node -> Evergreen.V50.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }
