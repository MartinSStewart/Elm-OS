module Main exposing (Model, Msg, PowerAction, ScreenshotPreview, persistConfig)

{-| Elm OS: a mouse cursor, a toolbar with a clock, and apps that open from the toolbar,
drawn by the UI framework (Ui.elm, from town-collab). Each open app gets a window, laid
out automatically by its size limits (Layout.elm, `windows`). Among them: the debug app,
the network app (wired Ethernet: plug in a cable; wifi: pick a network, type its
password, join it; networks joined before are joined again by themselves), the weather
once either is connected, and a calculator (Calculator.elm).

The host (host/init, in Rust) sends input events and everything else on Effect.fromHost,
including a Frame whenever the screen is ready for a frame (HostMessage.elm). `update` answers with a
list of effects (Effect.elm), such as the triangles to draw, which go back on one port.

-}

import About
import About.Types
import App exposing (App)
import AsciiCollab
import AsciiCollab.Types
import Async
import Atlas
import Audio exposing (Audio)
import BootInfo
import Bounds exposing (Bounds)
import Brightness
import BuildInfo
import Bytes exposing (Bytes)
import Bytes.Encode
import Calculator
import Calculator.Types
import Clock
import Code
import Code.GitHub
import Code.Types
import CodeEditor
import Color exposing (Color)
import Coord exposing (Coord)
import Cursor exposing (Cursor)
import Date
import DebugInfo
import DebugInfo.Types
import Display exposing (Display)
import Drawing
import Duration exposing (Duration)
import Editor
import Editor.Types
import Effect exposing (Effect)
import Email
import Email.Types
import Generated.ModelTree
import HackerNews
import HackerNews.Types
import History
import History.Types
import HostMessage
import ImageCache exposing (ImageCache)
import Install
import Install.Types
import Json.Decode
import Json.Encode
import Keyboard
import LargeData exposing (LargeData)
import MidiViewer
import MidiViewer.Songs
import MidiViewer.Types
import ModelTree
import ModelViewer
import ModelViewer.Types
import Network exposing (Network)
import Network.Ipv4
import Network.Types
import News
import News.Types
import Paint
import Paint.Types
import Persist
import Quantity exposing (Quantity)
import ScreenshotViewer
import ScreenshotViewer.Types
import Scroll
import SeqDict exposing (SeqDict)
import SoundVolume
import Sprite
import SpritePictures
import TextInput
import TextInputMultiline
import TicTacToe
import TicTacToe.Types
import Time
import TypeCheck
import Ui
import UiId exposing (UiId)
import Units
import VectorEditor
import VectorEditor.Types
import Weather
import Weather.Types
import WebViewer
import WebViewer.Types
import Workers



-- INPUT


type Input
    = Displays (List Display)
      -- A display was plugged in or out (an app on a display that has gone shows on
      -- the main one, and goes back when the display does).
    | DisplaysChanged (List Display)
      -- The host's monotonic clock, in milliseconds, when it asked for the frame, and
      -- the wall clock then: draw now.
    | Frame Float Time.Posix
    | HttpResponse String (Result Effect.HttpError Effect.HttpResponse)
    | Mouse Int Int
    | Button Int Bool
    | Wheel Int -- clicks, positive is up
    | Scroll Float Float Float -- touchpad scrolling: UI pixels across and down (positive is right and down), and the pinch ratio
    | ScrollMomentum Float -- the fingers lifted: keep going at this many UI pixels a second, 0 stops
    | Key Int Bool Bool -- code, down, autorepeat
    | Renderer DebugInfo.Types.RendererInfo
    | Stats DebugInfo.Types.SystemStats (List DebugInfo.Types.FrameTiming)
    | WifiDevice Network.WifiDevice
    | WifiScan (List Network.WifiNetwork)
    | WifiStatus Network.WifiStatus
    | WiredLinks (List Network.WiredLink)
    | NetConfig { geoUrl : String, weatherUrl : String }
    | System About.Types.SystemInfo
    | BootInfo BootInfo.Input
    | Brightness Brightness.Input
      -- The host is about to replace this program with a newer build (named by the
      -- string): show it, and answer once the snapshot is written.
    | Switching String
      -- The newest deployed build needs the USB stick flashed again (host/init/src/update.rs).
    | ReflashNeeded String
      -- WebSockets (Effect.WebSocketOpen): the ids of the ones open now, after a
      -- restart (Persist.elm); one has opened, with the server's headers; a message
      -- on one; one has closed, and why.
    | WebSocketsOpen (List String)
    | WebSocketOpened String (List ( String, String ))
    | WebSocketMessage String Bytes
    | WebSocketClosed String String
      -- TLS connections (Effect.TlsOpen), only the email app's.
    | TlsOpened String
    | TlsData String Bytes
    | TlsClosed String String
      -- How a build of Elm OS made here is going (the Code app's Build button).
    | BuildUpdate Code.Types.BuildStatus
      -- A build of Elm OS made here needs a migration from the running Model's types.
    | BuildMigrationNeeded { path : String, text : String, changes : String }
      -- The types a migration made here is between, as the host wrote them for the build.
    | BuildLocalTypes (List ( String, String ))
      -- The computer's disks, and how an install is going (the Install app).
    | DisksListed (List Install.Types.Disk)
    | InstallUpdate Install.Types.Status
      -- Random bytes in hex, for AsciiCollab's client id.
    | RandomBytes (Maybe String)
      -- The kernel's command line (/proc/cmdline), read at start: ELMOS_TEST=1 turns on
      -- the test facts (`testFacts`).
    | CommandLine (Maybe String)
      -- A laptop's lid closed (True) or opened.
    | Lid Bool
    | Sleeps DebugInfo.Types.Sleeps
      -- The MIDI inputs (USB piano keyboards) now, and bytes one sent: its id, when.
    | MidiDevices (List MidiViewer.Types.Device)
    | MidiInput Int Time.Posix Bytes
      -- A folder on a USB stick (under /media) listed, and a file read, for the MIDI app.
    | MidiDir String (Maybe (List String))
    | MidiFile String (Maybe Bytes)
      -- A worker's answer to Async.run, by its id (`asyncRequestIdToString`). Err is a
      -- bug (the worker crashed, or its answer couldn't be read): it is logged, and an
      -- app never sees it.
    | AsyncResponse String (Result String Workers.Answer)
      -- A job's worker was killed because the computer ran out of memory: the
      -- low-memory warning asks whether to run it again (`outOfMemory`).
    | AsyncOutOfMemory String
      -- Whether the computer is low on memory (the warning).
    | MemoryLow Bool
      -- How the data disk is (the low-space and not-saving warnings).
    | StorageChanged HostMessage.StorageState


{-| What a message from the host (HostMessage.elm) means here.
-}
toInput : HostMessage.ToElm -> Result String Input
toInput message =
    case message of
        HostMessage.Displays displays ->
            Ok (Displays displays)

        HostMessage.DisplaysChanged displays ->
            Ok (DisplaysChanged displays)

        HostMessage.Frame time posix ->
            Ok (Frame time posix)

        HostMessage.Mouse x y ->
            Ok (Mouse x y)

        HostMessage.Button b down ->
            Ok (Button b down)

        HostMessage.Wheel dy ->
            Ok (Wheel dy)

        HostMessage.Scroll dy ->
            Ok (Scroll 0 dy 1)

        HostMessage.Gesture dx dy pinch ->
            Ok (Scroll dx dy pinch)

        HostMessage.ScrollMomentum velocity ->
            Ok (ScrollMomentum velocity)

        HostMessage.Key code down repeat ->
            Ok (Key code down repeat)

        HostMessage.Renderer info ->
            Ok (Renderer info)

        HostMessage.System info ->
            Ok (System info)

        HostMessage.Boot times ->
            Ok (BootInfo (BootInfo.Boot times))

        HostMessage.Stats stats ->
            Ok
                (Stats
                    { cores = stats.cores
                    , cpu = stats.cpu
                    , cpuElm = stats.cpuElm
                    , cpuHost = stats.cpuHost
                    , cpuGpu = stats.cpuGpu
                    , memUsed = stats.memUsed
                    , memTotal = stats.memTotal
                    }
                    (List.map
                        (\frame ->
                            { interval = milliseconds frame.interval
                            , elm = frame.elm
                            , submit = milliseconds frame.submit
                            , received = milliseconds frame.received
                            , queued = milliseconds frame.queued
                            , gpu = milliseconds frame.gpu
                            , shown = milliseconds frame.shown
                            }
                        )
                        stats.frames
                    )
                )

        HostMessage.WifiDevice name ->
            Ok
                (WifiDevice
                    (case name of
                        Just n ->
                            Network.Card n

                        Nothing ->
                            Network.NoCard
                    )
                )

        HostMessage.WifiScan networks ->
            Ok (WifiScan networks)

        HostMessage.WifiStatus status ->
            Ok (WifiStatus status)

        HostMessage.Wired links ->
            Ok (WiredLinks links)

        HostMessage.NetConfig urls ->
            Ok (NetConfig urls)

        HostMessage.DataDisk _ _ _ ->
            Err "the data disk message is Persist's"

        HostMessage.HttpResponse id status body ->
            Ok (HttpResponse id (Ok { status = status, body = body }))

        HostMessage.HttpError id failure text ->
            Ok
                (HttpResponse id
                    (Err
                        (case failure of
                            HostMessage.BadUrl ->
                                Effect.BadUrl text

                            HostMessage.Timeout ->
                                Effect.Timeout

                            HostMessage.Network ->
                                Effect.NetworkError text
                        )
                    )
                )

        HostMessage.Dir path entries ->
            if path == Brightness.backlightDir then
                Ok (Brightness (Brightness.Dir entries))

            else if MidiViewer.isMediaPath path then
                Ok (MidiDir path entries)

            else
                Ok (BootInfo (BootInfo.Dir path entries))

        HostMessage.Files id files ->
            if id == commandLineId then
                Ok (CommandLine (List.head files |> Maybe.andThen Tuple.second))

            else if id == Brightness.filesId then
                Ok (Brightness (Brightness.Files files))

            else
                Ok (BootInfo (BootInfo.Files id files))

        HostMessage.Bytes path offset hex ->
            if path == AsciiCollab.randomBytesPath then
                Ok (RandomBytes hex)

            else
                Ok (BootInfo (BootInfo.Bytes path offset hex))

        HostMessage.Sha256 path hex ->
            Ok (BootInfo (BootInfo.Sha256 path hex))

        HostMessage.Switching build ->
            Ok (Switching build)

        HostMessage.ReflashNeeded build ->
            Ok (ReflashNeeded build)

        HostMessage.Tick _ ->
            Err "Tick is a Msg of its own (fromHost)"

        HostMessage.Snapshot _ ->
            Err "the snapshot is for Persist.elm"

        HostMessage.ReplayDone _ ->
            Err "ReplayDone is for Persist.elm"

        HostMessage.WebSocketOpened id headers ->
            Ok (WebSocketOpened id headers)

        HostMessage.WebSocketMessage id data ->
            Ok (WebSocketMessage id data)

        HostMessage.WebSocketClosed id reason ->
            Ok (WebSocketClosed id reason)

        HostMessage.TlsOpened id ->
            Ok (TlsOpened id)

        HostMessage.TlsData id data ->
            Ok (TlsData id data)

        HostMessage.TlsClosed id reason ->
            Ok (TlsClosed id reason)

        HostMessage.Build status ->
            Ok (BuildUpdate status)

        HostMessage.MigrationNeeded need ->
            Ok (BuildMigrationNeeded need)

        HostMessage.LocalTypes modules ->
            Ok (BuildLocalTypes modules)

        HostMessage.Disks disks ->
            Ok (DisksListed disks)

        HostMessage.Install status ->
            Ok (InstallUpdate status)

        HostMessage.Lid closed ->
            Ok (Lid closed)

        HostMessage.Sleeps sleeps ->
            Ok (Sleeps sleeps)

        HostMessage.AsyncJob _ _ ->
            Err "jobs are for worker processes (Persist.elm)"

        HostMessage.AsyncAnswer id answer ->
            Ok (AsyncResponse id (Async.answer answer))

        HostMessage.AsyncFailed id why ->
            Ok (AsyncResponse id (Err why))

        HostMessage.AsyncOutOfMemory id ->
            Ok (AsyncOutOfMemory id)

        HostMessage.Memory low ->
            Ok (MemoryLow low)

        HostMessage.Storage storage ->
            Ok (StorageChanged storage)

        HostMessage.AudioGraph _ _ ->
            Err "audio graphs are for the audio process (Persist.elm)"

        HostMessage.AudioNeed _ ->
            Err "sample requests are for the audio process (Persist.elm)"

        HostMessage.AudioRestarted ->
            Err "Persist.elm handles AudioRestarted"

        HostMessage.MidiDevices devices ->
            Ok (MidiDevices devices)

        HostMessage.Midi device time data ->
            Ok (MidiInput device time data)

        HostMessage.File path data ->
            Ok (MidiFile path data)


{-| The host sends -1 for a time it doesn't know.
-}
milliseconds : Float -> Maybe Float
milliseconds ms =
    if ms < 0 then
        Nothing

    else
        Just ms



-- MODEL


type alias Model =
    { -- Side by side; the first is the main one, with the panels on it.
      displays : List Display
    , -- The apps open, oldest first, and the display each shows on, by Display.name; the
      -- main one if it isn't connected.
      appDisplays : SeqDict UiId.App String
    , mouse : Coord Units.DevicePixels
    , colorIndex : Int
    , pressed : Bool
    , renderer : Maybe DebugInfo.Types.RendererInfo
    , stats : Maybe DebugInfo.Types.SystemStats
    , lastFrame : Maybe Float
    , frameIntervals : List Float -- milliseconds, newest first
    , frames : Int
    , -- The host's timings of the last few frames (`frameTimingWindow`), newest first.
      frameTimings : List DebugInfo.Types.FrameTiming
    , -- Last frame's `Ui.lazy` elements: never saved (tools/wire saves it as empty).
      lazyCache : Ui.LazyCache UiId
    , -- Where the image chunks on screen are in the image texture: never saved (tools/wire
      -- saves it as empty).
      imageCache : ImageCache
    , -- The picture last opened in Paint or the Vector editor (Ctrl+click on its Drawings
      -- function, or opening it there), whose uses in code they list.
      openedDrawing : Maybe { kind : Drawing.Kind, name : String }
    , -- The Code app's type check: never saved (tools/wire saves it as empty)...
      typeCheck : TypeCheck.TypeCheckCache
    , -- ...but what it found is (TypeCheck.toSave), for after a restart or a switch.
      typeCheckSaved : Bytes
    , shift : Bool
    , ctrl : Bool
    , alt : Bool
    , capsLock : Bool
    , lastPressedKeys : List Int
    , clipboard : String
    , selectingText : Bool -- the mouse went down in the focused text box and is still down
    , network : Network
    , weather : Weather.WeatherState
    , lastSnapshot : Maybe { bytes : Int, time : Maybe Time.Posix } -- the newest snapshot: its size, and when it was written
    , time : Maybe Time.Posix -- the wall clock, from each Frame and the host's Tick each second
    , utcOffsetMinutes : Maybe Int -- where this computer is, from the forecast; kept when the weather goes
    , geoUrl : String
    , weatherUrl : String
    , system : Maybe About.Types.SystemInfo

    -- How the computer slept since boot (the Debug app).
    , sleeps : DebugInfo.Types.Sleeps
    , bootInfo : BootInfo.Model
    , brightness : Brightness.Model
    , volume : SoundVolume.Model
    , news : News.Types.NewsState
    , hackerNews : HackerNews.Model
    , email : Email.Model
    , webViewer : WebViewer.Model
    , asciiCollab : AsciiCollab.Model
    , calculator : Calculator.Model
    , ticTacToe : TicTacToe.Model
    , paint : Paint.Model
    , vectorEditor : VectorEditor.Model
    , confirmPower : Maybe PowerAction
    , code : Code.Model
    , upgradingTo : Maybe String -- the build the host is switching to, from "switching"
    , reflashNeeded : Maybe String -- the deployed build this computer can't switch to
    , uiState : Ui.Model UiId
    , showUiBorders : Bool

    -- The element clicked in the outline mode, and the ones it is in (innermost first),
    -- listed in the corner of the display it is on.
    , uiSourceMap : Maybe { display : Int, sources : List Ui.Source }
    , screenshotViewer : ScreenshotViewer.Model
    , install : Install.Model
    , history : History.Types.Model
    , modelViewer : ModelViewer.Model
    , midiViewer : MidiViewer.Model
    , takingScreenshot : Maybe ScreenshotPreview
    , screenshots : List (LargeData Ui.Screenshot)

    -- With ELMOS_TEST=1 on the kernel's command line, the facts the QEMU tests check, as
    -- last written to the log (see `testFacts`); Nothing otherwise.
    , testFacts : Maybe (List ( String, String ))

    -- When the test sound (the Debug app's button, and the QEMU tests) started playing.
    , testSoundAt : Maybe Time.Posix

    -- The jobs for workers (Effect.Async) waiting for their answer, by id. Kept here, so
    -- they are saved with the Model and migrated with it, and started again after a
    -- restart (Persist's restartJobs). `update` keeps it, from the effects and answers.
    , asyncJobs : SeqDict String Workers.Job

    -- Jobs in `asyncJobs` whose worker the computer ran out of memory for, in the order
    -- it happened: the low-memory warning lists them, to run again or stop. Persist
    -- doesn't start them again after a restart.
    , outOfMemory : List String

    -- Whether the computer is low on memory (the host says), which shows the warning.
    , memoryLow : Bool

    -- How the data disk is (the host says): low on space, or not written to.
    , storage : HostMessage.StorageState
    , showAppList : Bool
    }


type alias ScreenshotPreview =
    { display : Display, recording : Ui.ScreenRecording }


type PowerAction
    = PowerOff
    | Restart


{-| Every app, in the order the ones open at start are laid out.
-}
allApps : List UiId.App
allApps =
    [ UiId.DebugApp
    , UiId.NetworkApp
    , UiId.WeatherApp
    , UiId.AboutApp
    , UiId.NewsApp
    , UiId.HackerNewsApp
    , UiId.EmailApp
    , UiId.WebViewerApp
    , UiId.AsciiCollabApp
    , UiId.CalculatorApp
    , UiId.TicTacToeApp
    , UiId.PaintApp
    , UiId.VectorEditorApp
    , UiId.EditorApp
    , UiId.CodeApp
    , UiId.ScreenshotViewerApp
    , UiId.InstallApp
    , UiId.HistoryApp
    , UiId.ModelViewerApp
    , UiId.MidiViewerApp
    ]


{-| Msg and Model hold only plain data (no Json values or functions), so they can be
saved and sent elsewhere later.
-}
type Msg
    = GotInput (Result String Input)
    | Tick Time.Posix
    | -- Persist wrote a snapshot of this many bytes (not logged).
      SnapshotWritten Int


init : Model
init =
    { displays = []
    , appDisplays = SeqDict.empty
    , mouse = Coord.xy 320 240
    , colorIndex = 0
    , pressed = False
    , renderer = Nothing
    , stats = Nothing
    , lastFrame = Nothing
    , frameIntervals = []
    , frameTimings = []
    , frames = 0
    , lazyCache = Ui.noLazyCache
    , imageCache = ImageCache.empty
    , openedDrawing = Nothing
    , typeCheck = TypeCheck.emptyCache
    , typeCheckSaved = Bytes.Encode.encode (Bytes.Encode.sequence [])
    , shift = False
    , ctrl = False
    , alt = False
    , capsLock = False
    , lastPressedKeys = []
    , clipboard = ""
    , selectingText = False
    , network = Network.init
    , weather = Weather.NoWeather
    , lastSnapshot = Nothing
    , time = Nothing
    , utcOffsetMinutes = Nothing
    , geoUrl = Weather.defaultGeoUrl
    , weatherUrl = Weather.defaultWeatherUrl
    , system = Nothing
    , sleeps = DebugInfo.Types.noSleeps
    , bootInfo = BootInfo.init
    , brightness = Brightness.init
    , volume = SoundVolume.init
    , news = News.Types.NewsNotRequested
    , hackerNews = HackerNews.init
    , email = Email.init
    , webViewer = WebViewer.init
    , asciiCollab = AsciiCollab.init
    , calculator = Calculator.init
    , ticTacToe = TicTacToe.init
    , paint = Paint.init
    , vectorEditor = VectorEditor.init
    , confirmPower = Nothing
    , code = Code.init
    , upgradingTo = Nothing
    , reflashNeeded = Nothing
    , uiState =
        Ui.init
            |> Ui.insertElement
                (UiId.MidiViewer MidiViewer.Types.TempoInput)
                (Ui.TextInputState (TextInput.paste "100" TextInput.init))
            |> Ui.insertElement
                (UiId.MidiViewer MidiViewer.Types.DelayInput)
                (Ui.TextInputState (TextInput.paste "0" TextInput.init))
    , showUiBorders = False
    , uiSourceMap = Nothing
    , screenshotViewer = ScreenshotViewer.init
    , install = Install.init
    , history = History.Types.init
    , modelViewer = ModelViewer.init
    , midiViewer = MidiViewer.init
    , takingScreenshot = Nothing
    , screenshots = []
    , testFacts = Nothing
    , testSoundAt = Nothing
    , asyncJobs = SeqDict.empty
    , outOfMemory = []
    , memoryLow = False
    , storage = { low = False, freeMiB = 0, notSaving = Nothing }
    , showAppList = True
    }


{-| How many frame intervals the average and maximum are over.
-}
frameWindow : Int
frameWindow =
    60


{-| How many frames' timings the Debug app keeps: two seconds at 60 frames a second.
-}
frameTimingWindow : Int
frameTimingWindow =
    120


update : Msg -> Model -> ( Model, List Effect )
update msg model =
    let
        ( updated, effects ) =
            updateHelp msg model
    in
    -- A module's check also depends on the modules it imports: when one of them is saved
    -- (or reverted), the shown module is checked again. (The same SeqDict when nothing
    -- was saved, which == sees at once.)
    ( if updated.code.saved == model.code.saved then
        { updated | asyncJobs = trackJobs msg effects updated.asyncJobs }

      else
        { updated
            | typeCheck = TypeCheck.forgetResults updated.typeCheck
            , asyncJobs = trackJobs msg effects updated.asyncJobs
        }
    , effects
    )


{-| The jobs for workers waiting for an answer, after `msg` and the effects it gave:
less the one it answers, plus the ones started.
-}
trackJobs : Msg -> List Effect -> SeqDict String Workers.Job -> SeqDict String Workers.Job
trackJobs msg effects jobs =
    List.foldl
        (\effect acc ->
            case effect of
                Effect.Async { id, job } ->
                    SeqDict.insert id job acc

                _ ->
                    acc
        )
        (case msg of
            GotInput (Ok (AsyncResponse id _)) ->
                SeqDict.remove id jobs

            GotInput (Ok _) ->
                jobs

            GotInput (Err _) ->
                jobs

            Tick _ ->
                jobs

            SnapshotWritten _ ->
                jobs
        )
        effects


{-| Persist's restartJobs: the jobs waiting for an answer that the host isn't running
(it is running those in `inFlight`).
-}
restartJobs : List String -> Model -> List Effect
restartJobs inFlight model =
    SeqDict.toList model.asyncJobs
        |> List.filter (\( id, _ ) -> not (List.member id inFlight) && not (List.member id model.outOfMemory))
        |> List.map (\( id, job ) -> Effect.Async { id = id, job = job })


updateHelp : Msg -> Model -> ( Model, List Effect )
updateHelp msg model =
    case msg of
        Tick time ->
            let
                ( bootInfo, bootEffects ) =
                    BootInfo.tick model.bootInfo

                ( asciiCollab, asciiEffects ) =
                    AsciiCollab.tick (appIsOpen UiId.AsciiCollabApp model) time model.asciiCollab

                ( email, emailEffects ) =
                    Email.tick (Time.posixToMillis time) model.email
            in
            ( { model
                | bootInfo = bootInfo
                , time = Just time
                , midiViewer = MidiViewer.expire time model.midiViewer
                , asciiCollab = asciiCollab
                , email = email
                , testSoundAt =
                    case model.testSoundAt of
                        Just _ ->
                            model.testSoundAt

                        Nothing ->
                            case model.testFacts of
                                Just _ ->
                                    -- The QEMU tests record it (make test).
                                    Just (Time.millisToPosix (Time.posixToMillis time + 2000))

                                Nothing ->
                                    Nothing
              }
            , bootEffects
                ++ asciiEffects
                ++ emailEffects
                ++ (case Code.awaitedCommit model.code of
                        Just commit ->
                            -- Every five minutes: is what runs here in the deployed builds yet?
                            if modBy 300 (Time.posixToMillis time // 1000) == 0 then
                                [ Effect.Http (Code.GitHub.containsCheck (Code.githubToken model.uiState) commit) ]

                            else
                                []

                        Nothing ->
                            []
                   )
            )

        SnapshotWritten bytes ->
            ( { model | lastSnapshot = Just { bytes = bytes, time = model.time } }, [] )

        GotInput value ->
            case value of
                Ok event ->
                    step event model
                        |> Tuple.mapFirst
                            (\next ->
                                { next
                                    | code = Code.afterEvent next.uiState next.code
                                    , uiState = Code.syncSearch next.code next.uiState |> Code.syncChanges next.code
                                }
                            )

                Err error ->
                    ( model, [ Effect.Log ("couldn't read a message from the host: " ++ error) ] )


mousePosition : Model -> Coord Units.DevicePixels
mousePosition model =
    model.mouse


step : Input -> Model -> ( Model, List Effect )
step event unnoted =
    let
        -- Keys other than Shift stop a double Shift from opening the module search.
        model : Model
        model =
            case event of
                Key code True False ->
                    if Keyboard.isShift code then
                        unnoted

                    else
                        { unnoted
                            | code =
                                Code.keyTyped
                                    (Time.posixToMillis (Maybe.withDefault (Time.millisToPosix 0) unnoted.time))
                                    unnoted.code
                        }

                _ ->
                    unnoted
    in
    case event of
        Displays displays ->
            -- The host's first message to each program it starts: it is listening for
            -- effects now. The notices are about the program before this one (the
            -- Model is the one it saved); the host sends ReflashNeeded again if it
            -- still applies.
            let
                next =
                    { model | displays = displays }

                main_ =
                    mainDisplay next
            in
            ( { next
                | mouse = Coord.plus main_.position (Coord.xy (Coord.xRaw main_.size // 2) (Coord.yRaw main_.size // 2))
                , upgradingTo = Nothing
                , reflashNeeded = Nothing
                , testFacts = Nothing
              }
            , Effect.ReadFiles { id = commandLineId, paths = [ "/proc/cmdline" ] }
                -- A keyboard's lights start off at each boot.
                :: Effect.KeyboardLights { capsLock = model.capsLock }
                :: BootInfo.start
                ++ Brightness.start
            )

        CommandLine text ->
            if List.member "ELMOS_TEST=1" (String.words (Maybe.withDefault "" text)) then
                ( { model | testFacts = Just [] }
                , -- To see that worker processes work (the "worker" fact).
                  [ Async.run (asyncRequestIdToString SelfTestJob) (Workers.SelfTest (List.range 1 1000)) ]
                )

            else
                ( { model | testFacts = Nothing }, [] )

        DisplaysChanged displays ->
            -- The host sends where the mouse is next.
            ( { model | displays = displays }, [] )

        Lid closed ->
            ( model, lidEffects closed model.displays )

        Sleeps sleeps ->
            ( { model | sleeps = sleeps }, [] )

        MidiDevices devices ->
            ( { model | midiViewer = MidiViewer.devicesChanged devices model.midiViewer }, [] )

        MidiInput device time data ->
            ( { model | midiViewer = MidiViewer.received device time data model.midiViewer }, [] )

        MidiDir path entries ->
            ( { model | midiViewer = MidiViewer.listed path entries model.midiViewer }, [] )

        MidiFile path data ->
            ( { model | midiViewer = MidiViewer.fileRead path data model.midiViewer }, [] )

        AsyncResponse id result ->
            case stringToAsyncRequestId id of
                Just SelfTestJob ->
                    -- A test fact, written here rather than kept in the Model: only the
                    -- QEMU tests ask for it.
                    ( model
                    , [ Effect.Log
                            ("test worker "
                                ++ Json.Encode.encode 0
                                    (case result of
                                        Ok (Workers.SelfTestDone answer) ->
                                            Json.Encode.object [ ( "count", Json.Encode.int answer.count ), ( "sum", Json.Encode.int answer.sum ) ]

                                        Ok (Workers.TypeChecked _) ->
                                            Json.Encode.object [ ( "error", Json.Encode.string "a type check's answer" ) ]

                                        Ok (Workers.PictureDecoded _) ->
                                            Json.Encode.object [ ( "error", Json.Encode.string "a picture's answer" ) ]

                                        Err error ->
                                            Json.Encode.object [ ( "error", Json.Encode.string error ) ]
                                    )
                            )
                      ]
                    )

                Just (TypeCheckJob job) ->
                    ( { model
                        | typeCheck =
                            Code.typeCheckAnswer job
                                (case result of
                                    Ok (Workers.TypeChecked checked) ->
                                        Ok checked

                                    Ok (Workers.SelfTestDone _) ->
                                        Err "the answer wasn't a type check's"

                                    Ok (Workers.PictureDecoded _) ->
                                        Err "the answer wasn't a type check's"

                                    Err error ->
                                        Err error
                                )
                                model.uiState
                                model.code
                                model.typeCheck
                      }
                    , []
                    )

                Just (WebViewerJob picture) ->
                    case result of
                        Ok (Workers.PictureDecoded decoded) ->
                            ( { model | webViewer = WebViewer.gotPicture picture decoded model.webViewer }, [] )

                        Ok (Workers.SelfTestDone _) ->
                            ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.TypeChecked _) ->
                            ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                        Err error ->
                            ( model, [ asyncBug id error ] )

                Nothing ->
                    ( model, [] )

        AsyncOutOfMemory id ->
            if SeqDict.member id model.asyncJobs then
                showDebug { model | outOfMemory = List.filter ((/=) id) model.outOfMemory ++ [ id ] }

            else
                -- Not one the Model keeps (a Code app type check, which `draw` starts):
                -- the type check takes it as failed, and starts it again when it can.
                step (AsyncResponse id (Err "the computer ran out of memory")) model

        MemoryLow low ->
            if low && not model.memoryLow then
                let
                    -- Saved LargeData values wait in their files until `get` reads them again.
                    droppedMiB =
                        LargeData.evict 0 // 1048576
                in
                showDebug { model | memoryLow = low }
                    |> Tuple.mapSecond
                        (\effects ->
                            if droppedMiB > 0 then
                                effects
                                    ++ [ Effect.Log
                                            ("low on memory: dropped "
                                                ++ String.fromInt droppedMiB
                                                ++ " MiB of LargeData values from memory"
                                            )
                                       ]

                            else
                                effects
                        )

            else
                ( { model | memoryLow = low }, [] )

        StorageChanged storage ->
            if
                (storage.low && not model.storage.low)
                    || (storage.notSaving /= Nothing && model.storage.notSaving == Nothing)
            then
                showDebug { model | storage = storage }

            else
                ( { model | storage = storage }, [] )

        Frame time posix ->
            let
                -- The host's clock starts again at each boot, but lastFrame is saved with
                -- the Model, so the first frame after a restart can come "before" the last
                -- one. A negative (or huge) step would break the animations.
                elapsedTime : Duration
                elapsedTime =
                    case model.lastFrame of
                        Just lastFrame ->
                            time - lastFrame |> clamp 0 1000 |> Duration.milliseconds

                        Nothing ->
                            Quantity.zero

                next =
                    { model
                        | lastFrame = Just time
                        , time = Just posix
                        , frames = model.frames + 1
                        , frameIntervals =
                            case model.lastFrame of
                                Just last ->
                                    List.take frameWindow ((time - last) :: model.frameIntervals)

                                Nothing ->
                                    model.frameIntervals
                        , uiState =
                            Ui.onAnimationFrame elapsedTime (uiMouse model) model.uiState
                    }
            in
            -- `draw` draws it, unless the message is being replayed.
            ( next, [] )

        HttpResponse id result ->
            case stringToHttpRequestId id of
                Just id2 ->
                    let
                        decoded : Json.Decode.Decoder value -> Result Effect.HttpError value
                        decoded decoder =
                            case result of
                                Ok response ->
                                    if response.status >= 200 && response.status < 300 then
                                        case Effect.bodyToString response.body of
                                            Just text ->
                                                Json.Decode.decodeString decoder text
                                                    |> Result.mapError
                                                        (\error -> Effect.FailedToDecodeBody (Json.Decode.errorToString error))

                                            Nothing ->
                                                Err (Effect.badBody response)

                                    else
                                        Err (Effect.badBody response)

                                Err error ->
                                    Err error
                    in
                    case id2 of
                        GeoRequest ->
                            case model.weather of
                                Weather.FindingPlace ->
                                    case decoded Weather.decodePlace of
                                        Ok place ->
                                            ( { model | weather = Weather.LoadingForecast place }
                                            , [ httpGet ForecastRequest (Weather.forecastUrl model.weatherUrl place) ]
                                            )

                                        Err error ->
                                            ( { model | weather = Weather.WeatherFailed error }
                                            , []
                                            )

                                _ ->
                                    ( model, [] )

                        ForecastRequest ->
                            ( case model.weather of
                                Weather.LoadingForecast place ->
                                    case decoded Weather.decodeForecast of
                                        Ok forecast ->
                                            { model
                                                | weather = Weather.GotWeather place forecast
                                                , utcOffsetMinutes =
                                                    case forecast.utcOffsetSeconds of
                                                        Just seconds ->
                                                            Just (seconds // 60)

                                                        Nothing ->
                                                            model.utcOffsetMinutes
                                            }

                                        Err error ->
                                            { model | weather = Weather.WeatherFailed error }

                                _ ->
                                    model
                            , []
                            )

                        NewsRequest ->
                            ( case decoded News.decoder of
                                Ok data ->
                                    { model | news = News.Types.LoadedNews data }

                                Err error ->
                                    { model | news = News.Types.NewsFailed error }
                            , []
                            )

                        HackerNewsRequest request2 ->
                            ( { model | hackerNews = HackerNews.gotHttpRequest request2 result model.hackerNews }
                            , []
                            )

                        WebViewerRequest request ->
                            let
                                ( webViewer, requests ) =
                                    WebViewer.gotHttpRequest request result model.webViewer
                            in
                            ( { model | webViewer = webViewer }
                            , List.map webViewerNext requests
                            )

                        CodeRequest n ->
                            Code.httpResponse
                                n
                                (case result of
                                    Ok response ->
                                        Ok
                                            { status = response.status
                                            , body = Effect.bodyToString response.body |> Maybe.withDefault ""
                                            }

                                    Err (Effect.NetworkError why) ->
                                        -- What the host said, which tells a missing network from a refused one.
                                        Err
                                            ("Couldn't reach GitHub ("
                                                ++ why
                                                ++ "). Is Elm OS online? The Network app connects it."
                                            )

                                    Err error ->
                                        Err (Effect.httpErrorToString error)
                                )
                                model.code
                                |> Tuple.mapFirst (\code -> { model | code = code })

                        CodeDeployedCheck ->
                            -- Back to following the deployed builds, if the push is in them
                            -- and nothing was changed since.
                            ( model
                            , case ( Code.awaitedCommit model.code, decoded (Json.Decode.field "status" Json.Decode.string) ) of
                                ( Just _, Ok "ahead" ) ->
                                    [ Effect.FollowDeployed ]

                                ( Just _, Ok "identical" ) ->
                                    [ Effect.FollowDeployed ]

                                ( Just _, Ok _ ) ->
                                    []

                                ( Just _, Err _ ) ->
                                    []

                                ( Nothing, _ ) ->
                                    []
                            )

                        HistoryDetailRequest sha ->
                            ( { model | history = History.gotDetail sha result model.history }, [] )

                        HistoryBaseRequest generation i ->
                            ( { model | history = History.gotBase generation i result model.history }, [] )

                        HistoryTreeRequest generation ->
                            let
                                ( history, historyEffects ) =
                                    History.gotCheckoutTree generation result model.history
                            in
                            takeCheckout { model | history = history }
                                |> Tuple.mapSecond (\checkoutEffects -> historyEffects ++ checkoutEffects)

                        HistoryFileRequest generation i ->
                            let
                                ( history, historyEffects ) =
                                    History.gotCheckoutFile generation i result model.history
                            in
                            takeCheckout { model | history = history }
                                |> Tuple.mapSecond (\checkoutEffects -> historyEffects ++ checkoutEffects)

                        HistoryRequest generation i ->
                            ( { model | history = History.gotResponse generation i result model.history }, [] )

                Nothing ->
                    ( model, [] )

        Mouse x y ->
            let
                modelOld =
                    model

                model2 =
                    dragScreenshot model { model | mouse = Coord.xy x y }
                        |> paintStroke model
                        |> vectorEditorMoved model
            in
            case ( model2.selectingText, model2.uiState.focus ) of
                ( True, Just focus ) ->
                    case findInput focus modelOld of
                        Just ( display, Ui.TextInputType { position } ) ->
                            -- The mouse in that display's UI pixels, even once it has left it.
                            ( dragSelect focus (uiMouseOn display model2.mouse) position model2, [] )

                        Just ( _, Ui.ButtonType _ ) ->
                            ( model2, [] )

                        Just ( display, Ui.ViewportType viewport ) ->
                            ( { model2
                                | uiState =
                                    Ui.dragScrollbar
                                        focus
                                        (uiMouseOn display model2.mouse)
                                        viewport
                                        model2.uiState
                              }
                            , []
                            )

                        Nothing ->
                            ( model2, [] )

                _ ->
                    ( model2, [] )

        Button 0 True ->
            let
                cursor =
                    uiMouse model
            in
            if model.paint.pickingColor then
                -- The paint program's colour picker: this click, wherever it is, only chooses.
                ( { model | paint = Paint.chooseColor (colorUnderMouse model) model.paint }, [] )

            else if model.showUiBorders then
                -- The outline mode's UI Source Map: a click on one of its lines opens the
                -- Code app there; anywhere else it shows where the element under the mouse
                -- was made, and doesn't press it.
                case sourceMapLineUnderMouse model of
                    Just source ->
                        openSource source model

                    Nothing ->
                        let
                            display : Display
                            display =
                                mouseDisplay model
                        in
                        ( { model
                            | uiSourceMap =
                                case Ui.sourcesAt model.uiState cursor (displayUi model display) of
                                    [] ->
                                        Nothing

                                    found ->
                                        Just { display = display.id, sources = List.map .source found }
                          }
                        , []
                        )

            else
                case hover model of
                    ( UiId.ScreenshotViewer ScreenshotViewer.Types.ImageArea, _ ) :: _ ->
                        ( { model
                            | screenshotViewer = ScreenshotViewer.startDragging model.screenshotViewer
                            , uiState = Ui.setFocus Nothing model.uiState
                          }
                        , []
                        )

                    ( UiId.Paint Paint.Types.Canvas, { relativePositionToUi } ) :: _ ->
                        ( { model
                            | paint = Paint.startStroke (Coord.minus relativePositionToUi cursor) model.paint
                            , uiState = Ui.setFocus Nothing model.uiState
                          }
                        , []
                        )

                    ( UiId.VectorEditor VectorEditor.Types.Canvas, { relativePositionToUi } ) :: _ ->
                        ( { model
                            | vectorEditor =
                                VectorEditor.mouseDown
                                    (appUiSize UiId.VectorEditorApp model)
                                    { ctrl = model.ctrl, shift = model.shift }
                                    (Coord.minus relativePositionToUi cursor)
                                    model.vectorEditor
                            , uiState = Ui.setFocus Nothing model.uiState
                          }
                        , []
                        )

                    ( UiId.Paint (Paint.Types.ColorSlider channel), { relativePositionToUi } ) :: _ ->
                        ( { model
                            | paint =
                                Paint.startSlider
                                    channel
                                    (Coord.xRaw (Coord.minus relativePositionToUi cursor))
                                    model.paint
                            , uiState = Ui.setFocus Nothing model.uiState
                          }
                        , []
                        )

                    ( UiId.AsciiCollab AsciiCollab.Types.GridArea, { relativePositionToUi } ) :: _ ->
                        ( { model
                            | asciiCollab =
                                AsciiCollab.clickGrid
                                    (Coord.minus relativePositionToUi cursor)
                                    model.asciiCollab
                            , uiState =
                                Ui.setFocus
                                    (Just (UiId.AsciiCollab AsciiCollab.Types.GridArea))
                                    model.uiState
                          }
                        , []
                        )

                    ( UiId.HackerNews HackerNews.Types.CommentLink, { relativePositionToUi, ui } ) :: _ ->
                        case Ui.linkAt (Coord.minus relativePositionToUi cursor) ui of
                            Just url ->
                                if HackerNews.isExternalLink url then
                                    openInWebViewer url model

                                else
                                    ( model, [] )

                            Nothing ->
                                ( model, [] )

                    ( id, { relativePositionToUi, ui } ) :: _ ->
                        let
                            model2 : Model
                            model2 =
                                { model
                                    | uiState =
                                        Ui.onMouseDown
                                            (Maybe.withDefault (Time.millisToPosix 0) model.time)
                                            model.shift
                                            relativePositionToUi
                                            cursor
                                            id
                                            ui
                                            model.uiState
                                }

                            ( model3, effects ) =
                                click model2 id
                        in
                        case ( id, model3.ctrl ) of
                            ( UiId.Code Code.Types.Input, True ) ->
                                -- Ctrl+click on a name goes to its definition (or from
                                -- its definition to where it is used), and on a picture of
                                -- Drawings opens it in Paint or the Vector editor.
                                case
                                    Code.drawingAt model3.uiState model3.code
                                        |> Maybe.andThen (\function -> openDrawing function model3)
                                of
                                    Just ( model4, openEffects ) ->
                                        ( model4, effects ++ openEffects )

                                    Nothing ->
                                        ctrlClickName id model3 effects

                            _ ->
                                -- Only a press on the focused text box itself starts a
                                -- drag selection (a button that moves the focus to a
                                -- text box, like the module list, must not).
                                ( { model3 | selectingText = model3.uiState.focus == Just id }, effects )

                    [] ->
                        ( { model | pressed = True, uiState = Ui.setFocus Nothing model.uiState }, [] )

        Button 0 False ->
            ( { model
                | pressed = False
                , selectingText = False
                , uiState = Ui.onMouseUp model.uiState
                , screenshotViewer = ScreenshotViewer.stopDragging model.screenshotViewer
                , paint = Paint.endStroke model.paint
                , vectorEditor =
                    VectorEditor.mouseUp
                        (appUiSize UiId.VectorEditorApp model)
                        { ctrl = model.ctrl, shift = model.shift }
                        model.vectorEditor
              }
            , []
            )

        Button 2 True ->
            -- The middle button over the paint canvas moves it with the mouse.
            case ( paintCanvasUnderMouse model, vectorCanvasUnderMouse model ) of
                ( Just _, _ ) ->
                    ( { model | paint = Paint.startPan model.paint }, [] )

                ( Nothing, Just _ ) ->
                    ( { model | vectorEditor = VectorEditor.startPan model.vectorEditor }, [] )

                ( Nothing, Nothing ) ->
                    ( model, [] )

        Button 2 False ->
            ( { model
                | paint = Paint.endPan model.paint
                , vectorEditor = VectorEditor.endPan model.vectorEditor
              }
            , []
            )

        Button _ down ->
            ( { model | pressed = down }, [] )

        Wheel clicks ->
            case paintCanvasUnderMouse model of
                Just mouse ->
                    ( { model
                        | paint =
                            Paint.wheel
                                (appUiSize UiId.PaintApp model)
                                mouse
                                model.ctrl
                                model.shift
                                clicks
                                model.paint
                      }
                    , []
                    )

                Nothing ->
                    case vectorCanvasUnderMouse model of
                        Just mouse ->
                            ( { model
                                | vectorEditor =
                                    VectorEditor.wheel
                                        (appUiSize UiId.VectorEditorApp model)
                                        mouse
                                        clicks
                                        model.vectorEditor
                              }
                            , []
                            )

                        Nothing ->
                            scrollUnderMouse (Scroll.WheelClicks clicks) model

        Scroll across pixels pinch ->
            case paintCanvasUnderMouse model of
                Just mouse ->
                    ( { model
                        | paint =
                            Paint.scrolledBy
                                (appUiSize UiId.PaintApp model)
                                mouse
                                model.ctrl
                                ( across, pixels )
                                pinch
                                model.paint
                      }
                    , []
                    )

                Nothing ->
                    case vectorCanvasUnderMouse model of
                        Just mouse ->
                            ( { model
                                | vectorEditor =
                                    VectorEditor.scrolledBy
                                        (appUiSize UiId.VectorEditorApp model)
                                        mouse
                                        model.ctrl
                                        ( across, pixels )
                                        pinch
                                        model.vectorEditor
                              }
                            , []
                            )

                        Nothing ->
                            scrollUnderMouse (Scroll.ScrollPixels (Units.ui pixels)) model

        ScrollMomentum velocity ->
            if velocity == 0 then
                ( { model | uiState = Ui.stopMomentum model.uiState }, [] )

            else
                scrollUnderMouse (Scroll.Momentum velocity) model

        Key code down repeat ->
            let
                -- Caps Lock only changes what letters type, not shortcuts: Ctrl+S is
                -- still "s", and Ctrl+Shift+Q still "Q".
                key : Keyboard.Key
                key =
                    Keyboard.fromCode
                        { shift = model.shift
                        , capsLock = model.capsLock && not model.ctrl && not model.alt
                        }
                        code

                model2 =
                    if down && not repeat then
                        { model | lastPressedKeys = code :: List.take 4 model.lastPressedKeys }

                    else
                        model
            in
            if key == Keyboard.Windows && down && not repeat then
                ( { model2 | showAppList = not model2.showAppList }, [] )

            else if key == Keyboard.PrintScreen then
                case model2.time of
                    Just time ->
                        let
                            display =
                                mouseDisplay model2
                        in
                        ( { model2
                            | takingScreenshot =
                                Just
                                    { display = mouseDisplay model2
                                    , recording =
                                        Ui.startRecording
                                            time
                                            (uiScale model2)
                                            model2.uiState
                                            (displayUi model display)
                                    }
                          }
                        , []
                        )

                    Nothing ->
                        ( model2, [] )

            else if model2.ctrl && model2.shift && key == Keyboard.Character "Q" && down then
                ( { model2 | showUiBorders = not model2.showUiBorders, uiSourceMap = Nothing }, [] )

            else if Keyboard.isShift code then
                if down && not repeat && appIsOpen UiId.CodeApp model2 && model2.uiState.focus == Just (UiId.Code Code.Types.Input) then
                    let
                        ( codeApp, uiState ) =
                            Code.shiftPressed
                                (Time.posixToMillis (Maybe.withDefault (Time.millisToPosix 0) model2.time))
                                model2.uiState
                                model2.code
                    in
                    ( { model2 | shift = down, code = codeApp, uiState = uiState }, [] )

                else
                    ( { model2 | shift = down }, [] )

            else if Keyboard.isCapsLock code then
                if down && not repeat then
                    ( { model2 | capsLock = not model2.capsLock }
                    , [ Effect.KeyboardLights { capsLock = not model2.capsLock } ]
                    )

                else
                    ( model2, [] )

            else if Keyboard.isCtrl code then
                ( { model2 | ctrl = down }, [] )

            else if Keyboard.isAlt code then
                ( { model2 | alt = down }, [] )

            else if not down then
                ( model2, [] )

            else if key == Keyboard.BrightnessUp then
                changeBrightness 1 model2

            else if key == Keyboard.BrightnessDown then
                changeBrightness -1 model2

            else if key == Keyboard.VolumeUp then
                ( { model2 | volume = SoundVolume.step model2.time 1 model2.volume }, [] )

            else if key == Keyboard.VolumeDown then
                ( { model2 | volume = SoundVolume.step model2.time -1 model2.volume }, [] )

            else if key == Keyboard.VolumeMute then
                if repeat then
                    ( model2, [] )

                else
                    ( { model2 | volume = SoundVolume.toggleMute model2.time model2.volume }, [] )

            else if model2.paint.pickingColor && key == Keyboard.Escape then
                let
                    paint =
                        model2.paint
                in
                ( { model2 | paint = { paint | pickingColor = False } }, [] )

            else if model2.takingScreenshot /= Nothing && key == Keyboard.Escape then
                ( { model2 | takingScreenshot = Nothing }, [] )

            else if model2.uiState.focus == Just (UiId.Network Network.Types.PasswordInput) then
                typeKey key model2

            else if
                model2.uiState.focus
                    == Just (UiId.ModelViewer ModelViewer.Types.EditInput)
                    && appIsOpen UiId.ModelViewerApp model2
            then
                ( modelViewerKey key model2, [] )

            else if model2.uiState.focus == Just (UiId.Editor Editor.Types.Input) then
                ( multilineKey (UiId.Editor Editor.Types.Input) (Editor.style (appUiSize UiId.EditorApp model2)) key model2, [] )

            else if model2.uiState.focus == Just (UiId.Code Code.Types.Input) && appIsOpen UiId.CodeApp model2 then
                case Code.actionsKey (codeStyle model2) model2.typeCheck key model2.uiState model2.code of
                    Just ( codeApp, uiState ) ->
                        ( { model2 | code = codeApp, uiState = uiState }, [] )

                    Nothing ->
                        codeKey key { model2 | code = Code.closeActions model2.code }

            else if model2.uiState.focus == Just (UiId.Code Code.Types.MoveTargetInput) && appIsOpen UiId.CodeApp model2 then
                case Code.moveTargetKey (codeStyle model2) key model2.uiState model2.code of
                    Just ( codeApp, uiState ) ->
                        ( { model2 | code = codeApp, uiState = uiState }, [] )

                    Nothing ->
                        let
                            typed : Model
                            typed =
                                singleLineKey (UiId.Code Code.Types.MoveTargetInput) False key model2
                        in
                        ( { typed | code = Code.moveTargetTyped typed.code }, [] )

            else if model2.uiState.focus == Just (UiId.Code Code.Types.ModuleSearchInput) && appIsOpen UiId.CodeApp model2 then
                case Code.moduleSearchKey key model2.uiState model2.code of
                    Just ( codeApp, uiState ) ->
                        ( { model2 | code = codeApp, uiState = uiState }, [] )

                    Nothing ->
                        let
                            typed : Model
                            typed =
                                singleLineKey (UiId.Code Code.Types.ModuleSearchInput) False key model2
                        in
                        ( { typed | code = Code.moduleSearchTyped typed.code }, [] )

            else if model2.uiState.focus == Just (UiId.Code Code.Types.RenameInput) && appIsOpen UiId.CodeApp model2 then
                case Code.renameKey (codeStyle model2) key model2.uiState model2.code of
                    Just ( codeApp, uiState ) ->
                        ( { model2 | code = codeApp, uiState = uiState }, [] )

                    Nothing ->
                        ( singleLineKey (UiId.Code Code.Types.RenameInput) False key model2, [] )

            else if
                appIsOpen UiId.CodeApp model2
                    && Code.findShown model2.code
                    && (model2.uiState.focus
                            == Just (UiId.Code Code.Types.FindInput)
                            || model2.uiState.focus
                            == Just (UiId.Code Code.Types.ReplaceInput)
                       )
            then
                ( codeFindKey key model2, [] )

            else if
                appIsOpen UiId.CodeApp model2
                    && model2.code.committing
                    && (model2.uiState.focus
                            == Just (UiId.Code Code.Types.TokenInput)
                            || model2.uiState.focus
                            == Just (UiId.Code Code.Types.MessageInput)
                       )
            then
                case model2.uiState.focus of
                    Just focus ->
                        ( singleLineKey focus (model2.uiState.focus == Just (UiId.Code Code.Types.TokenInput)) key model2
                        , []
                        )

                    Nothing ->
                        ( model2, [] )

            else if model2.uiState.focus == Just (UiId.WebViewer WebViewer.Types.UrlInput) && appIsOpen UiId.WebViewerApp model2 then
                webViewerKey key model2

            else if emailFieldFocused model2 /= Nothing then
                case emailFieldFocused model2 of
                    Just field ->
                        emailKey field key model2

                    Nothing ->
                        ( model2, [] )

            else if
                model2.uiState.focus
                    == Just (UiId.AsciiCollab AsciiCollab.Types.GridArea)
                    && appIsOpen UiId.AsciiCollabApp model2
            then
                AsciiCollab.key (appUiSize UiId.AsciiCollabApp model2) model2.ctrl key model2.asciiCollab
                    |> Tuple.mapFirst (\a -> { model2 | asciiCollab = a })

            else if midiInputFocused model2 then
                ( midiInputKey key model2, [] )

            else if drawingNameFocused model2 then
                ( drawingNameKey key model2, [] )

            else if key == Keyboard.Spacebar && midiSpacebar model2 then
                ( { model2 | midiViewer = MidiViewer.spacebar model2.time model2.midiViewer }, [] )

            else if
                midiKeysGo model2
                    && not model2.ctrl
                    && not model2.alt
                    && not repeat
                    && MidiViewer.hotkey key model2.midiViewer
                    /= Nothing
            then
                case MidiViewer.hotkey key model2.midiViewer of
                    Just id ->
                        MidiViewer.onClick model2.time id model2.midiViewer
                            |> Tuple.mapFirst (\midiViewer -> { model2 | midiViewer = midiViewer })

                    Nothing ->
                        ( model2, [] )

            else if model2.uiState.focus == Just (UiId.Calculator Calculator.Types.Panel) then
                case ( model2.ctrl, Calculator.fromKeyboard key ) of
                    ( False, Just key2 ) ->
                        if repeat && key2 /= Calculator.Types.Backspace then
                            ( model2, [] )

                        else
                            ( { model2 | calculator = Calculator.press key2 model2.calculator }, [] )

                    _ ->
                        ( model2, [] )

            else if
                appIsOpen UiId.VectorEditorApp model2
                    && model2.ctrl
                    && (key == Keyboard.Character "z" || key == Keyboard.Character "Z")
                    && vectorCanvasUnderMouse model2
                    /= Nothing
            then
                ( { model2 | vectorEditor = VectorEditor.undoOrRedo model2.shift model2.vectorEditor }, [] )

            else if
                appIsOpen UiId.VectorEditorApp model2
                    && model2.ctrl
                    && (key == Keyboard.Character "y" || key == Keyboard.Character "Y")
                    && vectorCanvasUnderMouse model2
                    /= Nothing
            then
                ( { model2 | vectorEditor = VectorEditor.redo model2.vectorEditor }, [] )

            else if appIsOpen UiId.VectorEditorApp model2 && key == Keyboard.Delete && model2.uiState.focus == Nothing then
                ( { model2 | vectorEditor = VectorEditor.deleteSelected model2.vectorEditor }, [] )

            else if
                appIsOpen UiId.PaintApp model2
                    && model2.ctrl
                    && (key == Keyboard.Character "z" || key == Keyboard.Character "Z")
            then
                ( { model2 | paint = Paint.undoOrRedo model2.shift model2.paint }, [] )

            else if
                appIsOpen UiId.PaintApp model2
                    && model2.ctrl
                    && (key == Keyboard.Character "y" || key == Keyboard.Character "Y")
            then
                ( { model2 | paint = Paint.redo model2.paint }, [] )

            else
                ( model2, [] )

        Renderer renderer ->
            ( { model | renderer = Just renderer }, [] )

        Stats stats frames ->
            ( { model
                | stats = Just stats
                , frameTimings = List.take frameTimingWindow (List.reverse frames ++ model.frameTimings)
              }
            , []
            )

        WifiDevice device ->
            ( { model | network = Network.gotDevice device model.network }, [] )

        WifiScan networks ->
            reconnect { model | network = Network.gotScan networks model.network }

        WifiStatus status ->
            whenOnline model { model | network = Network.gotStatus (passwordText model) status model.network }

        WiredLinks links ->
            whenOnline model { model | network = Network.gotWired links model.network }

        System info ->
            -- The host says this as a program starts.
            let
                code : Code.Model
                code =
                    Code.programStarted info.build model.code |> Code.forgetPushed BuildInfo.commit
            in
            ( { model
                | system = Just info
                , code = code
                , uiState = Code.reloadShown model.uiState code
                , install = Install.programStarted model.install
              }
            , -- Also to know whether Elm OS started from the USB stick (Install.fromUsbStick).
              Effect.ListDisks
                -- The host's texture atlas is the last program's, or empty: this one's
                -- own, made from elm/assets.
                :: List.map
                    (\w -> Effect.WriteTexture { texture = Effect.AtlasTexture, left = w.left, top = w.top, width = w.width, pixels = w.pixels })
                    (Atlas.writes ())
            )

        BootInfo bootInput ->
            BootInfo.update bootInput model.bootInfo |> Tuple.mapFirst (\info -> { model | bootInfo = info })

        Brightness brightnessInput ->
            Brightness.update brightnessInput model.brightness
                |> Tuple.mapFirst (\brightness -> { model | brightness = brightness })

        Switching build ->
            -- Persist writes the snapshot before SwitchReady goes to the host. The
            -- notice shows on the frame the host asks for after it.
            showDebug { model | upgradingTo = Just build } |> Tuple.mapSecond (\effects -> effects ++ [ Effect.SwitchReady ])

        ReflashNeeded build ->
            showDebug { model | reflashNeeded = Just build }

        WebSocketsOpen ids ->
            webSocketInput (WebSocketsOpen ids) model

        WebSocketOpened id headers ->
            webSocketInput (WebSocketOpened id headers) model

        WebSocketMessage id data ->
            webSocketInput (WebSocketMessage id data) model

        WebSocketClosed id reason ->
            webSocketInput (WebSocketClosed id reason) model

        TlsOpened id ->
            ( { model | email = Email.tlsOpened id model.email }, [] )

        TlsData id data ->
            Email.tlsData id data model.email |> Tuple.mapFirst (\email -> { model | email = email })

        TlsClosed id reason ->
            ( { model | email = Email.tlsClosed id reason model.email }, [] )

        BuildUpdate status ->
            let
                model2 =
                    { model | code = Code.buildUpdate status model.code }
            in
            case status of
                Code.Types.BuildFailed _ _ ->
                    -- The errors show at once.
                    ensureOpen UiId.CodeApp model2

                Code.Types.BuildRunning _ ->
                    ( model2, [] )

                Code.Types.Built _ ->
                    ( model2, [] )

        BuildMigrationNeeded need ->
            ensureOpen UiId.CodeApp { model | code = Code.migrationNeeded need model.code }

        BuildLocalTypes modules ->
            ( { model | code = Code.localTypes modules model.code }, [] )

        DisksListed disks ->
            let
                model2 =
                    { model | install = Install.disksListed disks model.install }
            in
            if Install.fromUsbStick model2.install then
                ( model2, [] )

            else
                closeApp UiId.InstallApp model2

        InstallUpdate status ->
            ( { model | install = Install.statusUpdate status model.install }, [] )

        RandomBytes hex ->
            AsciiCollab.gotRandomBytes hex model.asciiCollab |> Tuple.mapFirst (\a -> { model | asciiCollab = a })

        NetConfig urls ->
            ( { model
                | geoUrl = nonEmpty urls.geoUrl Weather.defaultGeoUrl
                , weatherUrl = nonEmpty urls.weatherUrl Weather.defaultWeatherUrl
              }
            , []
            )


{-| After a scan, while wifi is idle (as after a restart), join the strongest network
there is a saved password for. Not after a failure: a saved password that has stopped
working would be tried again after every scan, every 30 seconds.
-}
reconnect : Model -> ( Model, List Effect )
reconnect model =
    case Network.reconnect model.network of
        Just ( network, effect ) ->
            ( { model | network = network, weather = weatherWithoutWifi model }, [ effect ] )

        Nothing ->
            ( model, [] )


{-| Fetches the weather when the computer has just got onto a network, by cable or wifi.
-}
whenOnline : Model -> Model -> ( Model, List Effect )
whenOnline before after =
    if Network.isOnline after.network && not (Network.isOnline before.network) then
        fetchWeather after

    else
        ( after, [] )


{-| The weather to show when wifi goes (or is about to change networks): it stays if a
cable keeps the computer online.
-}
weatherWithoutWifi : Model -> Weather.WeatherState
weatherWithoutWifi model =
    if Network.isWiredConnected model.network then
        model.weather

    else
        Weather.NoWeather


nonEmpty : String -> String -> String
nonEmpty value default =
    if value == "" then
        default

    else
        value


fetchWeather : Model -> ( Model, List Effect )
fetchWeather model =
    ( { model | weather = Weather.FindingPlace }, [ httpGet GeoRequest model.geoUrl ] )


{-| A click on a toolbar's app button opens the app on that toolbar's display, or moves
it there if it is open on another one.
-}
click : Model -> UiId -> ( Model, List Effect )
click model id =
    case id of
        UiId.Network networkId ->
            clickNetwork model networkId

        UiId.Weather weatherId ->
            case weatherId of
                Weather.Types.RefreshButton ->
                    fetchWeather model

        UiId.Editor editorId ->
            case editorId of
                Editor.Types.Input ->
                    ( model, [] )

                Editor.Types.Window ->
                    -- A click on the window around the text still types into it.
                    ( { model | uiState = Ui.setFocus (Just (UiId.Editor Editor.Types.Input)) model.uiState }, [] )

        UiId.Code codeId ->
            let
                ( code, uiState, effects ) =
                    Code.onClick (model.paint.saved ++ model.vectorEditor.saved) codeId (codeStyle model) model.typeCheck model.uiState model.code
            in
            ( { model | code = code, uiState = uiState }, effects )

        UiId.DebugInfo debugId ->
            case debugId of
                DebugInfo.Types.RowsViewport ->
                    ( model, [] )

        UiId.PowerOffButton ->
            ( { model | confirmPower = Just PowerOff }, [] )

        UiId.RestartButton ->
            ( { model | confirmPower = Just Restart }, [] )

        UiId.CancelPowerButton ->
            ( { model | confirmPower = Nothing }, [] )

        UiId.RetryJobButton jobId ->
            ( { model | outOfMemory = List.filter ((/=) jobId) model.outOfMemory }
            , case SeqDict.get jobId model.asyncJobs of
                Just job ->
                    [ Async.run jobId job ]

                Nothing ->
                    []
            )

        UiId.StopJobButton jobId ->
            ( { model
                | outOfMemory = List.filter ((/=) jobId) model.outOfMemory
                , asyncJobs = SeqDict.remove jobId model.asyncJobs
              }
            , []
            )

        UiId.BrightnessDownButton ->
            changeBrightness -1 model

        UiId.BrightnessUpButton ->
            changeBrightness 1 model

        UiId.VolumeDownButton ->
            ( { model | volume = SoundVolume.step model.time -1 model.volume }, [] )

        UiId.VolumeUpButton ->
            ( { model | volume = SoundVolume.step model.time 1 model.volume }, [] )

        UiId.MuteButton ->
            ( { model | volume = SoundVolume.toggleMute model.time model.volume }, [] )

        UiId.TestSoundButton ->
            -- A little ahead, as the sound card plays what it is given some tens of ms
            -- later: a sound that starts "now" would lose its start.
            ( { model
                | testSoundAt = Maybe.map (\time -> Time.millisToPosix (Time.posixToMillis time + 100)) model.time
              }
            , []
            )

        UiId.ConfirmPowerButton ->
            ( { model | confirmPower = Nothing }
            , [ Effect.Power
                    (case model.confirmPower of
                        Just Restart ->
                            Effect.Restart

                        Just PowerOff ->
                            Effect.PowerOff

                        Nothing ->
                            Effect.PowerOff
                    )
              ]
            )

        UiId.Calculator calculatorId ->
            case calculatorId of
                Calculator.Types.KeyButton key ->
                    ( { model
                        | calculator = Calculator.press key model.calculator
                        , uiState = Ui.setFocus (Just (UiId.Calculator Calculator.Types.Panel)) model.uiState
                      }
                    , []
                    )

                Calculator.Types.Panel ->
                    ( { model | uiState = Ui.setFocus (Just (UiId.Calculator Calculator.Types.Panel)) model.uiState }, [] )

        UiId.TicTacToe ticTacToeId ->
            case ticTacToeId of
                TicTacToe.Types.NewGameButton ->
                    ( { model
                        | ticTacToe = TicTacToe.init
                        , uiState = Ui.setFocus (Just (UiId.TicTacToe TicTacToe.Types.Panel)) model.uiState
                      }
                    , []
                    )

                TicTacToe.Types.Square i ->
                    ( { model
                        | ticTacToe = TicTacToe.press i model.ticTacToe
                        , uiState = Ui.setFocus (Just (UiId.TicTacToe TicTacToe.Types.Panel)) model.uiState
                      }
                    , []
                    )

                TicTacToe.Types.Panel ->
                    ( { model | uiState = Ui.setFocus (Just (UiId.TicTacToe TicTacToe.Types.Panel)) model.uiState }, [] )

        UiId.News _ ->
            ( model, [] )

        UiId.Lazy _ ->
            ( model, [] )

        UiId.AsciiCollab asciiCollabId ->
            asciiCollabClick asciiCollabId model model.uiState

        UiId.HackerNews uiId2 ->
            hackerNewsClick uiId2 model

        UiId.Email uiId2 ->
            emailClick uiId2 model

        UiId.WebViewer uiId2 ->
            webViewerClick uiId2 model

        UiId.Paint (Paint.Types.UsageButton index) ->
            openUsage index model

        UiId.Paint uiId2 ->
            ( paintClick uiId2 model, [] )

        UiId.VectorEditor (VectorEditor.Types.UsageButton index) ->
            openUsage index model

        UiId.VectorEditor uiId2 ->
            ( vectorEditorClick uiId2 model, [] )

        UiId.Install uiId2 ->
            Install.onClick uiId2 model.install |> Tuple.mapFirst (\install -> { model | install = install })

        UiId.History uiId2 ->
            History.onClick uiId2 (historyRequest model) model.history
                |> Tuple.mapFirst (\history -> { model | history = history })

        UiId.ModelViewer uiId2 ->
            ( modelViewerClick uiId2 model, [] )

        UiId.MidiViewer uiId2 ->
            MidiViewer.onClick model.time uiId2 model.midiViewer
                |> Tuple.mapFirst
                    (\midiViewer ->
                        { model
                            | midiViewer = midiViewer
                            , uiState =
                                case uiId2 of
                                    MidiViewer.Types.TempoInput ->
                                        Ui.setFocus (Just (UiId.MidiViewer uiId2)) model.uiState

                                    MidiViewer.Types.DelayInput ->
                                        Ui.setFocus (Just (UiId.MidiViewer uiId2)) model.uiState

                                    _ ->
                                        model.uiState
                        }
                    )

        UiId.ScreenshotViewer uiId2 ->
            ( { model
                | screenshotViewer =
                    ScreenshotViewer.onClick
                        (Display.uiScale (displayOf UiId.ScreenshotViewerApp model))
                        (screenshotViewerArea model)
                        model.screenshots
                        uiId2
                        model.screenshotViewer
              }
            , []
            )

        UiId.UiSourceMapLine _ ->
            -- Its click goes to `openSource`, before any element's.
            ( model, [] )

        UiId.AppListOverlay ->
            ( { model | showAppList = False }, [] )

        UiId.AppListStart app ->
            let
                display =
                    mouseDisplay model
            in
            if shownOn display app model then
                closeApp app model

            else
                openApp app display model

        UiId.DummyId ->
            ( model, [] )

        UiId.CloseApp app ->
            closeApp app model


{-| Opens an app on a display, as the newest window there, and lets it know
(`onAppOpen`). An app that is open already only moves.
-}
openApp : UiId.App -> Display -> Model -> ( Model, List Effect )
openApp app display model =
    let
        moved : Model
        moved =
            { model
                | appDisplays = SeqDict.remove app model.appDisplays |> SeqDict.insert app display.name
            }
    in
    if appIsOpen app model then
        ( moved, [] )

    else
        onAppOpen app moved


{-| Closes an app, if it is open, and lets it know (`onAppClose`). Keys stop going to it.
-}
closeApp : UiId.App -> Model -> ( Model, List Effect )
closeApp app model =
    if appIsOpen app model then
        onAppClose
            app
            { model
                | appDisplays = SeqDict.remove app model.appDisplays
                , uiState =
                    if Maybe.andThen appOf model.uiState.focus == Just app then
                        Ui.setFocus Nothing model.uiState

                    else
                        model.uiState
            }

    else
        ( model, [] )


{-| What an app does as it opens. It is in appDisplays already.
-}
onAppOpen : UiId.App -> Model -> ( Model, List Effect )
onAppOpen app model =
    case app of
        UiId.AboutApp ->
            ( model, [] )

        UiId.NewsApp ->
            case model.news of
                News.Types.LoadingNews _ ->
                    ( model, [] )

                News.Types.LoadedNews days ->
                    loadNews (Just days) model

                News.Types.NewsNotRequested ->
                    loadNews Nothing model

                News.Types.NewsFailed _ ->
                    loadNews Nothing model

        UiId.HackerNewsApp ->
            HackerNews.onAppOpen model.hackerNews
                |> Tuple.mapBoth (\hackerNews -> { model | hackerNews = hackerNews }) (List.map hackerNewsEffect)

        UiId.EmailApp ->
            ( { model | email = Email.onAppOpen model.email }, [] )

        UiId.WebViewerApp ->
            ( { model | webViewer = WebViewer.onAppOpen model.webViewer }, [] )

        UiId.AsciiCollabApp ->
            AsciiCollab.onAppOpen model.asciiCollab
                |> Tuple.mapFirst (\asciiCollab -> { model | asciiCollab = asciiCollab })

        UiId.CalculatorApp ->
            ( { model
                | calculator = Calculator.onAppOpen model.calculator
                , uiState = Ui.setFocus (Just (UiId.Calculator Calculator.Types.Panel)) model.uiState
              }
            , []
            )

        UiId.TicTacToeApp ->
            ( { model
                | ticTacToe = TicTacToe.onAppOpen model.ticTacToe
                , uiState = Ui.setFocus (Just (UiId.TicTacToe TicTacToe.Types.Panel)) model.uiState
              }
            , []
            )

        UiId.PaintApp ->
            ( { model | paint = Paint.onAppOpen model.paint }, [] )

        UiId.VectorEditorApp ->
            ( { model | vectorEditor = VectorEditor.onAppOpen model.vectorEditor }, [] )

        UiId.EditorApp ->
            ( { model | uiState = Ui.setFocus (Just (UiId.Editor Editor.Types.Input)) model.uiState }, [] )

        UiId.CodeApp ->
            let
                ( code, uiState ) =
                    Code.onAppOpen model.uiState model.code
            in
            ( { model | code = code, uiState = uiState }, [] )

        UiId.ScreenshotViewerApp ->
            ( { model | screenshotViewer = ScreenshotViewer.onAppOpen model.screenshotViewer }, [] )

        UiId.InstallApp ->
            Install.onAppOpen model.install |> Tuple.mapFirst (\install -> { model | install = install })

        UiId.HistoryApp ->
            History.onAppOpen (historyRequest model) model.history
                |> Tuple.mapFirst (\history -> { model | history = history })

        UiId.ModelViewerApp ->
            ( { model | modelViewer = ModelViewer.onAppOpen model.modelViewer }, [] )

        UiId.MidiViewerApp ->
            ( { model | midiViewer = MidiViewer.onAppOpen model.midiViewer }, [] )

        UiId.DebugApp ->
            ( model, [] )

        UiId.NetworkApp ->
            ( { model | network = Network.onAppOpen model.network }, [] )

        UiId.WeatherApp ->
            ( model, [] )


{-| Asks for the last two days' news, showing the `old` ones until they come.
-}
loadNews : Maybe (List News.Types.Day) -> Model -> ( Model, List Effect )
loadNews old model =
    ( { model | news = News.Types.LoadingNews old }
    , case model.time of
        Just time ->
            [ News.request
                "news"
                [ Date.fromPosix Time.utc time
                , Date.fromPosix Time.utc time |> Date.add Date.Days -1
                ]
            ]

        Nothing ->
            []
    )


{-| What an app does as it closes. It is out of appDisplays already.
-}
onAppClose : UiId.App -> Model -> ( Model, List Effect )
onAppClose app model =
    case app of
        UiId.AboutApp ->
            ( model, [] )

        UiId.NewsApp ->
            ( model, [] )

        UiId.HackerNewsApp ->
            ( { model | hackerNews = HackerNews.onAppClose model.hackerNews }, [] )

        UiId.EmailApp ->
            ( { model | email = Email.onAppClose model.email }, [] )

        UiId.WebViewerApp ->
            ( { model | webViewer = WebViewer.onAppClose model.webViewer }, [] )

        UiId.AsciiCollabApp ->
            AsciiCollab.onAppClose model.asciiCollab
                |> Tuple.mapFirst (\asciiCollab -> { model | asciiCollab = asciiCollab })

        UiId.CalculatorApp ->
            ( { model | calculator = Calculator.onAppClose model.calculator }, [] )

        UiId.TicTacToeApp ->
            ( { model | ticTacToe = TicTacToe.onAppClose model.ticTacToe }, [] )

        UiId.PaintApp ->
            ( { model | paint = Paint.onAppClose model.paint }, [] )

        UiId.VectorEditorApp ->
            ( { model | vectorEditor = VectorEditor.onAppClose model.vectorEditor }, [] )

        UiId.EditorApp ->
            ( model, [] )

        UiId.CodeApp ->
            ( { model | code = Code.onAppClose model.code }, [] )

        UiId.ScreenshotViewerApp ->
            ( { model | screenshotViewer = ScreenshotViewer.onAppClose model.screenshotViewer }, [] )

        UiId.InstallApp ->
            ( { model | install = Install.onAppClose model.install }, [] )

        UiId.HistoryApp ->
            ( { model | history = History.onAppClose model.history }, [] )

        UiId.ModelViewerApp ->
            ( { model | modelViewer = ModelViewer.onAppClose model.modelViewer }, [] )

        UiId.MidiViewerApp ->
            ( { model | midiViewer = MidiViewer.onAppClose model.time model.midiViewer }, [] )

        UiId.DebugApp ->
            ( model, [] )

        UiId.NetworkApp ->
            ( { model | network = Network.onAppClose model.network }, [] )

        UiId.WeatherApp ->
            ( model, [] )


{-| The app an element belongs to, if any.
-}
appOf : UiId -> Maybe UiId.App
appOf id =
    case id of
        UiId.DebugInfo _ ->
            Just UiId.DebugApp

        UiId.Editor _ ->
            Just UiId.EditorApp

        UiId.Weather _ ->
            Just UiId.WeatherApp

        UiId.PowerOffButton ->
            Nothing

        UiId.RestartButton ->
            Nothing

        UiId.ConfirmPowerButton ->
            Nothing

        UiId.CancelPowerButton ->
            Nothing

        UiId.RetryJobButton _ ->
            Nothing

        UiId.StopJobButton _ ->
            Nothing

        UiId.BrightnessDownButton ->
            Nothing

        UiId.BrightnessUpButton ->
            Nothing

        UiId.VolumeDownButton ->
            Nothing

        UiId.VolumeUpButton ->
            Nothing

        UiId.MuteButton ->
            Nothing

        UiId.TestSoundButton ->
            Nothing

        UiId.Network _ ->
            Just UiId.NetworkApp

        UiId.Calculator _ ->
            Just UiId.CalculatorApp

        UiId.TicTacToe _ ->
            Just UiId.TicTacToeApp

        UiId.Paint _ ->
            Just UiId.PaintApp

        UiId.Code _ ->
            Just UiId.CodeApp

        UiId.News _ ->
            Just UiId.NewsApp

        UiId.HackerNews _ ->
            Just UiId.HackerNewsApp

        UiId.AsciiCollab _ ->
            Just UiId.AsciiCollabApp

        UiId.Email _ ->
            Just UiId.EmailApp

        UiId.WebViewer _ ->
            Just UiId.WebViewerApp

        UiId.ScreenshotViewer _ ->
            Just UiId.ScreenshotViewerApp

        UiId.Install _ ->
            Just UiId.InstallApp

        UiId.History _ ->
            Just UiId.HistoryApp

        UiId.ModelViewer _ ->
            Just UiId.ModelViewerApp

        UiId.MidiViewer _ ->
            Just UiId.MidiViewerApp

        UiId.VectorEditor _ ->
            Just UiId.VectorEditorApp

        UiId.UiSourceMapLine _ ->
            Nothing

        UiId.Lazy _ ->
            Nothing

        UiId.AppListOverlay ->
            Nothing

        UiId.AppListStart _ ->
            Nothing

        UiId.DummyId ->
            Nothing

        UiId.CloseApp app ->
            Just app


{-| Opens an app on the display the mouse is on, unless it is open already (then it stays
where it is).
-}
ensureOpen : UiId.App -> Model -> ( Model, List Effect )
ensureOpen app model =
    if appIsOpen app model then
        ( model, [] )

    else
        openApp app (mouseDisplay model) model


appIsOpen : UiId.App -> Model -> Bool
appIsOpen app model =
    SeqDict.member app model.appDisplays


emailFieldFocused : Model -> Maybe Email.Types.Field
emailFieldFocused model =
    case model.uiState.focus of
        Just (UiId.Email (Email.Types.InputField field)) ->
            Just field

        _ ->
            Nothing


{-| A click on one of the ASCII collab app's elements.
-}
asciiCollabClick : AsciiCollab.Types.UiId -> Model -> Ui.Model UiId -> ( Model, List Effect )
asciiCollabClick uiId model uiState =
    let
        ( asciiCollab, effects ) =
            AsciiCollab.onClick uiId model.asciiCollab
    in
    ( { model
        | asciiCollab = asciiCollab
        , uiState =
            if appIsOpen UiId.AsciiCollabApp model then
                Ui.setFocus (Just (UiId.AsciiCollab AsciiCollab.Types.GridArea)) uiState

            else
                uiState
      }
    , effects
    )


{-| A link that is not to Hacker News opens in the website viewer, which opens if it
isn't already.
-}
openInWebViewer : String -> Model -> ( Model, List Effect )
openInWebViewer url model =
    let
        ( opened, openEffects ) =
            ensureOpen UiId.WebViewerApp model

        ( webViewer, request ) =
            WebViewer.go url opened.webViewer
    in
    ( { opened
        | webViewer = webViewer
        , uiState =
            Ui.insertElement
                (UiId.WebViewer WebViewer.Types.UrlInput)
                (Ui.TextInputState
                    { current = { cursorPosition = String.length url, cursorSize = 0, text = url }
                    , undoHistory = []
                    , redoHistory = []
                    , lastClick = Nothing
                    }
                )
                opened.uiState
      }
    , case request of
        Just ( request2, url2 ) ->
            openEffects ++ [ httpGet (WebViewerRequest request2) url2 ]

        Nothing ->
            openEffects
    )


{-| A click on one of the Hacker News app's elements.
-}
hackerNewsClick : HackerNews.Types.UiId -> Model -> ( Model, List Effect )
hackerNewsClick uiId model =
    HackerNews.onClick uiId model.hackerNews
        |> Tuple.mapBoth (\hackerNews -> { model | hackerNews = hackerNews }) (List.map hackerNewsEffect)


hackerNewsEffect : HackerNews.Effect -> Effect
hackerNewsEffect effect =
    case effect of
        HackerNews.HttpRequest requestId url ->
            httpGet (HackerNewsRequest requestId) url


{-| A click on one of the website viewer's elements. The address box and Go button
need the text typed in the box, which Ui keeps.
-}
webViewerClick : WebViewer.Types.UiId -> Model -> ( Model, List Effect )
webViewerClick uiId model =
    case uiId of
        WebViewer.Types.UrlInput ->
            ( { model | uiState = Ui.setFocus (Just (UiId.WebViewer uiId)) model.uiState }, [] )

        WebViewer.Types.GoButton ->
            webViewerGo model

        _ ->
            ( { model | webViewer = WebViewer.onClick uiId model.webViewer }, [] )


{-| Loads the page whose address is in the box.
-}
webViewerGo : Model -> ( Model, List Effect )
webViewerGo model =
    let
        typed : String
        typed =
            Ui.getTextInput (UiId.WebViewer WebViewer.Types.UrlInput) model.uiState |> .current |> .text

        ( webViewer, request ) =
            WebViewer.go typed model.webViewer
    in
    ( { model | webViewer = webViewer }
    , case request of
        Just ( request2, url ) ->
            [ httpGet (WebViewerRequest request2) url ]

        Nothing ->
            []
    )


{-| A key typed in the website viewer's address box.
-}
webViewerKey : Keyboard.Key -> Model -> ( Model, List Effect )
webViewerKey key model =
    let
        id : UiId
        id =
            UiId.WebViewer WebViewer.Types.UrlInput
    in
    case ( model.ctrl, key ) of
        ( False, Keyboard.Enter ) ->
            webViewerGo model

        ( False, Keyboard.Escape ) ->
            ( { model | uiState = Ui.setFocus Nothing model.uiState }, [] )

        ( True, Keyboard.Character "v" ) ->
            ( { model
                | uiState =
                    Ui.updateElement
                        id
                        (\maybe ->
                            TextInput.paste
                                model.clipboard
                                (case maybe of
                                    Just (Ui.TextInputState state) ->
                                        state

                                    _ ->
                                        TextInput.init
                                )
                                |> Ui.TextInputState
                                |> Just
                        )
                        model.uiState
              }
            , []
            )

        _ ->
            let
                ( state, outMsg ) =
                    TextInput.keyMsg model.ctrl model.shift key (Ui.getTextInput id model.uiState)
            in
            ( { model
                | uiState = Ui.insertElement id (Ui.TextInputState state) model.uiState
                , clipboard =
                    case outMsg of
                        TextInput.CopyText text ->
                            text

                        TextInput.NoOutMsg ->
                            model.clipboard
              }
            , []
            )


{-| A key typed in the one-line text box `id`: Escape leaves it, Ctrl+V pastes, and the
rest edits it. What's copied out of a `secret` box (a token) doesn't go on the clipboard.
-}
singleLineKey : UiId -> Bool -> Keyboard.Key -> Model -> Model
singleLineKey id secret key model =
    case ( model.ctrl, key ) of
        ( False, Keyboard.Escape ) ->
            { model | uiState = Ui.setFocus Nothing model.uiState }

        ( True, Keyboard.Character "v" ) ->
            { model
                | uiState =
                    Ui.insertElement id
                        (Ui.TextInputState
                            (TextInput.paste
                                (String.replace "\n" " " model.clipboard)
                                (Ui.getTextInput id model.uiState)
                            )
                        )
                        model.uiState
            }

        _ ->
            let
                ( state, outMsg ) =
                    TextInput.keyMsg model.ctrl model.shift key (Ui.getTextInput id model.uiState)
            in
            { model
                | uiState = Ui.insertElement id (Ui.TextInputState state) model.uiState
                , clipboard =
                    case outMsg of
                        TextInput.CopyText text ->
                            if secret then
                                model.clipboard

                            else
                                text

                        TextInput.NoOutMsg ->
                            model.clipboard
            }


dragSelectWebViewer : UiId -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
dragSelectWebViewer focus mouse position model =
    { model
        | uiState =
            Ui.updateElement
                focus
                (\maybe ->
                    TextInput.mouseDownMove
                        (WebViewer.urlStyle (appUiSize UiId.WebViewerApp model))
                        mouse
                        position
                        (case maybe of
                            Just (Ui.TextInputState state) ->
                                state

                            _ ->
                                TextInput.init
                        )
                        |> Ui.TextInputState
                        |> Just
                )
                model.uiState
    }


{-| A click on one of the email app's elements. The form's boxes and Link button need
the text typed in them, which Ui keeps.
-}
emailClick : Email.Types.UiId -> Model -> ( Model, List Effect )
emailClick uiId model =
    case uiId of
        Email.Types.InputField _ ->
            ( { model | uiState = Ui.setFocus (Just (UiId.Email uiId)) model.uiState }, [] )

        Email.Types.LinkButton ->
            linkEmail model

        _ ->
            Email.onClick uiId model.email |> Tuple.mapFirst (\email -> { model | email = email })


{-| Links the account the form describes, if the address and password are filled in.
-}
linkEmail : Model -> ( Model, List Effect )
linkEmail model =
    let
        typed : Email.Types.Field -> String
        typed field =
            Ui.getTextInput (UiId.Email (Email.Types.InputField field)) model.uiState |> .current |> .text |> String.trim

        address : String
        address =
            typed Email.Types.AddressField

        password : String
        password =
            Ui.getTextInput (UiId.Email (Email.Types.InputField Email.Types.PasswordField)) model.uiState
                |> .current
                |> .text
    in
    if String.contains "@" address && not (String.isEmpty password) then
        Email.link
            { server =
                case typed Email.Types.ServerField of
                    "" ->
                        Email.serverFor address

                    server ->
                        server
            , address = address
            , password = password
            }
            model.email
            |> Tuple.mapFirst (\email -> { model | email = email })

    else
        let
            email : Email.Model
            email =
                model.email
        in
        ( { model | email = { email | error = Just "Type your email address and an app password." } }, [] )


emailStyle : Email.Types.Field -> TextInput.Style
emailStyle field =
    case field of
        Email.Types.PasswordField ->
            Email.passwordStyle

        _ ->
            Email.inputStyle


{-| A key typed in the email form's box `field`.
-}
emailKey : Email.Types.Field -> Keyboard.Key -> Model -> ( Model, List Effect )
emailKey field key model =
    let
        id : UiId
        id =
            UiId.Email (Email.Types.InputField field)

        nextField : Email.Types.Field
        nextField =
            case field of
                Email.Types.AddressField ->
                    Email.Types.PasswordField

                Email.Types.PasswordField ->
                    Email.Types.ServerField

                Email.Types.ServerField ->
                    Email.Types.AddressField
    in
    case ( model.ctrl, key ) of
        ( False, Keyboard.Enter ) ->
            linkEmail model

        ( False, Keyboard.Tab ) ->
            ( { model | uiState = Ui.setFocus (Just (UiId.Email (Email.Types.InputField nextField))) model.uiState }
            , []
            )

        ( False, Keyboard.Escape ) ->
            ( { model | uiState = Ui.setFocus Nothing model.uiState }, [] )

        ( True, Keyboard.Character "v" ) ->
            ( { model
                | uiState =
                    Ui.updateElement
                        id
                        (\maybe ->
                            TextInput.paste
                                model.clipboard
                                (case maybe of
                                    Just (Ui.TextInputState state) ->
                                        state

                                    _ ->
                                        TextInput.init
                                )
                                |> Ui.TextInputState
                                |> Just
                        )
                        model.uiState
              }
            , []
            )

        _ ->
            let
                ( state, outMsg ) =
                    TextInput.keyMsg model.ctrl model.shift key (Ui.getTextInput id model.uiState)
            in
            ( { model
                | uiState = Ui.insertElement id (Ui.TextInputState state) model.uiState
                , clipboard =
                    case outMsg of
                        TextInput.CopyText text ->
                            if field == Email.Types.PasswordField then
                                model.clipboard

                            else
                                text

                        TextInput.NoOutMsg ->
                            model.clipboard
              }
            , []
            )


dragSelectMidi : UiId -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
dragSelectMidi focus mouse position model =
    { model
        | uiState =
            Ui.updateElement
                focus
                (\maybe ->
                    TextInput.mouseDownMove
                        MidiViewer.inputStyle
                        mouse
                        position
                        (case maybe of
                            Just (Ui.TextInputState state) ->
                                state

                            _ ->
                                TextInput.init
                        )
                        |> Ui.TextInputState
                        |> Just
                )
                model.uiState
    }


dragSelectEmail : UiId -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
dragSelectEmail focus mouse position model =
    case focus of
        UiId.Email (Email.Types.InputField field) ->
            { model
                | uiState =
                    Ui.updateElement
                        focus
                        (\maybe ->
                            TextInput.mouseDownMove
                                (emailStyle field)
                                mouse
                                position
                                (case maybe of
                                    Just (Ui.TextInputState state) ->
                                        state

                                    _ ->
                                        TextInput.init
                                )
                                |> Ui.TextInputState
                                |> Just
                        )
                        model.uiState
            }

        _ ->
            model


{-| What the History app shows besides its own Model.
-}
historyContext : Model -> History.Types.Context
historyContext model =
    { running =
        case Code.runningCommit model.code of
            Just commit ->
                commit

            Nothing ->
                History.uncommittedSha
    , base = Tuple.first (Code.GitHub.startingPoint model.code.git)
    , uncommitted = Code.uncommittedChanges model.code
    , now = model.time
    }


{-| What the History app needs to ask GitHub for the branches.
-}
historyRequest : Model -> History.Request
historyRequest model =
    { branches = historyBranches model
    , token = Code.githubToken model.uiState
    , base = Tuple.first (Code.GitHub.startingPoint model.code.git)
    , uncommitted = Code.uncommittedModules model.code
    }


{-| The branches the History app lists besides the usual ones: the one the Code app pushed
its edits to.
-}
historyBranches : Model -> List String
historyBranches model =
    [ Tuple.second (Code.GitHub.startingPoint model.code.git) ]


{-| What a job for a worker (Async.run) is for: the id its answer comes back with.
-}
type AsyncRequestId
    = -- The QEMU tests' check that workers work (`CommandLine`).
      SelfTestJob
      -- A Code app type check (TypeCheck.elm's id for it, "typecheck_<n>").
    | TypeCheckJob String
      -- A picture the web viewer fetched, to decode.
    | WebViewerJob WebViewer.RequestId


{-| Every one starts "async\_", so it can't be an HTTP request's id.
-}
asyncRequestIdToString : AsyncRequestId -> String
asyncRequestIdToString request =
    case request of
        SelfTestJob ->
            "async_selftest"

        TypeCheckJob id ->
            "async_" ++ id

        WebViewerJob picture ->
            "async_webviewer_" ++ WebViewer.requestIdToString picture


{-| A worker's answer that can't happen (a bug): logged, and the job dropped.
-}
asyncBug : String -> String -> Effect
asyncBug id why =
    Effect.Log ("async job " ++ id ++ " got no answer (a bug): " ++ why)


stringToAsyncRequestId : String -> Maybe AsyncRequestId
stringToAsyncRequestId string =
    case String.split "_" string of
        [ "async", "selftest" ] ->
            Just SelfTestJob

        [ "async", "typecheck", n ] ->
            Just (TypeCheckJob ("typecheck_" ++ n))

        "async" :: "webviewer" :: rest ->
            WebViewer.stringToRequestId rest |> Maybe.map WebViewerJob

        _ ->
            Nothing


{-| A step the web viewer asks for: a fetch, or a picture to decode in a worker.
-}
webViewerNext : WebViewer.Next -> Effect
webViewerNext next =
    case next of
        WebViewer.Fetch request url ->
            httpGet (WebViewerRequest request) url

        WebViewer.Decode request body ->
            Async.run (asyncRequestIdToString (WebViewerJob request)) (Workers.DecodePicture body)


httpGet : HttpRequestId -> String -> Effect
httpGet id url =
    Effect.Http
        { id = httpRequestIdToString id
        , method = "GET"
        , url = url
        , headers = []
        , body = Effect.noBody
        , timeoutMs = Just (Duration.seconds 30)
        }


type HttpRequestId
    = GeoRequest
    | ForecastRequest
    | NewsRequest
    | HackerNewsRequest HackerNews.HttpRequestId
    | WebViewerRequest WebViewer.RequestId
      -- The Code app's commits (Code.GitHub.requestId).
    | CodeRequest Int
      -- Whether the deployed builds have the commit the Code app pushed (Code.GitHub.containsCheck).
    | CodeDeployedCheck
      -- What a commit changed (History.detailRequestId), and the texts of the changed modules
      -- in the commit the uncommitted changes are on top of.
    | HistoryDetailRequest String
    | HistoryBaseRequest Int Int
    | HistoryTreeRequest Int
    | HistoryFileRequest Int Int
      -- The History app's commits: which refresh, and which branch of it.
    | HistoryRequest Int Int


httpRequestIdToString : HttpRequestId -> String
httpRequestIdToString request =
    case request of
        GeoRequest ->
            "geo"

        ForecastRequest ->
            "forecast"

        NewsRequest ->
            "news"

        HackerNewsRequest request2 ->
            "hackernews_" ++ HackerNews.httpRequestIdToString request2

        WebViewerRequest request2 ->
            "webviewer_" ++ WebViewer.requestIdToString request2

        CodeRequest n ->
            Code.GitHub.requestId n

        CodeDeployedCheck ->
            Code.GitHub.containsCheckId

        HistoryDetailRequest sha ->
            History.detailRequestId sha

        HistoryBaseRequest generation i ->
            History.baseRequestId generation i

        HistoryTreeRequest generation ->
            History.checkoutTreeRequestId generation

        HistoryFileRequest generation i ->
            History.checkoutFileRequestId generation i

        HistoryRequest generation i ->
            History.requestId generation i


stringToHttpRequestId : String -> Maybe HttpRequestId
stringToHttpRequestId string =
    case String.split "_" string of
        [ "geo" ] ->
            Just GeoRequest

        [ "forecast" ] ->
            Just ForecastRequest

        [ "news" ] ->
            Just NewsRequest

        "hackernews" :: rest ->
            HackerNews.stringToHttpRequestId rest |> Maybe.map HackerNewsRequest

        "webviewer" :: rest ->
            WebViewer.stringToRequestId rest |> Maybe.map WebViewerRequest

        [ "code", n ] ->
            String.toInt n |> Maybe.map CodeRequest

        [ "codecheck" ] ->
            Just CodeDeployedCheck

        [ "historydetail", sha ] ->
            Just (HistoryDetailRequest sha)

        [ "historybase", generation, i ] ->
            Maybe.map2 HistoryBaseRequest (String.toInt generation) (String.toInt i)

        [ "historytree", generation ] ->
            Maybe.map HistoryTreeRequest (String.toInt generation)

        [ "historyfile", generation, i ] ->
            Maybe.map2 HistoryFileRequest (String.toInt generation) (String.toInt i)

        [ "history", generation, i ] ->
            Maybe.map2 HistoryRequest (String.toInt generation) (String.toInt i)

        _ ->
            Nothing


{-| Once the History app has all of a commit's modules (its "Go to this commit"), the Code
app takes them as its edits, to build with Build and run.
-}
takeCheckout : Model -> ( Model, List Effect )
takeCheckout model =
    case History.checkedOut model.history of
        Just ( sha, files ) ->
            let
                ( code, uiState ) =
                    Code.checkoutCommit sha files model.uiState model.code
            in
            ensureOpen UiId.CodeApp
                { model
                    | history = History.clearCheckout model.history
                    , code = code
                    , uiState = uiState
                }

        Nothing ->
            ( model, [] )


{-| An ordinary Ctrl+click in the Code app: goes to a name's definition or usages, and
else is a click that starts a drag selection.
-}
ctrlClickName : UiId -> Model -> List Effect -> ( Model, List Effect )
ctrlClickName id model effects =
    case
        Code.ctrlClick
            (appUiSize UiId.CodeApp model)
            model.typeCheck
            model.uiState
            model.code
    of
        Just ( code, uiState ) ->
            ( { model | code = code, uiState = uiState }, effects )

        Nothing ->
            ( { model | selectingText = model.uiState.focus == Just id }, effects )


{-| Opens the picture a function of Drawings draws, in Paint or the Vector editor (whichever
saved it), which then list where code uses it. Nothing if neither has it saved.
-}
openDrawing : String -> Model -> Maybe ( Model, List Effect )
openDrawing function model =
    let
        named : List { a | name : String } -> Maybe String
        named saved =
            List.filter (\picture -> Drawing.identifier picture.name == function) saved
                |> List.head
                |> Maybe.map .name
    in
    case ( named model.paint.saved, named model.vectorEditor.saved ) of
        ( Just name, _ ) ->
            let
                ( opened, effects ) =
                    openApp UiId.PaintApp (mouseDisplay model) model
            in
            Just ( paintClick (Paint.Types.SavedButton name) opened, effects )

        ( Nothing, Just name ) ->
            let
                ( opened, effects ) =
                    openApp UiId.VectorEditorApp (mouseDisplay model) model
            in
            Just ( vectorEditorClick (VectorEditor.Types.SavedButton name) opened, effects )

        ( Nothing, Nothing ) ->
            Nothing


{-| Shows a place where the open picture is used, in the Code app.
-}
openUsage : Int -> Model -> ( Model, List Effect )
openUsage index model =
    case
        model.openedDrawing
            |> Maybe.andThen
                (\drawing ->
                    Code.drawingUsages (Drawing.identifier drawing.name) model.code.saved
                        |> List.drop index
                        |> List.head
                )
    of
        Just usage ->
            let
                ( opened, effects ) =
                    openApp UiId.CodeApp (mouseDisplay model) model

                ( code, uiState ) =
                    Code.goToUsage (appUiSize UiId.CodeApp opened) usage opened.uiState opened.code
            in
            ( { opened | code = code, uiState = uiState }, effects )

        Nothing ->
            ( model, [] )


{-| Remembers the picture opened, for the editor that has it open.
-}
withOpenedDrawing : Drawing.Kind -> String -> Model -> Model
withOpenedDrawing kind name model =
    { model | openedDrawing = Just { kind = kind, name = name } }


{-| The box of where code uses a picture, found only when the picture or the code changes.
-}
usagesBox : Drawing.Kind -> String -> SeqDict String String -> Ui.Element UiId
usagesBox kind name saved =
    Drawing.usagesList
        { viewport =
            case kind of
                Drawing.Painted ->
                    UiId.Paint Paint.Types.UsagesViewport

                Drawing.Vector ->
                    UiId.VectorEditor VectorEditor.Types.UsagesViewport
        , button =
            \index ->
                case kind of
                    Drawing.Painted ->
                        UiId.Paint (Paint.Types.UsageButton index)

                    Drawing.Vector ->
                        UiId.VectorEditor (VectorEditor.Types.UsageButton index)
        , width =
            case kind of
                Drawing.Painted ->
                    Paint.sidebarWidth

                Drawing.Vector ->
                    VectorEditor.sidebarWidth
        , height = 90
        , found = Code.drawingUsages (Drawing.identifier name) saved
        }


{-| What an editor of this kind lists: where code uses the picture last opened, if it is
one of its own.
-}
shownUsages : Drawing.Kind -> Model -> Maybe (Ui.Element UiId)
shownUsages kind model =
    case model.openedDrawing of
        Just drawing ->
            if drawing.kind == kind then
                Just (Ui.lazy3 model.lazyCache usagesBox drawing.kind drawing.name model.code.saved)

            else
                Nothing

        Nothing ->
            Nothing


{-| A click in Paint. Save keeps the canvas under the name typed (and opening a saved
picture puts its name there), and Drawings follows the saved pictures.
-}
paintClick : Paint.Types.UiId -> Model -> Model
paintClick uiId model =
    let
        nameId : UiId
        nameId =
            UiId.Paint Paint.Types.NameInput

        paint : Paint.Model
        paint =
            case uiId of
                Paint.Types.SaveButton ->
                    Paint.save (Ui.getTextInput nameId model.uiState |> .current |> .text) model.paint

                _ ->
                    Paint.onClick (appUiSize UiId.PaintApp model) uiId model.paint

        uiState : Ui.Model UiId
        uiState =
            case uiId of
                Paint.Types.NameInput ->
                    Ui.setFocus (Just nameId) model.uiState

                Paint.Types.SavedButton name ->
                    Ui.insertElement nameId (Ui.TextInputState (TextInput.withText name)) model.uiState

                _ ->
                    model.uiState
    in
    drawingsChanged Drawing.Painted
        model.paint.saved
        paint.saved
        (case uiId of
            Paint.Types.SavedButton name ->
                withOpenedDrawing Drawing.Painted name { model | paint = paint, uiState = uiState }

            _ ->
                { model | paint = paint, uiState = uiState }
        )


{-| A click in the Vector editor, like `paintClick`.
-}
vectorEditorClick : VectorEditor.Types.UiId -> Model -> Model
vectorEditorClick uiId model =
    let
        nameId : UiId
        nameId =
            UiId.VectorEditor VectorEditor.Types.NameInput

        vectorEditor : VectorEditor.Model
        vectorEditor =
            case uiId of
                VectorEditor.Types.SaveButton ->
                    VectorEditor.save (Ui.getTextInput nameId model.uiState |> .current |> .text) model.vectorEditor

                _ ->
                    VectorEditor.onClick uiId model.vectorEditor

        uiState : Ui.Model UiId
        uiState =
            case uiId of
                VectorEditor.Types.NameInput ->
                    Ui.setFocus (Just nameId) model.uiState

                VectorEditor.Types.SavedButton name ->
                    Ui.insertElement nameId (Ui.TextInputState (TextInput.withText name)) model.uiState

                _ ->
                    model.uiState
    in
    drawingsChanged Drawing.Vector
        model.vectorEditor.saved
        vectorEditor.saved
        (case uiId of
            VectorEditor.Types.SavedButton name ->
                withOpenedDrawing Drawing.Vector name { model | vectorEditor = vectorEditor, uiState = uiState }

            _ ->
                { model | vectorEditor = vectorEditor, uiState = uiState }
        )


{-| After Paint or the Vector editor saved or deleted pictures (`before` to `after`): the
module Drawings has a function for each saved one (Code.changeDrawings), and the Code app
shows it again if it is open on it.
-}
drawingsChanged : Drawing.Kind -> List Drawing.Saved -> List Drawing.Saved -> Model -> Model
drawingsChanged kind before after model =
    if before == after then
        model

    else
        let
            removed : List Drawing.Saved
            removed =
                List.filter (\old -> not (List.any (\new -> new.name == old.name) after)) before

            added : List Drawing.Saved
            added =
                List.filter (\new -> not (List.member new before)) after

            change : List Drawing.Entry -> List Drawing.Entry
            change entries =
                List.foldr (\saved -> Drawing.withSaved (Drawing.entryOf kind saved))
                    (List.foldl Drawing.without entries removed)
                    added

            code : Code.Model
            code =
                Code.changeDrawings change model.code
        in
        { model | code = code, uiState = Code.reloadShown model.uiState code }


{-| The name box of Paint or the Vector editor has the focus.
-}
drawingNameFocused : Model -> Bool
drawingNameFocused model =
    case model.uiState.focus of
        Just (UiId.Paint Paint.Types.NameInput) ->
            appIsOpen UiId.PaintApp model

        Just (UiId.VectorEditor VectorEditor.Types.NameInput) ->
            appIsOpen UiId.VectorEditorApp model

        _ ->
            False


{-| A key typed in the name box of Paint or the Vector editor: Enter saves.
-}
drawingNameKey : Keyboard.Key -> Model -> Model
drawingNameKey key model =
    case ( model.uiState.focus, key ) of
        ( Just (UiId.Paint Paint.Types.NameInput), Keyboard.Enter ) ->
            paintClick Paint.Types.SaveButton { model | uiState = Ui.setFocus Nothing model.uiState }

        ( Just (UiId.VectorEditor VectorEditor.Types.NameInput), Keyboard.Enter ) ->
            vectorEditorClick VectorEditor.Types.SaveButton { model | uiState = Ui.setFocus Nothing model.uiState }

        ( Just focus, _ ) ->
            singleLineKey focus False key model

        ( Nothing, _ ) ->
            model


{-| The mouse dragging in a one-line text box with this style: it selects.
-}
dragSelectSingleLine : TextInput.Style -> UiId -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
dragSelectSingleLine style focus mouse position model =
    { model
        | uiState =
            Ui.updateElement
                focus
                (\maybe ->
                    TextInput.mouseDownMove
                        style
                        mouse
                        position
                        (case maybe of
                            Just (Ui.TextInputState state) ->
                                state

                            _ ->
                                TextInput.init
                        )
                        |> Ui.TextInputState
                        |> Just
                )
                model.uiState
    }


{-| The Tempo or Delay box of the MIDI app has the focus.
-}
midiInputFocused : Model -> Bool
midiInputFocused model =
    appIsOpen UiId.MidiViewerApp model
        && (case model.uiState.focus of
                Just (UiId.MidiViewer MidiViewer.Types.TempoInput) ->
                    True

                Just (UiId.MidiViewer MidiViewer.Types.DelayInput) ->
                    True

                _ ->
                    False
           )


{-| A key typed in the MIDI app's Tempo or Delay box: Enter leaves it, and what it says
sets the speed and the delay.
-}
midiInputKey : Keyboard.Key -> Model -> Model
midiInputKey key model =
    case model.uiState.focus of
        Just focus ->
            let
                typed : Model
                typed =
                    if key == Keyboard.Enter then
                        { model | uiState = Ui.setFocus Nothing model.uiState }

                    else
                        singleLineKey focus False key model

                text id =
                    Ui.getTextInput (UiId.MidiViewer id) typed.uiState |> .current |> .text
            in
            { typed
                | midiViewer =
                    MidiViewer.settingsTyped model.time
                        { tempo = text MidiViewer.Types.TempoInput, delay = text MidiViewer.Types.DelayInput }
                        typed.midiViewer
            }

        Nothing ->
            model


{-| Whether the MIDI app's hotkeys work: it is open, and it or nothing has the focus.
-}
midiKeysGo : Model -> Bool
midiKeysGo model =
    appIsOpen UiId.MidiViewerApp model
        && (case model.uiState.focus of
                Just (UiId.MidiViewer _) ->
                    True

                Just _ ->
                    False

                Nothing ->
                    True
           )


{-| Whether Space goes back to the MIDI app's start point: the app has a song open, and
it or nothing has the focus.
-}
midiSpacebar : Model -> Bool
midiSpacebar model =
    appIsOpen UiId.MidiViewerApp model
        && (model.midiViewer.song /= Nothing)
        && (case model.uiState.focus of
                Just (UiId.MidiViewer _) ->
                    True

                Just _ ->
                    False

                Nothing ->
                    True
           )


{-| What is typed in the password box, if anything has been.
-}
passwordText : Model -> Maybe String
passwordText model =
    case SeqDict.get passwordId model.uiState.uiState of
        Just (Ui.TextInputState password) ->
            Just password.current.text

        _ ->
            Nothing


passwordId : UiId
passwordId =
    UiId.Network Network.Types.PasswordInput


clickNetwork : Model -> Network.Types.UiId -> ( Model, List Effect )
clickNetwork model id =
    case id of
        Network.Types.RefreshButton ->
            ( { model | network = Network.refresh model.network }, [ Effect.WifiScan ] )

        Network.Types.NetworkButton ssid ->
            case Network.select ssid model.network of
                Just network ->
                    ( { model
                        | network = network
                        , uiState =
                            Ui.setFocus
                                (if Network.selectedNeedsPassword network then
                                    Just passwordId

                                 else
                                    Nothing
                                )
                                model.uiState
                      }
                    , []
                    )

                Nothing ->
                    ( model, [] )

        Network.Types.PasswordInput ->
            ( { model | uiState = Ui.setFocus (Just passwordId) model.uiState }, [] )

        Network.Types.ShowPasswordButton ->
            ( { model | network = Network.toggleShowPassword model.network }, [] )

        Network.Types.ConnectButton ->
            connect model

        Network.Types.NetworkListViewport ->
            ( model, [] )

        Network.Types.DisconnectButton ->
            ( { model
                | weather = weatherWithoutWifi model
              }
            , [ Effect.WifiDisconnect ]
            )


connect : Model -> ( Model, List Effect )
connect model =
    let
        ( network, effects ) =
            Network.connect (passwordText model) model.network
    in
    ( { model
        | network = network
        , weather =
            if List.isEmpty effects then
                model.weather

            else
                weatherWithoutWifi model
      }
    , effects
    )


typeKey : Keyboard.Key -> Model -> ( Model, List Effect )
typeKey key model =
    case ( model.ctrl, key ) of
        ( False, Keyboard.Enter ) ->
            connect model

        ( False, Keyboard.Escape ) ->
            ( { model | uiState = Ui.setFocus Nothing model.uiState }, [] )

        ( True, Keyboard.Character "v" ) ->
            ( { model
                | uiState =
                    Ui.updateElement
                        passwordId
                        (\maybe ->
                            TextInput.paste
                                model.clipboard
                                (case maybe of
                                    Just (Ui.TextInputState password) ->
                                        password

                                    _ ->
                                        TextInput.init
                                )
                                |> limitPassword
                                |> Ui.TextInputState
                                |> Just
                        )
                        model.uiState
              }
            , []
            )

        _ ->
            let
                ( password, outMsg ) =
                    TextInput.keyMsg
                        model.ctrl
                        model.shift
                        key
                        (Ui.getTextInput passwordId model.uiState)
            in
            ( { model
                | uiState =
                    Ui.insertElement passwordId (Ui.TextInputState (limitPassword password)) model.uiState
                , clipboard =
                    case outMsg of
                        TextInput.CopyText text ->
                            if model.network.showPassword then
                                text

                            else
                                model.clipboard

                        TextInput.NoOutMsg ->
                            model.clipboard
              }
            , []
            )


{-| Selects in the text box with many lines `id` while the mouse drags.
-}
dragSelectMultiline : UiId -> TextInputMultiline.Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
dragSelectMultiline id style mouse position model =
    { model
        | uiState =
            Ui.updateElement
                id
                (\maybe ->
                    TextInputMultiline.mouseDownMove
                        style
                        mouse
                        position
                        (case maybe of
                            Just (Ui.TextInputMultilineState editor) ->
                                editor

                            _ ->
                                TextInputMultiline.init
                        )
                        |> Ui.TextInputMultilineState
                        |> Just
                )
                model.uiState
    }


{-| The mouse moved with its button down after going down in the text box `focus`, at
`position` on its display: select from there to the mouse (`mouse`, in that display's
UI pixels).
-}
dragSelect : UiId -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
dragSelect focus mouse position model =
    case focus of
        UiId.Network Network.Types.PasswordInput ->
            { model
                | uiState =
                    Ui.updateElement
                        passwordId
                        (\maybe ->
                            TextInput.mouseDownMove
                                (Network.passwordStyle model.network)
                                mouse
                                position
                                (case maybe of
                                    Just (Ui.TextInputState password) ->
                                        password

                                    _ ->
                                        TextInput.init
                                )
                                |> limitPassword
                                |> Ui.TextInputState
                                |> Just
                        )
                        model.uiState
            }

        UiId.Editor Editor.Types.Input ->
            dragSelectMultiline
                (UiId.Editor Editor.Types.Input)
                (Editor.style (appUiSize UiId.EditorApp model))
                mouse
                position
                model

        UiId.Code Code.Types.Input ->
            dragSelectCode (codeStyle model) mouse position model

        UiId.Code _ ->
            model

        UiId.Network Network.Types.RefreshButton ->
            model

        UiId.Network (Network.Types.NetworkButton _) ->
            model

        UiId.Network Network.Types.ShowPasswordButton ->
            model

        UiId.Network Network.Types.ConnectButton ->
            model

        UiId.Network Network.Types.DisconnectButton ->
            model

        UiId.Network Network.Types.NetworkListViewport ->
            model

        UiId.PowerOffButton ->
            model

        UiId.RestartButton ->
            model

        UiId.ConfirmPowerButton ->
            model

        UiId.CancelPowerButton ->
            model

        UiId.RetryJobButton _ ->
            model

        UiId.StopJobButton _ ->
            model

        UiId.BrightnessDownButton ->
            model

        UiId.BrightnessUpButton ->
            model

        UiId.VolumeDownButton ->
            model

        UiId.VolumeUpButton ->
            model

        UiId.MuteButton ->
            model

        UiId.TestSoundButton ->
            model

        UiId.Calculator _ ->
            model

        UiId.TicTacToe _ ->
            model

        UiId.Editor Editor.Types.Window ->
            model

        UiId.DebugInfo _ ->
            model

        UiId.Weather _ ->
            model

        UiId.News _ ->
            model

        UiId.HackerNews _ ->
            model

        UiId.WebViewer WebViewer.Types.UrlInput ->
            dragSelectWebViewer focus mouse position model

        UiId.WebViewer _ ->
            model

        UiId.Email (Email.Types.InputField _) ->
            dragSelectEmail focus mouse position model

        UiId.Email _ ->
            model

        UiId.AsciiCollab _ ->
            model

        UiId.ScreenshotViewer _ ->
            model

        UiId.Paint Paint.Types.NameInput ->
            dragSelectSingleLine Paint.nameStyle focus mouse position model

        UiId.Paint _ ->
            model

        UiId.VectorEditor VectorEditor.Types.NameInput ->
            dragSelectSingleLine VectorEditor.nameStyle focus mouse position model

        UiId.VectorEditor _ ->
            model

        UiId.Install _ ->
            model

        UiId.History _ ->
            model

        UiId.ModelViewer _ ->
            model

        UiId.MidiViewer MidiViewer.Types.TempoInput ->
            dragSelectMidi focus mouse position model

        UiId.MidiViewer MidiViewer.Types.DelayInput ->
            dragSelectMidi focus mouse position model

        UiId.MidiViewer _ ->
            model

        UiId.UiSourceMapLine _ ->
            model

        UiId.Lazy _ ->
            model

        UiId.AppListOverlay ->
            model

        UiId.AppListStart _ ->
            model

        UiId.DummyId ->
            model

        UiId.CloseApp _ ->
            model


{-| Selects in the Code app's text box while the mouse drags.
-}
dragSelectCode : CodeEditor.Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
dragSelectCode style mouse position model =
    let
        id : UiId
        id =
            UiId.Code Code.Types.Input
    in
    { model
        | uiState =
            Ui.insertElement
                id
                (Ui.CodeEditorState (CodeEditor.mouseDownMove style mouse position (Ui.getCodeEditor id model.uiState)))
                model.uiState
    }


{-| A key for the Code app's code (with the Alt+Enter menu closed): Ctrl+S saves, Ctrl+F
finds, Alt+Enter shows the menu, Alt+Shift+Left and Right go through the cursor's history,
and the rest go to the text box.
-}
codeKey : Keyboard.Key -> Model -> ( Model, List Effect )
codeKey key model =
    let
        moved : Maybe Code.Model
        moved =
            if model.ctrl && key == Keyboard.ArrowUp then
                Code.moveSuggestion -1 model.typeCheck model.uiState model.code

            else if model.ctrl && key == Keyboard.ArrowDown then
                Code.moveSuggestion 1 model.typeCheck model.uiState model.code

            else
                Nothing
    in
    case moved of
        Just code ->
            -- Ctrl+Up and Down pick a suggestion while any show (plain arrows never do).
            ( { model | code = code }, [] )

        Nothing ->
            if key == Keyboard.Tab then
                -- Tab takes the picked suggestion, so it mustn't reset it first.
                codeKeyAfterSuggestions key model

            else
                codeKeyAfterSuggestions key { model | code = Code.resetSuggestion model.code }


codeKeyAfterSuggestions : Keyboard.Key -> Model -> ( Model, List Effect )
codeKeyAfterSuggestions key model =
    if model.alt && key == Keyboard.Enter then
        ( { model | code = Code.openActions model.uiState model.code }, [] )

    else if key == Keyboard.Tab && not model.ctrl && not model.alt && not model.shift then
        -- Tab takes the picked suggestion if there is one.
        case Code.acceptSuggestion (codeStyle model) model.typeCheck model.uiState model.code of
            Just uiState ->
                ( { model | uiState = uiState, code = Code.resetSuggestion model.code }, [] )

            Nothing ->
                ( codeEditorKey (codeStyle model) key { model | code = Code.resetSuggestion model.code }, [] )

    else if model.ctrl && key == Keyboard.Character "s" then
        let
            ( savedCode, uiState ) =
                Code.saveShown (codeStyle model) model.uiState model.code
        in
        ( { model | code = savedCode, uiState = uiState }, [] )

    else if model.ctrl && key == Keyboard.Character "f" then
        let
            ( codeApp, uiState ) =
                Code.openFind (appUiSize UiId.CodeApp model) model.uiState model.code
        in
        ( { model | code = codeApp, uiState = uiState }, [] )

    else if model.alt && model.shift && key == Keyboard.ArrowLeft then
        -- Back to where the cursor was before it last jumped (and Right goes on again).
        codeCursorHistory Code.cursorBack model

    else if model.alt && model.shift && key == Keyboard.ArrowRight then
        codeCursorHistory Code.cursorForward model

    else
        ( codeEditorKey (codeStyle model) key model, [] )


{-| A key for the Code app's text box. Its copies go in the same clipboard as the other
boxes'.
-}
codeEditorKey : CodeEditor.Style -> Keyboard.Key -> Model -> Model
codeEditorKey style key model =
    let
        id : UiId
        id =
            UiId.Code Code.Types.Input

        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor id model.uiState
    in
    case ( model.ctrl, key ) of
        ( False, Keyboard.Escape ) ->
            { model | uiState = Ui.setFocus Nothing model.uiState }

        ( True, Keyboard.Character "v" ) ->
            { model
                | uiState =
                    Ui.insertElement
                        id
                        (Ui.CodeEditorState (CodeEditor.chunkEdit (Maybe.withDefault (Time.millisToPosix 0) model.time) editor (CodeEditor.paste style model.clipboard editor)))
                        model.uiState
            }

        _ ->
            let
                ( typedRaw, outMsg ) =
                    CodeEditor.keyMsg style model.ctrl model.shift key editor

                typed =
                    CodeEditor.chunkEdit (Maybe.withDefault (Time.millisToPosix 0) model.time) editor typedRaw
            in
            { model
                | uiState = Ui.insertElement id (Ui.CodeEditorState typed) model.uiState
                , clipboard =
                    case outMsg of
                        TextInput.CopyText text ->
                            text

                        TextInput.NoOutMsg ->
                            model.clipboard
            }


{-| A key for a text box with many lines (the text editor's), `id`.
Its copies go in the same clipboard as the password box's.
-}
multilineKey : UiId -> TextInputMultiline.Style -> Keyboard.Key -> Model -> Model
multilineKey id style key model =
    case ( model.ctrl, key ) of
        ( False, Keyboard.Escape ) ->
            { model | uiState = Ui.setFocus Nothing model.uiState }

        ( True, Keyboard.Character "v" ) ->
            { model
                | uiState =
                    Ui.updateElement
                        id
                        (\maybe ->
                            TextInputMultiline.paste
                                style
                                model.clipboard
                                (case maybe of
                                    Just (Ui.TextInputMultilineState editor) ->
                                        editor

                                    _ ->
                                        TextInputMultiline.init
                                )
                                |> Ui.TextInputMultilineState
                                |> Just
                        )
                        model.uiState
            }

        _ ->
            let
                ( editor, outMsg ) =
                    TextInputMultiline.keyMsg
                        style
                        model.ctrl
                        model.shift
                        key
                        (Ui.getTextInputMultiline id model.uiState)
            in
            { model
                | uiState = Ui.insertElement id (Ui.TextInputMultilineState editor) model.uiState
                , clipboard =
                    case outMsg of
                        TextInput.CopyText text ->
                            text

                        TextInput.NoOutMsg ->
                            model.clipboard
            }


{-| WPA passphrases have at most 63 characters.
-}
limitPassword : TextInput.Model -> TextInput.Model
limitPassword textInput =
    if String.length textInput.current.text > 63 then
        TextInput.replaceState
            (\state ->
                { state
                    | text = String.left 63 state.text
                    , cursorPosition = min 63 state.cursorPosition
                    , cursorSize = 0
                }
            )
            textInput

    else
        textInput


cursorColor : Model -> Color
cursorColor model =
    if model.pressed then
        Color.focusedUiColor

    else
        Color.white


{-| The mouse cursor's shape: a crosshair while picking what to screenshot, otherwise
whatever the UI under the mouse asks for (`Ui.cursorAt`). `uis` is each display's UI, as
`draw` built them.
-}
cursorShape : Model -> List ( Display, Ui.Element UiId ) -> Cursor
cursorShape model uis =
    case ( model.takingScreenshot, model.paint.pickingColor ) of
        ( Just _, _ ) ->
            Cursor.Crosshair

        ( Nothing, True ) ->
            Cursor.Crosshair

        ( Nothing, False ) ->
            let
                display =
                    mouseDisplay model
            in
            if model.showUiBorders && sourceMapLineUnderMouse model /= Nothing then
                -- A UI Source Map line is a button, over the rest of the UI.
                Cursor.Pointer

            else
                case List.filter (\( d, _ ) -> d.id == display.id) uis of
                    ( _, ui ) :: _ ->
                        Ui.cursorAt model.uiState (uiMouseOn display (mousePosition model)) ui

                    [] ->
                        Cursor.Arrow



-- VIEW


{-| What one display shows: its part of the UI (`ui`), and the cursor if the mouse is on it.
-}
view : Model -> Cursor -> Display -> Ui.Element UiId -> List (Sprite.Triangle Units.DevicePixels)
view model cursor display ui =
    let
        hovered : Maybe UiId
        hovered =
            if (mouseDisplay model).id == display.id then
                Ui.hoverIdOnly model.uiState (uiMouseOn display (mousePosition model)) ui
                    |> List.head
                    |> Maybe.map Tuple.first

            else
                Nothing
    in
    Ui.view
        model.uiState
        (Maybe.withDefault (Time.millisToPosix 0) model.time)
        (Display.uiScale display)
        model.showUiBorders
        hovered
        display.size
        ui
        ++ uiSourceMapView model display ui
        ++ (if Display.contains model.mouse display then
                Cursor.view
                    (if Maybe.map .hardwareCursor model.renderer == Just True then
                        -- The host moves the real cursor; this orange one trails it by however
                        -- long a frame takes to get from the mouse to the screen.
                        Color.rgb255 255 150 40

                     else
                        cursorColor model
                    )
                    (Display.uiScale display)
                    (Display.local display model.mouse)
                    cursor

            else
                []
           )


{-| The outline mode's UI Source Map (Ctrl+Shift+Q): a blue tint over the element under
the mouse, and in the bottom right corner the element last clicked on this display and the
ones it is in, each with where it was made (Ui.sourcesAt). A click on one of those opens
the Code app at that line (`openSource`).
-}
uiSourceMapView : Model -> Display -> Ui.Element UiId -> List (Sprite.Triangle Units.DevicePixels)
uiSourceMapView model display ui =
    if model.showUiBorders then
        let
            scale : Units.UiScale
            scale =
                Display.uiScale display

            mouseHere : Bool
            mouseHere =
                (mouseDisplay model).id == display.id

            panel : Maybe (Ui.Element UiId)
            panel =
                uiSourceMapPanel model display

            -- The panel's line under the mouse, drawn hovered (it is a button).
            hoveredLine : Maybe UiId
            hoveredLine =
                case panel of
                    Just panelUi ->
                        if mouseHere then
                            Ui.hoverIdOnly model.uiState (uiMouseOn display (mousePosition model)) panelUi
                                |> List.head
                                |> Maybe.map Tuple.first

                        else
                            Nothing

                    Nothing ->
                        Nothing

            hovered : List (Sprite.Triangle Units.DevicePixels)
            hovered =
                if mouseHere && hoveredLine == Nothing then
                    case Ui.sourcesAt model.uiState (uiMouseOn display (mousePosition model)) ui of
                        { bounds } :: _ ->
                            Sprite.rectangle
                                (Color.rgba255 40 120 255 70)
                                bounds
                                bounds.topLeft
                                (Coord.minus bounds.topLeft bounds.bottomRight)
                                |> Sprite.toDevice scale

                        [] ->
                            []

                else
                    []

            clicked : List (Sprite.Triangle Units.DevicePixels)
            clicked =
                case panel of
                    Just panelUi ->
                        Ui.view
                            model.uiState
                            (Maybe.withDefault (Time.millisToPosix 0) model.time)
                            scale
                            False
                            hoveredLine
                            display.size
                            panelUi

                    Nothing ->
                        []
        in
        hovered ++ clicked

    else
        []


{-| The UI Source Map's list in the bottom right corner of a display, if the element last
clicked was on it.
-}
uiSourceMapPanel : Model -> Display -> Maybe (Ui.Element UiId)
uiSourceMapPanel model display =
    case model.uiSourceMap of
        Just clicked ->
            if clicked.display == display.id then
                Just (Ui.bottomRight { size = Display.uiSize display } (uiSourceMapList clicked.sources))

            else
                Nothing

        Nothing ->
            Nothing


{-| How many of the clicked element's parents the UI Source Map lists at most.
-}
uiSourceMapLines : Int
uiSourceMapLines =
    40


{-| The clicked element and the ones it is in, innermost first: the Ui function that
made each, and the module and line it was called on. Each is a button that opens the
Code app there.
-}
uiSourceMapList : List Ui.Source -> Ui.Element UiId
uiSourceMapList sources =
    let
        shown : List Ui.Source
        shown =
            List.take uiSourceMapLines sources

        functionWidth : Int
        functionWidth =
            List.map (\source -> String.length source.function) shown |> List.maximum |> Maybe.withDefault 0

        lines : List String
        lines =
            List.map
                (\source ->
                    String.padRight (functionWidth + 5) ' ' ("Ui." ++ source.function)
                        ++ source.module_
                        ++ ":"
                        ++ String.fromInt source.line
                )
                shown

        -- Every button as wide as the longest line.
        width : Int
        width =
            List.map String.length lines |> List.maximum |> Maybe.withDefault 0
    in
    Ui.el
        { pad = Ui.padXY 8 6, style = Ui.windowBorderAndFill }
        (Ui.column
            2
            (Ui.text "UI Source Map: the clicked element, then the ones it is in. Click one to open its code."
                :: List.indexedMap
                    (\index line ->
                        Ui.button
                            { id = UiId.UiSourceMapLine index, pad = Ui.padXY 4 1 }
                            (Ui.monoText (String.padRight width ' ' line))
                    )
                    lines
            )
        )


{-| The UI Source Map's line under the mouse, if any.
-}
sourceMapLineUnderMouse : Model -> Maybe Ui.Source
sourceMapLineUnderMouse model =
    let
        display : Display
        display =
            mouseDisplay model
    in
    case ( uiSourceMapPanel model display, model.uiSourceMap ) of
        ( Just panelUi, Just clicked ) ->
            case Ui.hoverIdOnly model.uiState (uiMouseOn display (mousePosition model)) panelUi of
                ( UiId.UiSourceMapLine index, _ ) :: _ ->
                    List.drop index clicked.sources |> List.head

                _ ->
                    Nothing

        _ ->
            Nothing


{-| Opens the Code app (on the display the mouse is on, unless it is shown already) with
the cursor at the start of the line an element was made on, and leaves the outline mode
so that the code can be edited right away.
-}
openSource : Ui.Source -> Model -> ( Model, List Effect )
openSource source model =
    let
        ( opened, effects ) =
            ensureOpen UiId.CodeApp model

        ( code, uiState ) =
            Code.goToLine (appUiSize UiId.CodeApp opened) source.module_ source.line opened.uiState opened.code
    in
    ( { opened | code = code, uiState = uiState, showUiBorders = False, uiSourceMap = Nothing }, effects )


{-| Closing a laptop's lid puts it to sleep, unless a screen other than its own is
connected: then the laptop is likely used closed, on a desk with that screen. Opening
the lid wakes it (the firmware does that), so nothing needs doing then.
-}
lidEffects : Bool -> List Display -> List Effect
lidEffects closed displays =
    if closed && List.all Display.builtIn displays then
        [ Effect.Power Effect.Sleep ]

    else
        []


{-| The main display: the first, with the notices on it, and the apps that haven't been
moved to another display. A stand-in until the host says which displays there are.
-}
mainDisplay : Model -> Display
mainDisplay model =
    case model.displays of
        first :: _ ->
            first

        [] ->
            { id = 0, name = "", position = Coord.origin, size = Coord.xy 640 480, sizeMm = ( 0, 0 ) }


{-| The display the mouse is on.
-}
mouseDisplay : Model -> Display
mouseDisplay model =
    Display.at (mousePosition model) model.displays |> Maybe.withDefault (mainDisplay model)


{-| The display an app shows on.
-}
displayOf : UiId.App -> Model -> Display
displayOf app model =
    case SeqDict.get app model.appDisplays of
        Just name ->
            List.filter (\display -> display.name == name) model.displays
                |> List.head
                |> Maybe.withDefault (mainDisplay model)

        Nothing ->
            mainDisplay model


{-| The size, in UI pixels, of an app's window (`windows`); the whole display it shows
on while it isn't open.
-}
appUiSize : UiId.App -> Model -> Coord Units.UiPixels
appUiSize app model =
    let
        display =
            displayOf app model
    in
    case List.filter (\( windowApp, _ ) -> windowApp == app) (windows model display) of
        ( _, bounds ) :: _ ->
            Coord.minus bounds.topLeft bounds.bottomRight

        [] ->
            Display.uiSize display


{-| Device pixels per UI pixel where the mouse is: the cursor's size, and how far the
mouse moves it.
-}
uiScale : Model -> Units.UiScale
uiScale model =
    Display.uiScale (mouseDisplay model)


{-| The UI pixel the mouse is over, on the display it is on.
-}
uiMouse : Model -> Coord Units.UiPixels
uiMouse model =
    uiMouseOn (mouseDisplay model) (mousePosition model)


{-| A point in the displays' space, in a display's UI pixels.
-}
uiMouseOn : Display -> Coord Units.DevicePixels -> Coord Units.UiPixels
uiMouseOn display point =
    Coord.toUi (Display.uiScale display) (Display.local display point)


{-| The size of the area the screenshot viewer shows its picture in, in UI pixels.
-}
screenshotViewerArea : Model -> Coord Units.UiPixels
screenshotViewerArea model =
    ScreenshotViewer.areaSize (appUiSize UiId.ScreenshotViewerApp model)


{-| The mouse moved from where `before` has it to where `after` has it: moves a screenshot
being dragged with it.
-}
dragScreenshot : Model -> Model -> Model
dragScreenshot before after =
    let
        display : Display
        display =
            displayOf UiId.ScreenshotViewerApp after
    in
    { after
        | screenshotViewer =
            ScreenshotViewer.dragged
                (Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse))
                after.screenshotViewer
    }


{-| The mouse moved from where `before` has it to where `after` has it: paints along the
way if a stroke is being drawn.
-}
paintStroke : Model -> Model -> Model
paintStroke before after =
    let
        display : Display
        display =
            displayOf UiId.PaintApp after

        by =
            Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse)
    in
    case after.paint.stroke of
        Just _ ->
            { after | paint = Paint.strokeBy by after.paint }

        Nothing ->
            if after.paint.slider /= Nothing then
                { after | paint = Paint.slideBy (Coord.xRaw by) after.paint }

            else if after.paint.panning then
                { after
                    | paint =
                        Paint.panBy
                            (appUiSize UiId.PaintApp after)
                            (Coord.toTuple by |> Tuple.mapBoth toFloat toFloat)
                            after.paint
                }

            else
                after


{-| The colour the screen shows under the mouse, which the paint program's colour picker
takes (see Sprite.colorAt: not text). The colour it has now, if there's nothing to see.
-}
colorUnderMouse : Model -> Color
colorUnderMouse model =
    let
        display : Display
        display =
            mouseDisplay model

        ( x, y ) =
            Coord.toTuple (Display.local display model.mouse) |> Tuple.mapBoth toFloat toFloat
    in
    Ui.view
        model.uiState
        (Maybe.withDefault (Time.millisToPosix 0) model.time)
        (Display.uiScale display)
        False
        Nothing
        display.size
        (displayUi model display)
        |> Sprite.colorAt (Units.scaleInt (Display.uiScale display)) ( x, y )
        |> Maybe.withDefault model.paint.color


{-| The mouse moved from where `before` has it to where `after` has it: the vector editor
follows it.
-}
vectorEditorMoved : Model -> Model -> Model
vectorEditorMoved before after =
    let
        display : Display
        display =
            displayOf UiId.VectorEditorApp after
    in
    { after
        | vectorEditor =
            VectorEditor.mouseMoved
                { ctrl = after.ctrl, shift = after.shift }
                { over =
                    -- Not while it's closed: this lays out every window, on each mouse move.
                    if SeqDict.member UiId.VectorEditorApp after.appDisplays then
                        vectorCanvasUnderMouse after

                    else
                        Nothing
                , by = Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse)
                }
                after.vectorEditor
    }


{-| Where the mouse is on the vector editor's canvas, if it is over it.
-}
vectorCanvasUnderMouse : Model -> Maybe (Coord Units.UiPixels)
vectorCanvasUnderMouse model =
    case List.filter (\( id, _ ) -> id == UiId.VectorEditor VectorEditor.Types.Canvas) (hover model) of
        ( _, { relativePositionToUi } ) :: _ ->
            Just (Coord.minus relativePositionToUi (uiMouse model))

        [] ->
            Nothing


{-| Where the mouse is on the paint canvas, if it is over it.
-}
paintCanvasUnderMouse : Model -> Maybe (Coord Units.UiPixels)
paintCanvasUnderMouse model =
    case List.filter (\( id, _ ) -> id == UiId.Paint Paint.Types.Canvas) (hover model) of
        ( _, { relativePositionToUi } ) :: _ ->
            Just (Coord.minus relativePositionToUi (uiMouse model))

        [] ->
            Nothing


{-| The wheel or a touchpad scrolled: the grid or the innermost scrolling element under
the mouse scrolls.
-}
scrollUnderMouse : Scroll.By -> Model -> ( Model, List Effect )
scrollUnderMouse scrollBy model =
    case List.filter (\( id, _ ) -> id == UiId.ScreenshotViewer ScreenshotViewer.Types.ImageArea) (hover model) of
        ( _, { relativePositionToUi } ) :: _ ->
            -- The wheel zooms the screenshot; two fingers on a touchpad move it.
            ( { model
                | screenshotViewer =
                    case scrollBy of
                        Scroll.WheelClicks clicks ->
                            ScreenshotViewer.wheel
                                (Coord.minus relativePositionToUi (uiMouse model))
                                clicks
                                model.screenshotViewer

                        Scroll.ScrollPixels pixels ->
                            ScreenshotViewer.scrolledBy model.shift (Quantity.unwrap pixels) model.screenshotViewer

                        Scroll.Momentum _ ->
                            model.screenshotViewer
              }
            , []
            )

        [] ->
            case List.filter (\( id, _ ) -> id == UiId.MidiViewer MidiViewer.Types.RollArea) (hover model) of
                _ :: _ ->
                    -- The wheel and the touchpad move through the song.
                    case scrollBy of
                        Scroll.WheelClicks clicks ->
                            ( { model
                                | midiViewer =
                                    MidiViewer.scrolled
                                        model.time
                                        (toFloat (clicks * -wheelClickPixels))
                                        model.midiViewer
                              }
                            , []
                            )

                        Scroll.ScrollPixels pixels ->
                            ( { model
                                | midiViewer = MidiViewer.scrolled model.time (Quantity.unwrap pixels) model.midiViewer
                              }
                            , []
                            )

                        Scroll.Momentum _ ->
                            ( model, [] )

                [] ->
                    scrollUnderMouseOutsideViewer scrollBy model


{-| How far a click of the wheel moves the MIDI roll, in UI pixels.
-}
wheelClickPixels : Int
wheelClickPixels =
    60


scrollUnderMouseOutsideViewer : Scroll.By -> Model -> ( Model, List Effect )
scrollUnderMouseOutsideViewer scrollBy model =
    case List.filter (\( id, _ ) -> id == UiId.AsciiCollab AsciiCollab.Types.GridArea) (hover model) of
        _ :: _ ->
            (case scrollBy of
                Scroll.WheelClicks clicks ->
                    AsciiCollab.wheel (appUiSize UiId.AsciiCollabApp model) model.shift clicks model.asciiCollab

                Scroll.ScrollPixels pixels ->
                    AsciiCollab.scrollPixels (appUiSize UiId.AsciiCollabApp model) (Quantity.unwrap pixels) model.asciiCollab

                Scroll.Momentum _ ->
                    -- the grid moves a whole row at a time, so it doesn't glide
                    ( model.asciiCollab, [] )
            )
                |> Tuple.mapFirst (\a -> { model | asciiCollab = a })

        [] ->
            case List.filter (\( _, { ui } ) -> Ui.scrolls ui) (hover model) of
                ( id, { ui } ) :: _ ->
                    ( { model | uiState = Ui.onWheel id scrollBy ui model.uiState }, [] )

                _ ->
                    ( model, [] )


{-| What is under the mouse, innermost first.
-}
hover : Model -> List ( UiId, { relativePositionToUi : Coord Units.UiPixels, ui : Ui.Element UiId } )
hover model =
    let
        display =
            mouseDisplay model
    in
    Ui.hoverIdOnly model.uiState (uiMouseOn display (mousePosition model)) (displayUi model display)


{-| The text box or button `id`, and the display it is on.
-}
findInput : UiId -> Model -> Maybe ( Display, Ui.InputType UiId )
findInput id model =
    List.filterMap
        (\display -> Ui.findInput model.uiState id (displayUi model display) |> Maybe.map (Tuple.pair display))
        model.displays
        |> List.head


{-| Everything the UI framework draws on a display: the toolbar along the top, each
app open on this display in the window `windows` gives it, and the brightness or volume
slider.
-}
displayUi : Model -> Display -> Ui.Element UiId
displayUi model display =
    let
        displaySize =
            Display.uiSize display
    in
    List.map
        (\( app, bounds ) ->
            ( bounds.topLeft
            , (appConfig app model).view (Coord.minus bounds.topLeft bounds.bottomRight)
                |> warnIfWrongSize (Coord.minus bounds.topLeft bounds.bottomRight)
            )
        )
        (windows model display)
        ++ [ ( Coord.origin
             , if model.showAppList then
                Ui.el2
                    { pad = Ui.padXY 0 0
                    , style = Ui.FillOnly (Color.rgba255 0 0 0 150)
                    }
                    (Ui.columnFromTop
                        0
                        [ \_ -> toolbar model display
                        , Ui.center2 (appOpenList display model (Units.ui 800))
                        ]
                    )
                    { width = Just (Coord.xRaw displaySize), height = Just (Coord.yRaw displaySize) }
                    |> Ui.elWithId UiId.AppListOverlay { pad = Ui.padXY 0 0, style = Ui.NoBorderOrFill }

               else
                Ui.empty
             )
           , -- The brightness or the volume slider, whichever changed last: they go in the same place.
             if adjustedAt model.volume.lastAdjusted > adjustedAt model.brightness.lastAdjusted then
                SoundVolume.view
                    displaySize
                    (Maybe.withDefault (Time.millisToPosix 0) model.time)
                    model.volume

             else
                Brightness.view
                    displaySize
                    (Maybe.withDefault (Time.millisToPosix 0) model.time)
                    model.brightness
           , case ( model.takingScreenshot, model.time ) of
                ( Just data, Just time ) ->
                    if Ui.isRecording time data.recording then
                        ( Coord.origin
                        , Ui.el { pad = Ui.padXY 8 8, style = Ui.FillOnly (Color.rgb255 255 0 0) } Ui.empty
                        )

                    else
                        ( Coord.origin, Ui.empty )

                _ ->
                    ( Coord.origin, Ui.empty )
           ]
        |> Ui.inFront


adjustedAt : Maybe Time.Posix -> Int
adjustedAt lastAdjusted =
    Maybe.withDefault -1 (Maybe.map Time.posixToMillis lastAdjusted)


{-| An app's view, with a warning over its top left corner if it isn't the size of the
window it was given: an app must fill its window exactly, and when it doesn't, this says
by how much rather than leaving you to hunt for it.
-}
warnIfWrongSize : Coord Units.UiPixels -> Ui.Element UiId -> Ui.Element UiId
warnIfWrongSize windowSize appElement =
    let
        viewSize : Coord Units.UiPixels
        viewSize =
            Ui.size appElement
    in
    if viewSize == windowSize then
        appElement

    else
        Ui.inFront
            [ ( Coord.origin, appElement )
            , ( Coord.origin
              , Ui.el
                    { pad = Ui.padXY 6 3
                    , style =
                        Ui.BorderAndFill
                            { borderWidth = 2, borderColor = Color.errorColor, fillColor = Color.fillColor }
                    }
                    (Ui.colorText
                        Color.errorColor
                        ("Wrong size: the app is "
                            ++ sizeToString viewSize
                            ++ ", its window "
                            ++ sizeToString windowSize
                        )
                    )
              )
            ]


sizeToString : Coord Units.UiPixels -> String
sizeToString coord =
    String.fromInt (Coord.xRaw coord) ++ " x " ++ String.fromInt (Coord.yRaw coord)


{-| Opens the Debug app on the main display as the newest window, for something in
`notices` or `outOfMemory`.
-}
showDebug : Model -> ( Model, List Effect )
showDebug model =
    openApp UiId.DebugApp (mainDisplay model) model



-- WINDOW LAYOUT


{-| Where each app open on a display goes, in UI pixels from the display's top left
corner: laid out by Layout.elm under the toolbar, in the order they were opened (the
ones open from the start first). The oldest are left out when there isn't room for them
all; they stay open, and their toolbar buttons bring them back.
-}
windows : Model -> Display -> List ( UiId.App, Bounds Units.UiPixels )
windows model display =
    SeqDict.keys model.appDisplays
        |> List.filter (\app -> (displayOf app model).id == display.id)
        |> List.map (\app -> ( app, (appConfig app model).limits ))
        |> App.layout windowGap (Display.uiSize display)
        |> List.map (\( app, bounds ) -> ( app, { topLeft = bounds.topLeft, bottomRight = bounds.bottomRight } ))


{-| Whether an app has a window on a display: it is open there, and there was room for it.
-}
shownOn : Display -> UiId.App -> Model -> Bool
shownOn display app model =
    List.any (\( windowApp, _ ) -> windowApp == app) (windows model display)


{-| Space between windows, and around them.
-}
windowGap : Int
windowGap =
    8


{-| What the OS needs of an app: its name, window size limits, and a view that takes the
size of its App.
-}
appConfig : UiId.App -> Model -> App
appConfig app model =
    let
        closeButton =
            UiId.CloseApp app
    in
    case app of
        UiId.AboutApp ->
            { name = "About"
            , view =
                \_ ->
                    About.view
                        closeButton
                        { commit = Maybe.map .commit model.system
                        , kernel = Maybe.map .kernel model.system
                        , cpu = Maybe.map .cpu model.system
                        , memTotalMb = Maybe.map .memTotal model.stats
                        , graphics = Maybe.map .name model.renderer
                        }
            , limits = About.limits
            }

        UiId.NewsApp ->
            { name = "News"
            , view = \size -> News.view model.lazyCache (Coord.x size) (Coord.y size) model.news
            , limits = { min = Coord.xy 500 300, preferred = Coord.xy 800 1100, max = Coord.xy 1000 100000 }
            }

        UiId.HackerNewsApp ->
            { name = "HackerNews"
            , view = \size -> HackerNews.view model.lazyCache size model.hackerNews
            , limits =
                { min = Coord.xy 400 300
                , preferred = Coord.xy HackerNews.maxWindowWidth 1100
                , max = Coord.xy HackerNews.maxWindowWidth 100000
                }
            }

        UiId.EmailApp ->
            { name = "Email"
            , view = \size -> Email.view closeButton size model.email
            , limits = { min = Coord.xy 400 300, preferred = Coord.xy 900 700, max = Coord.xy 1200 100000 }
            }

        UiId.WebViewerApp ->
            { name = "WebViewer"
            , view = \size -> WebViewer.view closeButton size model.webViewer
            , limits = { min = Coord.xy 400 300, preferred = Coord.xy 900 900, max = Coord.xy 1400 100000 }
            }

        UiId.AsciiCollabApp ->
            { name = "AsciiCollab"
            , view =
                \size ->
                    AsciiCollab.view
                        closeButton
                        size
                        (model.uiState.focus == Just (UiId.AsciiCollab AsciiCollab.Types.GridArea))
                        model.asciiCollab
            , limits = { min = Coord.xy 400 300, preferred = Coord.xy 1200 800, max = Coord.xy 100000 100000 }
            }

        UiId.CalculatorApp ->
            { name = "Calculator"
            , view =
                \_ ->
                    Calculator.view
                        closeButton
                        (model.uiState.focus == Just (UiId.Calculator Calculator.Types.Panel))
                        model.calculator
            , limits = Calculator.appSize
            }

        UiId.TicTacToeApp ->
            { name = "TicTacToe"
            , view = \_ -> TicTacToe.view closeButton model.ticTacToe
            , limits = TicTacToe.appSize
            }

        UiId.PaintApp ->
            { name = "Paint"
            , view = \size -> Paint.view closeButton size (shownUsages Drawing.Painted model) model.paint
            , limits = Paint.limits
            }

        UiId.VectorEditorApp ->
            { name = "VectorEditor"
            , view = \size -> VectorEditor.view closeButton size (shownUsages Drawing.Vector model) model.vectorEditor
            , limits = VectorEditor.limits
            }

        UiId.EditorApp ->
            { name = "Editor"
            , view =
                \size ->
                    Editor.view closeButton size (Ui.getTextInputMultiline (UiId.Editor Editor.Types.Input) model.uiState)
            , limits = Editor.limits
            }

        UiId.CodeApp ->
            { name = "Code"
            , view =
                \size ->
                    Code.view
                        closeButton
                        model.lazyCache
                        size
                        (Ui.getCodeEditor (UiId.Code Code.Types.Input) model.uiState)
                        (Code.moveTargetText model.uiState)
                        (Code.moduleSearchText model.uiState)
                        (Maybe.map .build model.system |> Maybe.withDefault "")
                        model.upgradingTo
                        (model.uiState.focus == Just (UiId.Code Code.Types.Input))
                        model.typeCheck
                        model.code
            , limits = Code.appSize
            }

        UiId.DebugApp ->
            { name = "Debug"
            , view = DebugInfo.view closeButton model
            , limits = DebugInfo.limits
            }

        UiId.NetworkApp ->
            { name = "Network"
            , view = Network.view closeButton model.network
            , limits = Network.limits
            }

        UiId.WeatherApp ->
            { name = "Weather"
            , view = Weather.view closeButton (Network.isOnline model.network) model.weather
            , limits = Weather.limits
            }

        UiId.InstallApp ->
            { name = "Install"
            , view = Install.view closeButton model.install
            , limits = Install.appSize
            }

        UiId.ModelViewerApp ->
            { name = "ModelViewer"
            , view = ModelViewer.view closeButton (modelTree model) model.modelViewer
            , limits = ModelViewer.appSize
            }

        UiId.MidiViewerApp ->
            { name = "MidiViewer"
            , view = \size -> MidiViewer.view closeButton size model.time model.midiViewer
            , limits = MidiViewer.limits
            }

        UiId.HistoryApp ->
            { name = "History"
            , view = History.view closeButton model.lazyCache (historyContext model) model.history
            , limits = History.appSize
            }

        UiId.ScreenshotViewerApp ->
            { name = "ScreenshotViewer"
            , view =
                \size ->
                    ScreenshotViewer.view
                        closeButton
                        (Display.uiScale (displayOf UiId.ScreenshotViewerApp model))
                        size
                        model.screenshots
                        model.screenshotViewer
            , limits = { min = Coord.xy 500 400, preferred = Coord.xy 1200 900, max = Coord.xy 100000 100000 }
            }


{-| The program. The Model is kept on the data disk and comes back after a restart
(Persist.elm). Its `main` is in build/wire/src/ElmOs.elm, which tools/wire writes along
with the encoders and decoders for the Model and Msg.
-}
persistConfig : Persist.Config Model Msg
persistConfig =
    { init = init
    , update = update
    , fromHost = fromHost
    , httpAnswered = httpAnswered
    , httpInterrupted = \id -> GotInput (Ok (HttpResponse id (Err Effect.Interrupted)))
    , restartJobs = restartJobs
    , runJob = Async.runJob
    , audio = audio
    , webSocketsOpen = \ids -> GotInput (Ok (WebSocketsOpen ids))
    , draw = draw
    , snapshotWritten = SnapshotWritten
    }


{-| The frame the host asks for with a Frame message: what each display shows, with
last frame's `Ui.lazy` elements, which are kept for the next. Persist calls it after
`update`, except while replaying the log.
-}
draw : Msg -> Model -> ( Model, List Effect )
draw msg beforeDraw =
    case msg of
        GotInput (Ok (Frame _ _)) ->
            let
                -- The Code app's type check goes further (TypeCheck.frame), here rather
                -- than in `update` as it is a cache that isn't saved: the jobs it starts
                -- in workers, whose answers come to `update`.
                ( unfaded, typeCheckJobs ) =
                    let
                        ( checked, jobs ) =
                            Code.typeCheckFrame
                                (appIsOpen UiId.CodeApp beforeDraw)
                                (List.head beforeDraw.frameIntervals |> Maybe.withDefault 0 |> clamp 0 1000)
                                beforeDraw.typeCheckSaved
                                beforeDraw.uiState
                                beforeDraw.code
                                beforeDraw.typeCheck
                    in
                    ( case TypeCheck.toSave checked of
                        Just ( saved, cache ) ->
                            { beforeDraw | typeCheck = cache, typeCheckSaved = saved }

                        Nothing ->
                            { beforeDraw | typeCheck = checked }
                    , List.map (\( id, job ) -> Async.run (asyncRequestIdToString (TypeCheckJob id)) job) jobs
                    )

                uis : List ( Display, Ui.Element UiId )
                uis =
                    List.map (\display -> ( display, displayUi unfaded display )) unfaded.displays

                -- The scroll bars fade here rather than in `update`, with the UI built
                -- for drawing anyway: what is under the mouse takes building it.
                model : Model
                model =
                    let
                        mouseOn : Display
                        mouseOn =
                            mouseDisplay unfaded

                        mouse : Coord Units.UiPixels
                        mouse =
                            uiMouseOn mouseOn (mousePosition unfaded)

                        hovered : List ( UiId, { relativePositionToUi : Coord Units.UiPixels, ui : Ui.Element UiId } )
                        hovered =
                            case List.filter (\( display, _ ) -> display.id == mouseOn.id) uis of
                                ( _, ui ) :: _ ->
                                    Ui.hoverIdOnly unfaded.uiState mouse ui

                                [] ->
                                    hover unfaded

                        -- The frame's step, as `update` took it.
                        elapsed : Duration
                        elapsed =
                            List.head unfaded.frameIntervals
                                |> Maybe.withDefault 0
                                |> clamp 0 1000
                                |> Duration.milliseconds
                    in
                    { unfaded | uiState = Ui.fadeScrollbars elapsed mouse hovered unfaded.uiState }

                cursor =
                    cursorShape model uis

                scenes : List { display : Int, triangles : List (Sprite.Triangle Units.DevicePixels) }
                scenes =
                    List.map
                        (\( display, ui ) -> { display = display.id, triangles = view model cursor display ui })
                        uis

                -- The image chunks on screen, found in the image texture (or put there).
                ( imageCache, placed, imageWrites ) =
                    ImageCache.place model.imageCache (List.map .triangles scenes)

                ( facts, factLogs ) =
                    case model.testFacts of
                        Just written ->
                            let
                                now =
                                    testFacts model uis
                            in
                            ( Just now
                            , List.filter (\fact -> not (List.member fact written)) now
                                |> List.map (\( name, value ) -> Effect.Log ("test " ++ name ++ " " ++ value))
                            )

                        Nothing ->
                            ( Nothing, [] )
            in
            ( { model
                | typeCheck = unfaded.typeCheck
                , lazyCache = Ui.lazyCache (List.map Tuple.second uis)
                , imageCache = imageCache
                , testFacts = facts
              }
            , Effect.SetCursor
                { image = Cursor.image (uiScale model) cursor, color = cursorColor model, scale = uiScale model }
                :: imageWrites
                ++ Effect.Render
                    (\() -> List.map2 (\scene triangles -> { scene | triangles = triangles }) scenes placed)
                :: factLogs
                ++ typeCheckJobs
            )

        GotInput _ ->
            ( beforeDraw, [] )

        Tick _ ->
            ( beforeDraw, [] )

        SnapshotWritten _ ->
            ( beforeDraw, [] )


{-| What should be playing (Persist.elm sends it to the audio process).
-}
audio : Model -> Audio
audio model =
    Audio.group
        [ case model.testSoundAt of
            Just at ->
                Audio.audio testSound at

            Nothing ->
                Audio.silence
        , MidiViewer.audio model.time model.midiViewer
        ]
        |> SoundVolume.apply model.volume


{-| A second of A (440 Hz), quietly, faded in and out so it doesn't click.
-}
testSound : Audio.Source
testSound =
    Audio.fromSamples 48000
        (List.map
            (\i ->
                let
                    t =
                        toFloat i / 48000
                in
                0.25 * min 1 (min (t / 0.02) ((1 - t) / 0.02)) * sin (2 * pi * 440 * t)
            )
            (List.range 0 47999)
        )


{-| The id of the request for the kernel's command line (`CommandLine`).
-}
commandLineId : String
commandLineId =
    "cmdline"


{-| What the QEMU tests (scripts/test-\*.py) check, by name, each as JSON. With
ELMOS\_TEST=1 on the kernel's command line, `draw` writes each one to the log when it
changes, as a line `[elm] test <name> <JSON>` (and all of them again whenever this
program starts). The tests wait for those lines instead of reading the screen, so
changing how something looks doesn't break them; they click buttons by their text, at
the place `buttons` gives.

  - pointer: where the mouse is, in device pixels, [x, y].
  - windows: the open apps (`appConfig`) on each display, in layout order:
    [["Debug", "Network", "Weather"]] with one display.
  - buttons: every button and text box that can be seen, with its text (what is typed,
    for a text box), whether it has the keyboard focus, and the middle of the part of it
    that can be seen, in device pixels:
    [{"label": ..., "textBox": false, "focused": false, "x": ..., "y": ...}, ...] (Ui.buttons).
  - editor: the text editor's text. calculator: what its display shows.
  - code: the Code app's module, the modules saved with changes, and how the last
    build went: {"module": ..., "edited": [...], "build": "running Linking"}
    ("failed <step>", "built <name>", "" before any).
  - wifi: {"state": ..., "ssid": ..., "ip": ...}. weather: the place the forecast is for,
    "" until there is one.
  - notice: what the notice in the bottom right corner says, "" when there is none.

-}
testFacts : Model -> List ( Display, Ui.Element UiId ) -> List ( String, String )
testFacts model uis =
    let
        json name value =
            ( name, Json.Encode.encode 0 value )

        button : Display -> Ui.Clickable -> Json.Encode.Value
        button display found =
            let
                middle =
                    Coord.plus display.position
                        (Coord.toDevice
                            (Display.uiScale display)
                            (Coord.xy
                                ((Coord.xRaw found.bounds.topLeft + Coord.xRaw found.bounds.bottomRight) // 2)
                                ((Coord.yRaw found.bounds.topLeft + Coord.yRaw found.bounds.bottomRight) // 2)
                            )
                        )
            in
            Json.Encode.object
                [ ( "label", Json.Encode.string found.label )
                , ( "textBox", Json.Encode.bool found.textBox )
                , ( "focused", Json.Encode.bool found.focused )
                , ( "x", Json.Encode.int (Coord.xRaw middle) )
                , ( "y", Json.Encode.int (Coord.yRaw middle) )
                ]
    in
    [ json "pointer" (Json.Encode.list Json.Encode.int [ Coord.xRaw model.mouse, Coord.yRaw model.mouse ])
    , json "windows"
        (Json.Encode.list
            (\display -> Json.Encode.list (\( app, _ ) -> Json.Encode.string (appConfig app model).name) (windows model display))
            model.displays
        )
    , json "buttons"
        (Json.Encode.list identity
            (List.concatMap (\( display, ui ) -> List.map (button display) (Ui.buttons model.uiState ui)) uis)
        )
    , json "editor" (Json.Encode.string (Ui.getTextInputMultiline (UiId.Editor Editor.Types.Input) model.uiState).input.current.text)
    , json "calculator" (Json.Encode.string (Calculator.display model.calculator))
    , -- Each screenshot's time, read through LargeData: a screenshot whose file is gone
      -- stops the program (scripts/test-persist.py).
      json "screenshots" (Json.Encode.list (\shot -> Json.Encode.int (Time.posixToMillis (LargeData.get shot).frame.time)) model.screenshots)
    , -- The assets' sizes, read from their files: the MIDI app's songs (bytes) and the first
      -- sprite's 2x picture (pixels) (scripts/test-persist.py).
      json "assets"
        (Json.Encode.list Json.Encode.int
            (List.map (\song -> Bytes.width (LargeData.get song.file)) MidiViewer.Songs.builtIn
                ++ List.map
                    (\( name, _ ) -> String.length (SpritePictures.get 2 name).rgba // 8)
                    (List.take 1 SpritePictures.all)
            )
        )
    , json "code" (Code.testFact model.code)
    , json "typecheck"
        (case TypeCheck.progress model.typeCheck of
            Just working ->
                Json.Encode.object [ ( "done", Json.Encode.int working.done ), ( "total", Json.Encode.int working.total ) ]

            Nothing ->
                case Maybe.andThen (\name -> TypeCheck.latest name model.typeCheck) model.code.module_ of
                    Just checked ->
                        Json.Encode.object [ ( "problems", Json.Encode.list (\problem -> Json.Encode.string problem.title) checked.problems ) ]

                    Nothing ->
                        Json.Encode.null
        )
    , json "install" (Install.testFact model.install)
    , json "history" (History.testFact model.history)
    , json "midi" (MidiViewer.testFact model.midiViewer)
    , json "wifi"
        (Json.Encode.object
            [ ( "state"
              , Json.Encode.string
                    (case model.network.wifiStatus.state of
                        Network.Idle ->
                            "idle"

                        Network.Connecting ->
                            "connecting"

                        Network.Dhcp ->
                            "dhcp"

                        Network.Connected ->
                            "connected"

                        Network.Failed ->
                            "failed"
                    )
              )
            , ( "ssid", Json.Encode.string (Network.Types.ssidToString model.network.wifiStatus.ssid) )
            , ( "ip", Json.Encode.string (Maybe.withDefault "" (Maybe.map Network.Ipv4.toString model.network.wifiStatus.ip)) )
            ]
        )
    , json "weather"
        (Json.Encode.string
            (case model.weather of
                Weather.GotWeather place _ ->
                    place.name

                Weather.NoWeather ->
                    ""

                Weather.FindingPlace ->
                    ""

                Weather.LoadingForecast _ ->
                    ""

                Weather.WeatherFailed _ ->
                    ""
            )
        )
    , json "notice" (Json.Encode.string (String.join "; " (DebugInfo.notices model)))
    ]


{-| A message from the host. The host's Tick, once a second, paces BootInfo's battery
checks and USB stick search, and carries the wall clock.
-}
fromHost : Result String HostMessage.ToElm -> Msg
fromHost message =
    case message of
        Ok (HostMessage.Tick time) ->
            Tick time

        Ok other ->
            GotInput (toInput other)

        Err problem ->
            GotInput (Err problem)


httpAnswered : Msg -> Maybe String
httpAnswered msg =
    case msg of
        GotInput (Ok (HttpResponse id _)) ->
            Just id

        -- Only HttpResponse answers a request, so new kinds of input fall in here.
        GotInput (Ok _) ->
            Nothing

        GotInput (Err _) ->
            Nothing

        Tick _ ->
            Nothing

        SnapshotWritten _ ->
            Nothing


{-| What the host says about the WebSockets: they belong to the ascii-collab app
(AsciiCollab.elm), the only thing that opens one.
-}
webSocketInput : Input -> Model -> ( Model, List Effect )
webSocketInput input model =
    let
        withAsciiCollab ( asciiCollab, effects ) =
            ( { model | asciiCollab = asciiCollab }, effects )
    in
    case input of
        WebSocketsOpen ids ->
            AsciiCollab.webSocketsOpen ids model.asciiCollab |> withAsciiCollab

        WebSocketOpened id headers ->
            if id == AsciiCollab.socketId then
                AsciiCollab.webSocketOpened (appUiSize UiId.AsciiCollabApp model) headers model.asciiCollab
                    |> withAsciiCollab

            else
                ( model, [] )

        WebSocketMessage id data ->
            if id == AsciiCollab.socketId then
                AsciiCollab.webSocketMessage (appUiSize UiId.AsciiCollabApp model) data model.asciiCollab |> withAsciiCollab

            else
                ( model, [] )

        WebSocketClosed id reason ->
            if id == AsciiCollab.socketId then
                AsciiCollab.webSocketClosed reason model.asciiCollab |> withAsciiCollab

            else
                ( model, [] )

        _ ->
            ( model, [] )



-- NETWORK AND WEATHER


{-| The date and time, once the host has said (each second), at the right end of the
toolbar: just the time when the date doesn't fit in `room`. In UTC until the weather says
where this computer is.
-}
clock : Quantity Int Units.UiPixels -> Model -> Ui.Element UiId
clock room model =
    case model.time of
        Just time ->
            let
                box string =
                    Ui.el { pad = Ui.padXY 6 3, style = Ui.defaultElBorderAndFill } (Ui.text string)

                full =
                    box (Clock.toString model.utcOffsetMinutes time)
            in
            if Coord.x (Ui.size full) |> Quantity.lessThanOrEqualTo room then
                full

            else
                box (Clock.timeOnly model.utcOffsetMinutes time)

        Nothing ->
            Ui.empty



-- TOOLBAR AND ABOUT PAGE


appOpenList : Display -> Model -> Quantity Int Units.UiPixels -> Ui.Element UiId
appOpenList display model width =
    let
        shown : List ( UiId.App, Bounds Units.UiPixels )
        shown =
            windows model display

        openHere : UiId.App -> Bool
        openHere app =
            List.any (\( windowApp, _ ) -> windowApp == app) shown

        small =
            Ui.padXY 12 6

        row items =
            Ui.centerX width (Ui.row 4 (List.reverse items))
    in
    List.filterMap
        (\app ->
            if app /= UiId.InstallApp || Install.fromUsbStick model.install then
                appConfig app model
                    |> .name
                    |> Ui.bigText
                    |> Ui.selectableButton { id = UiId.AppListStart app, pad = small } (openHere app)
                    |> Just

            else
                Nothing
        )
        allApps
        |> List.foldl
            (\item state ->
                let
                    itemWidth =
                        Coord.xRaw (Ui.size item)
                in
                if state.width + itemWidth < Units.inUi width then
                    { rows = state.rows
                    , currentRow = item :: state.currentRow
                    , width = state.width + itemWidth
                    }

                else
                    { rows = row state.currentRow :: state.rows, currentRow = [ item ], width = itemWidth }
            )
            { rows = [], currentRow = [], width = 0 }
        |> (\state -> row state.currentRow :: state.rows |> List.reverse |> Ui.column 4)


{-| The toolbar on a display. An app's button looks pressed where the app is open; on
another display it moves the app there.
-}
toolbar : Model -> Display -> Ui.Element UiId
toolbar model display =
    let
        small =
            Ui.padXY 6 3

        buttons =
            case model.confirmPower of
                Just action ->
                    [ Ui.el
                        { pad = small, style = Ui.defaultElBorderAndFill }
                        (Ui.text
                            (case action of
                                PowerOff ->
                                    "Power off?"

                                Restart ->
                                    "Restart?"
                            )
                        )
                    , -- Cancel first, where the button that asked was, so a double click is harmless.
                      Ui.button { id = UiId.CancelPowerButton, pad = small } (Ui.text "Cancel")
                    , Ui.customButton
                        { id = UiId.ConfirmPowerButton
                        , pad = small
                        , inFront = []
                        , style =
                            Ui.BorderAndFill
                                { borderWidth = 2, borderColor = Color.outlineColor, fillColor = Color.dangerColor }
                        , borderAndFillFocus = Ui.defaultButtonBorderAndFillFocus
                        }
                        (Ui.text "Yes")
                    ]

                Nothing ->
                    [ Ui.button { id = UiId.RestartButton, pad = small } (Ui.text "Restart")
                    , Ui.button { id = UiId.PowerOffButton, pad = small } (Ui.text "Power off")
                    ]
    in
    Ui.el2
        { pad = Ui.padXY 8 8, style = Ui.NoBorderOrFill }
        (Ui.rowFromLeft
            8
            [ Ui.fixed2 (Ui.row 4 buttons)
            , \target ->
                let
                    room : Int
                    room =
                        Maybe.withDefault 0 target.width
                in
                Ui.right
                    { width = Units.ui room }
                    (Ui.row
                        8
                        [ case model.bootInfo.battery of
                            Just battery ->
                                case battery.percent of
                                    Just percent ->
                                        Ui.el
                                            { pad = Ui.padXY 6 3
                                            , style =
                                                Ui.BorderAndFill
                                                    { borderWidth = 2
                                                    , borderColor = Color.outlineColor
                                                    , fillColor = Color.fillColor
                                                    }
                                            }
                                            (String.fromInt (round percent)
                                                ++ "%"
                                                ++ (case battery.status of
                                                        BootInfo.Charging _ ->
                                                            "+"

                                                        BootInfo.Discharging _ ->
                                                            "-"

                                                        BootInfo.FullyCharged ->
                                                            ""

                                                        BootInfo.BatteryStatusUnknown ->
                                                            "?"
                                                   )
                                                |> Ui.text
                                            )

                                    Nothing ->
                                        Ui.empty

                            Nothing ->
                                Ui.empty
                        , clock (Units.ui room) model
                        ]
                    )
            ]
        )
        { width = Just (Coord.xRaw (Display.uiSize display)), height = Nothing }


{-| A brightness key or the debug app's - and + buttons: one step brighter (1) or darker (-1).
-}
changeBrightness : Int -> Model -> ( Model, List Effect )
changeBrightness direction model =
    Brightness.step model.time direction model.brightness
        |> Tuple.mapFirst (\brightness -> { model | brightness = brightness })



-- CODE


{-| The Code app's text box, as big as its App.
-}
codeStyle : Model -> CodeEditor.Style
codeStyle model =
    Code.style (appUiSize UiId.CodeApp model) model.code


{-| A key typed in the Code app's find or replace box: the bar's own keys (Escape, Enter),
and for the rest the box's, going on to the next match when the find box's text changes.
-}
codeFindKey : Keyboard.Key -> Model -> Model
codeFindKey key model =
    case model.uiState.focus of
        Just focus ->
            let
                inFindBox : Bool
                inFindBox =
                    focus == UiId.Code Code.Types.FindInput
            in
            case Code.findKeyDown (codeStyle model) inFindBox model.shift key model.code model.uiState of
                Just ( code, uiState ) ->
                    { model | code = code, uiState = uiState }

                Nothing ->
                    let
                        typed : Model
                        typed =
                            singleLineKey focus False key model
                    in
                    if inFindBox && Code.findText typed.uiState /= Code.findText model.uiState then
                        { typed | uiState = Code.findChanged (codeStyle typed) typed.uiState }

                    else
                        typed

        Nothing ->
            model


{-| Alt+Shift+Left or Right in the Code app's text box: moves the cursor back or forward
through the places it jumped from, which can be in another module.
-}
codeCursorHistory :
    (CodeEditor.Style -> Ui.Model UiId -> Code.Model -> ( Code.Model, Ui.Model UiId ))
    -> Model
    -> ( Model, List Effect )
codeCursorHistory move model =
    let
        ( code, uiState ) =
            move (codeStyle model) model.uiState model.code
    in
    ( { model | code = code, uiState = uiState }, [] )


{-| The Model as a tree, for the Model viewer (Generated/ModelTree.elm, which tools/wire
writes from the Model's types).
-}
modelTree : Model -> ModelTree.Node Model
modelTree model =
    Generated.ModelTree.model (ModelTree.Put identity) model


modelViewerClick : ModelViewer.Types.UiId -> Model -> Model
modelViewerClick id model =
    let
        viewer =
            model.modelViewer
    in
    case id of
        ModelViewer.Types.Row path ->
            case ModelViewer.clickRow path (modelTree model) viewer of
                ( viewer2, Just text ) ->
                    { model
                        | modelViewer = viewer2
                        , uiState =
                            model.uiState
                                |> Ui.insertElement
                                    (UiId.ModelViewer ModelViewer.Types.EditInput)
                                    (Ui.TextInputState (TextInput.withText text))
                                |> Ui.setFocus (Just (UiId.ModelViewer ModelViewer.Types.EditInput))
                    }

                ( viewer2, Nothing ) ->
                    { model | modelViewer = viewer2 }

        ModelViewer.Types.Choice path choice ->
            ModelViewer.choose path choice (modelTree model) |> Maybe.withDefault model

        ModelViewer.Types.SaveButton ->
            modelViewerSave model

        ModelViewer.Types.CancelButton ->
            modelViewerCancel model

        ModelViewer.Types.EditInput ->
            model

        ModelViewer.Types.ListViewport ->
            model


{-| A key typed in the Model viewer's edit box: Enter saves, Escape cancels.
-}
modelViewerKey : Keyboard.Key -> Model -> Model
modelViewerKey key model =
    case ( model.ctrl, key ) of
        ( False, Keyboard.Enter ) ->
            modelViewerSave model

        ( False, Keyboard.Escape ) ->
            modelViewerCancel model

        _ ->
            singleLineKey (UiId.ModelViewer ModelViewer.Types.EditInput) False key model


{-| The Model with the value being edited changed to what the edit box says. The new
Model is made from this one, so the viewer's own state and the focus are set on it after.
-}
modelViewerSave : Model -> Model
modelViewerSave model =
    let
        text =
            Ui.getTextInput (UiId.ModelViewer ModelViewer.Types.EditInput) model.uiState |> .current |> .text
    in
    case ModelViewer.save text (modelTree model) model.modelViewer of
        Ok changed ->
            modelViewerCancel changed

        Err viewer ->
            { model | modelViewer = viewer }


modelViewerCancel : Model -> Model
modelViewerCancel model =
    let
        viewer =
            model.modelViewer
    in
    { model
        | modelViewer = { viewer | editing = Nothing }
        , uiState = Ui.setFocus Nothing model.uiState
    }
