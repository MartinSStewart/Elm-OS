module Evergreen.Migrate.V34 exposing (model)

{-| How a Model saved by version 33 becomes one of version 34 (changed: Brightness.Model, Code.Types.Actions).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 34 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V29.BootInfo, Evergreen.V29.Bounds, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V29.Code.Index, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V29.Paint, Evergreen.V29.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V32.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 34 can still be called as `Evergreen.V34.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V29.Brightness
import Evergreen.V30.TypeCheck
import Evergreen.V32.Code.Types
import Evergreen.V32.Ui
import Evergreen.V33.Code
import Evergreen.V33.Main
import Evergreen.V33.UiId
import Evergreen.V34.Brightness
import Evergreen.V34.Code
import Evergreen.V34.Code.Types
import Evergreen.V34.Main
import Evergreen.V34.TypeCheck
import Evergreen.V34.UiId
import Quantity
import SeqDict


model : Evergreen.V33.Main.Model -> Evergreen.V34.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V33.Main.Model -> Evergreen.V34.Main.Model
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


migrate_Brightness_Model : Evergreen.V29.Brightness.Model -> Evergreen.V34.Brightness.Model
migrate_Brightness_Model old =
    { backlight = Maybe.map migrate_Brightness_Backlight old.backlight
    , level = old.level
    , lastAdjusted = Nothing

    {- lastAdjusted is new in version 34 -}
    }


migrate_Code_Model : Evergreen.V33.Code.Model -> Evergreen.V34.Code.Model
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
    , checkedOut = old.checkedOut
    , removed = old.removed
    }


migrate_Main_App : Evergreen.V33.Main.App -> Evergreen.V34.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V33.Main.AboutApp ->
            Evergreen.V34.Main.AboutApp

        Evergreen.V33.Main.NewsApp ->
            Evergreen.V34.Main.NewsApp

        Evergreen.V33.Main.HackerNewsApp ->
            Evergreen.V34.Main.HackerNewsApp

        Evergreen.V33.Main.EmailApp ->
            Evergreen.V34.Main.EmailApp

        Evergreen.V33.Main.WebViewerApp ->
            Evergreen.V34.Main.WebViewerApp

        Evergreen.V33.Main.AsciiCollabApp ->
            Evergreen.V34.Main.AsciiCollabApp

        Evergreen.V33.Main.CalculatorApp ->
            Evergreen.V34.Main.CalculatorApp

        Evergreen.V33.Main.TicTacToeApp ->
            Evergreen.V34.Main.TicTacToeApp

        Evergreen.V33.Main.PaintApp ->
            Evergreen.V34.Main.PaintApp

        Evergreen.V33.Main.EditorApp ->
            Evergreen.V34.Main.EditorApp

        Evergreen.V33.Main.CodeApp ->
            Evergreen.V34.Main.CodeApp

        Evergreen.V33.Main.ScreenshotViewerApp ->
            Evergreen.V34.Main.ScreenshotViewerApp

        Evergreen.V33.Main.InstallApp ->
            Evergreen.V34.Main.InstallApp

        Evergreen.V33.Main.HistoryApp ->
            Evergreen.V34.Main.HistoryApp

        Evergreen.V33.Main.ModelViewerApp ->
            Evergreen.V34.Main.ModelViewerApp

        Evergreen.V33.Main.DebugApp ->
            Evergreen.V34.Main.DebugApp

        Evergreen.V33.Main.NetworkApp ->
            Evergreen.V34.Main.NetworkApp

        Evergreen.V33.Main.WeatherApp ->
            Evergreen.V34.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V33.Main.PowerAction -> Evergreen.V34.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V33.Main.PowerOff ->
            Evergreen.V34.Main.PowerOff

        Evergreen.V33.Main.Restart ->
            Evergreen.V34.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V33.Main.ScreenshotPreview -> Evergreen.V34.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_TypeCheck_TypeCheckCache : Evergreen.V30.TypeCheck.TypeCheckCache -> Evergreen.V34.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V34.TypeCheck.emptyCache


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


migrate_UiId_UiId : Evergreen.V33.UiId.UiId -> Evergreen.V34.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V33.UiId.About w3_x0 ->
            Evergreen.V34.UiId.About w3_x0

        Evergreen.V33.UiId.DebugInfo w3_x0 ->
            Evergreen.V34.UiId.DebugInfo w3_x0

        Evergreen.V33.UiId.Editor w3_x0 ->
            Evergreen.V34.UiId.Editor w3_x0

        Evergreen.V33.UiId.Weather w3_x0 ->
            Evergreen.V34.UiId.Weather w3_x0

        Evergreen.V33.UiId.NewsButton ->
            Evergreen.V34.UiId.NewsButton

        Evergreen.V33.UiId.CalculatorButton ->
            Evergreen.V34.UiId.CalculatorButton

        Evergreen.V33.UiId.TicTacToeButton ->
            Evergreen.V34.UiId.TicTacToeButton

        Evergreen.V33.UiId.PowerOffButton ->
            Evergreen.V34.UiId.PowerOffButton

        Evergreen.V33.UiId.RestartButton ->
            Evergreen.V34.UiId.RestartButton

        Evergreen.V33.UiId.ConfirmPowerButton ->
            Evergreen.V34.UiId.ConfirmPowerButton

        Evergreen.V33.UiId.CancelPowerButton ->
            Evergreen.V34.UiId.CancelPowerButton

        Evergreen.V33.UiId.BrightnessDownButton ->
            Evergreen.V34.UiId.BrightnessDownButton

        Evergreen.V33.UiId.BrightnessUpButton ->
            Evergreen.V34.UiId.BrightnessUpButton

        Evergreen.V33.UiId.Network w3_x0 ->
            Evergreen.V34.UiId.Network w3_x0

        Evergreen.V33.UiId.Calculator w3_x0 ->
            Evergreen.V34.UiId.Calculator w3_x0

        Evergreen.V33.UiId.TicTacToe w3_x0 ->
            Evergreen.V34.UiId.TicTacToe w3_x0

        Evergreen.V33.UiId.Paint w3_x0 ->
            Evergreen.V34.UiId.Paint w3_x0

        Evergreen.V33.UiId.Code w3_x0 ->
            Evergreen.V34.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V33.UiId.News w3_x0 ->
            Evergreen.V34.UiId.News w3_x0

        Evergreen.V33.UiId.HackerNews w3_x0 ->
            Evergreen.V34.UiId.HackerNews w3_x0

        Evergreen.V33.UiId.AsciiCollab w3_x0 ->
            Evergreen.V34.UiId.AsciiCollab w3_x0

        Evergreen.V33.UiId.Email w3_x0 ->
            Evergreen.V34.UiId.Email w3_x0

        Evergreen.V33.UiId.WebViewer w3_x0 ->
            Evergreen.V34.UiId.WebViewer w3_x0

        Evergreen.V33.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V34.UiId.ScreenshotViewer w3_x0

        Evergreen.V33.UiId.Install w3_x0 ->
            Evergreen.V34.UiId.Install w3_x0

        Evergreen.V33.UiId.History w3_x0 ->
            Evergreen.V34.UiId.History w3_x0

        Evergreen.V33.UiId.ModelViewer w3_x0 ->
            Evergreen.V34.UiId.ModelViewer w3_x0

        Evergreen.V33.UiId.Lazy w3_x0 ->
            Evergreen.V34.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_Brightness_Backlight : Evergreen.V29.Brightness.Backlight -> Evergreen.V34.Brightness.Backlight
migrate_Brightness_Backlight old =
    { path = old.path
    , max = old.max
    }


migrate_Code_Types_Actions : Evergreen.V32.Code.Types.Actions -> Evergreen.V34.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = False

    {- unannotated is new in version 34 -}
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V32.Code.Types.BuildStatus -> Evergreen.V34.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V32.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V34.Code.Types.BuildRunning w3_x0

        Evergreen.V32.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V34.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V32.Code.Types.Built w3_x0 ->
            Evergreen.V34.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V32.Code.Types.Git -> Evergreen.V34.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V32.Code.Types.Place -> Evergreen.V34.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V32.Code.Types.UsageList -> Evergreen.V34.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Code_Types_UiId : Evergreen.V32.Code.Types.UiId -> Evergreen.V34.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V32.Code.Types.OpenButton ->
            Evergreen.V34.Code.Types.OpenButton

        Evergreen.V32.Code.Types.Window ->
            Evergreen.V34.Code.Types.Window

        Evergreen.V32.Code.Types.Input ->
            Evergreen.V34.Code.Types.Input

        Evergreen.V32.Code.Types.CloseButton ->
            Evergreen.V34.Code.Types.CloseButton

        Evergreen.V32.Code.Types.ModulesViewport ->
            Evergreen.V34.Code.Types.ModulesViewport

        Evergreen.V32.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V34.Code.Types.ModuleButton w3_x0

        Evergreen.V32.Code.Types.SaveButton ->
            Evergreen.V34.Code.Types.SaveButton

        Evergreen.V32.Code.Types.RevertButton ->
            Evergreen.V34.Code.Types.RevertButton

        Evergreen.V32.Code.Types.BuildButton ->
            Evergreen.V34.Code.Types.BuildButton

        Evergreen.V32.Code.Types.DeployedButton ->
            Evergreen.V34.Code.Types.DeployedButton

        Evergreen.V32.Code.Types.ErrorsCloseButton ->
            Evergreen.V34.Code.Types.ErrorsCloseButton

        Evergreen.V32.Code.Types.ErrorsViewport ->
            Evergreen.V34.Code.Types.ErrorsViewport

        Evergreen.V32.Code.Types.CommitButton ->
            Evergreen.V34.Code.Types.CommitButton

        Evergreen.V32.Code.Types.CommitCloseButton ->
            Evergreen.V34.Code.Types.CommitCloseButton

        Evergreen.V32.Code.Types.CommitViewport ->
            Evergreen.V34.Code.Types.CommitViewport

        Evergreen.V32.Code.Types.TokenInput ->
            Evergreen.V34.Code.Types.TokenInput

        Evergreen.V32.Code.Types.MessageInput ->
            Evergreen.V34.Code.Types.MessageInput

        Evergreen.V32.Code.Types.PushButton ->
            Evergreen.V34.Code.Types.PushButton

        Evergreen.V32.Code.Types.FindInput ->
            Evergreen.V34.Code.Types.FindInput

        Evergreen.V32.Code.Types.ReplaceInput ->
            Evergreen.V34.Code.Types.ReplaceInput

        Evergreen.V32.Code.Types.FindPreviousButton ->
            Evergreen.V34.Code.Types.FindPreviousButton

        Evergreen.V32.Code.Types.FindNextButton ->
            Evergreen.V34.Code.Types.FindNextButton

        Evergreen.V32.Code.Types.ReplaceButton ->
            Evergreen.V34.Code.Types.ReplaceButton

        Evergreen.V32.Code.Types.ReplaceAllButton ->
            Evergreen.V34.Code.Types.ReplaceAllButton

        Evergreen.V32.Code.Types.FindCloseButton ->
            Evergreen.V34.Code.Types.FindCloseButton

        Evergreen.V32.Code.Types.UsagesViewport ->
            Evergreen.V34.Code.Types.UsagesViewport

        Evergreen.V32.Code.Types.UsageButton w3_x0 ->
            Evergreen.V34.Code.Types.UsageButton w3_x0

        Evergreen.V32.Code.Types.UsagesCloseButton ->
            Evergreen.V34.Code.Types.UsagesCloseButton

        Evergreen.V32.Code.Types.ProblemsViewport ->
            Evergreen.V34.Code.Types.ProblemsViewport

        Evergreen.V32.Code.Types.ActionButton w3_x0 ->
            Evergreen.V34.Code.Types.ActionButton w3_x0

        Evergreen.V32.Code.Types.MoveTargetInput ->
            Evergreen.V34.Code.Types.MoveTargetInput

        Evergreen.V32.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V34.Code.Types.MoveTargetButton w3_x0

        Evergreen.V32.Code.Types.RenameInput ->
            Evergreen.V34.Code.Types.RenameInput


migrate_UiId_LazyKey : Evergreen.V33.UiId.LazyKey -> Evergreen.V34.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V33.UiId.Restored ->
            Evergreen.V34.UiId.Restored


migrate_Code_Types_ActionsStep : Evergreen.V32.Code.Types.ActionsStep -> Evergreen.V34.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V32.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V34.Code.Types.ChoosingAction w3_x0

        Evergreen.V32.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V34.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V32.Code.Types.Renaming ->
            Evergreen.V34.Code.Types.Renaming

        Evergreen.V32.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V34.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V32.Code.Types.GitStatus -> Evergreen.V34.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V32.Code.Types.GitIdle ->
            Evergreen.V34.Code.Types.GitIdle

        Evergreen.V32.Code.Types.GitWorking w3_x0 ->
            Evergreen.V34.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V32.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V34.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V32.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V34.Code.Types.GitFailed w3_x0 w3_x1


migrate_Code_Types_GitWork : Evergreen.V32.Code.Types.GitWork -> Evergreen.V34.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    }


migrate_Code_Types_GitStep : Evergreen.V32.Code.Types.GitStep -> Evergreen.V34.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V32.Code.Types.GettingBase ->
            Evergreen.V34.Code.Types.GettingBase

        Evergreen.V32.Code.Types.MakingTree ->
            Evergreen.V34.Code.Types.MakingTree

        Evergreen.V32.Code.Types.MakingCommit ->
            Evergreen.V34.Code.Types.MakingCommit

        Evergreen.V32.Code.Types.Pushing w3_x0 ->
            Evergreen.V34.Code.Types.Pushing w3_x0

        Evergreen.V32.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V34.Code.Types.MakingBranch w3_x0 w3_x1
