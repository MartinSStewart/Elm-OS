module Evergreen.Migrate.V32 exposing (model)

{-| How a Model saved by version 31 becomes one of version 32 (changed: Code.Types.ActionsStep, Code.Types.UiId, CodeEditor.Model, Main.Model; new: CodeEditor.Changes, History.Types.Detail, History.Types.Head, History.Types.Model; gone: History.Detail, History.Head, History.Model).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 32 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V29.BootInfo, Evergreen.V29.Bounds, Evergreen.V29.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V29.Code.Index, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V29.Paint, Evergreen.V29.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V30.TypeCheck, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 32 can still be called as `Evergreen.V32.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V29.CodeEditor
import Evergreen.V29.History
import Evergreen.V29.History.Types
import Evergreen.V29.Ui
import Evergreen.V31.Code
import Evergreen.V31.Code.Types
import Evergreen.V31.Main
import Evergreen.V31.UiId
import Evergreen.V32.Code
import Evergreen.V32.Code.Types
import Evergreen.V32.CodeEditor
import Evergreen.V32.History.Types
import Evergreen.V32.Main
import Evergreen.V32.Ui
import Evergreen.V32.UiId
import Quantity
import SeqDict


model : Evergreen.V31.Main.Model -> Evergreen.V32.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V31.Main.Model -> Evergreen.V32.Main.Model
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
    , paint = old.paint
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
    , inspected =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources })
            old.inspected
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = Evergreen.V32.History.Types.init

    {- was Evergreen.V29.History.Model, is History.Types.Model -}
    , modelViewer = old.modelViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = List.map migrate_Ui_Screenshot old.screenshots
    , testFacts = old.testFacts
    }


migrate_Code_Model : Evergreen.V31.Code.Model -> Evergreen.V32.Code.Model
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
    , actions = Maybe.map migrate_Code_Types_Actions old.actions
    }


migrate_Main_App : Evergreen.V31.Main.App -> Evergreen.V32.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V31.Main.AboutApp ->
            Evergreen.V32.Main.AboutApp

        Evergreen.V31.Main.NewsApp ->
            Evergreen.V32.Main.NewsApp

        Evergreen.V31.Main.HackerNewsApp ->
            Evergreen.V32.Main.HackerNewsApp

        Evergreen.V31.Main.EmailApp ->
            Evergreen.V32.Main.EmailApp

        Evergreen.V31.Main.WebViewerApp ->
            Evergreen.V32.Main.WebViewerApp

        Evergreen.V31.Main.AsciiCollabApp ->
            Evergreen.V32.Main.AsciiCollabApp

        Evergreen.V31.Main.CalculatorApp ->
            Evergreen.V32.Main.CalculatorApp

        Evergreen.V31.Main.TicTacToeApp ->
            Evergreen.V32.Main.TicTacToeApp

        Evergreen.V31.Main.PaintApp ->
            Evergreen.V32.Main.PaintApp

        Evergreen.V31.Main.EditorApp ->
            Evergreen.V32.Main.EditorApp

        Evergreen.V31.Main.CodeApp ->
            Evergreen.V32.Main.CodeApp

        Evergreen.V31.Main.ScreenshotViewerApp ->
            Evergreen.V32.Main.ScreenshotViewerApp

        Evergreen.V31.Main.InstallApp ->
            Evergreen.V32.Main.InstallApp

        Evergreen.V31.Main.HistoryApp ->
            Evergreen.V32.Main.HistoryApp

        Evergreen.V31.Main.ModelViewerApp ->
            Evergreen.V32.Main.ModelViewerApp

        Evergreen.V31.Main.DebugApp ->
            Evergreen.V32.Main.DebugApp

        Evergreen.V31.Main.NetworkApp ->
            Evergreen.V32.Main.NetworkApp

        Evergreen.V31.Main.WeatherApp ->
            Evergreen.V32.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V31.Main.PowerAction -> Evergreen.V32.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V31.Main.PowerOff ->
            Evergreen.V32.Main.PowerOff

        Evergreen.V31.Main.Restart ->
            Evergreen.V32.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V31.Main.ScreenshotPreview -> Evergreen.V32.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Ui_LazyCache : Evergreen.V29.Ui.LazyCache old_id -> Evergreen.V32.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V32.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V29.Ui.Model old_id -> Evergreen.V32.Ui.Model new_id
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


migrate_Ui_Screenshot : Evergreen.V29.Ui.Screenshot -> Evergreen.V32.Ui.Screenshot
migrate_Ui_Screenshot old =
    { time = old.time
    , uiState = migrate_Ui_Model identity old.uiState
    , uiScale = old.uiScale
    , screenshot = migrate_Ui_ElementFull identity identity old.screenshot
    }


migrate_Ui_Source : Evergreen.V29.Ui.Source -> Evergreen.V32.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_UiId : Evergreen.V31.UiId.UiId -> Evergreen.V32.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V31.UiId.About w3_x0 ->
            Evergreen.V32.UiId.About w3_x0

        Evergreen.V31.UiId.DebugInfo w3_x0 ->
            Evergreen.V32.UiId.DebugInfo w3_x0

        Evergreen.V31.UiId.Editor w3_x0 ->
            Evergreen.V32.UiId.Editor w3_x0

        Evergreen.V31.UiId.Weather w3_x0 ->
            Evergreen.V32.UiId.Weather w3_x0

        Evergreen.V31.UiId.NewsButton ->
            Evergreen.V32.UiId.NewsButton

        Evergreen.V31.UiId.CalculatorButton ->
            Evergreen.V32.UiId.CalculatorButton

        Evergreen.V31.UiId.TicTacToeButton ->
            Evergreen.V32.UiId.TicTacToeButton

        Evergreen.V31.UiId.PowerOffButton ->
            Evergreen.V32.UiId.PowerOffButton

        Evergreen.V31.UiId.RestartButton ->
            Evergreen.V32.UiId.RestartButton

        Evergreen.V31.UiId.ConfirmPowerButton ->
            Evergreen.V32.UiId.ConfirmPowerButton

        Evergreen.V31.UiId.CancelPowerButton ->
            Evergreen.V32.UiId.CancelPowerButton

        Evergreen.V31.UiId.BrightnessDownButton ->
            Evergreen.V32.UiId.BrightnessDownButton

        Evergreen.V31.UiId.BrightnessUpButton ->
            Evergreen.V32.UiId.BrightnessUpButton

        Evergreen.V31.UiId.Network w3_x0 ->
            Evergreen.V32.UiId.Network w3_x0

        Evergreen.V31.UiId.Calculator w3_x0 ->
            Evergreen.V32.UiId.Calculator w3_x0

        Evergreen.V31.UiId.TicTacToe w3_x0 ->
            Evergreen.V32.UiId.TicTacToe w3_x0

        Evergreen.V31.UiId.Paint w3_x0 ->
            Evergreen.V32.UiId.Paint w3_x0

        Evergreen.V31.UiId.Code w3_x0 ->
            Evergreen.V32.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V31.UiId.News w3_x0 ->
            Evergreen.V32.UiId.News w3_x0

        Evergreen.V31.UiId.HackerNews w3_x0 ->
            Evergreen.V32.UiId.HackerNews w3_x0

        Evergreen.V31.UiId.AsciiCollab w3_x0 ->
            Evergreen.V32.UiId.AsciiCollab w3_x0

        Evergreen.V31.UiId.Email w3_x0 ->
            Evergreen.V32.UiId.Email w3_x0

        Evergreen.V31.UiId.WebViewer w3_x0 ->
            Evergreen.V32.UiId.WebViewer w3_x0

        Evergreen.V31.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V32.UiId.ScreenshotViewer w3_x0

        Evergreen.V31.UiId.Install w3_x0 ->
            Evergreen.V32.UiId.Install w3_x0

        Evergreen.V31.UiId.History w3_x0 ->
            Evergreen.V32.UiId.History (migrate_History_Types_UiId w3_x0)

        Evergreen.V31.UiId.ModelViewer w3_x0 ->
            Evergreen.V32.UiId.ModelViewer w3_x0

        Evergreen.V31.UiId.Lazy w3_x0 ->
            Evergreen.V32.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_Code_Types_Actions : Evergreen.V31.Code.Types.Actions -> Evergreen.V32.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V31.Code.Types.BuildStatus -> Evergreen.V32.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V31.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V32.Code.Types.BuildRunning w3_x0

        Evergreen.V31.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V32.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V31.Code.Types.Built w3_x0 ->
            Evergreen.V32.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V31.Code.Types.Git -> Evergreen.V32.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V31.Code.Types.Place -> Evergreen.V32.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V31.Code.Types.UsageList -> Evergreen.V32.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Ui_ElementState : Evergreen.V29.Ui.ElementState -> Evergreen.V32.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V29.Ui.TextInputState w3_x0 ->
            Evergreen.V32.Ui.TextInputState w3_x0

        Evergreen.V29.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V32.Ui.TextInputMultilineState w3_x0

        Evergreen.V29.Ui.CodeEditorState w3_x0 ->
            Evergreen.V32.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V29.Ui.ViewportState w3_x0 ->
            Evergreen.V32.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V29.Ui.ButtonState w3_x0 ->
            Evergreen.V32.Ui.ButtonState w3_x0


migrate_Ui_ElementFull :
    (old_id -> new_id)
    -> (old_lazy -> new_lazy)
    -> Evergreen.V29.Ui.ElementFull old_id old_lazy
    -> Evergreen.V32.Ui.ElementFull new_id new_lazy
migrate_Ui_ElementFull migrate_id migrate_lazy old =
    case old of
        Evergreen.V29.Ui.TextInput w3_x0 ->
            Evergreen.V32.Ui.TextInput
                ((\w3_r1 -> { id = migrate_id w3_r1.id, style = w3_r1.style, isValid = w3_r1.isValid }) w3_x0)

        Evergreen.V29.Ui.TextInputMultiline w3_x0 ->
            Evergreen.V32.Ui.TextInputMultiline ((\w3_r1 -> { id = migrate_id w3_r1.id, style = w3_r1.style }) w3_x0)

        Evergreen.V29.Ui.CodeEditor w3_x0 ->
            Evergreen.V32.Ui.CodeEditor
                ((\w3_r1 ->
                    { id = migrate_id w3_r1.id
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V29.Ui.Text w3_x0 ->
            Evergreen.V32.Ui.Text
                ((\w3_r1 ->
                    { fontSize = w3_r1.fontSize
                    , segments = w3_r1.segments
                    , cachedSize = w3_r1.cachedSize
                    , linkId = Maybe.map migrate_id w3_r1.linkId
                    }
                 )
                    w3_x0
                )

        Evergreen.V29.Ui.Button w3_x0 w3_x1 ->
            Evergreen.V32.Ui.Button
                (migrate_Ui_ButtonData migrate_id migrate_lazy w3_x0)
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V29.Ui.Row w3_x0 w3_x1 ->
            Evergreen.V32.Ui.Row
                (migrate_Ui_RowColumn w3_x0)
                (List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) w3_x1)

        Evergreen.V29.Ui.Column w3_x0 w3_x1 ->
            Evergreen.V32.Ui.Column
                (migrate_Ui_RowColumn w3_x0)
                (List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) w3_x1)

        Evergreen.V29.Ui.Single w3_x0 w3_x1 ->
            Evergreen.V32.Ui.Single
                ((\w3_r1 ->
                    { pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , cachedSize = w3_r1.cachedSize
                    , id = Maybe.map migrate_id w3_r1.id
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V29.Ui.InFront w3_x0 w3_x1 ->
            Evergreen.V32.Ui.InFront
                w3_x0
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_ElementFull migrate_id migrate_lazy w3_t2_1 ))
                    w3_x1
                )

        Evergreen.V29.Ui.Quads w3_x0 ->
            Evergreen.V32.Ui.Quads w3_x0

        Evergreen.V29.Ui.Empty ->
            Evergreen.V32.Ui.Empty

        Evergreen.V29.Ui.Viewport w3_x0 w3_x1 ->
            Evergreen.V32.Ui.Viewport
                (migrate_Ui_ViewportData migrate_id w3_x0)
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V29.Ui.Lazy w3_x0 w3_x1 w3_x2 ->
            Evergreen.V32.Ui.Lazy
                (migrate_id w3_x0)
                (migrate_lazy w3_x1)
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x2)

        Evergreen.V29.Ui.Sourced w3_x0 w3_x1 ->
            Evergreen.V32.Ui.Sourced (migrate_Ui_Source w3_x0) (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)


migrate_Code_Types_UiId : Evergreen.V31.Code.Types.UiId -> Evergreen.V32.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V31.Code.Types.OpenButton ->
            Evergreen.V32.Code.Types.OpenButton

        Evergreen.V31.Code.Types.Window ->
            Evergreen.V32.Code.Types.Window

        Evergreen.V31.Code.Types.Input ->
            Evergreen.V32.Code.Types.Input

        Evergreen.V31.Code.Types.CloseButton ->
            Evergreen.V32.Code.Types.CloseButton

        Evergreen.V31.Code.Types.ModulesViewport ->
            Evergreen.V32.Code.Types.ModulesViewport

        Evergreen.V31.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V32.Code.Types.ModuleButton w3_x0

        Evergreen.V31.Code.Types.SaveButton ->
            Evergreen.V32.Code.Types.SaveButton

        Evergreen.V31.Code.Types.RevertButton ->
            Evergreen.V32.Code.Types.RevertButton

        Evergreen.V31.Code.Types.BuildButton ->
            Evergreen.V32.Code.Types.BuildButton

        Evergreen.V31.Code.Types.DeployedButton ->
            Evergreen.V32.Code.Types.DeployedButton

        Evergreen.V31.Code.Types.ErrorsCloseButton ->
            Evergreen.V32.Code.Types.ErrorsCloseButton

        Evergreen.V31.Code.Types.ErrorsViewport ->
            Evergreen.V32.Code.Types.ErrorsViewport

        Evergreen.V31.Code.Types.CommitButton ->
            Evergreen.V32.Code.Types.CommitButton

        Evergreen.V31.Code.Types.CommitCloseButton ->
            Evergreen.V32.Code.Types.CommitCloseButton

        Evergreen.V31.Code.Types.CommitViewport ->
            Evergreen.V32.Code.Types.CommitViewport

        Evergreen.V31.Code.Types.TokenInput ->
            Evergreen.V32.Code.Types.TokenInput

        Evergreen.V31.Code.Types.MessageInput ->
            Evergreen.V32.Code.Types.MessageInput

        Evergreen.V31.Code.Types.PushButton ->
            Evergreen.V32.Code.Types.PushButton

        Evergreen.V31.Code.Types.FindInput ->
            Evergreen.V32.Code.Types.FindInput

        Evergreen.V31.Code.Types.ReplaceInput ->
            Evergreen.V32.Code.Types.ReplaceInput

        Evergreen.V31.Code.Types.FindPreviousButton ->
            Evergreen.V32.Code.Types.FindPreviousButton

        Evergreen.V31.Code.Types.FindNextButton ->
            Evergreen.V32.Code.Types.FindNextButton

        Evergreen.V31.Code.Types.ReplaceButton ->
            Evergreen.V32.Code.Types.ReplaceButton

        Evergreen.V31.Code.Types.ReplaceAllButton ->
            Evergreen.V32.Code.Types.ReplaceAllButton

        Evergreen.V31.Code.Types.FindCloseButton ->
            Evergreen.V32.Code.Types.FindCloseButton

        Evergreen.V31.Code.Types.UsagesViewport ->
            Evergreen.V32.Code.Types.UsagesViewport

        Evergreen.V31.Code.Types.UsageButton w3_x0 ->
            Evergreen.V32.Code.Types.UsageButton w3_x0

        Evergreen.V31.Code.Types.UsagesCloseButton ->
            Evergreen.V32.Code.Types.UsagesCloseButton

        Evergreen.V31.Code.Types.ProblemsViewport ->
            Evergreen.V32.Code.Types.ProblemsViewport

        Evergreen.V31.Code.Types.ActionButton w3_x0 ->
            Evergreen.V32.Code.Types.ActionButton w3_x0

        Evergreen.V31.Code.Types.MoveTargetInput ->
            Evergreen.V32.Code.Types.MoveTargetInput

        Evergreen.V31.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V32.Code.Types.MoveTargetButton w3_x0


migrate_History_Types_UiId : Evergreen.V29.History.Types.UiId -> Evergreen.V32.History.Types.UiId
migrate_History_Types_UiId old =
    case old of
        Evergreen.V29.History.Types.OpenButton ->
            Evergreen.V32.History.Types.OpenButton

        Evergreen.V29.History.Types.CloseButton ->
            Evergreen.V32.History.Types.CloseButton

        Evergreen.V29.History.Types.RefreshButton ->
            Evergreen.V32.History.Types.RefreshButton

        Evergreen.V29.History.Types.PullButton ->
            Evergreen.V32.History.Types.PullButton

        Evergreen.V29.History.Types.ListViewport ->
            Evergreen.V32.History.Types.ListViewport

        Evergreen.V29.History.Types.RowButton w3_x0 ->
            Evergreen.V32.History.Types.RowButton w3_x0

        Evergreen.V29.History.Types.DetailViewport ->
            Evergreen.V32.History.Types.DetailViewport


migrate_UiId_LazyKey : Evergreen.V31.UiId.LazyKey -> Evergreen.V32.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V31.UiId.Restored ->
            Evergreen.V32.UiId.Restored


migrate_Code_Types_ActionsStep : Evergreen.V31.Code.Types.ActionsStep -> Evergreen.V32.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V31.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V32.Code.Types.ChoosingAction w3_x0

        Evergreen.V31.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V32.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V31.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V32.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V31.Code.Types.GitStatus -> Evergreen.V32.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V31.Code.Types.GitIdle ->
            Evergreen.V32.Code.Types.GitIdle

        Evergreen.V31.Code.Types.GitWorking w3_x0 ->
            Evergreen.V32.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V31.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V32.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V31.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V32.Code.Types.GitFailed w3_x0 w3_x1


migrate_CodeEditor_Model : Evergreen.V29.CodeEditor.Model -> Evergreen.V32.CodeEditor.Model
migrate_CodeEditor_Model old =
    { document = old.document
    , cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , lastClick = old.lastClick
    , revision = old.revision
    , nextRevision = old.nextRevision
    , savedRevision = old.savedRevision
    , offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , goalX = old.goalX
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    , changes =
        { revision = 0
        , key = ""
        , ranges = []
        }

    {- changes is new in version 32 -}
    }


migrate_Ui_ViewportModel : Evergreen.V29.Ui.ViewportModel -> Evergreen.V32.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_CodeEditor_Style : Evergreen.V29.CodeEditor.Style -> Evergreen.V32.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V29.CodeEditor.Underlines -> Evergreen.V32.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Ui_ButtonData :
    (old_id -> new_id)
    -> (old_lazy -> new_lazy)
    -> Evergreen.V29.Ui.ButtonData old_id old_lazy
    -> Evergreen.V32.Ui.ButtonData new_id new_lazy
migrate_Ui_ButtonData migrate_id migrate_lazy old =
    { id = migrate_id old.id
    , pad = migrate_Ui_Padding old.pad
    , style = migrate_Ui_Style old.style
    , borderAndFillFocus = migrate_Ui_Style old.borderAndFillFocus
    , borderAndFillHover = migrate_Ui_Style old.borderAndFillHover
    , cachedSize = old.cachedSize
    , inFront = List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) old.inFront
    }


migrate_Ui_Padding : Evergreen.V29.Ui.Padding -> Evergreen.V32.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V29.Ui.RowColumn -> Evergreen.V32.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V29.Ui.Style -> Evergreen.V32.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V29.Ui.NoBorderOrFill ->
            Evergreen.V32.Ui.NoBorderOrFill

        Evergreen.V29.Ui.BorderOnly w3_x0 ->
            Evergreen.V32.Ui.BorderOnly w3_x0

        Evergreen.V29.Ui.FillOnly w3_x0 ->
            Evergreen.V32.Ui.FillOnly w3_x0

        Evergreen.V29.Ui.BorderAndFill w3_x0 ->
            Evergreen.V32.Ui.BorderAndFill w3_x0

        Evergreen.V29.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V32.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportData :
    (old_id -> new_id)
    -> Evergreen.V29.Ui.ViewportData old_id
    -> Evergreen.V32.Ui.ViewportData new_id
migrate_Ui_ViewportData migrate_id old =
    { id = migrate_id old.id
    , viewportHeight = Quantity.unsafe (Quantity.unwrap old.viewportHeight)
    }


migrate_Code_Types_GitWork : Evergreen.V31.Code.Types.GitWork -> Evergreen.V32.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    }


migrate_CodeEditor_Step : Evergreen.V29.CodeEditor.Step -> Evergreen.V32.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    }


migrate_Code_Types_GitStep : Evergreen.V31.Code.Types.GitStep -> Evergreen.V32.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V31.Code.Types.GettingBase ->
            Evergreen.V32.Code.Types.GettingBase

        Evergreen.V31.Code.Types.MakingTree ->
            Evergreen.V32.Code.Types.MakingTree

        Evergreen.V31.Code.Types.MakingCommit ->
            Evergreen.V32.Code.Types.MakingCommit

        Evergreen.V31.Code.Types.Pushing w3_x0 ->
            Evergreen.V32.Code.Types.Pushing w3_x0

        Evergreen.V31.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V32.Code.Types.MakingBranch w3_x0 w3_x1


migrate_CodeEditor_Change : Evergreen.V29.CodeEditor.Change -> Evergreen.V32.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V29.CodeEditor.Selection -> Evergreen.V32.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }
