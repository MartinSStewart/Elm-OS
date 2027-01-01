module Evergreen.Migrate.V39 exposing (model)

{-| How a Model saved by version 38 becomes one of version 39 (changed: Main.App, Main.Model, UiId.UiId; new: MidiViewer.HeldNote, MidiViewer.Midi.Channel, MidiViewer.Midi.MidiEvent, MidiViewer.Midi.Note, MidiViewer.Midi.Parser, MidiViewer.Midi.Velocity, MidiViewer.Model, MidiViewer.PlayedNote, MidiViewer.Types.Device, MidiViewer.Types.UiId, TypeCheck.Run.Job, Workers.Job).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 39 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V34.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V34.Code.Types, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V38.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V38.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V32.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 39 can still be called as `Evergreen.V39.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V32.Ui
import Evergreen.V37.TypeCheck
import Evergreen.V38.Main
import Evergreen.V38.UiId
import Evergreen.V39.Main
import Evergreen.V39.TypeCheck
import Evergreen.V39.UiId
import Quantity
import SeqDict


model : Evergreen.V38.Main.Model -> Evergreen.V39.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V38.Main.Model -> Evergreen.V39.Main.Model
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
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = migrate_TypeCheck_TypeCheckCache old.typeCheck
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
    , sleeps = old.sleeps
    , bootInfo = old.bootInfo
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
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , inspected = old.inspected
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , midiViewer =
        { isOpen = False
        , devices = []
        , parsers = []
        , held = []
        , played = []
        , lastEvent = Nothing
        }

    {- midiViewer is new in version 39 -}
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = Nothing

    {- testSoundAt is new in version 39 -}
    , asyncJobs = SeqDict.empty

    {- asyncJobs is new in version 39 -}
    }


migrate_Main_App : Evergreen.V38.Main.App -> Evergreen.V39.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V38.Main.AboutApp ->
            Evergreen.V39.Main.AboutApp

        Evergreen.V38.Main.NewsApp ->
            Evergreen.V39.Main.NewsApp

        Evergreen.V38.Main.HackerNewsApp ->
            Evergreen.V39.Main.HackerNewsApp

        Evergreen.V38.Main.EmailApp ->
            Evergreen.V39.Main.EmailApp

        Evergreen.V38.Main.WebViewerApp ->
            Evergreen.V39.Main.WebViewerApp

        Evergreen.V38.Main.AsciiCollabApp ->
            Evergreen.V39.Main.AsciiCollabApp

        Evergreen.V38.Main.CalculatorApp ->
            Evergreen.V39.Main.CalculatorApp

        Evergreen.V38.Main.TicTacToeApp ->
            Evergreen.V39.Main.TicTacToeApp

        Evergreen.V38.Main.PaintApp ->
            Evergreen.V39.Main.PaintApp

        Evergreen.V38.Main.EditorApp ->
            Evergreen.V39.Main.EditorApp

        Evergreen.V38.Main.CodeApp ->
            Evergreen.V39.Main.CodeApp

        Evergreen.V38.Main.ScreenshotViewerApp ->
            Evergreen.V39.Main.ScreenshotViewerApp

        Evergreen.V38.Main.InstallApp ->
            Evergreen.V39.Main.InstallApp

        Evergreen.V38.Main.HistoryApp ->
            Evergreen.V39.Main.HistoryApp

        Evergreen.V38.Main.ModelViewerApp ->
            Evergreen.V39.Main.ModelViewerApp

        Evergreen.V38.Main.DebugApp ->
            Evergreen.V39.Main.DebugApp

        Evergreen.V38.Main.NetworkApp ->
            Evergreen.V39.Main.NetworkApp

        Evergreen.V38.Main.WeatherApp ->
            Evergreen.V39.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V38.Main.PowerAction -> Evergreen.V39.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V38.Main.PowerOff ->
            Evergreen.V39.Main.PowerOff

        Evergreen.V38.Main.Restart ->
            Evergreen.V39.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V38.Main.ScreenshotPreview -> Evergreen.V39.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_TypeCheck_TypeCheckCache : Evergreen.V37.TypeCheck.TypeCheckCache -> Evergreen.V39.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V39.TypeCheck.emptyCache


migrate_Ui_LazyCache : Evergreen.V32.Ui.LazyCache old_id -> Evergreen.V32.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V32.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V32.Ui.Model old_id -> Evergreen.V32.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList old.uiState))
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_UiId : Evergreen.V38.UiId.UiId -> Evergreen.V39.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V38.UiId.About w3_x0 ->
            Evergreen.V39.UiId.About w3_x0

        Evergreen.V38.UiId.DebugInfo w3_x0 ->
            Evergreen.V39.UiId.DebugInfo w3_x0

        Evergreen.V38.UiId.Editor w3_x0 ->
            Evergreen.V39.UiId.Editor w3_x0

        Evergreen.V38.UiId.Weather w3_x0 ->
            Evergreen.V39.UiId.Weather w3_x0

        Evergreen.V38.UiId.NewsButton ->
            Evergreen.V39.UiId.NewsButton

        Evergreen.V38.UiId.CalculatorButton ->
            Evergreen.V39.UiId.CalculatorButton

        Evergreen.V38.UiId.TicTacToeButton ->
            Evergreen.V39.UiId.TicTacToeButton

        Evergreen.V38.UiId.PowerOffButton ->
            Evergreen.V39.UiId.PowerOffButton

        Evergreen.V38.UiId.RestartButton ->
            Evergreen.V39.UiId.RestartButton

        Evergreen.V38.UiId.ConfirmPowerButton ->
            Evergreen.V39.UiId.ConfirmPowerButton

        Evergreen.V38.UiId.CancelPowerButton ->
            Evergreen.V39.UiId.CancelPowerButton

        Evergreen.V38.UiId.BrightnessDownButton ->
            Evergreen.V39.UiId.BrightnessDownButton

        Evergreen.V38.UiId.BrightnessUpButton ->
            Evergreen.V39.UiId.BrightnessUpButton

        Evergreen.V38.UiId.Network w3_x0 ->
            Evergreen.V39.UiId.Network w3_x0

        Evergreen.V38.UiId.Calculator w3_x0 ->
            Evergreen.V39.UiId.Calculator w3_x0

        Evergreen.V38.UiId.TicTacToe w3_x0 ->
            Evergreen.V39.UiId.TicTacToe w3_x0

        Evergreen.V38.UiId.Paint w3_x0 ->
            Evergreen.V39.UiId.Paint w3_x0

        Evergreen.V38.UiId.Code w3_x0 ->
            Evergreen.V39.UiId.Code w3_x0

        Evergreen.V38.UiId.News w3_x0 ->
            Evergreen.V39.UiId.News w3_x0

        Evergreen.V38.UiId.HackerNews w3_x0 ->
            Evergreen.V39.UiId.HackerNews w3_x0

        Evergreen.V38.UiId.AsciiCollab w3_x0 ->
            Evergreen.V39.UiId.AsciiCollab w3_x0

        Evergreen.V38.UiId.Email w3_x0 ->
            Evergreen.V39.UiId.Email w3_x0

        Evergreen.V38.UiId.WebViewer w3_x0 ->
            Evergreen.V39.UiId.WebViewer w3_x0

        Evergreen.V38.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V39.UiId.ScreenshotViewer w3_x0

        Evergreen.V38.UiId.Install w3_x0 ->
            Evergreen.V39.UiId.Install w3_x0

        Evergreen.V38.UiId.History w3_x0 ->
            Evergreen.V39.UiId.History w3_x0

        Evergreen.V38.UiId.ModelViewer w3_x0 ->
            Evergreen.V39.UiId.ModelViewer w3_x0

        Evergreen.V38.UiId.Lazy w3_x0 ->
            Evergreen.V39.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_UiId_LazyKey : Evergreen.V38.UiId.LazyKey -> Evergreen.V39.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V38.UiId.Restored ->
            Evergreen.V39.UiId.Restored
