module Evergreen.Migrate.V53 exposing (migrate_Ui_Screenshot, model)

{-| How a Model saved by version 52 becomes one of version 53 (changed: Code.Types.GitStep, Code.Types.GitWork, Paint.Saved, Paint.Types.UiId, VectorEditor.Model, VectorEditor.Types.UiId; new: Drawing.Saved; gone: Paint.Picture).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 53 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V51.AsciiCollab, Evergreen.V51.AsciiCollab.LocalGrid, Evergreen.V51.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V51.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V45.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V51.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V51.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V51.Email, Evergreen.V29.Email.Imap, Evergreen.V51.Email.Types, Evergreen.V51.HackerNews, Evergreen.V51.HackerNews.Types, Evergreen.V51.History.Types, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V51.Install, Evergreen.V51.Install.Types, Evergreen.V51.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V51.MidiViewer.Types, Evergreen.V51.ModelViewer, Evergreen.V51.ModelViewer.Types, Evergreen.V51.Network, Evergreen.V29.Network.Ipv4, Evergreen.V51.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V52.NonemptyArray, Evergreen.V51.ScreenshotViewer, Evergreen.V51.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V45.TextInput, Evergreen.V45.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V29.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V29.Weather, Evergreen.V51.Weather.Types, Evergreen.V51.WebViewer, Evergreen.V46.WebViewer.Picture, Evergreen.V51.WebViewer.Types, Evergreen.V46.Workers.
A function of version 53 can still be called as `Evergreen.V53.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V51.Code
import Evergreen.V51.Code.Types
import Evergreen.V51.Paint
import Evergreen.V51.Paint.Types
import Evergreen.V51.UiId
import Evergreen.V51.VectorEditor
import Evergreen.V51.VectorEditor.Types
import Evergreen.V52.Main
import Evergreen.V52.NonemptyArray
import Evergreen.V52.Ui
import Evergreen.V53.Code
import Evergreen.V53.Code.Types
import Evergreen.V53.Main
import Evergreen.V53.Paint
import Evergreen.V53.Paint.Types
import Evergreen.V53.Ui
import Evergreen.V53.UiId
import Evergreen.V53.VectorEditor
import Evergreen.V53.VectorEditor.Types
import Interned
import LargeData
import Quantity
import SeqDict


model : Evergreen.V52.Main.Model -> Evergreen.V53.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V52.Main.Model -> Evergreen.V53.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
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
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources })
            old.uiSourceMap
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = List.map LargeData.migrate old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    }


migrate_Code_Model : Evergreen.V51.Code.Model -> Evergreen.V53.Code.Model
migrate_Code_Model old =
    { local = old.local
    , module_ = old.module_
    , saved = old.saved
    , build = Maybe.map migrate_Code_Types_BuildStatus old.build
    , showErrors = old.showErrors
    , committing = old.committing
    , git = migrate_Code_Types_Git old.git
    , finding = old.finding
    , back = List.map migrate_Code_Types_Place old.back
    , forward = List.map migrate_Code_Types_Place old.forward
    , lastPlace = Maybe.map migrate_Code_Types_Place old.lastPlace
    , moduleSearch = old.moduleSearch
    , lastShift = old.lastShift
    , lastKey = old.lastKey
    , usages = Maybe.map migrate_Code_Types_UsageList old.usages
    , actions = Maybe.map migrate_Code_Types_Actions old.actions
    , checkedOut = old.checkedOut
    , removed = old.removed
    }


migrate_Main_PowerAction : Evergreen.V52.Main.PowerAction -> Evergreen.V53.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V52.Main.PowerOff ->
            Evergreen.V53.Main.PowerOff

        Evergreen.V52.Main.Restart ->
            Evergreen.V53.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V52.Main.ScreenshotPreview -> Evergreen.V53.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { display = old.display
    , recording = migrate_Ui_ScreenRecording old.recording
    }


migrate_Paint_Model : Evergreen.V51.Paint.Model -> Evergreen.V53.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = migrate_Paint_Types_Space old.space
    , channels = old.channels
    , slider = old.slider
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = migrate_Paint_Types_Tool old.tool
    , undoable = List.map migrate_Paint_Canvas old.undoable
    , redoable = List.map migrate_Paint_Canvas old.redoable
    , saved = []
    , picking = old.picking
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_Ui_LazyCache : Evergreen.V52.Ui.LazyCache old_id -> Evergreen.V53.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V53.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V52.Ui.Model old_id -> Evergreen.V53.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                (SeqDict.toList old.uiState)
            )
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Screenshot : Evergreen.V52.Ui.Screenshot -> Evergreen.V53.Ui.Screenshot
migrate_Ui_Screenshot old =
    { nodes = Interned.empty

    {- was Interned.Interner Evergreen.V52.Ui.ElementCompact, is Interned.Interner Ui.ElementCompact -}
    , frame = migrate_Ui_Frame old.frame
    }


migrate_Ui_Source : Evergreen.V52.Ui.Source -> Evergreen.V53.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V51.UiId.App -> Evergreen.V53.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V51.UiId.AboutApp ->
            Evergreen.V53.UiId.AboutApp

        Evergreen.V51.UiId.NewsApp ->
            Evergreen.V53.UiId.NewsApp

        Evergreen.V51.UiId.HackerNewsApp ->
            Evergreen.V53.UiId.HackerNewsApp

        Evergreen.V51.UiId.EmailApp ->
            Evergreen.V53.UiId.EmailApp

        Evergreen.V51.UiId.WebViewerApp ->
            Evergreen.V53.UiId.WebViewerApp

        Evergreen.V51.UiId.AsciiCollabApp ->
            Evergreen.V53.UiId.AsciiCollabApp

        Evergreen.V51.UiId.CalculatorApp ->
            Evergreen.V53.UiId.CalculatorApp

        Evergreen.V51.UiId.TicTacToeApp ->
            Evergreen.V53.UiId.TicTacToeApp

        Evergreen.V51.UiId.PaintApp ->
            Evergreen.V53.UiId.PaintApp

        Evergreen.V51.UiId.VectorEditorApp ->
            Evergreen.V53.UiId.VectorEditorApp

        Evergreen.V51.UiId.EditorApp ->
            Evergreen.V53.UiId.EditorApp

        Evergreen.V51.UiId.CodeApp ->
            Evergreen.V53.UiId.CodeApp

        Evergreen.V51.UiId.ScreenshotViewerApp ->
            Evergreen.V53.UiId.ScreenshotViewerApp

        Evergreen.V51.UiId.InstallApp ->
            Evergreen.V53.UiId.InstallApp

        Evergreen.V51.UiId.HistoryApp ->
            Evergreen.V53.UiId.HistoryApp

        Evergreen.V51.UiId.ModelViewerApp ->
            Evergreen.V53.UiId.ModelViewerApp

        Evergreen.V51.UiId.MidiViewerApp ->
            Evergreen.V53.UiId.MidiViewerApp

        Evergreen.V51.UiId.DebugApp ->
            Evergreen.V53.UiId.DebugApp

        Evergreen.V51.UiId.NetworkApp ->
            Evergreen.V53.UiId.NetworkApp

        Evergreen.V51.UiId.WeatherApp ->
            Evergreen.V53.UiId.WeatherApp


migrate_UiId_UiId : Evergreen.V51.UiId.UiId -> Evergreen.V53.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V51.UiId.DebugInfo w3_x0 ->
            Evergreen.V53.UiId.DebugInfo w3_x0

        Evergreen.V51.UiId.Editor w3_x0 ->
            Evergreen.V53.UiId.Editor w3_x0

        Evergreen.V51.UiId.Weather w3_x0 ->
            Evergreen.V53.UiId.Weather w3_x0

        Evergreen.V51.UiId.PowerOffButton ->
            Evergreen.V53.UiId.PowerOffButton

        Evergreen.V51.UiId.RestartButton ->
            Evergreen.V53.UiId.RestartButton

        Evergreen.V51.UiId.ConfirmPowerButton ->
            Evergreen.V53.UiId.ConfirmPowerButton

        Evergreen.V51.UiId.CancelPowerButton ->
            Evergreen.V53.UiId.CancelPowerButton

        Evergreen.V51.UiId.RetryJobButton w3_x0 ->
            Evergreen.V53.UiId.RetryJobButton w3_x0

        Evergreen.V51.UiId.StopJobButton w3_x0 ->
            Evergreen.V53.UiId.StopJobButton w3_x0

        Evergreen.V51.UiId.BrightnessDownButton ->
            Evergreen.V53.UiId.BrightnessDownButton

        Evergreen.V51.UiId.BrightnessUpButton ->
            Evergreen.V53.UiId.BrightnessUpButton

        Evergreen.V51.UiId.VolumeDownButton ->
            Evergreen.V53.UiId.VolumeDownButton

        Evergreen.V51.UiId.VolumeUpButton ->
            Evergreen.V53.UiId.VolumeUpButton

        Evergreen.V51.UiId.MuteButton ->
            Evergreen.V53.UiId.MuteButton

        Evergreen.V51.UiId.TestSoundButton ->
            Evergreen.V53.UiId.TestSoundButton

        Evergreen.V51.UiId.Network w3_x0 ->
            Evergreen.V53.UiId.Network w3_x0

        Evergreen.V51.UiId.Calculator w3_x0 ->
            Evergreen.V53.UiId.Calculator w3_x0

        Evergreen.V51.UiId.TicTacToe w3_x0 ->
            Evergreen.V53.UiId.TicTacToe w3_x0

        Evergreen.V51.UiId.Paint w3_x0 ->
            Evergreen.V53.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V51.UiId.Code w3_x0 ->
            Evergreen.V53.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V51.UiId.News w3_x0 ->
            Evergreen.V53.UiId.News w3_x0

        Evergreen.V51.UiId.HackerNews w3_x0 ->
            Evergreen.V53.UiId.HackerNews w3_x0

        Evergreen.V51.UiId.AsciiCollab w3_x0 ->
            Evergreen.V53.UiId.AsciiCollab w3_x0

        Evergreen.V51.UiId.Email w3_x0 ->
            Evergreen.V53.UiId.Email w3_x0

        Evergreen.V51.UiId.WebViewer w3_x0 ->
            Evergreen.V53.UiId.WebViewer w3_x0

        Evergreen.V51.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V53.UiId.ScreenshotViewer w3_x0

        Evergreen.V51.UiId.Install w3_x0 ->
            Evergreen.V53.UiId.Install w3_x0

        Evergreen.V51.UiId.History w3_x0 ->
            Evergreen.V53.UiId.History w3_x0

        Evergreen.V51.UiId.ModelViewer w3_x0 ->
            Evergreen.V53.UiId.ModelViewer w3_x0

        Evergreen.V51.UiId.MidiViewer w3_x0 ->
            Evergreen.V53.UiId.MidiViewer w3_x0

        Evergreen.V51.UiId.VectorEditor w3_x0 ->
            Evergreen.V53.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V51.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V53.UiId.UiSourceMapLine w3_x0

        Evergreen.V51.UiId.Lazy w3_x0 ->
            Evergreen.V53.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V51.UiId.AppListOverlay ->
            Evergreen.V53.UiId.AppListOverlay

        Evergreen.V51.UiId.AppListStart w3_x0 ->
            Evergreen.V53.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V51.UiId.DummyId ->
            Evergreen.V53.UiId.DummyId

        Evergreen.V51.UiId.CloseApp w3_x0 ->
            Evergreen.V53.UiId.CloseApp (migrate_UiId_App w3_x0)


migrate_VectorEditor_Model : Evergreen.V51.VectorEditor.Model -> Evergreen.V53.VectorEditor.Model
migrate_VectorEditor_Model old =
    { camera = old.camera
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
    , iconSize = old.iconSize
    , saved = []

    {- saved is new in version 53 -}
    }


migrate_Code_Types_Actions : Evergreen.V51.Code.Types.Actions -> Evergreen.V53.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V51.Code.Types.BuildStatus -> Evergreen.V53.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V51.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V53.Code.Types.BuildRunning w3_x0

        Evergreen.V51.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V53.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V51.Code.Types.Built w3_x0 ->
            Evergreen.V53.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V51.Code.Types.Git -> Evergreen.V53.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V51.Code.Types.Place -> Evergreen.V53.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V51.Code.Types.UsageList -> Evergreen.V53.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Ui_ScreenRecording : Evergreen.V52.Ui.ScreenRecording -> Evergreen.V53.Ui.ScreenRecording
migrate_Ui_ScreenRecording old =
    { nodes = Interned.empty

    {- was Interned.Interner Evergreen.V52.Ui.ElementCompact, is Interned.Interner Ui.ElementCompact -}
    , frames = migrate_NonemptyArray_NonemptyArray migrate_Ui_Frame old.frames
    }


migrate_Paint_Canvas : Evergreen.V51.Paint.Canvas -> Evergreen.V53.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Stroke : Evergreen.V51.Paint.Stroke -> Evergreen.V53.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V51.Paint.Types.Space -> Evergreen.V53.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V51.Paint.Types.Rgb ->
            Evergreen.V53.Paint.Types.Rgb

        Evergreen.V51.Paint.Types.Hsl ->
            Evergreen.V53.Paint.Types.Hsl

        Evergreen.V51.Paint.Types.Hsv ->
            Evergreen.V53.Paint.Types.Hsv

        Evergreen.V51.Paint.Types.Lab ->
            Evergreen.V53.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V51.Paint.Types.Tool -> Evergreen.V53.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V51.Paint.Types.Pen ->
            Evergreen.V53.Paint.Types.Pen

        Evergreen.V51.Paint.Types.Fill ->
            Evergreen.V53.Paint.Types.Fill


migrate_Ui_ElementState : Evergreen.V52.Ui.ElementState -> Evergreen.V53.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V52.Ui.TextInputState w3_x0 ->
            Evergreen.V53.Ui.TextInputState w3_x0

        Evergreen.V52.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V53.Ui.TextInputMultilineState w3_x0

        Evergreen.V52.Ui.CodeEditorState w3_x0 ->
            Evergreen.V53.Ui.CodeEditorState w3_x0

        Evergreen.V52.Ui.ViewportState w3_x0 ->
            Evergreen.V53.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V52.Ui.ButtonState w3_x0 ->
            Evergreen.V53.Ui.ButtonState w3_x0


migrate_Ui_Frame : Evergreen.V52.Ui.Frame -> Evergreen.V53.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_Code_Types_UiId : Evergreen.V51.Code.Types.UiId -> Evergreen.V53.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V51.Code.Types.Window ->
            Evergreen.V53.Code.Types.Window

        Evergreen.V51.Code.Types.Input ->
            Evergreen.V53.Code.Types.Input

        Evergreen.V51.Code.Types.ModulesViewport ->
            Evergreen.V53.Code.Types.ModulesViewport

        Evergreen.V51.Code.Types.ModuleSearchInput ->
            Evergreen.V53.Code.Types.ModuleSearchInput

        Evergreen.V51.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V53.Code.Types.ModuleButton w3_x0

        Evergreen.V51.Code.Types.SaveButton ->
            Evergreen.V53.Code.Types.SaveButton

        Evergreen.V51.Code.Types.RevertButton ->
            Evergreen.V53.Code.Types.RevertButton

        Evergreen.V51.Code.Types.BuildButton ->
            Evergreen.V53.Code.Types.BuildButton

        Evergreen.V51.Code.Types.DeployedButton ->
            Evergreen.V53.Code.Types.DeployedButton

        Evergreen.V51.Code.Types.ErrorsCloseButton ->
            Evergreen.V53.Code.Types.ErrorsCloseButton

        Evergreen.V51.Code.Types.ErrorsViewport ->
            Evergreen.V53.Code.Types.ErrorsViewport

        Evergreen.V51.Code.Types.CommitButton ->
            Evergreen.V53.Code.Types.CommitButton

        Evergreen.V51.Code.Types.CommitCloseButton ->
            Evergreen.V53.Code.Types.CommitCloseButton

        Evergreen.V51.Code.Types.CommitViewport ->
            Evergreen.V53.Code.Types.CommitViewport

        Evergreen.V51.Code.Types.TokenInput ->
            Evergreen.V53.Code.Types.TokenInput

        Evergreen.V51.Code.Types.MessageInput ->
            Evergreen.V53.Code.Types.MessageInput

        Evergreen.V51.Code.Types.PushButton ->
            Evergreen.V53.Code.Types.PushButton

        Evergreen.V51.Code.Types.FindInput ->
            Evergreen.V53.Code.Types.FindInput

        Evergreen.V51.Code.Types.ReplaceInput ->
            Evergreen.V53.Code.Types.ReplaceInput

        Evergreen.V51.Code.Types.FindPreviousButton ->
            Evergreen.V53.Code.Types.FindPreviousButton

        Evergreen.V51.Code.Types.FindNextButton ->
            Evergreen.V53.Code.Types.FindNextButton

        Evergreen.V51.Code.Types.ReplaceButton ->
            Evergreen.V53.Code.Types.ReplaceButton

        Evergreen.V51.Code.Types.ReplaceAllButton ->
            Evergreen.V53.Code.Types.ReplaceAllButton

        Evergreen.V51.Code.Types.FindCloseButton ->
            Evergreen.V53.Code.Types.FindCloseButton

        Evergreen.V51.Code.Types.UsagesViewport ->
            Evergreen.V53.Code.Types.UsagesViewport

        Evergreen.V51.Code.Types.UsageButton w3_x0 ->
            Evergreen.V53.Code.Types.UsageButton w3_x0

        Evergreen.V51.Code.Types.UsagesCloseButton ->
            Evergreen.V53.Code.Types.UsagesCloseButton

        Evergreen.V51.Code.Types.ProblemsViewport ->
            Evergreen.V53.Code.Types.ProblemsViewport

        Evergreen.V51.Code.Types.ActionButton w3_x0 ->
            Evergreen.V53.Code.Types.ActionButton w3_x0

        Evergreen.V51.Code.Types.MoveTargetInput ->
            Evergreen.V53.Code.Types.MoveTargetInput

        Evergreen.V51.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V53.Code.Types.MoveTargetButton w3_x0

        Evergreen.V51.Code.Types.RenameInput ->
            Evergreen.V53.Code.Types.RenameInput


migrate_Paint_Types_UiId : Evergreen.V51.Paint.Types.UiId -> Evergreen.V53.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V51.Paint.Types.ClearButton ->
            Evergreen.V53.Paint.Types.ClearButton

        Evergreen.V51.Paint.Types.UndoButton ->
            Evergreen.V53.Paint.Types.UndoButton

        Evergreen.V51.Paint.Types.RedoButton ->
            Evergreen.V53.Paint.Types.RedoButton

        Evergreen.V51.Paint.Types.Canvas ->
            Evergreen.V53.Paint.Types.Canvas

        Evergreen.V51.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V53.Paint.Types.ColorButton w3_x0

        Evergreen.V51.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V53.Paint.Types.BrushButton w3_x0

        Evergreen.V51.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V53.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V51.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V53.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V51.Paint.Types.SaveButton ->
            Evergreen.V53.Paint.Types.SaveButton

        Evergreen.V51.Paint.Types.LoadButton ->
            Evergreen.V53.Paint.Types.LoadButton

        Evergreen.V51.Paint.Types.PicturesViewport ->
            Evergreen.V53.Paint.Types.PicturesViewport

        Evergreen.V51.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V53.Paint.Types.SavedButton w3_x0

        Evergreen.V51.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V53.Paint.Types.DeleteButton w3_x0

        Evergreen.V51.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V53.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V51.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V53.Paint.Types.ColorSlider w3_x0

        Evergreen.V51.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V53.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V51.Paint.Types.PickButton ->
            Evergreen.V53.Paint.Types.PickButton


migrate_UiId_LazyKey : Evergreen.V51.UiId.LazyKey -> Evergreen.V53.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V51.UiId.Restored ->
            Evergreen.V53.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V51.VectorEditor.Types.UiId -> Evergreen.V53.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V51.VectorEditor.Types.Canvas ->
            Evergreen.V53.VectorEditor.Types.Canvas

        Evergreen.V51.VectorEditor.Types.UndoButton ->
            Evergreen.V53.VectorEditor.Types.UndoButton

        Evergreen.V51.VectorEditor.Types.RedoButton ->
            Evergreen.V53.VectorEditor.Types.RedoButton

        Evergreen.V51.VectorEditor.Types.AddLayerButton ->
            Evergreen.V53.VectorEditor.Types.AddLayerButton

        Evergreen.V51.VectorEditor.Types.DuplicateButton ->
            Evergreen.V53.VectorEditor.Types.DuplicateButton

        Evergreen.V51.VectorEditor.Types.MirrorButton ->
            Evergreen.V53.VectorEditor.Types.MirrorButton

        Evergreen.V51.VectorEditor.Types.LayersViewport ->
            Evergreen.V53.VectorEditor.Types.LayersViewport

        Evergreen.V51.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V53.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V51.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V53.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V51.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V53.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V51.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V53.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V51.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V53.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V51.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V53.VectorEditor.Types.ColorButton w3_x0


migrate_VectorEditor_EditorState : Evergreen.V51.VectorEditor.EditorState -> Evergreen.V53.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V51.VectorEditor.NodeId -> Evergreen.V53.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_Code_Types_ActionsStep : Evergreen.V51.Code.Types.ActionsStep -> Evergreen.V53.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V51.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V53.Code.Types.ChoosingAction w3_x0

        Evergreen.V51.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V53.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V51.Code.Types.Renaming ->
            Evergreen.V53.Code.Types.Renaming

        Evergreen.V51.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V53.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V51.Code.Types.GitStatus -> Evergreen.V53.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V51.Code.Types.GitIdle ->
            Evergreen.V53.Code.Types.GitIdle

        Evergreen.V51.Code.Types.GitWorking w3_x0 ->
            Evergreen.V53.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V51.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V53.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V51.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V53.Code.Types.GitFailed w3_x0 w3_x1


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ViewportModel : Evergreen.V52.Ui.ViewportModel -> Evergreen.V53.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Ui_NodeId : Evergreen.V52.Ui.NodeId -> Evergreen.V53.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_VectorEditor_Layer : Evergreen.V51.VectorEditor.Layer -> Evergreen.V53.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = old.color
    }


migrate_Code_Types_GitWork : Evergreen.V51.Code.Types.GitWork -> Evergreen.V53.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    , files = []

    {- files is new in version 53 -}
    , blobs = []

    {- blobs is new in version 53 -}
    }


migrate_VectorEditor_Node : Evergreen.V51.VectorEditor.Node -> Evergreen.V53.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_Code_Types_GitStep : Evergreen.V51.Code.Types.GitStep -> Evergreen.V53.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V51.Code.Types.GettingBase ->
            Evergreen.V53.Code.Types.GettingBase

        Evergreen.V51.Code.Types.MakingTree ->
            Evergreen.V53.Code.Types.MakingTree

        Evergreen.V51.Code.Types.MakingCommit ->
            Evergreen.V53.Code.Types.MakingCommit

        Evergreen.V51.Code.Types.Pushing w3_x0 ->
            Evergreen.V53.Code.Types.Pushing w3_x0

        Evergreen.V51.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V53.Code.Types.MakingBranch w3_x0 w3_x1
