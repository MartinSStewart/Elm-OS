module Evergreen.Migrate.V51 exposing (migrate_Paint_Picture, migrate_WebViewer_Picture, model)

{-| How a Model saved by version 50 becomes one of version 51 (changed: AsciiCollab.Model, AsciiCollab.Types.UiId, Calculator.Types.UiId, Code.Model, Code.Types.UiId, DebugInfo.Types.UiId, Editor.Types.UiId, Email.Model, Email.Types.UiId, HackerNews.Model, HackerNews.Types.UiId, History.Types.Model, History.Types.UiId, Install.Model, Install.Types.UiId, Main.Model, MidiViewer.Model, MidiViewer.Types.UiId, ModelViewer.Model, ModelViewer.Types.UiId, Network.Types.UiId, Paint.Model, Paint.Types.UiId, ScreenshotViewer.Model, ScreenshotViewer.Types.UiId, TicTacToe.Types.UiId, UiId.UiId, VectorEditor.Model, VectorEditor.Types.UiId, Weather.Types.UiId, WebViewer.Model, WebViewer.Types.UiId; gone: About.Types.UiId).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 51 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V45.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V29.Display, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email.Imap, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V45.TextInput, Evergreen.V45.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V46.Ui, Evergreen.V29.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V29.Weather, Evergreen.V46.WebViewer.Picture, Evergreen.V46.Workers.
A function of version 51 can still be called as `Evergreen.V51.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V29.AsciiCollab
import Evergreen.V29.AsciiCollab.LocalGrid
import Evergreen.V29.AsciiCollab.Types
import Evergreen.V29.Calculator
import Evergreen.V29.Calculator.Types
import Evergreen.V29.Coord
import Evergreen.V29.Editor.Types
import Evergreen.V29.Email
import Evergreen.V29.Email.Types
import Evergreen.V29.HackerNews
import Evergreen.V29.HackerNews.Types
import Evergreen.V29.Install
import Evergreen.V29.Install.Types
import Evergreen.V29.ModelViewer
import Evergreen.V29.ModelViewer.Types
import Evergreen.V29.Network
import Evergreen.V29.Network.Types
import Evergreen.V29.ScreenshotViewer
import Evergreen.V29.ScreenshotViewer.Types
import Evergreen.V29.TicTacToe.Types
import Evergreen.V29.Weather.Types
import Evergreen.V29.WebViewer.Types
import Evergreen.V33.History.Types
import Evergreen.V38.Paint.Types
import Evergreen.V41.Code.Types
import Evergreen.V43.MidiViewer
import Evergreen.V43.MidiViewer.Types
import Evergreen.V45.Paint
import Evergreen.V46.Ui
import Evergreen.V46.WebViewer
import Evergreen.V47.DebugInfo.Types
import Evergreen.V48.Code
import Evergreen.V50.Main
import Evergreen.V50.UiId
import Evergreen.V50.VectorEditor
import Evergreen.V50.VectorEditor.Types
import Evergreen.V51.AsciiCollab
import Evergreen.V51.AsciiCollab.LocalGrid
import Evergreen.V51.AsciiCollab.Types
import Evergreen.V51.Calculator
import Evergreen.V51.Calculator.Types
import Evergreen.V51.Code
import Evergreen.V51.Code.Types
import Evergreen.V51.DebugInfo.Types
import Evergreen.V51.Editor.Types
import Evergreen.V51.Email
import Evergreen.V51.Email.Types
import Evergreen.V51.HackerNews
import Evergreen.V51.HackerNews.Types
import Evergreen.V51.History.Types
import Evergreen.V51.Install
import Evergreen.V51.Install.Types
import Evergreen.V51.Main
import Evergreen.V51.MidiViewer
import Evergreen.V51.MidiViewer.Types
import Evergreen.V51.ModelViewer
import Evergreen.V51.ModelViewer.Types
import Evergreen.V51.Network
import Evergreen.V51.Network.Types
import Evergreen.V51.Paint
import Evergreen.V51.Paint.Types
import Evergreen.V51.ScreenshotViewer
import Evergreen.V51.ScreenshotViewer.Types
import Evergreen.V51.TicTacToe.Types
import Evergreen.V51.UiId
import Evergreen.V51.VectorEditor
import Evergreen.V51.VectorEditor.Types
import Evergreen.V51.Weather.Types
import Evergreen.V51.WebViewer
import Evergreen.V51.WebViewer.Types
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V50.Main.Model -> Evergreen.V51.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V50.Main.Model -> Evergreen.V51.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , mouse = old.mouse
    , colorIndex = old.colorIndex
    , pressed = old.pressed
    , renderer = Maybe.map migrate_DebugInfo_Types_RendererInfo old.renderer
    , stats = Maybe.map migrate_DebugInfo_Types_SystemStats old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = List.map migrate_DebugInfo_Types_FrameTiming old.frameTimings
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = old.typeCheck
    , typeCheckSaved = old.typeCheckSaved
    , shift = old.shift
    , ctrl = old.ctrl
    , alt = old.alt
    , capsLock = old.capsLock
    , lastPressedKeys = old.lastPressedKeys
    , clipboard = old.clipboard
    , selectingText = old.selectingText
    , network = migrate_Network_Network old.network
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
    , volume = old.volume
    , news = old.news
    , hackerNews = migrate_HackerNews_Model old.hackerNews
    , email = migrate_Email_Model old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = migrate_Calculator_Model old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap = old.uiSourceMap
    , screenshotViewer = migrate_ScreenshotViewer_Model old.screenshotViewer
    , install = migrate_Install_Model old.install
    , history = migrate_History_Types_Model old.history
    , modelViewer = migrate_ModelViewer_Model old.modelViewer
    , midiViewer = migrate_MidiViewer_Model old.midiViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    }


migrate_AsciiCollab_Model : Evergreen.V29.AsciiCollab.Model -> Evergreen.V51.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    { connection = migrate_AsciiCollab_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , appVersion = old.appVersion
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , state = migrate_AsciiCollab_State old.state
    , cursor = migrate_Coord_Coord old.cursor
    , lineStart = old.lineStart
    , viewPoint = migrate_Coord_Coord old.viewPoint
    , scrollRemainder = old.scrollRemainder
    , pendingChanges = List.map migrate_AsciiCollab_Types_LocalChange old.pendingChanges
    , now = old.now
    , lastUndoPoint = old.lastUndoPoint
    , lastSent = old.lastSent
    }


migrate_Calculator_Model : Evergreen.V29.Calculator.Model -> Evergreen.V51.Calculator.Model
migrate_Calculator_Model old =
    { entry = migrate_Calculator_Entry old.entry
    , pending = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Calculator_Types_Operator w3_t2_1 )) old.pending
    , repeat = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Calculator_Types_Operator w3_t2_0, w3_t2_1 )) old.repeat
    }


migrate_Code_Model : Evergreen.V48.Code.Model -> Evergreen.V51.Code.Model
migrate_Code_Model old =
    { local = old.local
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
    , moduleSearch = old.moduleSearch
    , lastShift = old.lastShift
    , lastKey = old.lastKey
    , usages = Maybe.map migrate_Code_Types_UsageList old.usages
    , actions = Maybe.map migrate_Code_Types_Actions old.actions
    , checkedOut = old.checkedOut
    , removed = old.removed
    }


migrate_DebugInfo_Types_FrameTiming :
    Evergreen.V47.DebugInfo.Types.FrameTiming
    -> Evergreen.V51.DebugInfo.Types.FrameTiming
migrate_DebugInfo_Types_FrameTiming old =
    { interval = old.interval
    , elm = old.elm
    , submit = old.submit
    , received = old.received
    , queued = old.queued
    , gpu = old.gpu
    , shown = old.shown
    }


migrate_DebugInfo_Types_RendererInfo :
    Evergreen.V47.DebugInfo.Types.RendererInfo
    -> Evergreen.V51.DebugInfo.Types.RendererInfo
migrate_DebugInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_DebugInfo_Types_Sleeps : Evergreen.V47.DebugInfo.Types.Sleeps -> Evergreen.V51.DebugInfo.Types.Sleeps
migrate_DebugInfo_Types_Sleeps old =
    { reports = List.map migrate_DebugInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_DebugInfo_Types_SystemStats :
    Evergreen.V47.DebugInfo.Types.SystemStats
    -> Evergreen.V51.DebugInfo.Types.SystemStats
migrate_DebugInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    }


migrate_Email_Model : Evergreen.V29.Email.Model -> Evergreen.V51.Email.Model
migrate_Email_Model old =
    { account = Maybe.map migrate_Email_Account old.account
    , inbox = List.map migrate_Email_Summary old.inbox
    , page = migrate_Email_Page old.page
    , session = Maybe.map migrate_Email_Session old.session
    , sessionCount = old.sessionCount
    , error = old.error
    }


migrate_HackerNews_Model : Evergreen.V29.HackerNews.Model -> Evergreen.V51.HackerNews.Model
migrate_HackerNews_Model old =
    { data = migrate_HackerNews_HackerNewsState old.data
    , page = migrate_HackerNews_Page old.page
    , comments =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_HackerNews_Types_PostId w3_p1_k
                    , (\w3_r2 -> { opened = w3_r2.opened, state = migrate_HackerNews_CommentsState w3_r2.state })
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.comments)
            )
    , openCount = old.openCount
    }


migrate_History_Types_Model : Evergreen.V33.History.Types.Model -> Evergreen.V51.History.Types.Model
migrate_History_Types_Model old =
    { generation = old.generation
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
    , checkout = Maybe.map migrate_History_Types_Checkout old.checkout
    }


migrate_Install_Model : Evergreen.V29.Install.Model -> Evergreen.V51.Install.Model
migrate_Install_Model old =
    { disks = Maybe.map (List.map migrate_Install_Types_Disk) old.disks
    , chosen = Maybe.map migrate_Install_Choice old.chosen
    , keepData = old.keepData
    , confirming = old.confirming
    , status = Maybe.map migrate_Install_Types_Status old.status
    }


migrate_Main_PowerAction : Evergreen.V50.Main.PowerAction -> Evergreen.V51.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V50.Main.PowerOff ->
            Evergreen.V51.Main.PowerOff

        Evergreen.V50.Main.Restart ->
            Evergreen.V51.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V50.Main.ScreenshotPreview -> Evergreen.V51.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_MidiViewer_Model : Evergreen.V43.MidiViewer.Model -> Evergreen.V51.MidiViewer.Model
migrate_MidiViewer_Model old =
    { devices = List.map migrate_MidiViewer_Types_Device old.devices
    , parsers = old.parsers
    , held = List.map migrate_MidiViewer_HeldNote old.held
    , played = List.map migrate_MidiViewer_PlayedNote old.played
    , lastEvent = old.lastEvent
    , lastBytes = old.lastBytes
    , song = Maybe.map migrate_MidiViewer_Song old.song
    , muted = old.muted
    , tempoPercent = old.tempoPercent
    , delayMs = old.delayMs
    , browser = Maybe.map migrate_MidiViewer_Browser old.browser
    }


migrate_ModelViewer_Model : Evergreen.V29.ModelViewer.Model -> Evergreen.V51.ModelViewer.Model
migrate_ModelViewer_Model old =
    { expanded = old.expanded
    , editing = old.editing
    }


migrate_Network_Network : Evergreen.V29.Network.Network -> Evergreen.V51.Network.Network
migrate_Network_Network old =
    { wifiDevice = migrate_Network_WifiDevice old.wifiDevice
    , networks = List.map migrate_Network_WifiNetwork old.networks
    , scanning = old.scanning
    , wifiStatus = migrate_Network_WifiStatus old.wifiStatus
    , wired = List.map migrate_Network_WiredLink old.wired
    , selected = Maybe.map migrate_Network_WifiNetwork old.selected
    , savedWifiPasswords =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_Network_Types_Ssid w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.savedWifiPasswords)
            )
    , showPassword = old.showPassword
    }


migrate_Paint_Model : Evergreen.V45.Paint.Model -> Evergreen.V51.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = migrate_Paint_Types_Space old.space
    , channels = old.channels
    , slider = old.slider
    , pickingColor = old.pickingColor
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


migrate_ScreenshotViewer_Model : Evergreen.V29.ScreenshotViewer.Model -> Evergreen.V51.ScreenshotViewer.Model
migrate_ScreenshotViewer_Model old =
    { selected = old.selected
    , zoom = old.zoom
    , offset = old.offset
    , dragging = old.dragging
    }


migrate_Ui_LazyCache : Evergreen.V46.Ui.LazyCache old_id -> Evergreen.V46.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V46.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V46.Ui.Model old_id -> Evergreen.V46.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList old.uiState))
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_App : Evergreen.V50.UiId.App -> Evergreen.V51.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V50.UiId.AboutApp ->
            Evergreen.V51.UiId.AboutApp

        Evergreen.V50.UiId.NewsApp ->
            Evergreen.V51.UiId.NewsApp

        Evergreen.V50.UiId.HackerNewsApp ->
            Evergreen.V51.UiId.HackerNewsApp

        Evergreen.V50.UiId.EmailApp ->
            Evergreen.V51.UiId.EmailApp

        Evergreen.V50.UiId.WebViewerApp ->
            Evergreen.V51.UiId.WebViewerApp

        Evergreen.V50.UiId.AsciiCollabApp ->
            Evergreen.V51.UiId.AsciiCollabApp

        Evergreen.V50.UiId.CalculatorApp ->
            Evergreen.V51.UiId.CalculatorApp

        Evergreen.V50.UiId.TicTacToeApp ->
            Evergreen.V51.UiId.TicTacToeApp

        Evergreen.V50.UiId.PaintApp ->
            Evergreen.V51.UiId.PaintApp

        Evergreen.V50.UiId.VectorEditorApp ->
            Evergreen.V51.UiId.VectorEditorApp

        Evergreen.V50.UiId.EditorApp ->
            Evergreen.V51.UiId.EditorApp

        Evergreen.V50.UiId.CodeApp ->
            Evergreen.V51.UiId.CodeApp

        Evergreen.V50.UiId.ScreenshotViewerApp ->
            Evergreen.V51.UiId.ScreenshotViewerApp

        Evergreen.V50.UiId.InstallApp ->
            Evergreen.V51.UiId.InstallApp

        Evergreen.V50.UiId.HistoryApp ->
            Evergreen.V51.UiId.HistoryApp

        Evergreen.V50.UiId.ModelViewerApp ->
            Evergreen.V51.UiId.ModelViewerApp

        Evergreen.V50.UiId.MidiViewerApp ->
            Evergreen.V51.UiId.MidiViewerApp

        Evergreen.V50.UiId.DebugApp ->
            Evergreen.V51.UiId.DebugApp

        Evergreen.V50.UiId.NetworkApp ->
            Evergreen.V51.UiId.NetworkApp

        Evergreen.V50.UiId.WeatherApp ->
            Evergreen.V51.UiId.WeatherApp


migrate_UiId_UiId : Evergreen.V50.UiId.UiId -> Evergreen.V51.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V50.UiId.About w3_x0 ->
            Evergreen.V51.UiId.DummyId

        {- About is gone in version 51 -}
        Evergreen.V50.UiId.DebugInfo w3_x0 ->
            Evergreen.V51.UiId.DebugInfo (migrate_DebugInfo_Types_UiId w3_x0)

        Evergreen.V50.UiId.Editor w3_x0 ->
            Evergreen.V51.UiId.Editor (migrate_Editor_Types_UiId w3_x0)

        Evergreen.V50.UiId.Weather w3_x0 ->
            Evergreen.V51.UiId.Weather (migrate_Weather_Types_UiId w3_x0)

        Evergreen.V50.UiId.NewsButton ->
            Evergreen.V51.UiId.DummyId

        {- NewsButton is gone in version 51 -}
        Evergreen.V50.UiId.CalculatorButton ->
            Evergreen.V51.UiId.DummyId

        {- CalculatorButton is gone in version 51 -}
        Evergreen.V50.UiId.TicTacToeButton ->
            Evergreen.V51.UiId.DummyId

        {- TicTacToeButton is gone in version 51 -}
        Evergreen.V50.UiId.PowerOffButton ->
            Evergreen.V51.UiId.PowerOffButton

        Evergreen.V50.UiId.RestartButton ->
            Evergreen.V51.UiId.RestartButton

        Evergreen.V50.UiId.ConfirmPowerButton ->
            Evergreen.V51.UiId.ConfirmPowerButton

        Evergreen.V50.UiId.CancelPowerButton ->
            Evergreen.V51.UiId.CancelPowerButton

        Evergreen.V50.UiId.RetryJobButton w3_x0 ->
            Evergreen.V51.UiId.RetryJobButton w3_x0

        Evergreen.V50.UiId.StopJobButton w3_x0 ->
            Evergreen.V51.UiId.StopJobButton w3_x0

        Evergreen.V50.UiId.BrightnessDownButton ->
            Evergreen.V51.UiId.BrightnessDownButton

        Evergreen.V50.UiId.BrightnessUpButton ->
            Evergreen.V51.UiId.BrightnessUpButton

        Evergreen.V50.UiId.VolumeDownButton ->
            Evergreen.V51.UiId.VolumeDownButton

        Evergreen.V50.UiId.VolumeUpButton ->
            Evergreen.V51.UiId.VolumeUpButton

        Evergreen.V50.UiId.MuteButton ->
            Evergreen.V51.UiId.MuteButton

        Evergreen.V50.UiId.TestSoundButton ->
            Evergreen.V51.UiId.TestSoundButton

        Evergreen.V50.UiId.Network w3_x0 ->
            Evergreen.V51.UiId.Network (migrate_Network_Types_UiId w3_x0)

        Evergreen.V50.UiId.Calculator w3_x0 ->
            Evergreen.V51.UiId.Calculator (migrate_Calculator_Types_UiId w3_x0)

        Evergreen.V50.UiId.TicTacToe w3_x0 ->
            Evergreen.V51.UiId.TicTacToe (migrate_TicTacToe_Types_UiId w3_x0)

        Evergreen.V50.UiId.Paint w3_x0 ->
            Evergreen.V51.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V50.UiId.Code w3_x0 ->
            Evergreen.V51.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V50.UiId.News w3_x0 ->
            Evergreen.V51.UiId.News w3_x0

        Evergreen.V50.UiId.HackerNews w3_x0 ->
            Evergreen.V51.UiId.HackerNews (migrate_HackerNews_Types_UiId w3_x0)

        Evergreen.V50.UiId.AsciiCollab w3_x0 ->
            Evergreen.V51.UiId.AsciiCollab (migrate_AsciiCollab_Types_UiId w3_x0)

        Evergreen.V50.UiId.Email w3_x0 ->
            Evergreen.V51.UiId.Email (migrate_Email_Types_UiId w3_x0)

        Evergreen.V50.UiId.WebViewer w3_x0 ->
            Evergreen.V51.UiId.WebViewer (migrate_WebViewer_Types_UiId w3_x0)

        Evergreen.V50.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V51.UiId.ScreenshotViewer (migrate_ScreenshotViewer_Types_UiId w3_x0)

        Evergreen.V50.UiId.Install w3_x0 ->
            Evergreen.V51.UiId.Install (migrate_Install_Types_UiId w3_x0)

        Evergreen.V50.UiId.History w3_x0 ->
            Evergreen.V51.UiId.History (migrate_History_Types_UiId w3_x0)

        Evergreen.V50.UiId.ModelViewer w3_x0 ->
            Evergreen.V51.UiId.ModelViewer (migrate_ModelViewer_Types_UiId w3_x0)

        Evergreen.V50.UiId.MidiViewer w3_x0 ->
            Evergreen.V51.UiId.MidiViewer (migrate_MidiViewer_Types_UiId w3_x0)

        Evergreen.V50.UiId.VectorEditor w3_x0 ->
            Evergreen.V51.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V50.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V51.UiId.UiSourceMapLine w3_x0

        Evergreen.V50.UiId.Lazy w3_x0 ->
            Evergreen.V51.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V50.UiId.AppListOverlay ->
            Evergreen.V51.UiId.AppListOverlay

        Evergreen.V50.UiId.AppListStart w3_x0 ->
            Evergreen.V51.UiId.AppListStart (migrate_UiId_App w3_x0)


migrate_VectorEditor_Model : Evergreen.V50.VectorEditor.Model -> Evergreen.V51.VectorEditor.Model
migrate_VectorEditor_Model old =
    { camera = old.camera
    , zoom = old.zoom
    , state = migrate_VectorEditor_EditorState old.state
    , undoable = List.map migrate_VectorEditor_EditorState old.undoable
    , redoable = List.map migrate_VectorEditor_EditorState old.redoable
    , mouse = old.mouse
    , mouseDownAt = old.mouseDownAt
    , panning = old.panning
    , placing =
        Maybe.map
            (\w3_r2 -> { index = migrate_VectorEditor_NodeId w3_r2.index, position = w3_r2.position })
            old.placing
    , ctrl = old.ctrl
    , iconSize = old.iconSize
    }


migrate_WebViewer_Model : Evergreen.V46.WebViewer.Model -> Evergreen.V51.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , requestCount = old.requestCount
    }


migrate_AsciiCollab_Connection : Evergreen.V29.AsciiCollab.Connection -> Evergreen.V51.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V29.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V51.AsciiCollab.Disconnected w3_x0

        Evergreen.V29.AsciiCollab.WaitingForId ->
            Evergreen.V51.AsciiCollab.WaitingForId

        Evergreen.V29.AsciiCollab.Connecting ->
            Evergreen.V51.AsciiCollab.Connecting

        Evergreen.V29.AsciiCollab.Connected ->
            Evergreen.V51.AsciiCollab.Connected


migrate_AsciiCollab_State : Evergreen.V29.AsciiCollab.State -> Evergreen.V51.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V29.AsciiCollab.NotLoaded ->
            Evergreen.V51.AsciiCollab.NotLoaded

        Evergreen.V29.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V51.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_AsciiCollab_Types_LocalChange :
    Evergreen.V29.AsciiCollab.Types.LocalChange
    -> Evergreen.V51.AsciiCollab.Types.LocalChange
migrate_AsciiCollab_Types_LocalChange old =
    case old of
        Evergreen.V29.AsciiCollab.Types.LocalGridChange w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.LocalGridChange (migrate_AsciiCollab_Types_LocalGridChangeData w3_x0)

        Evergreen.V29.AsciiCollab.Types.LocalUndo ->
            Evergreen.V51.AsciiCollab.Types.LocalUndo

        Evergreen.V29.AsciiCollab.Types.LocalRedo ->
            Evergreen.V51.AsciiCollab.Types.LocalRedo

        Evergreen.V29.AsciiCollab.Types.LocalAddUndo ->
            Evergreen.V51.AsciiCollab.Types.LocalAddUndo

        Evergreen.V29.AsciiCollab.Types.LocalHideUser w3_x0 w3_x1 ->
            Evergreen.V51.AsciiCollab.Types.LocalHideUser
                (migrate_AsciiCollab_Types_UserId w3_x0)
                (migrate_Coord_Coord w3_x1)

        Evergreen.V29.AsciiCollab.Types.LocalUnhideUser w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.LocalUnhideUser (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V29.AsciiCollab.Types.LocalToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.LocalToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Coord_Coord : Evergreen.V29.Coord.Coord old_units -> Evergreen.V29.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_Calculator_Entry : Evergreen.V29.Calculator.Entry -> Evergreen.V51.Calculator.Entry
migrate_Calculator_Entry old =
    case old of
        Evergreen.V29.Calculator.Typed w3_x0 ->
            Evergreen.V51.Calculator.Typed w3_x0

        Evergreen.V29.Calculator.Shown w3_x0 ->
            Evergreen.V51.Calculator.Shown w3_x0

        Evergreen.V29.Calculator.Error ->
            Evergreen.V51.Calculator.Error


migrate_Calculator_Types_Operator : Evergreen.V29.Calculator.Types.Operator -> Evergreen.V51.Calculator.Types.Operator
migrate_Calculator_Types_Operator old =
    case old of
        Evergreen.V29.Calculator.Types.Add ->
            Evergreen.V51.Calculator.Types.Add

        Evergreen.V29.Calculator.Types.Subtract ->
            Evergreen.V51.Calculator.Types.Subtract

        Evergreen.V29.Calculator.Types.Multiply ->
            Evergreen.V51.Calculator.Types.Multiply

        Evergreen.V29.Calculator.Types.Divide ->
            Evergreen.V51.Calculator.Types.Divide


migrate_Code_Types_Actions : Evergreen.V41.Code.Types.Actions -> Evergreen.V51.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V41.Code.Types.BuildStatus -> Evergreen.V51.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V41.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V51.Code.Types.BuildRunning w3_x0

        Evergreen.V41.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V51.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V41.Code.Types.Built w3_x0 ->
            Evergreen.V51.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V41.Code.Types.Git -> Evergreen.V51.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V41.Code.Types.Place -> Evergreen.V51.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V41.Code.Types.UsageList -> Evergreen.V51.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_DebugInfo_Types_SleepReport :
    Evergreen.V47.DebugInfo.Types.SleepReport
    -> Evergreen.V51.DebugInfo.Types.SleepReport
migrate_DebugInfo_Types_SleepReport old =
    { at = old.at
    , asleepS = old.asleepS
    , kind = old.kind
    , lowPowerS = old.lowPowerS
    , wokeBy = old.wokeBy
    , error = old.error
    }


migrate_Email_Account : Evergreen.V29.Email.Account -> Evergreen.V51.Email.Account
migrate_Email_Account old =
    { server = old.server
    , address = old.address
    , password = old.password
    }


migrate_Email_Page : Evergreen.V29.Email.Page -> Evergreen.V51.Email.Page
migrate_Email_Page old =
    case old of
        Evergreen.V29.Email.InboxPage ->
            Evergreen.V51.Email.InboxPage

        Evergreen.V29.Email.MessagePage w3_x0 ->
            Evergreen.V51.Email.MessagePage
                ((\w3_r1 -> { uid = w3_r1.uid, state = migrate_Email_MessageState w3_r1.state }) w3_x0)


migrate_Email_Session : Evergreen.V29.Email.Session -> Evergreen.V51.Email.Session
migrate_Email_Session old =
    { id = old.id
    , job = migrate_Email_Job old.job
    , stage = migrate_Email_Stage old.stage
    , buffer = old.buffer
    , exists = old.exists
    , results = old.results
    , startedAt = old.startedAt
    }


migrate_Email_Summary : Evergreen.V29.Email.Summary -> Evergreen.V51.Email.Summary
migrate_Email_Summary old =
    { uid = old.uid
    , from = old.from
    , subject = old.subject
    , date = old.date
    , seen = old.seen
    }


migrate_HackerNews_CommentsState : Evergreen.V29.HackerNews.CommentsState -> Evergreen.V51.HackerNews.CommentsState
migrate_HackerNews_CommentsState old =
    case old of
        Evergreen.V29.HackerNews.CommentsLoading ->
            Evergreen.V51.HackerNews.CommentsLoading

        Evergreen.V29.HackerNews.CommentsLoaded w3_x0 ->
            Evergreen.V51.HackerNews.CommentsLoaded (List.map migrate_HackerNews_Types_Comment w3_x0)

        Evergreen.V29.HackerNews.CommentsLoadFailed w3_x0 ->
            Evergreen.V51.HackerNews.CommentsLoadFailed w3_x0


migrate_HackerNews_HackerNewsState :
    Evergreen.V29.HackerNews.HackerNewsState
    -> Evergreen.V51.HackerNews.HackerNewsState
migrate_HackerNews_HackerNewsState old =
    case old of
        Evergreen.V29.HackerNews.NotLoading ->
            Evergreen.V51.HackerNews.NotLoading

        Evergreen.V29.HackerNews.Loading w3_x0 ->
            Evergreen.V51.HackerNews.Loading (Maybe.map (List.map migrate_HackerNews_Types_Post) w3_x0)

        Evergreen.V29.HackerNews.Loaded w3_x0 ->
            Evergreen.V51.HackerNews.Loaded (List.map migrate_HackerNews_Types_Post w3_x0)

        Evergreen.V29.HackerNews.LoadFailed w3_x0 ->
            Evergreen.V51.HackerNews.LoadFailed w3_x0


migrate_HackerNews_Page : Evergreen.V29.HackerNews.Page -> Evergreen.V51.HackerNews.Page
migrate_HackerNews_Page old =
    case old of
        Evergreen.V29.HackerNews.PostsPage ->
            Evergreen.V51.HackerNews.PostsPage

        Evergreen.V29.HackerNews.CommentsPage w3_x0 w3_x1 ->
            Evergreen.V51.HackerNews.CommentsPage (migrate_HackerNews_Types_PostId w3_x0) w3_x1


migrate_HackerNews_Types_PostId : Evergreen.V29.HackerNews.Types.PostId -> Evergreen.V51.HackerNews.Types.PostId
migrate_HackerNews_Types_PostId old =
    case old of
        Evergreen.V29.HackerNews.Types.PostId w3_x0 ->
            Evergreen.V51.HackerNews.Types.PostId w3_x0


migrate_History_Types_Checkout : Evergreen.V33.History.Types.Checkout -> Evergreen.V51.History.Types.Checkout
migrate_History_Types_Checkout old =
    { sha = old.sha
    , generation = old.generation
    , todo = old.todo
    , waiting = old.waiting
    , files = old.files
    , error = old.error
    }


migrate_History_Types_Commit : Evergreen.V33.History.Types.Commit -> Evergreen.V51.History.Types.Commit
migrate_History_Types_Commit old =
    { sha = old.sha
    , parents = old.parents
    , subject = old.subject
    , description = old.description
    , author = old.author
    , time = old.time
    }


migrate_History_Types_Detail : Evergreen.V33.History.Types.Detail -> Evergreen.V51.History.Types.Detail
migrate_History_Types_Detail old =
    case old of
        Evergreen.V33.History.Types.DetailLoading ->
            Evergreen.V51.History.Types.DetailLoading

        Evergreen.V33.History.Types.DetailFailed w3_x0 ->
            Evergreen.V51.History.Types.DetailFailed w3_x0

        Evergreen.V33.History.Types.DetailFiles w3_x0 ->
            Evergreen.V51.History.Types.DetailFiles (List.map migrate_History_Types_FileChange w3_x0)


migrate_History_Types_Head : Evergreen.V33.History.Types.Head -> Evergreen.V51.History.Types.Head
migrate_History_Types_Head old =
    { name = old.name
    , sha = old.sha
    }


migrate_Install_Choice : Evergreen.V29.Install.Choice -> Evergreen.V51.Install.Choice
migrate_Install_Choice old =
    case old of
        Evergreen.V29.Install.InstallOn w3_x0 w3_x1 ->
            Evergreen.V51.Install.InstallOn w3_x0 (migrate_Install_Types_Target w3_x1)

        Evergreen.V29.Install.UpdateOn w3_x0 ->
            Evergreen.V51.Install.UpdateOn w3_x0


migrate_Install_Types_Disk : Evergreen.V29.Install.Types.Disk -> Evergreen.V51.Install.Types.Disk
migrate_Install_Types_Disk old =
    { name = old.name
    , model = old.model
    , bytes = old.bytes
    , usb = old.usb
    , booted = old.booted
    , busy = old.busy
    , installed = old.installed
    , layout = old.layout
    , table = migrate_Install_Types_Table old.table
    , regions = List.map migrate_Install_Types_Region old.regions
    }


migrate_Install_Types_Status : Evergreen.V29.Install.Types.Status -> Evergreen.V51.Install.Types.Status
migrate_Install_Types_Status old =
    case old of
        Evergreen.V29.Install.Types.Running w3_x0 ->
            Evergreen.V51.Install.Types.Running w3_x0

        Evergreen.V29.Install.Types.Failed w3_x0 ->
            Evergreen.V51.Install.Types.Failed w3_x0

        Evergreen.V29.Install.Types.Installed w3_x0 ->
            Evergreen.V51.Install.Types.Installed w3_x0


migrate_MidiViewer_Browser : Evergreen.V43.MidiViewer.Browser -> Evergreen.V51.MidiViewer.Browser
migrate_MidiViewer_Browser old =
    { path = old.path
    , entries = old.entries
    , problem = old.problem
    }


migrate_MidiViewer_HeldNote : Evergreen.V43.MidiViewer.HeldNote -> Evergreen.V51.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V43.MidiViewer.PlayedNote -> Evergreen.V51.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V43.MidiViewer.Song -> Evergreen.V51.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = old.song
    , position = old.position
    , playingSince = old.playingSince
    , tempoPercent = old.tempoPercent
    , startPoint = old.startPoint
    }


migrate_MidiViewer_Types_Device : Evergreen.V43.MidiViewer.Types.Device -> Evergreen.V51.MidiViewer.Types.Device
migrate_MidiViewer_Types_Device old =
    { id = old.id
    , name = old.name
    }


migrate_Network_WifiDevice : Evergreen.V29.Network.WifiDevice -> Evergreen.V51.Network.WifiDevice
migrate_Network_WifiDevice old =
    case old of
        Evergreen.V29.Network.Unknown ->
            Evergreen.V51.Network.Unknown

        Evergreen.V29.Network.NoCard ->
            Evergreen.V51.Network.NoCard

        Evergreen.V29.Network.Card w3_x0 ->
            Evergreen.V51.Network.Card w3_x0


migrate_Network_WifiNetwork : Evergreen.V29.Network.WifiNetwork -> Evergreen.V51.Network.WifiNetwork
migrate_Network_WifiNetwork old =
    { ssid = migrate_Network_Types_Ssid old.ssid
    , signal = old.signal
    , security = migrate_Network_WifiSecurity old.security
    }


migrate_Network_WifiStatus : Evergreen.V29.Network.WifiStatus -> Evergreen.V51.Network.WifiStatus
migrate_Network_WifiStatus old =
    { state = migrate_Network_WifiState old.state
    , ssid = migrate_Network_Types_Ssid old.ssid
    , ip = old.ip
    , error = old.error
    }


migrate_Network_WiredLink : Evergreen.V29.Network.WiredLink -> Evergreen.V51.Network.WiredLink
migrate_Network_WiredLink old =
    { name = old.name
    , state = migrate_Network_WiredState old.state
    , ip = old.ip
    }


migrate_Network_Types_Ssid : Evergreen.V29.Network.Types.Ssid -> Evergreen.V51.Network.Types.Ssid
migrate_Network_Types_Ssid old =
    case old of
        Evergreen.V29.Network.Types.Ssid w3_x0 ->
            Evergreen.V51.Network.Types.Ssid w3_x0


migrate_Paint_Canvas : Evergreen.V45.Paint.Canvas -> Evergreen.V51.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V45.Paint.Saved -> Evergreen.V51.Paint.Saved
migrate_Paint_Saved old =
    { name = old.name
    , picture = LargeData.migrate old.picture
    }


migrate_Paint_Stroke : Evergreen.V45.Paint.Stroke -> Evergreen.V51.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V38.Paint.Types.Space -> Evergreen.V51.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V38.Paint.Types.Rgb ->
            Evergreen.V51.Paint.Types.Rgb

        Evergreen.V38.Paint.Types.Hsl ->
            Evergreen.V51.Paint.Types.Hsl

        Evergreen.V38.Paint.Types.Hsv ->
            Evergreen.V51.Paint.Types.Hsv

        Evergreen.V38.Paint.Types.Lab ->
            Evergreen.V51.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V38.Paint.Types.Tool -> Evergreen.V51.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V38.Paint.Types.Pen ->
            Evergreen.V51.Paint.Types.Pen

        Evergreen.V38.Paint.Types.Fill ->
            Evergreen.V51.Paint.Types.Fill


migrate_AsciiCollab_Types_UiId : Evergreen.V29.AsciiCollab.Types.UiId -> Evergreen.V51.AsciiCollab.Types.UiId
migrate_AsciiCollab_Types_UiId old =
    case old of
        Evergreen.V29.AsciiCollab.Types.OpenButton ->
            Evergreen.V51.AsciiCollab.Types.GridArea

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.AsciiCollab.Types.CloseButton ->
            Evergreen.V51.AsciiCollab.Types.GridArea

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.AsciiCollab.Types.GridArea ->
            Evergreen.V51.AsciiCollab.Types.GridArea


migrate_Calculator_Types_UiId : Evergreen.V29.Calculator.Types.UiId -> Evergreen.V51.Calculator.Types.UiId
migrate_Calculator_Types_UiId old =
    case old of
        Evergreen.V29.Calculator.Types.KeyButton w3_x0 ->
            Evergreen.V51.Calculator.Types.KeyButton (migrate_Calculator_Types_Key w3_x0)

        Evergreen.V29.Calculator.Types.CloseButton ->
            Evergreen.V51.Calculator.Types.Panel

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.Calculator.Types.Panel ->
            Evergreen.V51.Calculator.Types.Panel


migrate_Code_Types_UiId : Evergreen.V41.Code.Types.UiId -> Evergreen.V51.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V41.Code.Types.OpenButton ->
            Evergreen.V51.Code.Types.Window

        {- OpenButton is gone in version 51 -}
        Evergreen.V41.Code.Types.Window ->
            Evergreen.V51.Code.Types.Window

        Evergreen.V41.Code.Types.Input ->
            Evergreen.V51.Code.Types.Input

        Evergreen.V41.Code.Types.CloseButton ->
            Evergreen.V51.Code.Types.Window

        {- CloseButton is gone in version 51 -}
        Evergreen.V41.Code.Types.ModulesViewport ->
            Evergreen.V51.Code.Types.ModulesViewport

        Evergreen.V41.Code.Types.ModuleSearchInput ->
            Evergreen.V51.Code.Types.ModuleSearchInput

        Evergreen.V41.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V51.Code.Types.ModuleButton w3_x0

        Evergreen.V41.Code.Types.SaveButton ->
            Evergreen.V51.Code.Types.SaveButton

        Evergreen.V41.Code.Types.RevertButton ->
            Evergreen.V51.Code.Types.RevertButton

        Evergreen.V41.Code.Types.BuildButton ->
            Evergreen.V51.Code.Types.BuildButton

        Evergreen.V41.Code.Types.DeployedButton ->
            Evergreen.V51.Code.Types.DeployedButton

        Evergreen.V41.Code.Types.ErrorsCloseButton ->
            Evergreen.V51.Code.Types.ErrorsCloseButton

        Evergreen.V41.Code.Types.ErrorsViewport ->
            Evergreen.V51.Code.Types.ErrorsViewport

        Evergreen.V41.Code.Types.CommitButton ->
            Evergreen.V51.Code.Types.CommitButton

        Evergreen.V41.Code.Types.CommitCloseButton ->
            Evergreen.V51.Code.Types.CommitCloseButton

        Evergreen.V41.Code.Types.CommitViewport ->
            Evergreen.V51.Code.Types.CommitViewport

        Evergreen.V41.Code.Types.TokenInput ->
            Evergreen.V51.Code.Types.TokenInput

        Evergreen.V41.Code.Types.MessageInput ->
            Evergreen.V51.Code.Types.MessageInput

        Evergreen.V41.Code.Types.PushButton ->
            Evergreen.V51.Code.Types.PushButton

        Evergreen.V41.Code.Types.FindInput ->
            Evergreen.V51.Code.Types.FindInput

        Evergreen.V41.Code.Types.ReplaceInput ->
            Evergreen.V51.Code.Types.ReplaceInput

        Evergreen.V41.Code.Types.FindPreviousButton ->
            Evergreen.V51.Code.Types.FindPreviousButton

        Evergreen.V41.Code.Types.FindNextButton ->
            Evergreen.V51.Code.Types.FindNextButton

        Evergreen.V41.Code.Types.ReplaceButton ->
            Evergreen.V51.Code.Types.ReplaceButton

        Evergreen.V41.Code.Types.ReplaceAllButton ->
            Evergreen.V51.Code.Types.ReplaceAllButton

        Evergreen.V41.Code.Types.FindCloseButton ->
            Evergreen.V51.Code.Types.FindCloseButton

        Evergreen.V41.Code.Types.UsagesViewport ->
            Evergreen.V51.Code.Types.UsagesViewport

        Evergreen.V41.Code.Types.UsageButton w3_x0 ->
            Evergreen.V51.Code.Types.UsageButton w3_x0

        Evergreen.V41.Code.Types.UsagesCloseButton ->
            Evergreen.V51.Code.Types.UsagesCloseButton

        Evergreen.V41.Code.Types.ProblemsViewport ->
            Evergreen.V51.Code.Types.ProblemsViewport

        Evergreen.V41.Code.Types.ActionButton w3_x0 ->
            Evergreen.V51.Code.Types.ActionButton w3_x0

        Evergreen.V41.Code.Types.MoveTargetInput ->
            Evergreen.V51.Code.Types.MoveTargetInput

        Evergreen.V41.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V51.Code.Types.MoveTargetButton w3_x0

        Evergreen.V41.Code.Types.RenameInput ->
            Evergreen.V51.Code.Types.RenameInput


migrate_DebugInfo_Types_UiId : Evergreen.V47.DebugInfo.Types.UiId -> Evergreen.V51.DebugInfo.Types.UiId
migrate_DebugInfo_Types_UiId old =
    case old of
        Evergreen.V47.DebugInfo.Types.OpenButton ->
            Evergreen.V51.DebugInfo.Types.RowsViewport

        {- OpenButton is gone in version 51 -}
        Evergreen.V47.DebugInfo.Types.CloseButton ->
            Evergreen.V51.DebugInfo.Types.RowsViewport

        {- CloseButton is gone in version 51 -}
        Evergreen.V47.DebugInfo.Types.RowsViewport ->
            Evergreen.V51.DebugInfo.Types.RowsViewport


migrate_Editor_Types_UiId : Evergreen.V29.Editor.Types.UiId -> Evergreen.V51.Editor.Types.UiId
migrate_Editor_Types_UiId old =
    case old of
        Evergreen.V29.Editor.Types.OpenButton ->
            Evergreen.V51.Editor.Types.Input

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.Editor.Types.Input ->
            Evergreen.V51.Editor.Types.Input

        Evergreen.V29.Editor.Types.Window ->
            Evergreen.V51.Editor.Types.Window

        Evergreen.V29.Editor.Types.CloseButton ->
            Evergreen.V51.Editor.Types.Input



{- CloseButton is gone in version 51 -}


migrate_Email_Types_UiId : Evergreen.V29.Email.Types.UiId -> Evergreen.V51.Email.Types.UiId
migrate_Email_Types_UiId old =
    case old of
        Evergreen.V29.Email.Types.OpenButton ->
            Evergreen.V51.Email.Types.LinkButton

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.Email.Types.CloseButton ->
            Evergreen.V51.Email.Types.LinkButton

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.Email.Types.InputField w3_x0 ->
            Evergreen.V51.Email.Types.InputField (migrate_Email_Types_Field w3_x0)

        Evergreen.V29.Email.Types.LinkButton ->
            Evergreen.V51.Email.Types.LinkButton

        Evergreen.V29.Email.Types.RefreshButton ->
            Evergreen.V51.Email.Types.RefreshButton

        Evergreen.V29.Email.Types.SignOutButton ->
            Evergreen.V51.Email.Types.SignOutButton

        Evergreen.V29.Email.Types.BackButton ->
            Evergreen.V51.Email.Types.BackButton

        Evergreen.V29.Email.Types.MessageButton w3_x0 ->
            Evergreen.V51.Email.Types.MessageButton w3_x0

        Evergreen.V29.Email.Types.ListViewport ->
            Evergreen.V51.Email.Types.ListViewport

        Evergreen.V29.Email.Types.MessageViewport ->
            Evergreen.V51.Email.Types.MessageViewport


migrate_HackerNews_Types_UiId : Evergreen.V29.HackerNews.Types.UiId -> Evergreen.V51.HackerNews.Types.UiId
migrate_HackerNews_Types_UiId old =
    case old of
        Evergreen.V29.HackerNews.Types.PostButton w3_x0 ->
            Evergreen.V51.HackerNews.Types.PostButton (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V29.HackerNews.Types.OpenButton ->
            Evergreen.V51.HackerNews.Types.PostsViewport

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.HackerNews.Types.PostsViewport ->
            Evergreen.V51.HackerNews.Types.PostsViewport

        Evergreen.V29.HackerNews.Types.CommentsViewport w3_x0 ->
            Evergreen.V51.HackerNews.Types.CommentsViewport (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V29.HackerNews.Types.BackButton ->
            Evergreen.V51.HackerNews.Types.BackButton

        Evergreen.V29.HackerNews.Types.CommentToggle w3_x0 ->
            Evergreen.V51.HackerNews.Types.CommentToggle w3_x0

        Evergreen.V29.HackerNews.Types.CommentLink ->
            Evergreen.V51.HackerNews.Types.CommentLink


migrate_History_Types_UiId : Evergreen.V33.History.Types.UiId -> Evergreen.V51.History.Types.UiId
migrate_History_Types_UiId old =
    case old of
        Evergreen.V33.History.Types.OpenButton ->
            Evergreen.V51.History.Types.RefreshButton

        {- OpenButton is gone in version 51 -}
        Evergreen.V33.History.Types.CloseButton ->
            Evergreen.V51.History.Types.RefreshButton

        {- CloseButton is gone in version 51 -}
        Evergreen.V33.History.Types.RefreshButton ->
            Evergreen.V51.History.Types.RefreshButton

        Evergreen.V33.History.Types.PullButton ->
            Evergreen.V51.History.Types.PullButton

        Evergreen.V33.History.Types.ListViewport ->
            Evergreen.V51.History.Types.ListViewport

        Evergreen.V33.History.Types.RowButton w3_x0 ->
            Evergreen.V51.History.Types.RowButton w3_x0

        Evergreen.V33.History.Types.CheckoutButton w3_x0 ->
            Evergreen.V51.History.Types.CheckoutButton w3_x0

        Evergreen.V33.History.Types.DetailViewport ->
            Evergreen.V51.History.Types.DetailViewport


migrate_Install_Types_UiId : Evergreen.V29.Install.Types.UiId -> Evergreen.V51.Install.Types.UiId
migrate_Install_Types_UiId old =
    case old of
        Evergreen.V29.Install.Types.OpenButton ->
            Evergreen.V51.Install.Types.RefreshButton

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.Install.Types.CloseButton ->
            Evergreen.V51.Install.Types.RefreshButton

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.Install.Types.RefreshButton ->
            Evergreen.V51.Install.Types.RefreshButton

        Evergreen.V29.Install.Types.RegionButton w3_x0 w3_x1 ->
            Evergreen.V51.Install.Types.RegionButton w3_x0 w3_x1

        Evergreen.V29.Install.Types.WholeDiskButton w3_x0 ->
            Evergreen.V51.Install.Types.WholeDiskButton w3_x0

        Evergreen.V29.Install.Types.UpdateButton w3_x0 ->
            Evergreen.V51.Install.Types.UpdateButton w3_x0

        Evergreen.V29.Install.Types.KeepDataButton ->
            Evergreen.V51.Install.Types.KeepDataButton

        Evergreen.V29.Install.Types.InstallButton ->
            Evergreen.V51.Install.Types.InstallButton

        Evergreen.V29.Install.Types.ConfirmButton ->
            Evergreen.V51.Install.Types.ConfirmButton

        Evergreen.V29.Install.Types.CancelButton ->
            Evergreen.V51.Install.Types.CancelButton

        Evergreen.V29.Install.Types.DoneButton ->
            Evergreen.V51.Install.Types.DoneButton

        Evergreen.V29.Install.Types.ListViewport ->
            Evergreen.V51.Install.Types.ListViewport


migrate_MidiViewer_Types_UiId : Evergreen.V43.MidiViewer.Types.UiId -> Evergreen.V51.MidiViewer.Types.UiId
migrate_MidiViewer_Types_UiId old =
    case old of
        Evergreen.V43.MidiViewer.Types.OpenButton ->
            Evergreen.V51.MidiViewer.Types.ClearButton

        {- OpenButton is gone in version 51 -}
        Evergreen.V43.MidiViewer.Types.CloseButton ->
            Evergreen.V51.MidiViewer.Types.ClearButton

        {- CloseButton is gone in version 51 -}
        Evergreen.V43.MidiViewer.Types.ClearButton ->
            Evergreen.V51.MidiViewer.Types.ClearButton

        Evergreen.V43.MidiViewer.Types.PlayButton ->
            Evergreen.V51.MidiViewer.Types.PlayButton

        Evergreen.V43.MidiViewer.Types.ToStartButton ->
            Evergreen.V51.MidiViewer.Types.ToStartButton

        Evergreen.V43.MidiViewer.Types.SetStartButton ->
            Evergreen.V51.MidiViewer.Types.SetStartButton

        Evergreen.V43.MidiViewer.Types.BackButton ->
            Evergreen.V51.MidiViewer.Types.BackButton

        Evergreen.V43.MidiViewer.Types.ForwardButton ->
            Evergreen.V51.MidiViewer.Types.ForwardButton

        Evergreen.V43.MidiViewer.Types.MuteButton ->
            Evergreen.V51.MidiViewer.Types.MuteButton

        Evergreen.V43.MidiViewer.Types.OpenFileButton ->
            Evergreen.V51.MidiViewer.Types.OpenFileButton

        Evergreen.V43.MidiViewer.Types.UpButton ->
            Evergreen.V51.MidiViewer.Types.UpButton

        Evergreen.V43.MidiViewer.Types.CancelButton ->
            Evergreen.V51.MidiViewer.Types.CancelButton

        Evergreen.V43.MidiViewer.Types.FileEntry w3_x0 ->
            Evergreen.V51.MidiViewer.Types.FileEntry w3_x0

        Evergreen.V43.MidiViewer.Types.BuiltInSong w3_x0 ->
            Evergreen.V51.MidiViewer.Types.BuiltInSong w3_x0

        Evergreen.V43.MidiViewer.Types.FilesViewport ->
            Evergreen.V51.MidiViewer.Types.FilesViewport

        Evergreen.V43.MidiViewer.Types.RollArea ->
            Evergreen.V51.MidiViewer.Types.RollArea

        Evergreen.V43.MidiViewer.Types.TempoInput ->
            Evergreen.V51.MidiViewer.Types.TempoInput

        Evergreen.V43.MidiViewer.Types.DelayInput ->
            Evergreen.V51.MidiViewer.Types.DelayInput


migrate_ModelViewer_Types_UiId : Evergreen.V29.ModelViewer.Types.UiId -> Evergreen.V51.ModelViewer.Types.UiId
migrate_ModelViewer_Types_UiId old =
    case old of
        Evergreen.V29.ModelViewer.Types.OpenButton ->
            Evergreen.V51.ModelViewer.Types.ListViewport

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.ModelViewer.Types.CloseButton ->
            Evergreen.V51.ModelViewer.Types.ListViewport

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.ModelViewer.Types.ListViewport ->
            Evergreen.V51.ModelViewer.Types.ListViewport

        Evergreen.V29.ModelViewer.Types.Row w3_x0 ->
            Evergreen.V51.ModelViewer.Types.Row w3_x0

        Evergreen.V29.ModelViewer.Types.Choice w3_x0 w3_x1 ->
            Evergreen.V51.ModelViewer.Types.Choice w3_x0 w3_x1

        Evergreen.V29.ModelViewer.Types.EditInput ->
            Evergreen.V51.ModelViewer.Types.EditInput

        Evergreen.V29.ModelViewer.Types.SaveButton ->
            Evergreen.V51.ModelViewer.Types.SaveButton

        Evergreen.V29.ModelViewer.Types.CancelButton ->
            Evergreen.V51.ModelViewer.Types.CancelButton


migrate_Network_Types_UiId : Evergreen.V29.Network.Types.UiId -> Evergreen.V51.Network.Types.UiId
migrate_Network_Types_UiId old =
    case old of
        Evergreen.V29.Network.Types.OpenButton ->
            Evergreen.V51.Network.Types.RefreshButton

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.Network.Types.CloseButton ->
            Evergreen.V51.Network.Types.RefreshButton

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.Network.Types.RefreshButton ->
            Evergreen.V51.Network.Types.RefreshButton

        Evergreen.V29.Network.Types.NetworkButton w3_x0 ->
            Evergreen.V51.Network.Types.NetworkButton (migrate_Network_Types_Ssid w3_x0)

        Evergreen.V29.Network.Types.PasswordInput ->
            Evergreen.V51.Network.Types.PasswordInput

        Evergreen.V29.Network.Types.ShowPasswordButton ->
            Evergreen.V51.Network.Types.ShowPasswordButton

        Evergreen.V29.Network.Types.ConnectButton ->
            Evergreen.V51.Network.Types.ConnectButton

        Evergreen.V29.Network.Types.DisconnectButton ->
            Evergreen.V51.Network.Types.DisconnectButton

        Evergreen.V29.Network.Types.NetworkListViewport ->
            Evergreen.V51.Network.Types.NetworkListViewport


migrate_Paint_Types_UiId : Evergreen.V38.Paint.Types.UiId -> Evergreen.V51.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V38.Paint.Types.OpenButton ->
            Evergreen.V51.Paint.Types.ClearButton

        {- OpenButton is gone in version 51 -}
        Evergreen.V38.Paint.Types.CloseButton ->
            Evergreen.V51.Paint.Types.ClearButton

        {- CloseButton is gone in version 51 -}
        Evergreen.V38.Paint.Types.ClearButton ->
            Evergreen.V51.Paint.Types.ClearButton

        Evergreen.V38.Paint.Types.UndoButton ->
            Evergreen.V51.Paint.Types.UndoButton

        Evergreen.V38.Paint.Types.RedoButton ->
            Evergreen.V51.Paint.Types.RedoButton

        Evergreen.V38.Paint.Types.Canvas ->
            Evergreen.V51.Paint.Types.Canvas

        Evergreen.V38.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V51.Paint.Types.ColorButton w3_x0

        Evergreen.V38.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V51.Paint.Types.BrushButton w3_x0

        Evergreen.V38.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V51.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V38.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V51.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V38.Paint.Types.SaveButton ->
            Evergreen.V51.Paint.Types.SaveButton

        Evergreen.V38.Paint.Types.LoadButton ->
            Evergreen.V51.Paint.Types.LoadButton

        Evergreen.V38.Paint.Types.PicturesViewport ->
            Evergreen.V51.Paint.Types.PicturesViewport

        Evergreen.V38.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V51.Paint.Types.SavedButton w3_x0

        Evergreen.V38.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V51.Paint.Types.DeleteButton w3_x0

        Evergreen.V38.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V51.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V38.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V51.Paint.Types.ColorSlider w3_x0

        Evergreen.V38.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V51.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V38.Paint.Types.PickButton ->
            Evergreen.V51.Paint.Types.PickButton


migrate_ScreenshotViewer_Types_UiId :
    Evergreen.V29.ScreenshotViewer.Types.UiId
    -> Evergreen.V51.ScreenshotViewer.Types.UiId
migrate_ScreenshotViewer_Types_UiId old =
    case old of
        Evergreen.V29.ScreenshotViewer.Types.OpenButton ->
            Evergreen.V51.ScreenshotViewer.Types.PreviewList

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.ScreenshotViewer.Types.CloseButton ->
            Evergreen.V51.ScreenshotViewer.Types.PreviewList

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.ScreenshotViewer.Types.PreviewList ->
            Evergreen.V51.ScreenshotViewer.Types.PreviewList

        Evergreen.V29.ScreenshotViewer.Types.Preview w3_x0 ->
            Evergreen.V51.ScreenshotViewer.Types.Preview w3_x0

        Evergreen.V29.ScreenshotViewer.Types.ImageArea ->
            Evergreen.V51.ScreenshotViewer.Types.ImageArea

        Evergreen.V29.ScreenshotViewer.Types.ZoomInButton ->
            Evergreen.V51.ScreenshotViewer.Types.ZoomInButton

        Evergreen.V29.ScreenshotViewer.Types.ZoomOutButton ->
            Evergreen.V51.ScreenshotViewer.Types.ZoomOutButton

        Evergreen.V29.ScreenshotViewer.Types.ActualSizeButton ->
            Evergreen.V51.ScreenshotViewer.Types.ActualSizeButton

        Evergreen.V29.ScreenshotViewer.Types.FitButton ->
            Evergreen.V51.ScreenshotViewer.Types.FitButton


migrate_TicTacToe_Types_UiId : Evergreen.V29.TicTacToe.Types.UiId -> Evergreen.V51.TicTacToe.Types.UiId
migrate_TicTacToe_Types_UiId old =
    case old of
        Evergreen.V29.TicTacToe.Types.Square w3_x0 ->
            Evergreen.V51.TicTacToe.Types.Square w3_x0

        Evergreen.V29.TicTacToe.Types.NewGameButton ->
            Evergreen.V51.TicTacToe.Types.NewGameButton

        Evergreen.V29.TicTacToe.Types.CloseButton ->
            Evergreen.V51.TicTacToe.Types.Panel

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.TicTacToe.Types.Panel ->
            Evergreen.V51.TicTacToe.Types.Panel


migrate_UiId_LazyKey : Evergreen.V50.UiId.LazyKey -> Evergreen.V51.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V50.UiId.Restored ->
            Evergreen.V51.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V50.VectorEditor.Types.UiId -> Evergreen.V51.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V50.VectorEditor.Types.OpenButton ->
            Evergreen.V51.VectorEditor.Types.Canvas

        {- OpenButton is gone in version 51 -}
        Evergreen.V50.VectorEditor.Types.CloseButton ->
            Evergreen.V51.VectorEditor.Types.Canvas

        {- CloseButton is gone in version 51 -}
        Evergreen.V50.VectorEditor.Types.Canvas ->
            Evergreen.V51.VectorEditor.Types.Canvas

        Evergreen.V50.VectorEditor.Types.UndoButton ->
            Evergreen.V51.VectorEditor.Types.UndoButton

        Evergreen.V50.VectorEditor.Types.RedoButton ->
            Evergreen.V51.VectorEditor.Types.RedoButton

        Evergreen.V50.VectorEditor.Types.AddLayerButton ->
            Evergreen.V51.VectorEditor.Types.AddLayerButton

        Evergreen.V50.VectorEditor.Types.DuplicateButton ->
            Evergreen.V51.VectorEditor.Types.DuplicateButton

        Evergreen.V50.VectorEditor.Types.MirrorButton ->
            Evergreen.V51.VectorEditor.Types.MirrorButton

        Evergreen.V50.VectorEditor.Types.LayersViewport ->
            Evergreen.V51.VectorEditor.Types.LayersViewport

        Evergreen.V50.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V51.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V50.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V51.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V50.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V51.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V50.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V51.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V50.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V51.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V50.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V51.VectorEditor.Types.ColorButton w3_x0


migrate_Weather_Types_UiId : Evergreen.V29.Weather.Types.UiId -> Evergreen.V51.Weather.Types.UiId
migrate_Weather_Types_UiId old =
    case old of
        Evergreen.V29.Weather.Types.RefreshButton ->
            Evergreen.V51.Weather.Types.RefreshButton

        Evergreen.V29.Weather.Types.OpenButton ->
            Evergreen.V51.Weather.Types.RefreshButton

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.Weather.Types.CloseButton ->
            Evergreen.V51.Weather.Types.RefreshButton



{- CloseButton is gone in version 51 -}


migrate_WebViewer_Types_UiId : Evergreen.V29.WebViewer.Types.UiId -> Evergreen.V51.WebViewer.Types.UiId
migrate_WebViewer_Types_UiId old =
    case old of
        Evergreen.V29.WebViewer.Types.OpenButton ->
            Evergreen.V51.WebViewer.Types.UrlInput

        {- OpenButton is gone in version 51 -}
        Evergreen.V29.WebViewer.Types.CloseButton ->
            Evergreen.V51.WebViewer.Types.UrlInput

        {- CloseButton is gone in version 51 -}
        Evergreen.V29.WebViewer.Types.UrlInput ->
            Evergreen.V51.WebViewer.Types.UrlInput

        Evergreen.V29.WebViewer.Types.GoButton ->
            Evergreen.V51.WebViewer.Types.GoButton

        Evergreen.V29.WebViewer.Types.TextModeButton ->
            Evergreen.V51.WebViewer.Types.TextModeButton

        Evergreen.V29.WebViewer.Types.HtmlModeButton ->
            Evergreen.V51.WebViewer.Types.HtmlModeButton

        Evergreen.V29.WebViewer.Types.TextViewport ->
            Evergreen.V51.WebViewer.Types.TextViewport

        Evergreen.V29.WebViewer.Types.HtmlViewport ->
            Evergreen.V51.WebViewer.Types.HtmlViewport


migrate_VectorEditor_EditorState : Evergreen.V50.VectorEditor.EditorState -> Evergreen.V51.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V50.VectorEditor.NodeId -> Evergreen.V51.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_WebViewer_Mode : Evergreen.V46.WebViewer.Mode -> Evergreen.V51.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V46.WebViewer.TextMode ->
            Evergreen.V51.WebViewer.TextMode

        Evergreen.V46.WebViewer.HtmlMode ->
            Evergreen.V51.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V46.WebViewer.Page -> Evergreen.V51.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V46.WebViewer.NoPage ->
            Evergreen.V51.WebViewer.NoPage

        Evergreen.V46.WebViewer.Loading w3_x0 ->
            Evergreen.V51.WebViewer.Loading w3_x0

        Evergreen.V46.WebViewer.Loaded w3_x0 ->
            Evergreen.V51.WebViewer.Loaded
                ((\w3_r1 ->
                    { url = w3_r1.url
                    , status = w3_r1.status
                    , html = w3_r1.html
                    , blocks = List.map migrate_WebViewer_Block w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V46.WebViewer.Failed w3_x0 ->
            Evergreen.V51.WebViewer.Failed w3_x0


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V29.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V51.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = List.map migrate_AsciiCollab_Types_Change old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_AsciiCollab_Types_LocalGridChangeData :
    Evergreen.V29.AsciiCollab.Types.LocalGridChangeData
    -> Evergreen.V51.AsciiCollab.Types.LocalGridChangeData
migrate_AsciiCollab_Types_LocalGridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    }


migrate_AsciiCollab_Types_UserId : Evergreen.V29.AsciiCollab.Types.UserId -> Evergreen.V51.AsciiCollab.Types.UserId
migrate_AsciiCollab_Types_UserId old =
    case old of
        Evergreen.V29.AsciiCollab.Types.UserId w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.UserId w3_x0


migrate_Code_Types_ActionsStep : Evergreen.V41.Code.Types.ActionsStep -> Evergreen.V51.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V41.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V51.Code.Types.ChoosingAction w3_x0

        Evergreen.V41.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V51.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V41.Code.Types.Renaming ->
            Evergreen.V51.Code.Types.Renaming

        Evergreen.V41.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V51.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V41.Code.Types.GitStatus -> Evergreen.V51.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V41.Code.Types.GitIdle ->
            Evergreen.V51.Code.Types.GitIdle

        Evergreen.V41.Code.Types.GitWorking w3_x0 ->
            Evergreen.V51.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V41.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V51.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V41.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V51.Code.Types.GitFailed w3_x0 w3_x1


migrate_Email_MessageState : Evergreen.V29.Email.MessageState -> Evergreen.V51.Email.MessageState
migrate_Email_MessageState old =
    case old of
        Evergreen.V29.Email.MessageLoading ->
            Evergreen.V51.Email.MessageLoading

        Evergreen.V29.Email.MessageLoaded w3_x0 ->
            Evergreen.V51.Email.MessageLoaded w3_x0

        Evergreen.V29.Email.MessageFailed w3_x0 ->
            Evergreen.V51.Email.MessageFailed w3_x0


migrate_Email_Job : Evergreen.V29.Email.Job -> Evergreen.V51.Email.Job
migrate_Email_Job old =
    case old of
        Evergreen.V29.Email.ListInbox ->
            Evergreen.V51.Email.ListInbox

        Evergreen.V29.Email.ReadMessage w3_x0 ->
            Evergreen.V51.Email.ReadMessage w3_x0


migrate_Email_Stage : Evergreen.V29.Email.Stage -> Evergreen.V51.Email.Stage
migrate_Email_Stage old =
    case old of
        Evergreen.V29.Email.Connecting ->
            Evergreen.V51.Email.Connecting

        Evergreen.V29.Email.WaitingForGreeting ->
            Evergreen.V51.Email.WaitingForGreeting

        Evergreen.V29.Email.LoggingIn ->
            Evergreen.V51.Email.LoggingIn

        Evergreen.V29.Email.Selecting ->
            Evergreen.V51.Email.Selecting

        Evergreen.V29.Email.Fetching ->
            Evergreen.V51.Email.Fetching


migrate_HackerNews_Types_Comment : Evergreen.V29.HackerNews.Types.Comment -> Evergreen.V51.HackerNews.Types.Comment
migrate_HackerNews_Types_Comment old =
    case old of
        Evergreen.V29.HackerNews.Types.Comment w3_x0 ->
            Evergreen.V51.HackerNews.Types.Comment
                ((\w3_r1 ->
                    { index = w3_r1.index
                    , author = w3_r1.author
                    , date = w3_r1.date
                    , grey = w3_r1.grey
                    , content = List.map migrate_HackerNews_Types_Span w3_r1.content
                    , children = List.map migrate_HackerNews_Types_Comment w3_r1.children
                    , descendants = w3_r1.descendants
                    , isExpanded = w3_r1.isExpanded
                    }
                 )
                    w3_x0
                )


migrate_HackerNews_Types_Post : Evergreen.V29.HackerNews.Types.Post -> Evergreen.V51.HackerNews.Types.Post
migrate_HackerNews_Types_Post old =
    { id = migrate_HackerNews_Types_PostId old.id
    , title = old.title
    , comments = old.comments
    }


migrate_History_Types_FileChange : Evergreen.V33.History.Types.FileChange -> Evergreen.V51.History.Types.FileChange
migrate_History_Types_FileChange old =
    { filename = old.filename
    , status = old.status
    , patch = old.patch
    }


migrate_Install_Types_Target : Evergreen.V29.Install.Types.Target -> Evergreen.V51.Install.Types.Target
migrate_Install_Types_Target old =
    case old of
        Evergreen.V29.Install.Types.FreeSpace w3_x0 ->
            Evergreen.V51.Install.Types.FreeSpace w3_x0

        Evergreen.V29.Install.Types.InPartition w3_x0 ->
            Evergreen.V51.Install.Types.InPartition w3_x0

        Evergreen.V29.Install.Types.WholeDisk ->
            Evergreen.V51.Install.Types.WholeDisk


migrate_Install_Types_Region : Evergreen.V29.Install.Types.Region -> Evergreen.V51.Install.Types.Region
migrate_Install_Types_Region old =
    { start = old.start
    , bytes = old.bytes
    , partition = Maybe.map migrate_Install_Types_Partition old.partition
    }


migrate_Install_Types_Table : Evergreen.V29.Install.Types.Table -> Evergreen.V51.Install.Types.Table
migrate_Install_Types_Table old =
    case old of
        Evergreen.V29.Install.Types.Gpt ->
            Evergreen.V51.Install.Types.Gpt

        Evergreen.V29.Install.Types.Mbr ->
            Evergreen.V51.Install.Types.Mbr

        Evergreen.V29.Install.Types.NoTable ->
            Evergreen.V51.Install.Types.NoTable


migrate_Network_WifiSecurity : Evergreen.V29.Network.WifiSecurity -> Evergreen.V51.Network.WifiSecurity
migrate_Network_WifiSecurity old =
    case old of
        Evergreen.V29.Network.Open ->
            Evergreen.V51.Network.Open

        Evergreen.V29.Network.Wpa ->
            Evergreen.V51.Network.Wpa

        Evergreen.V29.Network.Enterprise ->
            Evergreen.V51.Network.Enterprise

        Evergreen.V29.Network.Wep ->
            Evergreen.V51.Network.Wep

        Evergreen.V29.Network.Wpa3 ->
            Evergreen.V51.Network.Wpa3


migrate_Network_WifiState : Evergreen.V29.Network.WifiState -> Evergreen.V51.Network.WifiState
migrate_Network_WifiState old =
    case old of
        Evergreen.V29.Network.Idle ->
            Evergreen.V51.Network.Idle

        Evergreen.V29.Network.Connecting ->
            Evergreen.V51.Network.Connecting

        Evergreen.V29.Network.Dhcp ->
            Evergreen.V51.Network.Dhcp

        Evergreen.V29.Network.Connected ->
            Evergreen.V51.Network.Connected

        Evergreen.V29.Network.Failed ->
            Evergreen.V51.Network.Failed


migrate_Network_WiredState : Evergreen.V29.Network.WiredState -> Evergreen.V51.Network.WiredState
migrate_Network_WiredState old =
    case old of
        Evergreen.V29.Network.WiredNoCable ->
            Evergreen.V51.Network.WiredNoCable

        Evergreen.V29.Network.WiredDhcp ->
            Evergreen.V51.Network.WiredDhcp

        Evergreen.V29.Network.WiredConnected ->
            Evergreen.V51.Network.WiredConnected

        Evergreen.V29.Network.WiredFailed ->
            Evergreen.V51.Network.WiredFailed


migrate_Paint_Picture : Evergreen.V45.Paint.Picture -> Evergreen.V51.Paint.Picture
migrate_Paint_Picture old =
    { canvas = migrate_Paint_Canvas old.canvas
    , pixels = old.pixels
    }


migrate_Calculator_Types_Key : Evergreen.V29.Calculator.Types.Key -> Evergreen.V51.Calculator.Types.Key
migrate_Calculator_Types_Key old =
    case old of
        Evergreen.V29.Calculator.Types.Digit w3_x0 ->
            Evergreen.V51.Calculator.Types.Digit w3_x0

        Evergreen.V29.Calculator.Types.Point ->
            Evergreen.V51.Calculator.Types.Point

        Evergreen.V29.Calculator.Types.Operator w3_x0 ->
            Evergreen.V51.Calculator.Types.Operator (migrate_Calculator_Types_Operator w3_x0)

        Evergreen.V29.Calculator.Types.Equals ->
            Evergreen.V51.Calculator.Types.Equals

        Evergreen.V29.Calculator.Types.Negate ->
            Evergreen.V51.Calculator.Types.Negate

        Evergreen.V29.Calculator.Types.Backspace ->
            Evergreen.V51.Calculator.Types.Backspace

        Evergreen.V29.Calculator.Types.Clear ->
            Evergreen.V51.Calculator.Types.Clear


migrate_Email_Types_Field : Evergreen.V29.Email.Types.Field -> Evergreen.V51.Email.Types.Field
migrate_Email_Types_Field old =
    case old of
        Evergreen.V29.Email.Types.AddressField ->
            Evergreen.V51.Email.Types.AddressField

        Evergreen.V29.Email.Types.PasswordField ->
            Evergreen.V51.Email.Types.PasswordField

        Evergreen.V29.Email.Types.ServerField ->
            Evergreen.V51.Email.Types.ServerField


migrate_VectorEditor_Layer : Evergreen.V50.VectorEditor.Layer -> Evergreen.V51.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = old.color
    }


migrate_WebViewer_Block : Evergreen.V46.WebViewer.Block -> Evergreen.V51.WebViewer.Block
migrate_WebViewer_Block old =
    case old of
        Evergreen.V46.WebViewer.TextBlock w3_x0 ->
            Evergreen.V51.WebViewer.TextBlock w3_x0

        Evergreen.V46.WebViewer.ImageBlock w3_x0 ->
            Evergreen.V51.WebViewer.ImageBlock w3_x0


migrate_WebViewer_PageImage : Evergreen.V46.WebViewer.PageImage -> Evergreen.V51.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V29.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V51.AsciiCollab.LocalGrid.LocalGrid
migrate_AsciiCollab_LocalGrid_LocalGrid old =
    { grid = migrate_AsciiCollab_Types_Grid old.grid
    , undoHistory = old.undoHistory
    , redoHistory = old.redoHistory
    , user = migrate_AsciiCollab_Types_UserId old.user
    , hiddenUsers = SeqSet.fromList (List.map migrate_AsciiCollab_Types_UserId (SeqSet.toList old.hiddenUsers))
    , adminHiddenUsers =
        SeqSet.fromList
            (List.map migrate_AsciiCollab_Types_UserId (SeqSet.toList old.adminHiddenUsers))
    , viewBounds = migrate_AsciiCollab_Types_Bounds old.viewBounds
    , undoCurrent = old.undoCurrent
    }


migrate_AsciiCollab_Types_Change : Evergreen.V29.AsciiCollab.Types.Change -> Evergreen.V51.AsciiCollab.Types.Change
migrate_AsciiCollab_Types_Change old =
    case old of
        Evergreen.V29.AsciiCollab.Types.LocalChange w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.LocalChange (migrate_AsciiCollab_Types_LocalChange w3_x0)

        Evergreen.V29.AsciiCollab.Types.ServerChange w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.ServerChange (migrate_AsciiCollab_Types_ServerChange w3_x0)

        Evergreen.V29.AsciiCollab.Types.ClientChange w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.ClientChange (migrate_AsciiCollab_Types_ClientChange w3_x0)


migrate_AsciiCollab_Types_Ascii : Evergreen.V29.AsciiCollab.Types.Ascii -> Evergreen.V51.AsciiCollab.Types.Ascii
migrate_AsciiCollab_Types_Ascii old =
    case old of
        Evergreen.V29.AsciiCollab.Types.Ascii w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.Ascii w3_x0


migrate_AsciiCollab_Types_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V29.AsciiCollab.Types.Nonempty old_a
    -> Evergreen.V51.AsciiCollab.Types.Nonempty new_a
migrate_AsciiCollab_Types_Nonempty migrate_a old =
    case old of
        Evergreen.V29.AsciiCollab.Types.Nonempty w3_x0 w3_x1 ->
            Evergreen.V51.AsciiCollab.Types.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_Code_Types_GitWork : Evergreen.V41.Code.Types.GitWork -> Evergreen.V51.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    }


migrate_HackerNews_Types_Span : Evergreen.V29.HackerNews.Types.Span -> Evergreen.V51.HackerNews.Types.Span
migrate_HackerNews_Types_Span old =
    { text = old.text
    , link = old.link
    , isItalic = old.isItalic
    }


migrate_Install_Types_Partition : Evergreen.V29.Install.Types.Partition -> Evergreen.V51.Install.Types.Partition
migrate_Install_Types_Partition old =
    { number = old.number
    , name = old.name
    , contents = migrate_Install_Types_Contents old.contents
    }


migrate_VectorEditor_Node : Evergreen.V50.VectorEditor.Node -> Evergreen.V51.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_WebViewer_ImageState : Evergreen.V46.WebViewer.ImageState -> Evergreen.V51.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V46.WebViewer.ImageLoading ->
            Evergreen.V51.WebViewer.ImageLoading

        Evergreen.V46.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V51.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V46.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V51.WebViewer.ImageFailed w3_x0


migrate_AsciiCollab_Types_Bounds :
    Evergreen.V29.AsciiCollab.Types.Bounds old_unit
    -> Evergreen.V51.AsciiCollab.Types.Bounds new_unit
migrate_AsciiCollab_Types_Bounds old =
    case old of
        Evergreen.V29.AsciiCollab.Types.Bounds w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.Bounds
                ((\w3_r1 -> { min = migrate_Coord_Coord w3_r1.min, max = migrate_Coord_Coord w3_r1.max }) w3_x0)


migrate_AsciiCollab_Types_Grid : Evergreen.V29.AsciiCollab.Types.Grid -> Evergreen.V51.AsciiCollab.Types.Grid
migrate_AsciiCollab_Types_Grid old =
    case old of
        Evergreen.V29.AsciiCollab.Types.Grid w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.Grid (Dict.map (\_ -> migrate_AsciiCollab_Types_Cell) w3_x0)


migrate_AsciiCollab_Types_ClientChange :
    Evergreen.V29.AsciiCollab.Types.ClientChange
    -> Evergreen.V51.AsciiCollab.Types.ClientChange
migrate_AsciiCollab_Types_ClientChange old =
    case old of
        Evergreen.V29.AsciiCollab.Types.ViewBoundsChange w3_x0 w3_x1 ->
            Evergreen.V51.AsciiCollab.Types.ViewBoundsChange
                (migrate_AsciiCollab_Types_Bounds w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_AsciiCollab_Types_Cell w3_t2_1 ))
                    w3_x1
                )


migrate_AsciiCollab_Types_ServerChange :
    Evergreen.V29.AsciiCollab.Types.ServerChange
    -> Evergreen.V51.AsciiCollab.Types.ServerChange
migrate_AsciiCollab_Types_ServerChange old =
    case old of
        Evergreen.V29.AsciiCollab.Types.ServerGridChange w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.ServerGridChange (migrate_AsciiCollab_Types_GridChangeData w3_x0)

        Evergreen.V29.AsciiCollab.Types.ServerUndoPoint w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.ServerUndoPoint
                ((\w3_r1 -> { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, undoPoints = w3_r1.undoPoints })
                    w3_x0
                )

        Evergreen.V29.AsciiCollab.Types.ServerToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.ServerToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Code_Types_GitStep : Evergreen.V41.Code.Types.GitStep -> Evergreen.V51.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V41.Code.Types.GettingBase ->
            Evergreen.V51.Code.Types.GettingBase

        Evergreen.V41.Code.Types.MakingTree ->
            Evergreen.V51.Code.Types.MakingTree

        Evergreen.V41.Code.Types.MakingCommit ->
            Evergreen.V51.Code.Types.MakingCommit

        Evergreen.V41.Code.Types.Pushing w3_x0 ->
            Evergreen.V51.Code.Types.Pushing w3_x0

        Evergreen.V41.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V51.Code.Types.MakingBranch w3_x0 w3_x1


migrate_Install_Types_Contents : Evergreen.V29.Install.Types.Contents -> Evergreen.V51.Install.Types.Contents
migrate_Install_Types_Contents old =
    case old of
        Evergreen.V29.Install.Types.EfiSystem ->
            Evergreen.V51.Install.Types.EfiSystem

        Evergreen.V29.Install.Types.Ntfs ->
            Evergreen.V51.Install.Types.Ntfs

        Evergreen.V29.Install.Types.BitLocker ->
            Evergreen.V51.Install.Types.BitLocker

        Evergreen.V29.Install.Types.Ext4 ->
            Evergreen.V51.Install.Types.Ext4

        Evergreen.V29.Install.Types.Btrfs ->
            Evergreen.V51.Install.Types.Btrfs

        Evergreen.V29.Install.Types.Fat ->
            Evergreen.V51.Install.Types.Fat

        Evergreen.V29.Install.Types.Swap ->
            Evergreen.V51.Install.Types.Swap

        Evergreen.V29.Install.Types.Luks ->
            Evergreen.V51.Install.Types.Luks

        Evergreen.V29.Install.Types.MicrosoftReserved ->
            Evergreen.V51.Install.Types.MicrosoftReserved

        Evergreen.V29.Install.Types.WindowsRecovery ->
            Evergreen.V51.Install.Types.WindowsRecovery

        Evergreen.V29.Install.Types.ElmOsData ->
            Evergreen.V51.Install.Types.ElmOsData

        Evergreen.V29.Install.Types.ElmOsTools ->
            Evergreen.V51.Install.Types.ElmOsTools

        Evergreen.V29.Install.Types.Empty ->
            Evergreen.V51.Install.Types.Empty

        Evergreen.V29.Install.Types.Other ->
            Evergreen.V51.Install.Types.Other


migrate_WebViewer_Picture : Evergreen.V46.WebViewer.Picture -> Evergreen.V51.WebViewer.Picture
migrate_WebViewer_Picture old =
    old


migrate_AsciiCollab_Types_Cell : Evergreen.V29.AsciiCollab.Types.Cell -> Evergreen.V51.AsciiCollab.Types.Cell
migrate_AsciiCollab_Types_Cell old =
    case old of
        Evergreen.V29.AsciiCollab.Types.Cell w3_x0 ->
            Evergreen.V51.AsciiCollab.Types.Cell
                ((\w3_r1 ->
                    { history =
                        List.map
                            (\w3_r3 ->
                                { userId = migrate_AsciiCollab_Types_UserId w3_r3.userId
                                , position = w3_r3.position
                                , line = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii w3_r3.line
                                }
                            )
                            w3_r1.history
                    , undoPoint = w3_r1.undoPoint
                    }
                 )
                    w3_x0
                )


migrate_AsciiCollab_Types_GridChangeData :
    Evergreen.V29.AsciiCollab.Types.GridChangeData
    -> Evergreen.V51.AsciiCollab.Types.GridChangeData
migrate_AsciiCollab_Types_GridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    , userId = migrate_AsciiCollab_Types_UserId old.userId
    }
