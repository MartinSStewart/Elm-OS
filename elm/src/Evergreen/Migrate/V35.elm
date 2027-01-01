module Evergreen.Migrate.V35 exposing (model)

{-| How a Model saved by version 34 becomes one of version 35 (changed: Paint.Model; new: Paint.Canvas; gone: Image.Image).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 35 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V29.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V34.Code, Evergreen.V34.Code.Annotate, Evergreen.V29.Code.Index, Evergreen.V34.Code.Types, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V29.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V34.TypeCheck, Evergreen.V32.Ui, Evergreen.V34.UiId, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 35 can still be called as `Evergreen.V35.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V29.Image
import Evergreen.V29.Paint
import Evergreen.V34.Main
import Evergreen.V35.Main
import Evergreen.V35.Paint
import SeqDict


model : Evergreen.V34.Main.Model -> Evergreen.V35.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V34.Main.Model -> Evergreen.V35.Main.Model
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
    , paint = migrate_Paint_Model old.paint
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


migrate_Main_App : Evergreen.V34.Main.App -> Evergreen.V35.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V34.Main.AboutApp ->
            Evergreen.V35.Main.AboutApp

        Evergreen.V34.Main.NewsApp ->
            Evergreen.V35.Main.NewsApp

        Evergreen.V34.Main.HackerNewsApp ->
            Evergreen.V35.Main.HackerNewsApp

        Evergreen.V34.Main.EmailApp ->
            Evergreen.V35.Main.EmailApp

        Evergreen.V34.Main.WebViewerApp ->
            Evergreen.V35.Main.WebViewerApp

        Evergreen.V34.Main.AsciiCollabApp ->
            Evergreen.V35.Main.AsciiCollabApp

        Evergreen.V34.Main.CalculatorApp ->
            Evergreen.V35.Main.CalculatorApp

        Evergreen.V34.Main.TicTacToeApp ->
            Evergreen.V35.Main.TicTacToeApp

        Evergreen.V34.Main.PaintApp ->
            Evergreen.V35.Main.PaintApp

        Evergreen.V34.Main.EditorApp ->
            Evergreen.V35.Main.EditorApp

        Evergreen.V34.Main.CodeApp ->
            Evergreen.V35.Main.CodeApp

        Evergreen.V34.Main.ScreenshotViewerApp ->
            Evergreen.V35.Main.ScreenshotViewerApp

        Evergreen.V34.Main.InstallApp ->
            Evergreen.V35.Main.InstallApp

        Evergreen.V34.Main.HistoryApp ->
            Evergreen.V35.Main.HistoryApp

        Evergreen.V34.Main.ModelViewerApp ->
            Evergreen.V35.Main.ModelViewerApp

        Evergreen.V34.Main.DebugApp ->
            Evergreen.V35.Main.DebugApp

        Evergreen.V34.Main.NetworkApp ->
            Evergreen.V35.Main.NetworkApp

        Evergreen.V34.Main.WeatherApp ->
            Evergreen.V35.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V34.Main.PowerAction -> Evergreen.V35.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V34.Main.PowerOff ->
            Evergreen.V35.Main.PowerOff

        Evergreen.V34.Main.Restart ->
            Evergreen.V35.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V34.Main.ScreenshotPreview -> Evergreen.V35.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Paint_Model : Evergreen.V29.Paint.Model -> Evergreen.V35.Paint.Model
migrate_Paint_Model old =
    Evergreen.V35.Paint.init


migrate_Paint_Stroke : Evergreen.V29.Paint.Stroke -> Evergreen.V35.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }
