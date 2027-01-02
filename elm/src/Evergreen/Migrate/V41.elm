module Evergreen.Migrate.V41 exposing (model)

{-| How a Model saved by version 40 becomes one of version 41 (changed: Code.Model, Code.Types.UiId, Main.Model, UiId.UiId; new: SoundVolume.Model).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 41 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V38.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V40.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V40.MidiViewer.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V38.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V32.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types, Evergreen.V39.Workers.
A function of version 41 can still be called as `Evergreen.V41.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V32.Ui
import Evergreen.V34.Code
import Evergreen.V34.Code.Types
import Evergreen.V40.Main
import Evergreen.V40.UiId
import Evergreen.V41.Code
import Evergreen.V41.Code.Types
import Evergreen.V41.Main
import Evergreen.V41.UiId
import Quantity
import SeqDict


model : Evergreen.V40.Main.Model -> Evergreen.V41.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V40.Main.Model -> Evergreen.V41.Main.Model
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
    , sleeps = old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume =
        { -- 0 to 1
          level = 1
        , muted = False

        -- When a key or button last changed it, for the on-screen slider and the fade.
        , lastAdjusted = Nothing

        -- What samples were scaled by before that change, to fade from.
        , gainBefore = 0
        }

    {- volume is new in version 41 -}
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
    , midiViewer = old.midiViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    }


migrate_Code_Model : Evergreen.V34.Code.Model -> Evergreen.V41.Code.Model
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
    , moduleSearch = Nothing

    {- moduleSearch is new in version 41 -}
    , lastShift = Nothing

    {- lastShift is new in version 41 -}
    , usages = Maybe.map migrate_Code_Types_UsageList old.usages
    , actions = Maybe.map migrate_Code_Types_Actions old.actions
    , checkedOut = old.checkedOut
    , removed = old.removed
    }


migrate_Main_App : Evergreen.V40.Main.App -> Evergreen.V41.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V40.Main.AboutApp ->
            Evergreen.V41.Main.AboutApp

        Evergreen.V40.Main.NewsApp ->
            Evergreen.V41.Main.NewsApp

        Evergreen.V40.Main.HackerNewsApp ->
            Evergreen.V41.Main.HackerNewsApp

        Evergreen.V40.Main.EmailApp ->
            Evergreen.V41.Main.EmailApp

        Evergreen.V40.Main.WebViewerApp ->
            Evergreen.V41.Main.WebViewerApp

        Evergreen.V40.Main.AsciiCollabApp ->
            Evergreen.V41.Main.AsciiCollabApp

        Evergreen.V40.Main.CalculatorApp ->
            Evergreen.V41.Main.CalculatorApp

        Evergreen.V40.Main.TicTacToeApp ->
            Evergreen.V41.Main.TicTacToeApp

        Evergreen.V40.Main.PaintApp ->
            Evergreen.V41.Main.PaintApp

        Evergreen.V40.Main.EditorApp ->
            Evergreen.V41.Main.EditorApp

        Evergreen.V40.Main.CodeApp ->
            Evergreen.V41.Main.CodeApp

        Evergreen.V40.Main.ScreenshotViewerApp ->
            Evergreen.V41.Main.ScreenshotViewerApp

        Evergreen.V40.Main.InstallApp ->
            Evergreen.V41.Main.InstallApp

        Evergreen.V40.Main.HistoryApp ->
            Evergreen.V41.Main.HistoryApp

        Evergreen.V40.Main.ModelViewerApp ->
            Evergreen.V41.Main.ModelViewerApp

        Evergreen.V40.Main.MidiViewerApp ->
            Evergreen.V41.Main.MidiViewerApp

        Evergreen.V40.Main.DebugApp ->
            Evergreen.V41.Main.DebugApp

        Evergreen.V40.Main.NetworkApp ->
            Evergreen.V41.Main.NetworkApp

        Evergreen.V40.Main.WeatherApp ->
            Evergreen.V41.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V40.Main.PowerAction -> Evergreen.V41.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V40.Main.PowerOff ->
            Evergreen.V41.Main.PowerOff

        Evergreen.V40.Main.Restart ->
            Evergreen.V41.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V40.Main.ScreenshotPreview -> Evergreen.V41.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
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


migrate_UiId_UiId : Evergreen.V40.UiId.UiId -> Evergreen.V41.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V40.UiId.About w3_x0 ->
            Evergreen.V41.UiId.About w3_x0

        Evergreen.V40.UiId.DebugInfo w3_x0 ->
            Evergreen.V41.UiId.DebugInfo w3_x0

        Evergreen.V40.UiId.Editor w3_x0 ->
            Evergreen.V41.UiId.Editor w3_x0

        Evergreen.V40.UiId.Weather w3_x0 ->
            Evergreen.V41.UiId.Weather w3_x0

        Evergreen.V40.UiId.NewsButton ->
            Evergreen.V41.UiId.NewsButton

        Evergreen.V40.UiId.CalculatorButton ->
            Evergreen.V41.UiId.CalculatorButton

        Evergreen.V40.UiId.TicTacToeButton ->
            Evergreen.V41.UiId.TicTacToeButton

        Evergreen.V40.UiId.PowerOffButton ->
            Evergreen.V41.UiId.PowerOffButton

        Evergreen.V40.UiId.RestartButton ->
            Evergreen.V41.UiId.RestartButton

        Evergreen.V40.UiId.ConfirmPowerButton ->
            Evergreen.V41.UiId.ConfirmPowerButton

        Evergreen.V40.UiId.CancelPowerButton ->
            Evergreen.V41.UiId.CancelPowerButton

        Evergreen.V40.UiId.BrightnessDownButton ->
            Evergreen.V41.UiId.BrightnessDownButton

        Evergreen.V40.UiId.BrightnessUpButton ->
            Evergreen.V41.UiId.BrightnessUpButton

        Evergreen.V40.UiId.TestSoundButton ->
            Evergreen.V41.UiId.TestSoundButton

        Evergreen.V40.UiId.Network w3_x0 ->
            Evergreen.V41.UiId.Network w3_x0

        Evergreen.V40.UiId.Calculator w3_x0 ->
            Evergreen.V41.UiId.Calculator w3_x0

        Evergreen.V40.UiId.TicTacToe w3_x0 ->
            Evergreen.V41.UiId.TicTacToe w3_x0

        Evergreen.V40.UiId.Paint w3_x0 ->
            Evergreen.V41.UiId.Paint w3_x0

        Evergreen.V40.UiId.Code w3_x0 ->
            Evergreen.V41.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V40.UiId.News w3_x0 ->
            Evergreen.V41.UiId.News w3_x0

        Evergreen.V40.UiId.HackerNews w3_x0 ->
            Evergreen.V41.UiId.HackerNews w3_x0

        Evergreen.V40.UiId.AsciiCollab w3_x0 ->
            Evergreen.V41.UiId.AsciiCollab w3_x0

        Evergreen.V40.UiId.Email w3_x0 ->
            Evergreen.V41.UiId.Email w3_x0

        Evergreen.V40.UiId.WebViewer w3_x0 ->
            Evergreen.V41.UiId.WebViewer w3_x0

        Evergreen.V40.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V41.UiId.ScreenshotViewer w3_x0

        Evergreen.V40.UiId.Install w3_x0 ->
            Evergreen.V41.UiId.Install w3_x0

        Evergreen.V40.UiId.History w3_x0 ->
            Evergreen.V41.UiId.History w3_x0

        Evergreen.V40.UiId.ModelViewer w3_x0 ->
            Evergreen.V41.UiId.ModelViewer w3_x0

        Evergreen.V40.UiId.MidiViewer w3_x0 ->
            Evergreen.V41.UiId.MidiViewer w3_x0

        Evergreen.V40.UiId.Lazy w3_x0 ->
            Evergreen.V41.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_Code_Types_Actions : Evergreen.V34.Code.Types.Actions -> Evergreen.V41.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V34.Code.Types.BuildStatus -> Evergreen.V41.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V34.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V41.Code.Types.BuildRunning w3_x0

        Evergreen.V34.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V41.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V34.Code.Types.Built w3_x0 ->
            Evergreen.V41.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V34.Code.Types.Git -> Evergreen.V41.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V34.Code.Types.Place -> Evergreen.V41.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V34.Code.Types.UsageList -> Evergreen.V41.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Code_Types_UiId : Evergreen.V34.Code.Types.UiId -> Evergreen.V41.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V34.Code.Types.OpenButton ->
            Evergreen.V41.Code.Types.OpenButton

        Evergreen.V34.Code.Types.Window ->
            Evergreen.V41.Code.Types.Window

        Evergreen.V34.Code.Types.Input ->
            Evergreen.V41.Code.Types.Input

        Evergreen.V34.Code.Types.CloseButton ->
            Evergreen.V41.Code.Types.CloseButton

        Evergreen.V34.Code.Types.ModulesViewport ->
            Evergreen.V41.Code.Types.ModulesViewport

        Evergreen.V34.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V41.Code.Types.ModuleButton w3_x0

        Evergreen.V34.Code.Types.SaveButton ->
            Evergreen.V41.Code.Types.SaveButton

        Evergreen.V34.Code.Types.RevertButton ->
            Evergreen.V41.Code.Types.RevertButton

        Evergreen.V34.Code.Types.BuildButton ->
            Evergreen.V41.Code.Types.BuildButton

        Evergreen.V34.Code.Types.DeployedButton ->
            Evergreen.V41.Code.Types.DeployedButton

        Evergreen.V34.Code.Types.ErrorsCloseButton ->
            Evergreen.V41.Code.Types.ErrorsCloseButton

        Evergreen.V34.Code.Types.ErrorsViewport ->
            Evergreen.V41.Code.Types.ErrorsViewport

        Evergreen.V34.Code.Types.CommitButton ->
            Evergreen.V41.Code.Types.CommitButton

        Evergreen.V34.Code.Types.CommitCloseButton ->
            Evergreen.V41.Code.Types.CommitCloseButton

        Evergreen.V34.Code.Types.CommitViewport ->
            Evergreen.V41.Code.Types.CommitViewport

        Evergreen.V34.Code.Types.TokenInput ->
            Evergreen.V41.Code.Types.TokenInput

        Evergreen.V34.Code.Types.MessageInput ->
            Evergreen.V41.Code.Types.MessageInput

        Evergreen.V34.Code.Types.PushButton ->
            Evergreen.V41.Code.Types.PushButton

        Evergreen.V34.Code.Types.FindInput ->
            Evergreen.V41.Code.Types.FindInput

        Evergreen.V34.Code.Types.ReplaceInput ->
            Evergreen.V41.Code.Types.ReplaceInput

        Evergreen.V34.Code.Types.FindPreviousButton ->
            Evergreen.V41.Code.Types.FindPreviousButton

        Evergreen.V34.Code.Types.FindNextButton ->
            Evergreen.V41.Code.Types.FindNextButton

        Evergreen.V34.Code.Types.ReplaceButton ->
            Evergreen.V41.Code.Types.ReplaceButton

        Evergreen.V34.Code.Types.ReplaceAllButton ->
            Evergreen.V41.Code.Types.ReplaceAllButton

        Evergreen.V34.Code.Types.FindCloseButton ->
            Evergreen.V41.Code.Types.FindCloseButton

        Evergreen.V34.Code.Types.UsagesViewport ->
            Evergreen.V41.Code.Types.UsagesViewport

        Evergreen.V34.Code.Types.UsageButton w3_x0 ->
            Evergreen.V41.Code.Types.UsageButton w3_x0

        Evergreen.V34.Code.Types.UsagesCloseButton ->
            Evergreen.V41.Code.Types.UsagesCloseButton

        Evergreen.V34.Code.Types.ProblemsViewport ->
            Evergreen.V41.Code.Types.ProblemsViewport

        Evergreen.V34.Code.Types.ActionButton w3_x0 ->
            Evergreen.V41.Code.Types.ActionButton w3_x0

        Evergreen.V34.Code.Types.MoveTargetInput ->
            Evergreen.V41.Code.Types.MoveTargetInput

        Evergreen.V34.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V41.Code.Types.MoveTargetButton w3_x0

        Evergreen.V34.Code.Types.RenameInput ->
            Evergreen.V41.Code.Types.RenameInput


migrate_UiId_LazyKey : Evergreen.V40.UiId.LazyKey -> Evergreen.V41.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V40.UiId.Restored ->
            Evergreen.V41.UiId.Restored


migrate_Code_Types_ActionsStep : Evergreen.V34.Code.Types.ActionsStep -> Evergreen.V41.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V34.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V41.Code.Types.ChoosingAction w3_x0

        Evergreen.V34.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V41.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V34.Code.Types.Renaming ->
            Evergreen.V41.Code.Types.Renaming

        Evergreen.V34.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V41.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V34.Code.Types.GitStatus -> Evergreen.V41.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V34.Code.Types.GitIdle ->
            Evergreen.V41.Code.Types.GitIdle

        Evergreen.V34.Code.Types.GitWorking w3_x0 ->
            Evergreen.V41.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V34.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V41.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V34.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V41.Code.Types.GitFailed w3_x0 w3_x1


migrate_Code_Types_GitWork : Evergreen.V34.Code.Types.GitWork -> Evergreen.V41.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    }


migrate_Code_Types_GitStep : Evergreen.V34.Code.Types.GitStep -> Evergreen.V41.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V34.Code.Types.GettingBase ->
            Evergreen.V41.Code.Types.GettingBase

        Evergreen.V34.Code.Types.MakingTree ->
            Evergreen.V41.Code.Types.MakingTree

        Evergreen.V34.Code.Types.MakingCommit ->
            Evergreen.V41.Code.Types.MakingCommit

        Evergreen.V34.Code.Types.Pushing w3_x0 ->
            Evergreen.V41.Code.Types.Pushing w3_x0

        Evergreen.V34.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V41.Code.Types.MakingBranch w3_x0 w3_x1
