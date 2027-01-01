module Evergreen.Migrate.V47 exposing (model)

{-| How a Model saved by version 46 becomes one of version 47 (changed: DebugInfo.Types.SystemStats, Main.Model; new: DebugInfo.Types.FrameTiming).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 47 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V41.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V41.Code.Types, Evergreen.V45.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V43.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V43.MidiViewer.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V45.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V45.TextInput, Evergreen.V45.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V46.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V46.WebViewer, Evergreen.V46.WebViewer.Picture, Evergreen.V29.WebViewer.Types, Evergreen.V46.Workers.
A function of version 47 can still be called as `Evergreen.V47.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V38.DebugInfo.Types
import Evergreen.V46.Main
import Evergreen.V46.Ui
import Evergreen.V46.UiId
import Evergreen.V47.DebugInfo.Types
import Evergreen.V47.Main
import Evergreen.V47.UiId
import Quantity
import SeqDict


model : Evergreen.V46.Main.Model -> Evergreen.V47.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V46.Main.Model -> Evergreen.V47.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_Main_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , mouse = old.mouse
    , colorIndex = old.colorIndex
    , pressed = old.pressed
    , renderer = Maybe.map migrate_DebugInfo_Types_RendererInfo old.renderer
    , stats = Maybe.map migrate_DebugInfo_Types_SystemStats old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = []

    {- frameTimings is new in version 47 -}
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = old.typeCheck
    , typeCheckSaved = old.typeCheckSaved
    , shift = old.shift
    , ctrl = old.ctrl
    , alt = old.alt
    , capsLock = old.capsLock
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
    , sleeps = migrate_DebugInfo_Types_Sleeps old.sleeps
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
    }


migrate_DebugInfo_Types_RendererInfo :
    Evergreen.V38.DebugInfo.Types.RendererInfo
    -> Evergreen.V47.DebugInfo.Types.RendererInfo
migrate_DebugInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_DebugInfo_Types_Sleeps : Evergreen.V38.DebugInfo.Types.Sleeps -> Evergreen.V47.DebugInfo.Types.Sleeps
migrate_DebugInfo_Types_Sleeps old =
    { reports = List.map migrate_DebugInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_DebugInfo_Types_SystemStats :
    Evergreen.V38.DebugInfo.Types.SystemStats
    -> Evergreen.V47.DebugInfo.Types.SystemStats
migrate_DebugInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    }


migrate_Main_App : Evergreen.V46.Main.App -> Evergreen.V47.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V46.Main.AboutApp ->
            Evergreen.V47.Main.AboutApp

        Evergreen.V46.Main.NewsApp ->
            Evergreen.V47.Main.NewsApp

        Evergreen.V46.Main.HackerNewsApp ->
            Evergreen.V47.Main.HackerNewsApp

        Evergreen.V46.Main.EmailApp ->
            Evergreen.V47.Main.EmailApp

        Evergreen.V46.Main.WebViewerApp ->
            Evergreen.V47.Main.WebViewerApp

        Evergreen.V46.Main.AsciiCollabApp ->
            Evergreen.V47.Main.AsciiCollabApp

        Evergreen.V46.Main.CalculatorApp ->
            Evergreen.V47.Main.CalculatorApp

        Evergreen.V46.Main.TicTacToeApp ->
            Evergreen.V47.Main.TicTacToeApp

        Evergreen.V46.Main.PaintApp ->
            Evergreen.V47.Main.PaintApp

        Evergreen.V46.Main.EditorApp ->
            Evergreen.V47.Main.EditorApp

        Evergreen.V46.Main.CodeApp ->
            Evergreen.V47.Main.CodeApp

        Evergreen.V46.Main.ScreenshotViewerApp ->
            Evergreen.V47.Main.ScreenshotViewerApp

        Evergreen.V46.Main.InstallApp ->
            Evergreen.V47.Main.InstallApp

        Evergreen.V46.Main.HistoryApp ->
            Evergreen.V47.Main.HistoryApp

        Evergreen.V46.Main.ModelViewerApp ->
            Evergreen.V47.Main.ModelViewerApp

        Evergreen.V46.Main.MidiViewerApp ->
            Evergreen.V47.Main.MidiViewerApp

        Evergreen.V46.Main.DebugApp ->
            Evergreen.V47.Main.DebugApp

        Evergreen.V46.Main.NetworkApp ->
            Evergreen.V47.Main.NetworkApp

        Evergreen.V46.Main.WeatherApp ->
            Evergreen.V47.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V46.Main.PowerAction -> Evergreen.V47.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V46.Main.PowerOff ->
            Evergreen.V47.Main.PowerOff

        Evergreen.V46.Main.Restart ->
            Evergreen.V47.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V46.Main.ScreenshotPreview -> Evergreen.V47.Main.ScreenshotPreview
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


migrate_UiId_UiId : Evergreen.V46.UiId.UiId -> Evergreen.V47.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V46.UiId.About w3_x0 ->
            Evergreen.V47.UiId.About w3_x0

        Evergreen.V46.UiId.DebugInfo w3_x0 ->
            Evergreen.V47.UiId.DebugInfo (migrate_DebugInfo_Types_UiId w3_x0)

        Evergreen.V46.UiId.Editor w3_x0 ->
            Evergreen.V47.UiId.Editor w3_x0

        Evergreen.V46.UiId.Weather w3_x0 ->
            Evergreen.V47.UiId.Weather w3_x0

        Evergreen.V46.UiId.NewsButton ->
            Evergreen.V47.UiId.NewsButton

        Evergreen.V46.UiId.CalculatorButton ->
            Evergreen.V47.UiId.CalculatorButton

        Evergreen.V46.UiId.TicTacToeButton ->
            Evergreen.V47.UiId.TicTacToeButton

        Evergreen.V46.UiId.PowerOffButton ->
            Evergreen.V47.UiId.PowerOffButton

        Evergreen.V46.UiId.RestartButton ->
            Evergreen.V47.UiId.RestartButton

        Evergreen.V46.UiId.ConfirmPowerButton ->
            Evergreen.V47.UiId.ConfirmPowerButton

        Evergreen.V46.UiId.CancelPowerButton ->
            Evergreen.V47.UiId.CancelPowerButton

        Evergreen.V46.UiId.RetryJobButton w3_x0 ->
            Evergreen.V47.UiId.RetryJobButton w3_x0

        Evergreen.V46.UiId.StopJobButton w3_x0 ->
            Evergreen.V47.UiId.StopJobButton w3_x0

        Evergreen.V46.UiId.BrightnessDownButton ->
            Evergreen.V47.UiId.BrightnessDownButton

        Evergreen.V46.UiId.BrightnessUpButton ->
            Evergreen.V47.UiId.BrightnessUpButton

        Evergreen.V46.UiId.VolumeDownButton ->
            Evergreen.V47.UiId.VolumeDownButton

        Evergreen.V46.UiId.VolumeUpButton ->
            Evergreen.V47.UiId.VolumeUpButton

        Evergreen.V46.UiId.MuteButton ->
            Evergreen.V47.UiId.MuteButton

        Evergreen.V46.UiId.TestSoundButton ->
            Evergreen.V47.UiId.TestSoundButton

        Evergreen.V46.UiId.Network w3_x0 ->
            Evergreen.V47.UiId.Network w3_x0

        Evergreen.V46.UiId.Calculator w3_x0 ->
            Evergreen.V47.UiId.Calculator w3_x0

        Evergreen.V46.UiId.TicTacToe w3_x0 ->
            Evergreen.V47.UiId.TicTacToe w3_x0

        Evergreen.V46.UiId.Paint w3_x0 ->
            Evergreen.V47.UiId.Paint w3_x0

        Evergreen.V46.UiId.Code w3_x0 ->
            Evergreen.V47.UiId.Code w3_x0

        Evergreen.V46.UiId.News w3_x0 ->
            Evergreen.V47.UiId.News w3_x0

        Evergreen.V46.UiId.HackerNews w3_x0 ->
            Evergreen.V47.UiId.HackerNews w3_x0

        Evergreen.V46.UiId.AsciiCollab w3_x0 ->
            Evergreen.V47.UiId.AsciiCollab w3_x0

        Evergreen.V46.UiId.Email w3_x0 ->
            Evergreen.V47.UiId.Email w3_x0

        Evergreen.V46.UiId.WebViewer w3_x0 ->
            Evergreen.V47.UiId.WebViewer w3_x0

        Evergreen.V46.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V47.UiId.ScreenshotViewer w3_x0

        Evergreen.V46.UiId.Install w3_x0 ->
            Evergreen.V47.UiId.Install w3_x0

        Evergreen.V46.UiId.History w3_x0 ->
            Evergreen.V47.UiId.History w3_x0

        Evergreen.V46.UiId.ModelViewer w3_x0 ->
            Evergreen.V47.UiId.ModelViewer w3_x0

        Evergreen.V46.UiId.MidiViewer w3_x0 ->
            Evergreen.V47.UiId.MidiViewer w3_x0

        Evergreen.V46.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V47.UiId.UiSourceMapLine w3_x0

        Evergreen.V46.UiId.Lazy w3_x0 ->
            Evergreen.V47.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_DebugInfo_Types_SleepReport :
    Evergreen.V38.DebugInfo.Types.SleepReport
    -> Evergreen.V47.DebugInfo.Types.SleepReport
migrate_DebugInfo_Types_SleepReport old =
    { at = old.at
    , asleepS = old.asleepS
    , kind = old.kind
    , lowPowerS = old.lowPowerS
    , wokeBy = old.wokeBy
    , error = old.error
    }


migrate_DebugInfo_Types_UiId : Evergreen.V38.DebugInfo.Types.UiId -> Evergreen.V47.DebugInfo.Types.UiId
migrate_DebugInfo_Types_UiId old =
    case old of
        Evergreen.V38.DebugInfo.Types.OpenButton ->
            Evergreen.V47.DebugInfo.Types.OpenButton

        Evergreen.V38.DebugInfo.Types.CloseButton ->
            Evergreen.V47.DebugInfo.Types.CloseButton

        Evergreen.V38.DebugInfo.Types.RowsViewport ->
            Evergreen.V47.DebugInfo.Types.RowsViewport


migrate_UiId_LazyKey : Evergreen.V46.UiId.LazyKey -> Evergreen.V47.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V46.UiId.Restored ->
            Evergreen.V47.UiId.Restored
