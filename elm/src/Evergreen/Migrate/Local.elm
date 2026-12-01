module Evergreen.Migrate.Local exposing (model)

{-| How the running build's Model becomes this build's (changed: Brightness.Model).

Made on this computer, for this build only, and never committed. Evergreen.Local is a copy
of the running build's types and code, and Evergreen.LocalNew of this build's (sharing the
modules that didn't change, whose types are passed on as they are). Where tools/wire couldn't
tell what to do, it wrote `Unimplemented`, which doesn't compile: replace each one. It can
call either build's code, such as `Evergreen.LocalNew.Calculator.init`.
-}

import Evergreen.Local.Brightness
import Evergreen.Local.Main
import Evergreen.LocalNew.Brightness
import Evergreen.LocalNew.Main
import SeqDict


model : Evergreen.Local.Main.Model -> Evergreen.LocalNew.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.Local.Main.Model -> Evergreen.LocalNew.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays = SeqDict.fromList (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_Main_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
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
    , brightness = migrate_Brightness_Model old.brightness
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


migrate_Brightness_Model : Evergreen.Local.Brightness.Model -> Evergreen.LocalNew.Brightness.Model
migrate_Brightness_Model old =
    { backlight = Maybe.map migrate_Brightness_Backlight old.backlight
    , level = old.level
    , lastAdjusted = Nothing
    }


migrate_Main_App : Evergreen.Local.Main.App -> Evergreen.LocalNew.Main.App
migrate_Main_App old =
    case old of
        Evergreen.Local.Main.AboutApp ->
            Evergreen.LocalNew.Main.AboutApp

        Evergreen.Local.Main.NewsApp ->
            Evergreen.LocalNew.Main.NewsApp

        Evergreen.Local.Main.HackerNewsApp ->
            Evergreen.LocalNew.Main.HackerNewsApp

        Evergreen.Local.Main.EmailApp ->
            Evergreen.LocalNew.Main.EmailApp

        Evergreen.Local.Main.WebViewerApp ->
            Evergreen.LocalNew.Main.WebViewerApp

        Evergreen.Local.Main.AsciiCollabApp ->
            Evergreen.LocalNew.Main.AsciiCollabApp

        Evergreen.Local.Main.CalculatorApp ->
            Evergreen.LocalNew.Main.CalculatorApp

        Evergreen.Local.Main.TicTacToeApp ->
            Evergreen.LocalNew.Main.TicTacToeApp

        Evergreen.Local.Main.PaintApp ->
            Evergreen.LocalNew.Main.PaintApp

        Evergreen.Local.Main.EditorApp ->
            Evergreen.LocalNew.Main.EditorApp

        Evergreen.Local.Main.CodeApp ->
            Evergreen.LocalNew.Main.CodeApp

        Evergreen.Local.Main.ScreenshotViewerApp ->
            Evergreen.LocalNew.Main.ScreenshotViewerApp

        Evergreen.Local.Main.InstallApp ->
            Evergreen.LocalNew.Main.InstallApp

        Evergreen.Local.Main.HistoryApp ->
            Evergreen.LocalNew.Main.HistoryApp

        Evergreen.Local.Main.ModelViewerApp ->
            Evergreen.LocalNew.Main.ModelViewerApp

        Evergreen.Local.Main.DebugApp ->
            Evergreen.LocalNew.Main.DebugApp

        Evergreen.Local.Main.NetworkApp ->
            Evergreen.LocalNew.Main.NetworkApp

        Evergreen.Local.Main.WeatherApp ->
            Evergreen.LocalNew.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.Local.Main.PowerAction -> Evergreen.LocalNew.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.Local.Main.PowerOff ->
            Evergreen.LocalNew.Main.PowerOff

        Evergreen.Local.Main.Restart ->
            Evergreen.LocalNew.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.Local.Main.ScreenshotPreview -> Evergreen.LocalNew.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Brightness_Backlight : Evergreen.Local.Brightness.Backlight -> Evergreen.LocalNew.Brightness.Backlight
migrate_Brightness_Backlight old =
    { path = old.path
    , max = old.max
    }
