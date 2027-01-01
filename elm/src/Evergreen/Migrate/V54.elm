module Evergreen.Migrate.V54 exposing (migrate_Ui_Screenshot, model)

{-| How a Model saved by version 53 becomes one of version 54 (changed: Code.Model, CodeEditor.Document.Document; new: CodeEditor.Declarations.Declarations).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 54 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V51.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V34.Brightness, Evergreen.V51.Calculator.Types, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V53.Code.Types, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V51.DebugInfo.Types, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email.Imap, Evergreen.V51.Email.Types, Evergreen.V51.HackerNews.Types, Evergreen.V51.History.Types, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V51.Install.Types, Evergreen.V40.MidiViewer.Midi, Evergreen.V51.MidiViewer.Types, Evergreen.V51.ModelViewer, Evergreen.V51.ModelViewer.Types, Evergreen.V29.Network.Ipv4, Evergreen.V51.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V52.NonemptyArray, Evergreen.V53.Paint.Types, Evergreen.V51.ScreenshotViewer, Evergreen.V51.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V39.TypeCheck.Run, Evergreen.V53.UiId, Evergreen.V49.VectorEditor.Fill, Evergreen.V53.VectorEditor.Types, Evergreen.V51.Weather.Types, Evergreen.V51.WebViewer, Evergreen.V46.WebViewer.Picture, Evergreen.V51.WebViewer.Types, Evergreen.V46.Workers.
A function of version 54 can still be called as `Evergreen.V54.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V29.Button
import Evergreen.V29.CodeEditor.Document
import Evergreen.V29.Coord
import Evergreen.V29.Display
import Evergreen.V29.Units
import Evergreen.V29.Weather
import Evergreen.V39.TypeCheck
import Evergreen.V40.MidiViewer.MidiFile
import Evergreen.V45.CodeEditor
import Evergreen.V45.Sprite
import Evergreen.V45.TextInput
import Evergreen.V45.TextInputMultiline
import Evergreen.V51.AsciiCollab
import Evergreen.V51.AsciiCollab.LocalGrid
import Evergreen.V51.Calculator
import Evergreen.V51.Email
import Evergreen.V51.HackerNews
import Evergreen.V51.Install
import Evergreen.V51.MidiViewer
import Evergreen.V51.Network
import Evergreen.V52.NonemptyArray
import Evergreen.V53.Code
import Evergreen.V53.Main
import Evergreen.V53.Paint
import Evergreen.V53.Ui
import Evergreen.V53.VectorEditor
import Evergreen.V54.AsciiCollab
import Evergreen.V54.AsciiCollab.LocalGrid
import Evergreen.V54.Button
import Evergreen.V54.Calculator
import Evergreen.V54.Code
import Evergreen.V54.CodeEditor
import Evergreen.V54.CodeEditor.Declarations exposing (Declarations(..))
import Evergreen.V54.CodeEditor.Document
import Evergreen.V54.Display
import Evergreen.V54.Email
import Evergreen.V54.HackerNews
import Evergreen.V54.Install
import Evergreen.V54.Main
import Evergreen.V54.MidiViewer
import Evergreen.V54.MidiViewer.MidiFile
import Evergreen.V54.Network
import Evergreen.V54.Paint
import Evergreen.V54.TextInput
import Evergreen.V54.TextInputMultiline
import Evergreen.V54.TypeCheck
import Evergreen.V54.Ui
import Evergreen.V54.Units
import Evergreen.V54.VectorEditor
import Evergreen.V54.Weather
import Interned
import LargeData
import Quantity
import SeqDict


model : Evergreen.V53.Main.Model -> Evergreen.V54.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V53.Main.Model -> Evergreen.V54.Main.Model
migrate_Main_Model old =
    { displays = List.map migrate_Display_Display old.displays
    , appDisplays = old.appDisplays
    , mouse = migrate_Coord_Coord old.mouse
    , colorIndex = old.colorIndex
    , pressed = old.pressed
    , renderer = old.renderer
    , stats = old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = old.frameTimings
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = migrate_TypeCheck_TypeCheckCache old.typeCheck
    , typeCheckSaved = old.typeCheckSaved
    , shift = old.shift
    , ctrl = old.ctrl
    , alt = old.alt
    , capsLock = old.capsLock
    , lastPressedKeys = old.lastPressedKeys
    , clipboard = old.clipboard
    , selectingText = old.selectingText
    , network = migrate_Network_Network old.network
    , weather = migrate_Weather_WeatherState old.weather
    , lastSnapshot = old.lastSnapshot
    , time = old.time
    , utcOffsetMinutes = old.utcOffsetMinutes
    , geoUrl = old.geoUrl
    , weatherUrl = old.weatherUrl
    , system = old.system
    , sleeps = old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , news = old.news
    , hackerNews = migrate_HackerNews_Model old.hackerNews
    , email = migrate_Email_Model old.email
    , webViewer = old.webViewer
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = migrate_Calculator_Model old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model identity old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources })
            old.uiSourceMap
    , screenshotViewer = old.screenshotViewer
    , install = migrate_Install_Model old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , midiViewer = migrate_MidiViewer_Model old.midiViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = List.map LargeData.migrate old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    }


migrate_AsciiCollab_Model : Evergreen.V51.AsciiCollab.Model -> Evergreen.V54.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    { connection = migrate_AsciiCollab_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , appVersion = old.appVersion
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , state = migrate_AsciiCollab_State old.state
    , cursor = old.cursor
    , lineStart = old.lineStart
    , viewPoint = old.viewPoint
    , scrollRemainder = old.scrollRemainder
    , pendingChanges = old.pendingChanges
    , now = old.now
    , lastUndoPoint = old.lastUndoPoint
    , lastSent = old.lastSent
    }


migrate_Calculator_Model : Evergreen.V51.Calculator.Model -> Evergreen.V54.Calculator.Model
migrate_Calculator_Model old =
    { entry = migrate_Calculator_Entry old.entry
    , pending = old.pending
    , repeat = old.repeat
    }


migrate_Code_Model : Evergreen.V53.Code.Model -> Evergreen.V54.Code.Model
migrate_Code_Model old =
    { local = old.local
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
    , moduleSearch = old.moduleSearch
    , lastShift = old.lastShift
    , lastKey = old.lastKey
    , usages = old.usages
    , actions = old.actions
    , suggestion = 0

    {- suggestion is new in version 54 -}
    , checkedOut = old.checkedOut
    , removed = old.removed
    }


migrate_Coord_Coord : Evergreen.V29.Coord.Coord old_units -> Evergreen.V29.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_Display_Display : Evergreen.V29.Display.Display -> Evergreen.V54.Display.Display
migrate_Display_Display old =
    { id = old.id
    , name = old.name
    , position = migrate_Coord_Coord old.position
    , size = migrate_Coord_Coord old.size
    , sizeMm = old.sizeMm
    }


migrate_Email_Model : Evergreen.V51.Email.Model -> Evergreen.V54.Email.Model
migrate_Email_Model old =
    { account = Maybe.map migrate_Email_Account old.account
    , inbox = List.map migrate_Email_Summary old.inbox
    , page = migrate_Email_Page old.page
    , session = Maybe.map migrate_Email_Session old.session
    , sessionCount = old.sessionCount
    , error = old.error
    }


migrate_HackerNews_Model : Evergreen.V51.HackerNews.Model -> Evergreen.V54.HackerNews.Model
migrate_HackerNews_Model old =
    { data = migrate_HackerNews_HackerNewsState old.data
    , page = migrate_HackerNews_Page old.page
    , comments =
        SeqDict.map
            (\_ -> \w3_r2 -> { opened = w3_r2.opened, state = migrate_HackerNews_CommentsState w3_r2.state })
            old.comments
    , openCount = old.openCount
    }


migrate_Install_Model : Evergreen.V51.Install.Model -> Evergreen.V54.Install.Model
migrate_Install_Model old =
    { disks = old.disks
    , chosen = Maybe.map migrate_Install_Choice old.chosen
    , keepData = old.keepData
    , confirming = old.confirming
    , status = old.status
    }


migrate_Main_PowerAction : Evergreen.V53.Main.PowerAction -> Evergreen.V54.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V53.Main.PowerOff ->
            Evergreen.V54.Main.PowerOff

        Evergreen.V53.Main.Restart ->
            Evergreen.V54.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V53.Main.ScreenshotPreview -> Evergreen.V54.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { display = migrate_Display_Display old.display
    , recording = migrate_Ui_ScreenRecording old.recording
    }


migrate_MidiViewer_Model : Evergreen.V51.MidiViewer.Model -> Evergreen.V54.MidiViewer.Model
migrate_MidiViewer_Model old =
    { devices = old.devices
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


migrate_Network_Network : Evergreen.V51.Network.Network -> Evergreen.V54.Network.Network
migrate_Network_Network old =
    { wifiDevice = migrate_Network_WifiDevice old.wifiDevice
    , networks = List.map migrate_Network_WifiNetwork old.networks
    , scanning = old.scanning
    , wifiStatus = migrate_Network_WifiStatus old.wifiStatus
    , wired = List.map migrate_Network_WiredLink old.wired
    , selected = Maybe.map migrate_Network_WifiNetwork old.selected
    , savedWifiPasswords = old.savedWifiPasswords
    , showPassword = old.showPassword
    }


migrate_Paint_Model : Evergreen.V53.Paint.Model -> Evergreen.V54.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = old.space
    , channels = old.channels
    , slider = old.slider
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = old.tool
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


migrate_TypeCheck_TypeCheckCache : Evergreen.V39.TypeCheck.TypeCheckCache -> Evergreen.V54.TypeCheck.TypeCheckCache
migrate_TypeCheck_TypeCheckCache old =
    Evergreen.V54.TypeCheck.emptyCache


migrate_Ui_LazyCache : Evergreen.V53.Ui.LazyCache old_id -> Evergreen.V54.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V54.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V53.Ui.Model old_id -> Evergreen.V54.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                (SeqDict.toList old.uiState)
            )
    , mouseStill =
        (\w3_r1 -> { at = migrate_Coord_Coord w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Screenshot : Evergreen.V53.Ui.Screenshot -> Evergreen.V54.Ui.Screenshot
migrate_Ui_Screenshot old =
    { nodes =
        List.foldl
            (\w3_p1_v w3_p1_acc ->
                Tuple.second (Interned.intern (migrate_Ui_ElementCompact (Interned.value w3_p1_v)) w3_p1_acc)
            )
            Interned.empty
            (List.filterMap (\w3_p1_i -> Interned.byId w3_p1_i old.nodes) (List.range 0 (Interned.size old.nodes - 1)))
    , frame = migrate_Ui_Frame old.frame
    }


migrate_Ui_Source : Evergreen.V53.Ui.Source -> Evergreen.V54.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_VectorEditor_Model : Evergreen.V53.VectorEditor.Model -> Evergreen.V54.VectorEditor.Model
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
    , saved = old.saved
    }


migrate_Weather_WeatherState : Evergreen.V29.Weather.WeatherState -> Evergreen.V54.Weather.WeatherState
migrate_Weather_WeatherState old =
    case old of
        Evergreen.V29.Weather.NoWeather ->
            Evergreen.V54.Weather.NoWeather

        Evergreen.V29.Weather.FindingPlace ->
            Evergreen.V54.Weather.FindingPlace

        Evergreen.V29.Weather.LoadingForecast w3_x0 ->
            Evergreen.V54.Weather.LoadingForecast (migrate_Weather_Place w3_x0)

        Evergreen.V29.Weather.GotWeather w3_x0 w3_x1 ->
            Evergreen.V54.Weather.GotWeather (migrate_Weather_Place w3_x0) (migrate_Weather_Forecast w3_x1)

        Evergreen.V29.Weather.WeatherFailed w3_x0 ->
            Evergreen.V54.Weather.WeatherFailed w3_x0


migrate_AsciiCollab_Connection : Evergreen.V51.AsciiCollab.Connection -> Evergreen.V54.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V51.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V54.AsciiCollab.Disconnected w3_x0

        Evergreen.V51.AsciiCollab.WaitingForId ->
            Evergreen.V54.AsciiCollab.WaitingForId

        Evergreen.V51.AsciiCollab.Connecting ->
            Evergreen.V54.AsciiCollab.Connecting

        Evergreen.V51.AsciiCollab.Connected ->
            Evergreen.V54.AsciiCollab.Connected


migrate_AsciiCollab_State : Evergreen.V51.AsciiCollab.State -> Evergreen.V54.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V51.AsciiCollab.NotLoaded ->
            Evergreen.V54.AsciiCollab.NotLoaded

        Evergreen.V51.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V54.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_Calculator_Entry : Evergreen.V51.Calculator.Entry -> Evergreen.V54.Calculator.Entry
migrate_Calculator_Entry old =
    case old of
        Evergreen.V51.Calculator.Typed w3_x0 ->
            Evergreen.V54.Calculator.Typed w3_x0

        Evergreen.V51.Calculator.Shown w3_x0 ->
            Evergreen.V54.Calculator.Shown w3_x0

        Evergreen.V51.Calculator.Error ->
            Evergreen.V54.Calculator.Error


migrate_Email_Account : Evergreen.V51.Email.Account -> Evergreen.V54.Email.Account
migrate_Email_Account old =
    { server = old.server
    , address = old.address
    , password = old.password
    }


migrate_Email_Page : Evergreen.V51.Email.Page -> Evergreen.V54.Email.Page
migrate_Email_Page old =
    case old of
        Evergreen.V51.Email.InboxPage ->
            Evergreen.V54.Email.InboxPage

        Evergreen.V51.Email.MessagePage w3_x0 ->
            Evergreen.V54.Email.MessagePage
                ((\w3_r1 -> { uid = w3_r1.uid, state = migrate_Email_MessageState w3_r1.state }) w3_x0)


migrate_Email_Session : Evergreen.V51.Email.Session -> Evergreen.V54.Email.Session
migrate_Email_Session old =
    { id = old.id
    , job = migrate_Email_Job old.job
    , stage = migrate_Email_Stage old.stage
    , buffer = old.buffer
    , exists = old.exists
    , results = old.results
    , startedAt = old.startedAt
    }


migrate_Email_Summary : Evergreen.V51.Email.Summary -> Evergreen.V54.Email.Summary
migrate_Email_Summary old =
    { uid = old.uid
    , from = old.from
    , subject = old.subject
    , date = old.date
    , seen = old.seen
    }


migrate_HackerNews_CommentsState : Evergreen.V51.HackerNews.CommentsState -> Evergreen.V54.HackerNews.CommentsState
migrate_HackerNews_CommentsState old =
    case old of
        Evergreen.V51.HackerNews.CommentsLoading ->
            Evergreen.V54.HackerNews.CommentsLoading

        Evergreen.V51.HackerNews.CommentsLoaded w3_x0 ->
            Evergreen.V54.HackerNews.CommentsLoaded w3_x0

        Evergreen.V51.HackerNews.CommentsLoadFailed w3_x0 ->
            Evergreen.V54.HackerNews.CommentsLoadFailed w3_x0


migrate_HackerNews_HackerNewsState :
    Evergreen.V51.HackerNews.HackerNewsState
    -> Evergreen.V54.HackerNews.HackerNewsState
migrate_HackerNews_HackerNewsState old =
    case old of
        Evergreen.V51.HackerNews.NotLoading ->
            Evergreen.V54.HackerNews.NotLoading

        Evergreen.V51.HackerNews.Loading w3_x0 ->
            Evergreen.V54.HackerNews.Loading w3_x0

        Evergreen.V51.HackerNews.Loaded w3_x0 ->
            Evergreen.V54.HackerNews.Loaded w3_x0

        Evergreen.V51.HackerNews.LoadFailed w3_x0 ->
            Evergreen.V54.HackerNews.LoadFailed w3_x0


migrate_HackerNews_Page : Evergreen.V51.HackerNews.Page -> Evergreen.V54.HackerNews.Page
migrate_HackerNews_Page old =
    case old of
        Evergreen.V51.HackerNews.PostsPage ->
            Evergreen.V54.HackerNews.PostsPage

        Evergreen.V51.HackerNews.CommentsPage w3_x0 w3_x1 ->
            Evergreen.V54.HackerNews.CommentsPage w3_x0 w3_x1


migrate_Install_Choice : Evergreen.V51.Install.Choice -> Evergreen.V54.Install.Choice
migrate_Install_Choice old =
    case old of
        Evergreen.V51.Install.InstallOn w3_x0 w3_x1 ->
            Evergreen.V54.Install.InstallOn w3_x0 w3_x1

        Evergreen.V51.Install.UpdateOn w3_x0 ->
            Evergreen.V54.Install.UpdateOn w3_x0


migrate_Ui_ScreenRecording : Evergreen.V53.Ui.ScreenRecording -> Evergreen.V54.Ui.ScreenRecording
migrate_Ui_ScreenRecording old =
    { nodes =
        List.foldl
            (\w3_p1_v w3_p1_acc ->
                Tuple.second (Interned.intern (migrate_Ui_ElementCompact (Interned.value w3_p1_v)) w3_p1_acc)
            )
            Interned.empty
            (List.filterMap (\w3_p1_i -> Interned.byId w3_p1_i old.nodes) (List.range 0 (Interned.size old.nodes - 1)))
    , frames = migrate_NonemptyArray_NonemptyArray migrate_Ui_Frame old.frames
    }


migrate_MidiViewer_Browser : Evergreen.V51.MidiViewer.Browser -> Evergreen.V54.MidiViewer.Browser
migrate_MidiViewer_Browser old =
    { path = old.path
    , entries = old.entries
    , problem = old.problem
    }


migrate_MidiViewer_HeldNote : Evergreen.V51.MidiViewer.HeldNote -> Evergreen.V54.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V51.MidiViewer.PlayedNote -> Evergreen.V54.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V51.MidiViewer.Song -> Evergreen.V54.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = migrate_MidiViewer_MidiFile_Song old.song
    , position = old.position
    , playingSince = old.playingSince
    , tempoPercent = old.tempoPercent
    , startPoint = old.startPoint
    }


migrate_Network_WifiDevice : Evergreen.V51.Network.WifiDevice -> Evergreen.V54.Network.WifiDevice
migrate_Network_WifiDevice old =
    case old of
        Evergreen.V51.Network.Unknown ->
            Evergreen.V54.Network.Unknown

        Evergreen.V51.Network.NoCard ->
            Evergreen.V54.Network.NoCard

        Evergreen.V51.Network.Card w3_x0 ->
            Evergreen.V54.Network.Card w3_x0


migrate_Network_WifiNetwork : Evergreen.V51.Network.WifiNetwork -> Evergreen.V54.Network.WifiNetwork
migrate_Network_WifiNetwork old =
    { ssid = old.ssid
    , signal = old.signal
    , security = migrate_Network_WifiSecurity old.security
    }


migrate_Network_WifiStatus : Evergreen.V51.Network.WifiStatus -> Evergreen.V54.Network.WifiStatus
migrate_Network_WifiStatus old =
    { state = migrate_Network_WifiState old.state
    , ssid = old.ssid
    , ip = old.ip
    , error = old.error
    }


migrate_Network_WiredLink : Evergreen.V51.Network.WiredLink -> Evergreen.V54.Network.WiredLink
migrate_Network_WiredLink old =
    { name = old.name
    , state = migrate_Network_WiredState old.state
    , ip = old.ip
    }


migrate_Paint_Canvas : Evergreen.V53.Paint.Canvas -> Evergreen.V54.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V53.Paint.Saved -> Evergreen.V54.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V53.Paint.Stroke -> Evergreen.V54.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Ui_ElementState : Evergreen.V53.Ui.ElementState -> Evergreen.V54.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V53.Ui.TextInputState w3_x0 ->
            Evergreen.V54.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V53.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V54.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V53.Ui.CodeEditorState w3_x0 ->
            Evergreen.V54.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V53.Ui.ViewportState w3_x0 ->
            Evergreen.V54.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V53.Ui.ButtonState w3_x0 ->
            Evergreen.V54.Ui.ButtonState (migrate_Button_Model w3_x0)


migrate_Ui_ElementCompact : Evergreen.V53.Ui.ElementCompact -> Evergreen.V54.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V53.Ui.CompactTextInput w3_x0 ->
            Evergreen.V54.Ui.CompactTextInput
                ((\w3_r1 ->
                    { state = migrate_TextInput_Model w3_r1.state
                    , style = migrate_TextInput_Style w3_r1.style
                    , isValid = w3_r1.isValid
                    }
                 )
                    w3_x0
                )

        Evergreen.V53.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V54.Ui.CompactTextInputMultiline
                ((\w3_r1 ->
                    { state = migrate_TextInputMultiline_Model w3_r1.state
                    , style = migrate_TextInputMultiline_Style w3_r1.style
                    }
                 )
                    w3_x0
                )

        Evergreen.V53.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V54.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V53.Ui.CompactText w3_x0 ->
            Evergreen.V54.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = w3_r1.fontSize
                    , segments = w3_r1.segments
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V53.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V54.Ui.CompactButton
                ((\w3_r1 ->
                    { state = migrate_Button_Model w3_r1.state
                    , pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , borderAndFillFocus = migrate_Ui_Style w3_r1.borderAndFillFocus
                    , borderAndFillHover = migrate_Ui_Style w3_r1.borderAndFillHover
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    , inFront = List.map migrate_Ui_NodeId w3_r1.inFront
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V53.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V54.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V53.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V54.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V53.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V54.Ui.CompactSingle
                ((\w3_r1 ->
                    { pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    , hasId = w3_r1.hasId
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V53.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V54.Ui.CompactInFront
                ((\w3_r1 -> { cachedSize = migrate_Coord_Coord w3_r1.cachedSize }) w3_x0)
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V53.Ui.CompactQuads w3_x0 ->
            Evergreen.V54.Ui.CompactQuads
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , triangles = List.map migrate_Sprite_Triangle w3_r1.triangles
                    }
                 )
                    w3_x0
                )

        Evergreen.V53.Ui.CompactPicture w3_x0 ->
            Evergreen.V54.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , scale = w3_r1.scale
                    , image = w3_r1.image
                    , sampling = w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V53.Ui.CompactEmpty ->
            Evergreen.V54.Ui.CompactEmpty

        Evergreen.V53.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V54.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V53.Ui.Frame -> Evergreen.V54.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = migrate_Units_UiScale old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_VectorEditor_EditorState : Evergreen.V53.VectorEditor.EditorState -> Evergreen.V54.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V53.VectorEditor.NodeId -> Evergreen.V54.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_Weather_Forecast : Evergreen.V29.Weather.Forecast -> Evergreen.V54.Weather.Forecast
migrate_Weather_Forecast old =
    { temperature = old.temperature
    , humidity = old.humidity
    , wind = old.wind
    , code = old.code
    , time = old.time
    , days = List.map migrate_Weather_Day old.days
    , utcOffsetSeconds = old.utcOffsetSeconds
    }


migrate_Weather_Place : Evergreen.V29.Weather.Place -> Evergreen.V54.Weather.Place
migrate_Weather_Place old =
    { latitude = old.latitude
    , longitude = old.longitude
    , name = old.name
    }


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V51.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V54.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_Email_MessageState : Evergreen.V51.Email.MessageState -> Evergreen.V54.Email.MessageState
migrate_Email_MessageState old =
    case old of
        Evergreen.V51.Email.MessageLoading ->
            Evergreen.V54.Email.MessageLoading

        Evergreen.V51.Email.MessageLoaded w3_x0 ->
            Evergreen.V54.Email.MessageLoaded w3_x0

        Evergreen.V51.Email.MessageFailed w3_x0 ->
            Evergreen.V54.Email.MessageFailed w3_x0


migrate_Email_Job : Evergreen.V51.Email.Job -> Evergreen.V54.Email.Job
migrate_Email_Job old =
    case old of
        Evergreen.V51.Email.ListInbox ->
            Evergreen.V54.Email.ListInbox

        Evergreen.V51.Email.ReadMessage w3_x0 ->
            Evergreen.V54.Email.ReadMessage w3_x0


migrate_Email_Stage : Evergreen.V51.Email.Stage -> Evergreen.V54.Email.Stage
migrate_Email_Stage old =
    case old of
        Evergreen.V51.Email.Connecting ->
            Evergreen.V54.Email.Connecting

        Evergreen.V51.Email.WaitingForGreeting ->
            Evergreen.V54.Email.WaitingForGreeting

        Evergreen.V51.Email.LoggingIn ->
            Evergreen.V54.Email.LoggingIn

        Evergreen.V51.Email.Selecting ->
            Evergreen.V54.Email.Selecting

        Evergreen.V51.Email.Fetching ->
            Evergreen.V54.Email.Fetching


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_MidiViewer_MidiFile_Song : Evergreen.V40.MidiViewer.MidiFile.Song -> Evergreen.V54.MidiViewer.MidiFile.Song
migrate_MidiViewer_MidiFile_Song old =
    { notes = List.map migrate_MidiViewer_MidiFile_SongNote old.notes
    , durationMs = old.durationMs
    }


migrate_Network_WifiSecurity : Evergreen.V51.Network.WifiSecurity -> Evergreen.V54.Network.WifiSecurity
migrate_Network_WifiSecurity old =
    case old of
        Evergreen.V51.Network.Open ->
            Evergreen.V54.Network.Open

        Evergreen.V51.Network.Wpa ->
            Evergreen.V54.Network.Wpa

        Evergreen.V51.Network.Enterprise ->
            Evergreen.V54.Network.Enterprise

        Evergreen.V51.Network.Wep ->
            Evergreen.V54.Network.Wep

        Evergreen.V51.Network.Wpa3 ->
            Evergreen.V54.Network.Wpa3


migrate_Network_WifiState : Evergreen.V51.Network.WifiState -> Evergreen.V54.Network.WifiState
migrate_Network_WifiState old =
    case old of
        Evergreen.V51.Network.Idle ->
            Evergreen.V54.Network.Idle

        Evergreen.V51.Network.Connecting ->
            Evergreen.V54.Network.Connecting

        Evergreen.V51.Network.Dhcp ->
            Evergreen.V54.Network.Dhcp

        Evergreen.V51.Network.Connected ->
            Evergreen.V54.Network.Connected

        Evergreen.V51.Network.Failed ->
            Evergreen.V54.Network.Failed


migrate_Network_WiredState : Evergreen.V51.Network.WiredState -> Evergreen.V54.Network.WiredState
migrate_Network_WiredState old =
    case old of
        Evergreen.V51.Network.WiredNoCable ->
            Evergreen.V54.Network.WiredNoCable

        Evergreen.V51.Network.WiredDhcp ->
            Evergreen.V54.Network.WiredDhcp

        Evergreen.V51.Network.WiredConnected ->
            Evergreen.V54.Network.WiredConnected

        Evergreen.V51.Network.WiredFailed ->
            Evergreen.V54.Network.WiredFailed


migrate_Button_Model : Evergreen.V29.Button.Model -> Evergreen.V54.Button.Model
migrate_Button_Model old =
    { buttonDown = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Coord_Coord w3_t2_1 )) old.buttonDown
    }


migrate_CodeEditor_Model : Evergreen.V45.CodeEditor.Model -> Evergreen.V54.CodeEditor.Model
migrate_CodeEditor_Model old =
    { document = migrate_CodeEditor_Document_Document old.document
    , cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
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
    , changes = migrate_CodeEditor_Changes old.changes
    }


migrate_TextInput_Model : Evergreen.V45.TextInput.Model -> Evergreen.V54.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInputMultiline_Model : Evergreen.V45.TextInputMultiline.Model -> Evergreen.V54.TextInputMultiline.Model
migrate_TextInputMultiline_Model old =
    { input = migrate_TextInput_Model old.input
    , offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , goalX = old.goalX
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Ui_ViewportModel : Evergreen.V53.Ui.ViewportModel -> Evergreen.V54.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_CodeEditor_Style : Evergreen.V45.CodeEditor.Style -> Evergreen.V54.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V45.CodeEditor.Underlines -> Evergreen.V54.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Sprite_Triangle : Evergreen.V45.Sprite.Triangle old_units -> Evergreen.V45.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V45.Sprite.Triangle w3_x0 ->
            Evergreen.V45.Sprite.Triangle w3_x0


migrate_TextInput_Style : Evergreen.V45.TextInput.Style -> Evergreen.V54.TextInput.Style
migrate_TextInput_Style old =
    { font = old.font
    , fontSize = old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , masked = old.masked
    }


migrate_TextInputMultiline_Style : Evergreen.V45.TextInputMultiline.Style -> Evergreen.V54.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = old.font
    , fontSize = old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_NodeId : Evergreen.V53.Ui.NodeId -> Evergreen.V54.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V53.Ui.Padding -> Evergreen.V54.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V53.Ui.RowColumn -> Evergreen.V54.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = migrate_Coord_Coord old.cachedSize
    }


migrate_Ui_Style : Evergreen.V53.Ui.Style -> Evergreen.V54.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V53.Ui.NoBorderOrFill ->
            Evergreen.V54.Ui.NoBorderOrFill

        Evergreen.V53.Ui.BorderOnly w3_x0 ->
            Evergreen.V54.Ui.BorderOnly w3_x0

        Evergreen.V53.Ui.FillOnly w3_x0 ->
            Evergreen.V54.Ui.FillOnly w3_x0

        Evergreen.V53.Ui.BorderAndFill w3_x0 ->
            Evergreen.V54.Ui.BorderAndFill w3_x0

        Evergreen.V53.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V54.Ui.BorderFillAndDots w3_x0


migrate_Units_UiScale : Evergreen.V29.Units.UiScale -> Evergreen.V54.Units.UiScale
migrate_Units_UiScale old =
    Quantity.unsafe (Quantity.unwrap old)


migrate_VectorEditor_Layer : Evergreen.V53.VectorEditor.Layer -> Evergreen.V54.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = old.color
    }


migrate_Weather_Day : Evergreen.V29.Weather.Day -> Evergreen.V54.Weather.Day
migrate_Weather_Day old =
    { date = old.date
    , code = old.code
    , high = old.high
    , low = old.low
    }


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V51.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V54.AsciiCollab.LocalGrid.LocalGrid
migrate_AsciiCollab_LocalGrid_LocalGrid old =
    { grid = old.grid
    , undoHistory = old.undoHistory
    , redoHistory = old.redoHistory
    , user = old.user
    , hiddenUsers = old.hiddenUsers
    , adminHiddenUsers = old.adminHiddenUsers
    , viewBounds = old.viewBounds
    , undoCurrent = old.undoCurrent
    }


migrate_MidiViewer_MidiFile_SongNote :
    Evergreen.V40.MidiViewer.MidiFile.SongNote
    -> Evergreen.V54.MidiViewer.MidiFile.SongNote
migrate_MidiViewer_MidiFile_SongNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , startMs = old.startMs
    , endMs = old.endMs
    }


migrate_CodeEditor_Changes : Evergreen.V45.CodeEditor.Changes -> Evergreen.V54.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V45.CodeEditor.Step -> Evergreen.V54.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    }


migrate_CodeEditor_Document_Document :
    Evergreen.V29.CodeEditor.Document.Document
    -> Evergreen.V54.CodeEditor.Document.Document
migrate_CodeEditor_Document_Document old =
    { chunks = Array.map migrate_CodeEditor_Document_Chunk old.chunks
    , length = old.length
    , lineCount = old.lineCount
    , needle = old.needle
    , columns = old.columns
    , declarations = NotBuilt

    {- declarations is new in version 54 -}
    }


migrate_TextInput_Click : Evergreen.V45.TextInput.Click -> Evergreen.V54.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_TextInput_State : Evergreen.V45.TextInput.State -> Evergreen.V54.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_VectorEditor_Node : Evergreen.V53.VectorEditor.Node -> Evergreen.V54.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_CodeEditor_Change : Evergreen.V45.CodeEditor.Change -> Evergreen.V54.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V45.CodeEditor.Selection -> Evergreen.V54.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_CodeEditor_Document_Chunk : Evergreen.V29.CodeEditor.Document.Chunk -> Evergreen.V54.CodeEditor.Document.Chunk
migrate_CodeEditor_Document_Chunk old =
    { lines = Array.map migrate_CodeEditor_Document_Line old.lines
    , chars = old.chars
    , rows = old.rows
    , rowsColumns = old.rowsColumns
    , matches = old.matches
    }


migrate_CodeEditor_Document_Line : Evergreen.V29.CodeEditor.Document.Line -> Evergreen.V54.CodeEditor.Document.Line
migrate_CodeEditor_Document_Line old =
    { text = old.text
    , length = old.length
    , start = old.start
    , matches = old.matches
    }
