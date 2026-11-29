module Evergreen.Migrate.V28 exposing (model)

{-| How a Model saved by version 27 becomes one of version 28 (changed: Code.Types.UiId, Main.Model, Paint.Types.UiId, TextInputMultiline.Model, TextInputMultiline.Style, Ui.ElementFull, Ui.ElementState; new: CodeEditor.Change, CodeEditor.Document.Chunk, CodeEditor.Document.Document, CodeEditor.Document.Line, CodeEditor.Model, CodeEditor.Selection, CodeEditor.Step, CodeEditor.Style, CodeEditor.Underlines, ElmSyntax.State, TypeCheck.TypeCheckCache; gone: TextInputMultiline.Glide, TextInputMultiline.Syntax).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 28 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V24.About.Types, Evergreen.V21.AsciiCollab, Evergreen.V21.AsciiCollab.LocalGrid, Evergreen.V21.AsciiCollab.Types, Evergreen.V21.BootInfo, Evergreen.V21.Bounds, Evergreen.V25.Brightness, Evergreen.V21.Button, Evergreen.V21.Calculator, Evergreen.V21.Calculator.Types, Evergreen.V22.Code.Index, Evergreen.V21.Color, Evergreen.V21.Coord, Evergreen.V21.DebugInfo.Types, Evergreen.V21.Display, Evergreen.V21.Editor.Types, Evergreen.V21.Effect, Evergreen.V21.Email, Evergreen.V21.Email.Imap, Evergreen.V21.Email.Types, Evergreen.V21.HackerNews, Evergreen.V21.HackerNews.Types, Evergreen.V27.History, Evergreen.V27.History.Types, Evergreen.V21.Image, Evergreen.V21.ImageCache, Evergreen.V21.Install, Evergreen.V21.Install.Types, Evergreen.V24.ModelViewer, Evergreen.V24.ModelViewer.Types, Evergreen.V21.Network, Evergreen.V21.Network.Ipv4, Evergreen.V21.Network.Types, Evergreen.V21.Network.Wpa2Password, Evergreen.V21.News.Types, Evergreen.V21.ScreenshotViewer, Evergreen.V21.ScreenshotViewer.Types, Evergreen.V21.Sprite, Evergreen.V21.Sprites, Evergreen.V21.TextInput, Evergreen.V21.TicTacToe, Evergreen.V21.TicTacToe.Types, Evergreen.V21.Units, Evergreen.V21.Weather, Evergreen.V21.Weather.Types, Evergreen.V21.WebViewer, Evergreen.V21.WebViewer.Types.
A function of version 28 can still be called as `Evergreen.V28.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V21.Paint
import Evergreen.V21.Paint.Types
import Evergreen.V21.TextInputMultiline
import Evergreen.V21.Ui
import Evergreen.V24.Code.Types
import Evergreen.V25.Code
import Evergreen.V27.Main
import Evergreen.V27.UiId
import Evergreen.V28.Code
import Evergreen.V28.Code.Types
import Evergreen.V28.Main
import Evergreen.V28.Paint
import Evergreen.V28.Paint.Types
import Evergreen.V28.TextInputMultiline
import Evergreen.V28.TypeCheck
import Evergreen.V28.Ui
import Evergreen.V28.UiId
import Quantity
import SeqDict


model : Evergreen.V27.Main.Model -> Evergreen.V28.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V27.Main.Model -> Evergreen.V28.Main.Model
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
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = Evergreen.V28.TypeCheck.emptyCache

    {- typeCheck is new in version 28 -}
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
    , code = migrate_Code_Model old.code
    , debugOpen = old.debugOpen
    , networkOpen = old.networkOpen
    , weatherOpen = old.weatherOpen
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , inspected = Maybe.map (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources }) old.inspected
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = List.map migrate_Ui_Screenshot old.screenshots
    , testFacts = old.testFacts
    }


migrate_Code_Model : Evergreen.V25.Code.Model -> Evergreen.V28.Code.Model
migrate_Code_Model old =
    { isOpen = old.isOpen
    , local = old.local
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
    , usages = Maybe.map migrate_Code_Types_UsageList old.usages
    }


migrate_Main_App : Evergreen.V27.Main.App -> Evergreen.V28.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V27.Main.AboutApp ->
            Evergreen.V28.Main.AboutApp

        Evergreen.V27.Main.NewsApp ->
            Evergreen.V28.Main.NewsApp

        Evergreen.V27.Main.HackerNewsApp ->
            Evergreen.V28.Main.HackerNewsApp

        Evergreen.V27.Main.EmailApp ->
            Evergreen.V28.Main.EmailApp

        Evergreen.V27.Main.WebViewerApp ->
            Evergreen.V28.Main.WebViewerApp

        Evergreen.V27.Main.AsciiCollabApp ->
            Evergreen.V28.Main.AsciiCollabApp

        Evergreen.V27.Main.CalculatorApp ->
            Evergreen.V28.Main.CalculatorApp

        Evergreen.V27.Main.TicTacToeApp ->
            Evergreen.V28.Main.TicTacToeApp

        Evergreen.V27.Main.PaintApp ->
            Evergreen.V28.Main.PaintApp

        Evergreen.V27.Main.EditorApp ->
            Evergreen.V28.Main.EditorApp

        Evergreen.V27.Main.CodeApp ->
            Evergreen.V28.Main.CodeApp

        Evergreen.V27.Main.ScreenshotViewerApp ->
            Evergreen.V28.Main.ScreenshotViewerApp

        Evergreen.V27.Main.InstallApp ->
            Evergreen.V28.Main.InstallApp

        Evergreen.V27.Main.HistoryApp ->
            Evergreen.V28.Main.HistoryApp

        Evergreen.V27.Main.ModelViewerApp ->
            Evergreen.V28.Main.ModelViewerApp

        Evergreen.V27.Main.DebugApp ->
            Evergreen.V28.Main.DebugApp

        Evergreen.V27.Main.NetworkApp ->
            Evergreen.V28.Main.NetworkApp

        Evergreen.V27.Main.WeatherApp ->
            Evergreen.V28.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V27.Main.PowerAction -> Evergreen.V28.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V27.Main.PowerOff ->
            Evergreen.V28.Main.PowerOff

        Evergreen.V27.Main.Restart ->
            Evergreen.V28.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V27.Main.ScreenshotPreview -> Evergreen.V28.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Paint_Model : Evergreen.V21.Paint.Model -> Evergreen.V28.Paint.Model
migrate_Paint_Model old =
    { isOpen = old.isOpen
    , canvas = old.canvas
    , color = old.color
    , brush = old.brush
    , tool = migrate_Paint_Types_Tool old.tool
    , undoable = old.undoable
    , redoable = old.redoable
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_Ui_LazyCache : Evergreen.V21.Ui.LazyCache old_id -> Evergreen.V28.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V28.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V21.Ui.Model old_id -> Evergreen.V28.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = SeqDict.fromList (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v )) (SeqDict.toList old.uiState))
    , mouseStill = (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) }) old.mouseStill
    }


migrate_Ui_Screenshot : Evergreen.V21.Ui.Screenshot -> Evergreen.V28.Ui.Screenshot
migrate_Ui_Screenshot old =
    { time = old.time
    , uiState = migrate_Ui_Model identity old.uiState
    , uiScale = old.uiScale
    , screenshot = migrate_Ui_ElementFull identity identity old.screenshot
    }


migrate_Ui_Source : Evergreen.V21.Ui.Source -> Evergreen.V28.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_UiId : Evergreen.V27.UiId.UiId -> Evergreen.V28.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V27.UiId.About w3_x0 ->
            Evergreen.V28.UiId.About w3_x0

        Evergreen.V27.UiId.DebugInfo w3_x0 ->
            Evergreen.V28.UiId.DebugInfo w3_x0

        Evergreen.V27.UiId.Editor w3_x0 ->
            Evergreen.V28.UiId.Editor w3_x0

        Evergreen.V27.UiId.Weather w3_x0 ->
            Evergreen.V28.UiId.Weather w3_x0

        Evergreen.V27.UiId.NewsButton ->
            Evergreen.V28.UiId.NewsButton

        Evergreen.V27.UiId.CalculatorButton ->
            Evergreen.V28.UiId.CalculatorButton

        Evergreen.V27.UiId.TicTacToeButton ->
            Evergreen.V28.UiId.TicTacToeButton

        Evergreen.V27.UiId.PowerOffButton ->
            Evergreen.V28.UiId.PowerOffButton

        Evergreen.V27.UiId.RestartButton ->
            Evergreen.V28.UiId.RestartButton

        Evergreen.V27.UiId.ConfirmPowerButton ->
            Evergreen.V28.UiId.ConfirmPowerButton

        Evergreen.V27.UiId.CancelPowerButton ->
            Evergreen.V28.UiId.CancelPowerButton

        Evergreen.V27.UiId.BrightnessDownButton ->
            Evergreen.V28.UiId.BrightnessDownButton

        Evergreen.V27.UiId.BrightnessUpButton ->
            Evergreen.V28.UiId.BrightnessUpButton

        Evergreen.V27.UiId.Network w3_x0 ->
            Evergreen.V28.UiId.Network w3_x0

        Evergreen.V27.UiId.Calculator w3_x0 ->
            Evergreen.V28.UiId.Calculator w3_x0

        Evergreen.V27.UiId.TicTacToe w3_x0 ->
            Evergreen.V28.UiId.TicTacToe w3_x0

        Evergreen.V27.UiId.Paint w3_x0 ->
            Evergreen.V28.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V27.UiId.Code w3_x0 ->
            Evergreen.V28.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V27.UiId.News w3_x0 ->
            Evergreen.V28.UiId.News w3_x0

        Evergreen.V27.UiId.HackerNews w3_x0 ->
            Evergreen.V28.UiId.HackerNews w3_x0

        Evergreen.V27.UiId.AsciiCollab w3_x0 ->
            Evergreen.V28.UiId.AsciiCollab w3_x0

        Evergreen.V27.UiId.Email w3_x0 ->
            Evergreen.V28.UiId.Email w3_x0

        Evergreen.V27.UiId.WebViewer w3_x0 ->
            Evergreen.V28.UiId.WebViewer w3_x0

        Evergreen.V27.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V28.UiId.ScreenshotViewer w3_x0

        Evergreen.V27.UiId.Install w3_x0 ->
            Evergreen.V28.UiId.Install w3_x0

        Evergreen.V27.UiId.History w3_x0 ->
            Evergreen.V28.UiId.History w3_x0

        Evergreen.V27.UiId.ModelViewer w3_x0 ->
            Evergreen.V28.UiId.ModelViewer w3_x0

        Evergreen.V27.UiId.Lazy w3_x0 ->
            Evergreen.V28.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_Code_Types_BuildStatus : Evergreen.V24.Code.Types.BuildStatus -> Evergreen.V28.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V24.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V28.Code.Types.BuildRunning w3_x0

        Evergreen.V24.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V28.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V24.Code.Types.Built w3_x0 ->
            Evergreen.V28.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V24.Code.Types.Git -> Evergreen.V28.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V24.Code.Types.Place -> Evergreen.V28.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V24.Code.Types.UsageList -> Evergreen.V28.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Paint_Stroke : Evergreen.V21.Paint.Stroke -> Evergreen.V28.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Tool : Evergreen.V21.Paint.Types.Tool -> Evergreen.V28.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V21.Paint.Types.Pen ->
            Evergreen.V28.Paint.Types.Pen

        Evergreen.V21.Paint.Types.Fill ->
            Evergreen.V28.Paint.Types.Fill


migrate_Ui_ElementState : Evergreen.V21.Ui.ElementState -> Evergreen.V28.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V21.Ui.TextInputState w3_x0 ->
            Evergreen.V28.Ui.TextInputState w3_x0

        Evergreen.V21.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V28.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V21.Ui.ViewportState w3_x0 ->
            Evergreen.V28.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V21.Ui.ButtonState w3_x0 ->
            Evergreen.V28.Ui.ButtonState w3_x0


migrate_Ui_ElementFull : (old_id -> new_id) -> (old_lazy -> new_lazy) -> Evergreen.V21.Ui.ElementFull old_id old_lazy -> Evergreen.V28.Ui.ElementFull new_id new_lazy
migrate_Ui_ElementFull migrate_id migrate_lazy old =
    case old of
        Evergreen.V21.Ui.TextInput w3_x0 ->
            Evergreen.V28.Ui.TextInput ((\w3_r1 -> { id = migrate_id w3_r1.id, style = w3_r1.style, isValid = w3_r1.isValid }) w3_x0)

        Evergreen.V21.Ui.TextInputMultiline w3_x0 ->
            Evergreen.V28.Ui.TextInputMultiline ((\w3_r1 -> { id = migrate_id w3_r1.id, style = migrate_TextInputMultiline_Style w3_r1.style }) w3_x0)

        Evergreen.V21.Ui.Text w3_x0 ->
            Evergreen.V28.Ui.Text ((\w3_r1 -> { fontSize = w3_r1.fontSize, segments = w3_r1.segments, cachedSize = w3_r1.cachedSize, linkId = Maybe.map migrate_id w3_r1.linkId }) w3_x0)

        Evergreen.V21.Ui.Button w3_x0 w3_x1 ->
            Evergreen.V28.Ui.Button (migrate_Ui_ButtonData migrate_id migrate_lazy w3_x0) (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V21.Ui.Row w3_x0 w3_x1 ->
            Evergreen.V28.Ui.Row (migrate_Ui_RowColumn w3_x0) (List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) w3_x1)

        Evergreen.V21.Ui.Column w3_x0 w3_x1 ->
            Evergreen.V28.Ui.Column (migrate_Ui_RowColumn w3_x0) (List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) w3_x1)

        Evergreen.V21.Ui.Single w3_x0 w3_x1 ->
            Evergreen.V28.Ui.Single ((\w3_r1 -> { pad = migrate_Ui_Padding w3_r1.pad, style = migrate_Ui_Style w3_r1.style, cachedSize = w3_r1.cachedSize, id = Maybe.map migrate_id w3_r1.id }) w3_x0) (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V21.Ui.InFront w3_x0 w3_x1 ->
            Evergreen.V28.Ui.InFront w3_x0 (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_ElementFull migrate_id migrate_lazy w3_t2_1 )) w3_x1)

        Evergreen.V21.Ui.Quads w3_x0 ->
            Evergreen.V28.Ui.Quads w3_x0

        Evergreen.V21.Ui.Empty ->
            Evergreen.V28.Ui.Empty

        Evergreen.V21.Ui.Viewport w3_x0 w3_x1 ->
            Evergreen.V28.Ui.Viewport (migrate_Ui_ViewportData migrate_id w3_x0) (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V21.Ui.Lazy w3_x0 w3_x1 w3_x2 ->
            Evergreen.V28.Ui.Lazy (migrate_id w3_x0) (migrate_lazy w3_x1) (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x2)

        Evergreen.V21.Ui.Sourced w3_x0 w3_x1 ->
            Evergreen.V28.Ui.Sourced (migrate_Ui_Source w3_x0) (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)


migrate_Code_Types_UiId : Evergreen.V24.Code.Types.UiId -> Evergreen.V28.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V24.Code.Types.OpenButton ->
            Evergreen.V28.Code.Types.OpenButton

        Evergreen.V24.Code.Types.Window ->
            Evergreen.V28.Code.Types.Window

        Evergreen.V24.Code.Types.Input ->
            Evergreen.V28.Code.Types.Input

        Evergreen.V24.Code.Types.CloseButton ->
            Evergreen.V28.Code.Types.CloseButton

        Evergreen.V24.Code.Types.ModulesViewport ->
            Evergreen.V28.Code.Types.ModulesViewport

        Evergreen.V24.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V28.Code.Types.ModuleButton w3_x0

        Evergreen.V24.Code.Types.SaveButton ->
            Evergreen.V28.Code.Types.SaveButton

        Evergreen.V24.Code.Types.RevertButton ->
            Evergreen.V28.Code.Types.RevertButton

        Evergreen.V24.Code.Types.BuildButton ->
            Evergreen.V28.Code.Types.BuildButton

        Evergreen.V24.Code.Types.DeployedButton ->
            Evergreen.V28.Code.Types.DeployedButton

        Evergreen.V24.Code.Types.ErrorsCloseButton ->
            Evergreen.V28.Code.Types.ErrorsCloseButton

        Evergreen.V24.Code.Types.ErrorsViewport ->
            Evergreen.V28.Code.Types.ErrorsViewport

        Evergreen.V24.Code.Types.CommitButton ->
            Evergreen.V28.Code.Types.CommitButton

        Evergreen.V24.Code.Types.CommitCloseButton ->
            Evergreen.V28.Code.Types.CommitCloseButton

        Evergreen.V24.Code.Types.CommitViewport ->
            Evergreen.V28.Code.Types.CommitViewport

        Evergreen.V24.Code.Types.TokenInput ->
            Evergreen.V28.Code.Types.TokenInput

        Evergreen.V24.Code.Types.MessageInput ->
            Evergreen.V28.Code.Types.MessageInput

        Evergreen.V24.Code.Types.PushButton ->
            Evergreen.V28.Code.Types.PushButton

        Evergreen.V24.Code.Types.FindInput ->
            Evergreen.V28.Code.Types.FindInput

        Evergreen.V24.Code.Types.ReplaceInput ->
            Evergreen.V28.Code.Types.ReplaceInput

        Evergreen.V24.Code.Types.FindPreviousButton ->
            Evergreen.V28.Code.Types.FindPreviousButton

        Evergreen.V24.Code.Types.FindNextButton ->
            Evergreen.V28.Code.Types.FindNextButton

        Evergreen.V24.Code.Types.ReplaceButton ->
            Evergreen.V28.Code.Types.ReplaceButton

        Evergreen.V24.Code.Types.ReplaceAllButton ->
            Evergreen.V28.Code.Types.ReplaceAllButton

        Evergreen.V24.Code.Types.FindCloseButton ->
            Evergreen.V28.Code.Types.FindCloseButton

        Evergreen.V24.Code.Types.UsagesViewport ->
            Evergreen.V28.Code.Types.UsagesViewport

        Evergreen.V24.Code.Types.UsageButton w3_x0 ->
            Evergreen.V28.Code.Types.UsageButton w3_x0

        Evergreen.V24.Code.Types.UsagesCloseButton ->
            Evergreen.V28.Code.Types.UsagesCloseButton


migrate_Paint_Types_UiId : Evergreen.V21.Paint.Types.UiId -> Evergreen.V28.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V21.Paint.Types.OpenButton ->
            Evergreen.V28.Paint.Types.OpenButton

        Evergreen.V21.Paint.Types.CloseButton ->
            Evergreen.V28.Paint.Types.CloseButton

        Evergreen.V21.Paint.Types.ClearButton ->
            Evergreen.V28.Paint.Types.ClearButton

        Evergreen.V21.Paint.Types.UndoButton ->
            Evergreen.V28.Paint.Types.UndoButton

        Evergreen.V21.Paint.Types.RedoButton ->
            Evergreen.V28.Paint.Types.RedoButton

        Evergreen.V21.Paint.Types.Canvas ->
            Evergreen.V28.Paint.Types.Canvas

        Evergreen.V21.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V28.Paint.Types.ColorButton w3_x0

        Evergreen.V21.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V28.Paint.Types.BrushButton w3_x0

        Evergreen.V21.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V28.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)


migrate_UiId_LazyKey : Evergreen.V27.UiId.LazyKey -> Evergreen.V28.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V27.UiId.Restored ->
            Evergreen.V28.UiId.Restored


migrate_Code_Types_GitStatus : Evergreen.V24.Code.Types.GitStatus -> Evergreen.V28.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V24.Code.Types.GitIdle ->
            Evergreen.V28.Code.Types.GitIdle

        Evergreen.V24.Code.Types.GitWorking w3_x0 ->
            Evergreen.V28.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V24.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V28.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V24.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V28.Code.Types.GitFailed w3_x0 w3_x1


migrate_TextInputMultiline_Model : Evergreen.V21.TextInputMultiline.Model -> Evergreen.V28.TextInputMultiline.Model
migrate_TextInputMultiline_Model old =
    { input = old.input
    , offset = Quantity.zero

    {- offset is new in version 28 -}
    , target = Quantity.zero

    {- target is new in version 28 -}
    , momentum = 0

    {- momentum is new in version 28 -}
    , bottom = Quantity.zero

    {- bottom is new in version 28 -}
    , goalX = old.goalX
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Ui_ViewportModel : Evergreen.V21.Ui.ViewportModel -> Evergreen.V28.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_TextInputMultiline_Style : Evergreen.V21.TextInputMultiline.Style -> Evergreen.V28.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = old.font
    , fontSize = old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_ButtonData : (old_id -> new_id) -> (old_lazy -> new_lazy) -> Evergreen.V21.Ui.ButtonData old_id old_lazy -> Evergreen.V28.Ui.ButtonData new_id new_lazy
migrate_Ui_ButtonData migrate_id migrate_lazy old =
    { id = migrate_id old.id
    , pad = migrate_Ui_Padding old.pad
    , style = migrate_Ui_Style old.style
    , borderAndFillFocus = migrate_Ui_Style old.borderAndFillFocus
    , borderAndFillHover = migrate_Ui_Style old.borderAndFillHover
    , cachedSize = old.cachedSize
    , inFront = List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) old.inFront
    }


migrate_Ui_Padding : Evergreen.V21.Ui.Padding -> Evergreen.V28.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V21.Ui.RowColumn -> Evergreen.V28.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V21.Ui.Style -> Evergreen.V28.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V21.Ui.NoBorderOrFill ->
            Evergreen.V28.Ui.NoBorderOrFill

        Evergreen.V21.Ui.BorderOnly w3_x0 ->
            Evergreen.V28.Ui.BorderOnly w3_x0

        Evergreen.V21.Ui.FillOnly w3_x0 ->
            Evergreen.V28.Ui.FillOnly w3_x0

        Evergreen.V21.Ui.BorderAndFill w3_x0 ->
            Evergreen.V28.Ui.BorderAndFill w3_x0

        Evergreen.V21.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V28.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportData : (old_id -> new_id) -> Evergreen.V21.Ui.ViewportData old_id -> Evergreen.V28.Ui.ViewportData new_id
migrate_Ui_ViewportData migrate_id old =
    { id = migrate_id old.id
    , viewportHeight = Quantity.unsafe (Quantity.unwrap old.viewportHeight)
    }


migrate_Code_Types_GitWork : Evergreen.V24.Code.Types.GitWork -> Evergreen.V28.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    }


migrate_Code_Types_GitStep : Evergreen.V24.Code.Types.GitStep -> Evergreen.V28.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V24.Code.Types.GettingBase ->
            Evergreen.V28.Code.Types.GettingBase

        Evergreen.V24.Code.Types.MakingTree ->
            Evergreen.V28.Code.Types.MakingTree

        Evergreen.V24.Code.Types.MakingCommit ->
            Evergreen.V28.Code.Types.MakingCommit

        Evergreen.V24.Code.Types.Pushing w3_x0 ->
            Evergreen.V28.Code.Types.Pushing w3_x0

        Evergreen.V24.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V28.Code.Types.MakingBranch w3_x0 w3_x1
