module Evergreen.Migrate.V33 exposing (model)

{-| How a Model saved by version 32 becomes one of version 33 (changed: Code.Model, History.Types.Model, History.Types.UiId; new: History.Types.Checkout).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 33 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V29.BootInfo, Evergreen.V29.Bounds, Evergreen.V29.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V29.Code.Index, Evergreen.V32.Code.Types, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V29.Paint, Evergreen.V29.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V30.TypeCheck, Evergreen.V32.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types.
A function of version 33 can still be called as `Evergreen.V33.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V32.Code
import Evergreen.V32.History.Types
import Evergreen.V32.Main
import Evergreen.V32.Ui
import Evergreen.V32.UiId
import Evergreen.V33.Code
import Evergreen.V33.History.Types
import Evergreen.V33.Main
import Evergreen.V33.UiId
import Quantity
import SeqDict


model : Evergreen.V32.Main.Model -> Evergreen.V33.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V32.Main.Model -> Evergreen.V33.Main.Model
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
    , history = migrate_History_Types_Model old.history
    , modelViewer = old.modelViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    }


migrate_Code_Model : Evergreen.V32.Code.Model -> Evergreen.V33.Code.Model
migrate_Code_Model old =
    { isOpen = old.isOpen
    , local = old.local
    , module_ = old.module_
    , saved = old.saved
    , build = old.build
    , showErrors = old.showErrors
    , committing = old.committing
    , git = old.git
    , finding = old.finding
    , back = old.back
    , forward = old.forward
    , lastPlace = old.lastPlace
    , usages = old.usages
    , actions = old.actions
    , checkedOut = Nothing

    {- checkedOut is new in version 33 -}
    , removed = []

    {- removed is new in version 33 -}
    }


migrate_History_Types_Model : Evergreen.V32.History.Types.Model -> Evergreen.V33.History.Types.Model
migrate_History_Types_Model old =
    { isOpen = old.isOpen
    , generation = old.generation
    , waiting = old.waiting
    , heads = List.map migrate_History_Types_Head old.heads
    , commits = SeqDict.map (\_ -> migrate_History_Types_Commit) old.commits
    , error = old.error
    , selected = old.selected
    , details = SeqDict.map (\_ -> migrate_History_Types_Detail) old.details
    , baseCommit = old.baseCommit
    , bases = old.bases
    , baseGeneration = old.baseGeneration
    , baseWaiting = old.baseWaiting
    , asked = old.asked
    , checkout = Nothing

    {- checkout is new in version 33 -}
    }


migrate_Main_App : Evergreen.V32.Main.App -> Evergreen.V33.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V32.Main.AboutApp ->
            Evergreen.V33.Main.AboutApp

        Evergreen.V32.Main.NewsApp ->
            Evergreen.V33.Main.NewsApp

        Evergreen.V32.Main.HackerNewsApp ->
            Evergreen.V33.Main.HackerNewsApp

        Evergreen.V32.Main.EmailApp ->
            Evergreen.V33.Main.EmailApp

        Evergreen.V32.Main.WebViewerApp ->
            Evergreen.V33.Main.WebViewerApp

        Evergreen.V32.Main.AsciiCollabApp ->
            Evergreen.V33.Main.AsciiCollabApp

        Evergreen.V32.Main.CalculatorApp ->
            Evergreen.V33.Main.CalculatorApp

        Evergreen.V32.Main.TicTacToeApp ->
            Evergreen.V33.Main.TicTacToeApp

        Evergreen.V32.Main.PaintApp ->
            Evergreen.V33.Main.PaintApp

        Evergreen.V32.Main.EditorApp ->
            Evergreen.V33.Main.EditorApp

        Evergreen.V32.Main.CodeApp ->
            Evergreen.V33.Main.CodeApp

        Evergreen.V32.Main.ScreenshotViewerApp ->
            Evergreen.V33.Main.ScreenshotViewerApp

        Evergreen.V32.Main.InstallApp ->
            Evergreen.V33.Main.InstallApp

        Evergreen.V32.Main.HistoryApp ->
            Evergreen.V33.Main.HistoryApp

        Evergreen.V32.Main.ModelViewerApp ->
            Evergreen.V33.Main.ModelViewerApp

        Evergreen.V32.Main.DebugApp ->
            Evergreen.V33.Main.DebugApp

        Evergreen.V32.Main.NetworkApp ->
            Evergreen.V33.Main.NetworkApp

        Evergreen.V32.Main.WeatherApp ->
            Evergreen.V33.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V32.Main.PowerAction -> Evergreen.V33.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V32.Main.PowerOff ->
            Evergreen.V33.Main.PowerOff

        Evergreen.V32.Main.Restart ->
            Evergreen.V33.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V32.Main.ScreenshotPreview -> Evergreen.V33.Main.ScreenshotPreview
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


migrate_UiId_UiId : Evergreen.V32.UiId.UiId -> Evergreen.V33.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V32.UiId.About w3_x0 ->
            Evergreen.V33.UiId.About w3_x0

        Evergreen.V32.UiId.DebugInfo w3_x0 ->
            Evergreen.V33.UiId.DebugInfo w3_x0

        Evergreen.V32.UiId.Editor w3_x0 ->
            Evergreen.V33.UiId.Editor w3_x0

        Evergreen.V32.UiId.Weather w3_x0 ->
            Evergreen.V33.UiId.Weather w3_x0

        Evergreen.V32.UiId.NewsButton ->
            Evergreen.V33.UiId.NewsButton

        Evergreen.V32.UiId.CalculatorButton ->
            Evergreen.V33.UiId.CalculatorButton

        Evergreen.V32.UiId.TicTacToeButton ->
            Evergreen.V33.UiId.TicTacToeButton

        Evergreen.V32.UiId.PowerOffButton ->
            Evergreen.V33.UiId.PowerOffButton

        Evergreen.V32.UiId.RestartButton ->
            Evergreen.V33.UiId.RestartButton

        Evergreen.V32.UiId.ConfirmPowerButton ->
            Evergreen.V33.UiId.ConfirmPowerButton

        Evergreen.V32.UiId.CancelPowerButton ->
            Evergreen.V33.UiId.CancelPowerButton

        Evergreen.V32.UiId.BrightnessDownButton ->
            Evergreen.V33.UiId.BrightnessDownButton

        Evergreen.V32.UiId.BrightnessUpButton ->
            Evergreen.V33.UiId.BrightnessUpButton

        Evergreen.V32.UiId.Network w3_x0 ->
            Evergreen.V33.UiId.Network w3_x0

        Evergreen.V32.UiId.Calculator w3_x0 ->
            Evergreen.V33.UiId.Calculator w3_x0

        Evergreen.V32.UiId.TicTacToe w3_x0 ->
            Evergreen.V33.UiId.TicTacToe w3_x0

        Evergreen.V32.UiId.Paint w3_x0 ->
            Evergreen.V33.UiId.Paint w3_x0

        Evergreen.V32.UiId.Code w3_x0 ->
            Evergreen.V33.UiId.Code w3_x0

        Evergreen.V32.UiId.News w3_x0 ->
            Evergreen.V33.UiId.News w3_x0

        Evergreen.V32.UiId.HackerNews w3_x0 ->
            Evergreen.V33.UiId.HackerNews w3_x0

        Evergreen.V32.UiId.AsciiCollab w3_x0 ->
            Evergreen.V33.UiId.AsciiCollab w3_x0

        Evergreen.V32.UiId.Email w3_x0 ->
            Evergreen.V33.UiId.Email w3_x0

        Evergreen.V32.UiId.WebViewer w3_x0 ->
            Evergreen.V33.UiId.WebViewer w3_x0

        Evergreen.V32.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V33.UiId.ScreenshotViewer w3_x0

        Evergreen.V32.UiId.Install w3_x0 ->
            Evergreen.V33.UiId.Install w3_x0

        Evergreen.V32.UiId.History w3_x0 ->
            Evergreen.V33.UiId.History (migrate_History_Types_UiId w3_x0)

        Evergreen.V32.UiId.ModelViewer w3_x0 ->
            Evergreen.V33.UiId.ModelViewer w3_x0

        Evergreen.V32.UiId.Lazy w3_x0 ->
            Evergreen.V33.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_History_Types_Commit : Evergreen.V32.History.Types.Commit -> Evergreen.V33.History.Types.Commit
migrate_History_Types_Commit old =
    { sha = old.sha
    , parents = old.parents
    , subject = old.subject
    , description = old.description
    , author = old.author
    , time = old.time
    }


migrate_History_Types_Detail : Evergreen.V32.History.Types.Detail -> Evergreen.V33.History.Types.Detail
migrate_History_Types_Detail old =
    case old of
        Evergreen.V32.History.Types.DetailLoading ->
            Evergreen.V33.History.Types.DetailLoading

        Evergreen.V32.History.Types.DetailFailed w3_x0 ->
            Evergreen.V33.History.Types.DetailFailed w3_x0

        Evergreen.V32.History.Types.DetailFiles w3_x0 ->
            Evergreen.V33.History.Types.DetailFiles (List.map migrate_History_Types_FileChange w3_x0)


migrate_History_Types_Head : Evergreen.V32.History.Types.Head -> Evergreen.V33.History.Types.Head
migrate_History_Types_Head old =
    { name = old.name
    , sha = old.sha
    }


migrate_History_Types_UiId : Evergreen.V32.History.Types.UiId -> Evergreen.V33.History.Types.UiId
migrate_History_Types_UiId old =
    case old of
        Evergreen.V32.History.Types.OpenButton ->
            Evergreen.V33.History.Types.OpenButton

        Evergreen.V32.History.Types.CloseButton ->
            Evergreen.V33.History.Types.CloseButton

        Evergreen.V32.History.Types.RefreshButton ->
            Evergreen.V33.History.Types.RefreshButton

        Evergreen.V32.History.Types.PullButton ->
            Evergreen.V33.History.Types.PullButton

        Evergreen.V32.History.Types.ListViewport ->
            Evergreen.V33.History.Types.ListViewport

        Evergreen.V32.History.Types.RowButton w3_x0 ->
            Evergreen.V33.History.Types.RowButton w3_x0

        Evergreen.V32.History.Types.DetailViewport ->
            Evergreen.V33.History.Types.DetailViewport


migrate_UiId_LazyKey : Evergreen.V32.UiId.LazyKey -> Evergreen.V33.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V32.UiId.Restored ->
            Evergreen.V33.UiId.Restored


migrate_History_Types_FileChange : Evergreen.V32.History.Types.FileChange -> Evergreen.V33.History.Types.FileChange
migrate_History_Types_FileChange old =
    { filename = old.filename
    , status = old.status
    , patch = old.patch
    }
