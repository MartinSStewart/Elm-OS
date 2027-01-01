module Evergreen.Migrate.V31 exposing (model)

{-| How a Model saved by version 30 becomes one of version 31 (changed: Code.Model, Code.Types.UiId; new: Code.Types.Actions, Code.Types.ActionsStep).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 31 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V29.BootInfo, Evergreen.V29.Bounds, Evergreen.V29.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V29.Code.Index, Evergreen.V29.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V29.History, Evergreen.V29.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V29.Paint, Evergreen.V29.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V30.TypeCheck, Evergreen.V29.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 31 can still be called as `Evergreen.V31.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V29.Code
import Evergreen.V29.Code.Types
import Evergreen.V29.Ui
import Evergreen.V29.UiId
import Evergreen.V30.Main
import Evergreen.V31.Code
import Evergreen.V31.Code.Types
import Evergreen.V31.Main
import Evergreen.V31.UiId
import Quantity
import SeqDict


model : Evergreen.V30.Main.Model -> Evergreen.V31.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V30.Main.Model -> Evergreen.V31.Main.Model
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
    , inspected = old.inspected
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    }


migrate_Code_Model : Evergreen.V29.Code.Model -> Evergreen.V31.Code.Model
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
    , actions = Nothing

    {- actions is new in version 31 -}
    }


migrate_Main_App : Evergreen.V30.Main.App -> Evergreen.V31.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V30.Main.AboutApp ->
            Evergreen.V31.Main.AboutApp

        Evergreen.V30.Main.NewsApp ->
            Evergreen.V31.Main.NewsApp

        Evergreen.V30.Main.HackerNewsApp ->
            Evergreen.V31.Main.HackerNewsApp

        Evergreen.V30.Main.EmailApp ->
            Evergreen.V31.Main.EmailApp

        Evergreen.V30.Main.WebViewerApp ->
            Evergreen.V31.Main.WebViewerApp

        Evergreen.V30.Main.AsciiCollabApp ->
            Evergreen.V31.Main.AsciiCollabApp

        Evergreen.V30.Main.CalculatorApp ->
            Evergreen.V31.Main.CalculatorApp

        Evergreen.V30.Main.TicTacToeApp ->
            Evergreen.V31.Main.TicTacToeApp

        Evergreen.V30.Main.PaintApp ->
            Evergreen.V31.Main.PaintApp

        Evergreen.V30.Main.EditorApp ->
            Evergreen.V31.Main.EditorApp

        Evergreen.V30.Main.CodeApp ->
            Evergreen.V31.Main.CodeApp

        Evergreen.V30.Main.ScreenshotViewerApp ->
            Evergreen.V31.Main.ScreenshotViewerApp

        Evergreen.V30.Main.InstallApp ->
            Evergreen.V31.Main.InstallApp

        Evergreen.V30.Main.HistoryApp ->
            Evergreen.V31.Main.HistoryApp

        Evergreen.V30.Main.ModelViewerApp ->
            Evergreen.V31.Main.ModelViewerApp

        Evergreen.V30.Main.DebugApp ->
            Evergreen.V31.Main.DebugApp

        Evergreen.V30.Main.NetworkApp ->
            Evergreen.V31.Main.NetworkApp

        Evergreen.V30.Main.WeatherApp ->
            Evergreen.V31.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V30.Main.PowerAction -> Evergreen.V31.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V30.Main.PowerOff ->
            Evergreen.V31.Main.PowerOff

        Evergreen.V30.Main.Restart ->
            Evergreen.V31.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V30.Main.ScreenshotPreview -> Evergreen.V31.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Ui_LazyCache : Evergreen.V29.Ui.LazyCache old_id -> Evergreen.V29.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V29.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V29.Ui.Model old_id -> Evergreen.V29.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList old.uiState))
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_UiId : Evergreen.V29.UiId.UiId -> Evergreen.V31.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V29.UiId.About w3_x0 ->
            Evergreen.V31.UiId.About w3_x0

        Evergreen.V29.UiId.DebugInfo w3_x0 ->
            Evergreen.V31.UiId.DebugInfo w3_x0

        Evergreen.V29.UiId.Editor w3_x0 ->
            Evergreen.V31.UiId.Editor w3_x0

        Evergreen.V29.UiId.Weather w3_x0 ->
            Evergreen.V31.UiId.Weather w3_x0

        Evergreen.V29.UiId.NewsButton ->
            Evergreen.V31.UiId.NewsButton

        Evergreen.V29.UiId.CalculatorButton ->
            Evergreen.V31.UiId.CalculatorButton

        Evergreen.V29.UiId.TicTacToeButton ->
            Evergreen.V31.UiId.TicTacToeButton

        Evergreen.V29.UiId.PowerOffButton ->
            Evergreen.V31.UiId.PowerOffButton

        Evergreen.V29.UiId.RestartButton ->
            Evergreen.V31.UiId.RestartButton

        Evergreen.V29.UiId.ConfirmPowerButton ->
            Evergreen.V31.UiId.ConfirmPowerButton

        Evergreen.V29.UiId.CancelPowerButton ->
            Evergreen.V31.UiId.CancelPowerButton

        Evergreen.V29.UiId.BrightnessDownButton ->
            Evergreen.V31.UiId.BrightnessDownButton

        Evergreen.V29.UiId.BrightnessUpButton ->
            Evergreen.V31.UiId.BrightnessUpButton

        Evergreen.V29.UiId.Network w3_x0 ->
            Evergreen.V31.UiId.Network w3_x0

        Evergreen.V29.UiId.Calculator w3_x0 ->
            Evergreen.V31.UiId.Calculator w3_x0

        Evergreen.V29.UiId.TicTacToe w3_x0 ->
            Evergreen.V31.UiId.TicTacToe w3_x0

        Evergreen.V29.UiId.Paint w3_x0 ->
            Evergreen.V31.UiId.Paint w3_x0

        Evergreen.V29.UiId.Code w3_x0 ->
            Evergreen.V31.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V29.UiId.News w3_x0 ->
            Evergreen.V31.UiId.News w3_x0

        Evergreen.V29.UiId.HackerNews w3_x0 ->
            Evergreen.V31.UiId.HackerNews w3_x0

        Evergreen.V29.UiId.AsciiCollab w3_x0 ->
            Evergreen.V31.UiId.AsciiCollab w3_x0

        Evergreen.V29.UiId.Email w3_x0 ->
            Evergreen.V31.UiId.Email w3_x0

        Evergreen.V29.UiId.WebViewer w3_x0 ->
            Evergreen.V31.UiId.WebViewer w3_x0

        Evergreen.V29.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V31.UiId.ScreenshotViewer w3_x0

        Evergreen.V29.UiId.Install w3_x0 ->
            Evergreen.V31.UiId.Install w3_x0

        Evergreen.V29.UiId.History w3_x0 ->
            Evergreen.V31.UiId.History w3_x0

        Evergreen.V29.UiId.ModelViewer w3_x0 ->
            Evergreen.V31.UiId.ModelViewer w3_x0

        Evergreen.V29.UiId.Lazy w3_x0 ->
            Evergreen.V31.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_Code_Types_BuildStatus : Evergreen.V29.Code.Types.BuildStatus -> Evergreen.V31.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V29.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V31.Code.Types.BuildRunning w3_x0

        Evergreen.V29.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V31.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V29.Code.Types.Built w3_x0 ->
            Evergreen.V31.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V29.Code.Types.Git -> Evergreen.V31.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V29.Code.Types.Place -> Evergreen.V31.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V29.Code.Types.UsageList -> Evergreen.V31.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Code_Types_UiId : Evergreen.V29.Code.Types.UiId -> Evergreen.V31.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V29.Code.Types.OpenButton ->
            Evergreen.V31.Code.Types.OpenButton

        Evergreen.V29.Code.Types.Window ->
            Evergreen.V31.Code.Types.Window

        Evergreen.V29.Code.Types.Input ->
            Evergreen.V31.Code.Types.Input

        Evergreen.V29.Code.Types.CloseButton ->
            Evergreen.V31.Code.Types.CloseButton

        Evergreen.V29.Code.Types.ModulesViewport ->
            Evergreen.V31.Code.Types.ModulesViewport

        Evergreen.V29.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V31.Code.Types.ModuleButton w3_x0

        Evergreen.V29.Code.Types.SaveButton ->
            Evergreen.V31.Code.Types.SaveButton

        Evergreen.V29.Code.Types.RevertButton ->
            Evergreen.V31.Code.Types.RevertButton

        Evergreen.V29.Code.Types.BuildButton ->
            Evergreen.V31.Code.Types.BuildButton

        Evergreen.V29.Code.Types.DeployedButton ->
            Evergreen.V31.Code.Types.DeployedButton

        Evergreen.V29.Code.Types.ErrorsCloseButton ->
            Evergreen.V31.Code.Types.ErrorsCloseButton

        Evergreen.V29.Code.Types.ErrorsViewport ->
            Evergreen.V31.Code.Types.ErrorsViewport

        Evergreen.V29.Code.Types.CommitButton ->
            Evergreen.V31.Code.Types.CommitButton

        Evergreen.V29.Code.Types.CommitCloseButton ->
            Evergreen.V31.Code.Types.CommitCloseButton

        Evergreen.V29.Code.Types.CommitViewport ->
            Evergreen.V31.Code.Types.CommitViewport

        Evergreen.V29.Code.Types.TokenInput ->
            Evergreen.V31.Code.Types.TokenInput

        Evergreen.V29.Code.Types.MessageInput ->
            Evergreen.V31.Code.Types.MessageInput

        Evergreen.V29.Code.Types.PushButton ->
            Evergreen.V31.Code.Types.PushButton

        Evergreen.V29.Code.Types.FindInput ->
            Evergreen.V31.Code.Types.FindInput

        Evergreen.V29.Code.Types.ReplaceInput ->
            Evergreen.V31.Code.Types.ReplaceInput

        Evergreen.V29.Code.Types.FindPreviousButton ->
            Evergreen.V31.Code.Types.FindPreviousButton

        Evergreen.V29.Code.Types.FindNextButton ->
            Evergreen.V31.Code.Types.FindNextButton

        Evergreen.V29.Code.Types.ReplaceButton ->
            Evergreen.V31.Code.Types.ReplaceButton

        Evergreen.V29.Code.Types.ReplaceAllButton ->
            Evergreen.V31.Code.Types.ReplaceAllButton

        Evergreen.V29.Code.Types.FindCloseButton ->
            Evergreen.V31.Code.Types.FindCloseButton

        Evergreen.V29.Code.Types.UsagesViewport ->
            Evergreen.V31.Code.Types.UsagesViewport

        Evergreen.V29.Code.Types.UsageButton w3_x0 ->
            Evergreen.V31.Code.Types.UsageButton w3_x0

        Evergreen.V29.Code.Types.UsagesCloseButton ->
            Evergreen.V31.Code.Types.UsagesCloseButton

        Evergreen.V29.Code.Types.ProblemsViewport ->
            Evergreen.V31.Code.Types.ProblemsViewport


migrate_UiId_LazyKey : Evergreen.V29.UiId.LazyKey -> Evergreen.V31.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V29.UiId.Restored ->
            Evergreen.V31.UiId.Restored


migrate_Code_Types_GitStatus : Evergreen.V29.Code.Types.GitStatus -> Evergreen.V31.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V29.Code.Types.GitIdle ->
            Evergreen.V31.Code.Types.GitIdle

        Evergreen.V29.Code.Types.GitWorking w3_x0 ->
            Evergreen.V31.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V29.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V31.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V29.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V31.Code.Types.GitFailed w3_x0 w3_x1


migrate_Code_Types_GitWork : Evergreen.V29.Code.Types.GitWork -> Evergreen.V31.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    }


migrate_Code_Types_GitStep : Evergreen.V29.Code.Types.GitStep -> Evergreen.V31.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V29.Code.Types.GettingBase ->
            Evergreen.V31.Code.Types.GettingBase

        Evergreen.V29.Code.Types.MakingTree ->
            Evergreen.V31.Code.Types.MakingTree

        Evergreen.V29.Code.Types.MakingCommit ->
            Evergreen.V31.Code.Types.MakingCommit

        Evergreen.V29.Code.Types.Pushing w3_x0 ->
            Evergreen.V31.Code.Types.Pushing w3_x0

        Evergreen.V29.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V31.Code.Types.MakingBranch w3_x0 w3_x1
