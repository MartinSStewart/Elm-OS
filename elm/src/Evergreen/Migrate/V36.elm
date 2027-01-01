module Evergreen.Migrate.V36 exposing (model)

{-| How a Model saved by version 35 becomes one of version 36 (changed: BootInfo.Battery; new: BootInfo.BatteryStatus).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 36 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V34.Code, Evergreen.V34.Code.Annotate, Evergreen.V29.Code.Index, Evergreen.V34.Code.Types, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V35.Paint, Evergreen.V29.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V34.TypeCheck, Evergreen.V32.Ui, Evergreen.V34.UiId, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 36 can still be called as `Evergreen.V36.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V29.BootInfo
import Evergreen.V35.Main
import Evergreen.V36.BootInfo
import Evergreen.V36.Main
import SeqDict


model : Evergreen.V35.Main.Model -> Evergreen.V36.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V35.Main.Model -> Evergreen.V36.Main.Model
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
    , lazyCache = old.lazyCache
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
    , bootInfo = migrate_BootInfo_Model old.bootInfo
    , brightness = old.brightness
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
    , uiState = old.uiState
    , showUiBorders = old.showUiBorders
    , inspected = old.inspected
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    }


migrate_BootInfo_Model : Evergreen.V29.BootInfo.Model -> Evergreen.V36.BootInfo.Model
migrate_BootInfo_Model old =
    { image = migrate_BootInfo_Image old.image
    , seconds = old.seconds
    , gptDisks = old.gptDisks
    , battery = Maybe.map migrate_BootInfo_Battery old.battery
    , cpufreqPolicies = old.cpufreqPolicies
    , clock = Maybe.map migrate_BootInfo_Clock old.clock
    , boot = Maybe.map migrate_BootInfo_BootTimes old.boot
    , firmwareMs = old.firmwareMs
    }


migrate_Main_App : Evergreen.V35.Main.App -> Evergreen.V36.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V35.Main.AboutApp ->
            Evergreen.V36.Main.AboutApp

        Evergreen.V35.Main.NewsApp ->
            Evergreen.V36.Main.NewsApp

        Evergreen.V35.Main.HackerNewsApp ->
            Evergreen.V36.Main.HackerNewsApp

        Evergreen.V35.Main.EmailApp ->
            Evergreen.V36.Main.EmailApp

        Evergreen.V35.Main.WebViewerApp ->
            Evergreen.V36.Main.WebViewerApp

        Evergreen.V35.Main.AsciiCollabApp ->
            Evergreen.V36.Main.AsciiCollabApp

        Evergreen.V35.Main.CalculatorApp ->
            Evergreen.V36.Main.CalculatorApp

        Evergreen.V35.Main.TicTacToeApp ->
            Evergreen.V36.Main.TicTacToeApp

        Evergreen.V35.Main.PaintApp ->
            Evergreen.V36.Main.PaintApp

        Evergreen.V35.Main.EditorApp ->
            Evergreen.V36.Main.EditorApp

        Evergreen.V35.Main.CodeApp ->
            Evergreen.V36.Main.CodeApp

        Evergreen.V35.Main.ScreenshotViewerApp ->
            Evergreen.V36.Main.ScreenshotViewerApp

        Evergreen.V35.Main.InstallApp ->
            Evergreen.V36.Main.InstallApp

        Evergreen.V35.Main.HistoryApp ->
            Evergreen.V36.Main.HistoryApp

        Evergreen.V35.Main.ModelViewerApp ->
            Evergreen.V36.Main.ModelViewerApp

        Evergreen.V35.Main.DebugApp ->
            Evergreen.V36.Main.DebugApp

        Evergreen.V35.Main.NetworkApp ->
            Evergreen.V36.Main.NetworkApp

        Evergreen.V35.Main.WeatherApp ->
            Evergreen.V36.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V35.Main.PowerAction -> Evergreen.V36.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V35.Main.PowerOff ->
            Evergreen.V36.Main.PowerOff

        Evergreen.V35.Main.Restart ->
            Evergreen.V36.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V35.Main.ScreenshotPreview -> Evergreen.V36.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_BootInfo_Battery : Evergreen.V29.BootInfo.Battery -> Evergreen.V36.BootInfo.Battery
migrate_BootInfo_Battery old =
    { batteries = old.batteries
    , percent = old.percent
    , status = Evergreen.V36.BootInfo.BatteryStatusUnknown
    }


migrate_BootInfo_BootTimes : Evergreen.V29.BootInfo.BootTimes -> Evergreen.V36.BootInfo.BootTimes
migrate_BootInfo_BootTimes old =
    { initMs = old.initMs
    , elmMs = old.elmMs
    , frameMs = old.frameMs
    }


migrate_BootInfo_Clock : Evergreen.V29.BootInfo.Clock -> Evergreen.V36.BootInfo.Clock
migrate_BootInfo_Clock old =
    { minMhz = old.minMhz
    , maxMhz = old.maxMhz
    , limitMhz = old.limitMhz
    , governor = old.governor
    , hint = old.hint
    }


migrate_BootInfo_Image : Evergreen.V29.BootInfo.Image -> Evergreen.V36.BootInfo.Image
migrate_BootInfo_Image old =
    case old of
        Evergreen.V29.BootInfo.Hashing w3_x0 ->
            Evergreen.V36.BootInfo.Hashing w3_x0

        Evergreen.V29.BootInfo.LookingForStick ->
            Evergreen.V36.BootInfo.LookingForStick

        Evergreen.V29.BootInfo.Hashed w3_x0 w3_x1 ->
            Evergreen.V36.BootInfo.Hashed w3_x0 w3_x1

        Evergreen.V29.BootInfo.NoImage ->
            Evergreen.V36.BootInfo.NoImage
