module Evergreen.Migrate.V30 exposing (model)

{-| How a Model saved by version 29 becomes one of version 30 (changed: Main.Model).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 30 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V29.BootInfo, Evergreen.V29.Bounds, Evergreen.V29.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V29.Code, Evergreen.V29.Code.Index, Evergreen.V29.Code.Types, Evergreen.V29.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V29.History, Evergreen.V29.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V29.Paint, Evergreen.V29.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V29.Ui, Evergreen.V29.UiId, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 30 can still be called as `Evergreen.V30.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Bytes.Encode
import Evergreen.V29.Main
import Evergreen.V29.TypeCheck
import Evergreen.V30.Main
import Evergreen.V30.TypeCheck
import SeqDict


model : Evergreen.V29.Main.Model -> Evergreen.V30.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V29.Main.Model -> Evergreen.V30.Main.Model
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
    , typeCheck = migrate_TypeCheck_TypeCheckCache old.typeCheck
    , typeCheckSaved = Bytes.Encode.sequence [] |> Bytes.Encode.encode

    {- typeCheckSaved is new in version 30 -}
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


migrate_Main_App : Evergreen.V29.Main.App -> Evergreen.V30.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V29.Main.AboutApp ->
            Evergreen.V30.Main.AboutApp

        Evergreen.V29.Main.NewsApp ->
            Evergreen.V30.Main.NewsApp

        Evergreen.V29.Main.HackerNewsApp ->
            Evergreen.V30.Main.HackerNewsApp

        Evergreen.V29.Main.EmailApp ->
            Evergreen.V30.Main.EmailApp

        Evergreen.V29.Main.WebViewerApp ->
            Evergreen.V30.Main.WebViewerApp

        Evergreen.V29.Main.AsciiCollabApp ->
            Evergreen.V30.Main.AsciiCollabApp

        Evergreen.V29.Main.CalculatorApp ->
            Evergreen.V30.Main.CalculatorApp

        Evergreen.V29.Main.TicTacToeApp ->
            Evergreen.V30.Main.TicTacToeApp

        Evergreen.V29.Main.PaintApp ->
            Evergreen.V30.Main.PaintApp

        Evergreen.V29.Main.EditorApp ->
            Evergreen.V30.Main.EditorApp

        Evergreen.V29.Main.CodeApp ->
            Evergreen.V30.Main.CodeApp

        Evergreen.V29.Main.ScreenshotViewerApp ->
            Evergreen.V30.Main.ScreenshotViewerApp

        Evergreen.V29.Main.InstallApp ->
            Evergreen.V30.Main.InstallApp

        Evergreen.V29.Main.HistoryApp ->
            Evergreen.V30.Main.HistoryApp

        Evergreen.V29.Main.ModelViewerApp ->
            Evergreen.V30.Main.ModelViewerApp

        Evergreen.V29.Main.DebugApp ->
            Evergreen.V30.Main.DebugApp

        Evergreen.V29.Main.NetworkApp ->
            Evergreen.V30.Main.NetworkApp

        Evergreen.V29.Main.WeatherApp ->
            Evergreen.V30.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V29.Main.PowerAction -> Evergreen.V30.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V29.Main.PowerOff ->
            Evergreen.V30.Main.PowerOff

        Evergreen.V29.Main.Restart ->
            Evergreen.V30.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V29.Main.ScreenshotPreview -> Evergreen.V30.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_TypeCheck_TypeCheckCache : Evergreen.V29.TypeCheck.TypeCheckCache -> Evergreen.V30.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V30.TypeCheck.emptyCache
