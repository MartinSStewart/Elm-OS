module Evergreen.Migrate.V38 exposing (model)

{-| How a Model saved by version 37 becomes one of version 38 (changed: DebugInfo.Types.UiId, Paint.Model, Paint.Types.UiId; new: Paint.Types.Space).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 38 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V34.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V34.Code.Types, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V37.TypeCheck, Evergreen.V32.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 38 can still be called as `Evergreen.V38.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V32.Ui
import Evergreen.V37.DebugInfo.Types
import Evergreen.V37.Main
import Evergreen.V37.Paint
import Evergreen.V37.Paint.Types
import Evergreen.V37.UiId
import Evergreen.V38.DebugInfo.Types
import Evergreen.V38.Main
import Evergreen.V38.Paint
import Evergreen.V38.Paint.Types
import Evergreen.V38.UiId
import Quantity
import SeqDict


model : Evergreen.V37.Main.Model -> Evergreen.V38.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V37.Main.Model -> Evergreen.V38.Main.Model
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
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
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


migrate_DebugInfo_Types_RendererInfo :
    Evergreen.V37.DebugInfo.Types.RendererInfo
    -> Evergreen.V38.DebugInfo.Types.RendererInfo
migrate_DebugInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_DebugInfo_Types_Sleeps : Evergreen.V37.DebugInfo.Types.Sleeps -> Evergreen.V38.DebugInfo.Types.Sleeps
migrate_DebugInfo_Types_Sleeps old =
    { reports = List.map migrate_DebugInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_DebugInfo_Types_SystemStats :
    Evergreen.V37.DebugInfo.Types.SystemStats
    -> Evergreen.V38.DebugInfo.Types.SystemStats
migrate_DebugInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    , gpuMs = old.gpuMs
    , elmMs = old.elmMs
    , drawMs = old.drawMs
    }


migrate_Main_App : Evergreen.V37.Main.App -> Evergreen.V38.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V37.Main.AboutApp ->
            Evergreen.V38.Main.AboutApp

        Evergreen.V37.Main.NewsApp ->
            Evergreen.V38.Main.NewsApp

        Evergreen.V37.Main.HackerNewsApp ->
            Evergreen.V38.Main.HackerNewsApp

        Evergreen.V37.Main.EmailApp ->
            Evergreen.V38.Main.EmailApp

        Evergreen.V37.Main.WebViewerApp ->
            Evergreen.V38.Main.WebViewerApp

        Evergreen.V37.Main.AsciiCollabApp ->
            Evergreen.V38.Main.AsciiCollabApp

        Evergreen.V37.Main.CalculatorApp ->
            Evergreen.V38.Main.CalculatorApp

        Evergreen.V37.Main.TicTacToeApp ->
            Evergreen.V38.Main.TicTacToeApp

        Evergreen.V37.Main.PaintApp ->
            Evergreen.V38.Main.PaintApp

        Evergreen.V37.Main.EditorApp ->
            Evergreen.V38.Main.EditorApp

        Evergreen.V37.Main.CodeApp ->
            Evergreen.V38.Main.CodeApp

        Evergreen.V37.Main.ScreenshotViewerApp ->
            Evergreen.V38.Main.ScreenshotViewerApp

        Evergreen.V37.Main.InstallApp ->
            Evergreen.V38.Main.InstallApp

        Evergreen.V37.Main.HistoryApp ->
            Evergreen.V38.Main.HistoryApp

        Evergreen.V37.Main.ModelViewerApp ->
            Evergreen.V38.Main.ModelViewerApp

        Evergreen.V37.Main.DebugApp ->
            Evergreen.V38.Main.DebugApp

        Evergreen.V37.Main.NetworkApp ->
            Evergreen.V38.Main.NetworkApp

        Evergreen.V37.Main.WeatherApp ->
            Evergreen.V38.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V37.Main.PowerAction -> Evergreen.V38.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V37.Main.PowerOff ->
            Evergreen.V38.Main.PowerOff

        Evergreen.V37.Main.Restart ->
            Evergreen.V38.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V37.Main.ScreenshotPreview -> Evergreen.V38.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Paint_Model : Evergreen.V37.Paint.Model -> Evergreen.V38.Paint.Model
migrate_Paint_Model old =
    { isOpen = old.isOpen
    , canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = Evergreen.V38.Paint.Types.Rgb

    {- space is new in version 38 -}
    , channels = ( 0, 0, 0 )

    {- channels is new in version 38 -}
    , slider = Nothing

    {- slider is new in version 38 -}
    , pickingColor = False

    {- pickingColor is new in version 38 -}
    , brush = old.brush
    , tool = migrate_Paint_Types_Tool old.tool
    , undoable = List.map migrate_Paint_Canvas old.undoable
    , redoable = List.map migrate_Paint_Canvas old.redoable
    , saved = List.map migrate_Paint_Saved old.saved
    , picking = old.picking
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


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


migrate_UiId_UiId : Evergreen.V37.UiId.UiId -> Evergreen.V38.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V37.UiId.About w3_x0 ->
            Evergreen.V38.UiId.About w3_x0

        Evergreen.V37.UiId.DebugInfo w3_x0 ->
            Evergreen.V38.UiId.DebugInfo (migrate_DebugInfo_Types_UiId w3_x0)

        Evergreen.V37.UiId.Editor w3_x0 ->
            Evergreen.V38.UiId.Editor w3_x0

        Evergreen.V37.UiId.Weather w3_x0 ->
            Evergreen.V38.UiId.Weather w3_x0

        Evergreen.V37.UiId.NewsButton ->
            Evergreen.V38.UiId.NewsButton

        Evergreen.V37.UiId.CalculatorButton ->
            Evergreen.V38.UiId.CalculatorButton

        Evergreen.V37.UiId.TicTacToeButton ->
            Evergreen.V38.UiId.TicTacToeButton

        Evergreen.V37.UiId.PowerOffButton ->
            Evergreen.V38.UiId.PowerOffButton

        Evergreen.V37.UiId.RestartButton ->
            Evergreen.V38.UiId.RestartButton

        Evergreen.V37.UiId.ConfirmPowerButton ->
            Evergreen.V38.UiId.ConfirmPowerButton

        Evergreen.V37.UiId.CancelPowerButton ->
            Evergreen.V38.UiId.CancelPowerButton

        Evergreen.V37.UiId.BrightnessDownButton ->
            Evergreen.V38.UiId.BrightnessDownButton

        Evergreen.V37.UiId.BrightnessUpButton ->
            Evergreen.V38.UiId.BrightnessUpButton

        Evergreen.V37.UiId.Network w3_x0 ->
            Evergreen.V38.UiId.Network w3_x0

        Evergreen.V37.UiId.Calculator w3_x0 ->
            Evergreen.V38.UiId.Calculator w3_x0

        Evergreen.V37.UiId.TicTacToe w3_x0 ->
            Evergreen.V38.UiId.TicTacToe w3_x0

        Evergreen.V37.UiId.Paint w3_x0 ->
            Evergreen.V38.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V37.UiId.Code w3_x0 ->
            Evergreen.V38.UiId.Code w3_x0

        Evergreen.V37.UiId.News w3_x0 ->
            Evergreen.V38.UiId.News w3_x0

        Evergreen.V37.UiId.HackerNews w3_x0 ->
            Evergreen.V38.UiId.HackerNews w3_x0

        Evergreen.V37.UiId.AsciiCollab w3_x0 ->
            Evergreen.V38.UiId.AsciiCollab w3_x0

        Evergreen.V37.UiId.Email w3_x0 ->
            Evergreen.V38.UiId.Email w3_x0

        Evergreen.V37.UiId.WebViewer w3_x0 ->
            Evergreen.V38.UiId.WebViewer w3_x0

        Evergreen.V37.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V38.UiId.ScreenshotViewer w3_x0

        Evergreen.V37.UiId.Install w3_x0 ->
            Evergreen.V38.UiId.Install w3_x0

        Evergreen.V37.UiId.History w3_x0 ->
            Evergreen.V38.UiId.History w3_x0

        Evergreen.V37.UiId.ModelViewer w3_x0 ->
            Evergreen.V38.UiId.ModelViewer w3_x0

        Evergreen.V37.UiId.Lazy w3_x0 ->
            Evergreen.V38.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_DebugInfo_Types_SleepReport :
    Evergreen.V37.DebugInfo.Types.SleepReport
    -> Evergreen.V38.DebugInfo.Types.SleepReport
migrate_DebugInfo_Types_SleepReport old =
    { at = old.at
    , asleepS = old.asleepS
    , kind = old.kind
    , lowPowerS = old.lowPowerS
    , wokeBy = old.wokeBy
    , error = old.error
    }


migrate_Paint_Canvas : Evergreen.V37.Paint.Canvas -> Evergreen.V38.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V37.Paint.Saved -> Evergreen.V38.Paint.Saved
migrate_Paint_Saved old =
    { name = old.name
    , canvas = migrate_Paint_Canvas old.canvas
    }


migrate_Paint_Stroke : Evergreen.V37.Paint.Stroke -> Evergreen.V38.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Tool : Evergreen.V37.Paint.Types.Tool -> Evergreen.V38.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V37.Paint.Types.Pen ->
            Evergreen.V38.Paint.Types.Pen

        Evergreen.V37.Paint.Types.Fill ->
            Evergreen.V38.Paint.Types.Fill


migrate_DebugInfo_Types_UiId : Evergreen.V37.DebugInfo.Types.UiId -> Evergreen.V38.DebugInfo.Types.UiId
migrate_DebugInfo_Types_UiId old =
    case old of
        Evergreen.V37.DebugInfo.Types.OpenButton ->
            Evergreen.V38.DebugInfo.Types.OpenButton

        Evergreen.V37.DebugInfo.Types.CloseButton ->
            Evergreen.V38.DebugInfo.Types.CloseButton


migrate_Paint_Types_UiId : Evergreen.V37.Paint.Types.UiId -> Evergreen.V38.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V37.Paint.Types.OpenButton ->
            Evergreen.V38.Paint.Types.OpenButton

        Evergreen.V37.Paint.Types.CloseButton ->
            Evergreen.V38.Paint.Types.CloseButton

        Evergreen.V37.Paint.Types.ClearButton ->
            Evergreen.V38.Paint.Types.ClearButton

        Evergreen.V37.Paint.Types.UndoButton ->
            Evergreen.V38.Paint.Types.UndoButton

        Evergreen.V37.Paint.Types.RedoButton ->
            Evergreen.V38.Paint.Types.RedoButton

        Evergreen.V37.Paint.Types.Canvas ->
            Evergreen.V38.Paint.Types.Canvas

        Evergreen.V37.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V38.Paint.Types.ColorButton w3_x0

        Evergreen.V37.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V38.Paint.Types.BrushButton w3_x0

        Evergreen.V37.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V38.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V37.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V38.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V37.Paint.Types.SaveButton ->
            Evergreen.V38.Paint.Types.SaveButton

        Evergreen.V37.Paint.Types.LoadButton ->
            Evergreen.V38.Paint.Types.LoadButton

        Evergreen.V37.Paint.Types.PicturesViewport ->
            Evergreen.V38.Paint.Types.PicturesViewport

        Evergreen.V37.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V38.Paint.Types.SavedButton w3_x0

        Evergreen.V37.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V38.Paint.Types.DeleteButton w3_x0

        Evergreen.V37.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V38.Paint.Types.SpriteButton w3_x0 w3_x1


migrate_UiId_LazyKey : Evergreen.V37.UiId.LazyKey -> Evergreen.V38.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V37.UiId.Restored ->
            Evergreen.V38.UiId.Restored
