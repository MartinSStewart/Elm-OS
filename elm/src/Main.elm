module Main exposing (Model, Msg, PowerAction, ScreenCapture, persistConfig)

{-| Elm OS: a mouse cursor, an app list with a clock, and apps that open from the app list,
drawn by the UI framework (Ui.elm, from town-collab). Each open app gets a window, laid
out automatically by the sizes it can be (Layout.elm, `windows`). Among them: the System info app,
the network app (wired Ethernet: plug in a cable; wifi: pick a network, type its
password, join it; networks joined before are joined again by themselves), the weather
once either is connected, and a calculator (Calculator.elm).

The host (host/init, in Rust) sends input events and everything else on Effect.fromHost,
including a Frame whenever the screen is ready for a frame (HostMessage.elm). `update` answers with a
list of effects (Effect.elm), such as the triangles to draw, which go back on one port.

-}

import About
import About.Types
import ActiveTime exposing (ActiveTime)
import App exposing (App)
import AppList
import Array exposing (Array)
import AsciiCollab
import AsciiCollab.Types
import Assets.Drawings
import Async
import AtChat
import AtChat.Types
import Atlas
import Audio exposing (Audio)
import AuditLog exposing (AuditLog)
import Blogs
import Blogs.Types
import Bluesky
import Bluesky.Types
import BootInfo
import Bounds exposing (Bounds)
import Brightness
import Bytes exposing (Bytes)
import Bytes.Encode
import Calculator
import Calculator.Types
import Calendar
import Calendar.LinkId
import Calendar.Types
import Chess
import Chess.Board
import Chess.Computer
import Chess.Types
import Clock
import Code
import Code.GitHub
import Code.Module
import Code.Types
import CodeEditor
import Color exposing (Color)
import Coord exposing (Coord)
import Cursor exposing (Cursor)
import Dict
import Display exposing (Display)
import Doom
import Doom.Types
import Doom.Wads
import Drawing
import Duration exposing (Duration)
import Editor
import Editor.Types
import Effect exposing (Effect)
import Email
import Email.Types
import FilePicker
import FilePicker.Types
import FloatCheck
import GameBoy
import GameBoy.Types
import Generated.ModelTree
import Git
import Git.CommitHash
import Git.Types
import GoGame
import GoGame.Bot
import GoGame.Types
import HackerNews
import HackerNews.Types
import HostMessage
import ImageCache exposing (ImageCache)
import Inspect
import Install
import Install.Types
import Json.Decode
import Json.Encode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import MediaViewer
import MediaViewer.Types
import MediaViewer.Videos
import MidiViewer
import MidiViewer.Types
import ModelTree
import ModelViewer
import ModelViewer.Types
import MsgHistory exposing (MsgHistory)
import Music
import Music.Types
import Network exposing (Network)
import Network.Ipv4
import Network.Types
import News
import News.Types
import NonemptyArray
import Notifications
import Paint
import Paint.Types
import Persist
import PictureZoom
import Quantity exposing (Quantity)
import Reddit
import Reddit.Types
import Replay
import Replay.Types
import SavedPictures
import Scroll
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import SoundVolume
import Spreadsheet
import Spreadsheet.Types
import Sprite
import SpritePictures
import StartupSound
import Syncthing
import Syncthing.Protocol
import Syncthing.Types
import SystemInfo
import SystemInfo.Types
import TextCursor
import TextInput
import TextInputMultiline
import TicTacToe
import TicTacToe.Types
import Time
import TypeCheck
import TypeCheck.Run
import TypeCheck.Saved
import Ui
import UiId exposing (UiId)
import Units
import VectorEditor
import VectorEditor.Types
import VideoFile exposing (VideoFile)
import VideoStream
import Weather
import Weather.Types
import WebViewer
import WebViewer.Picture
import WebViewer.Types
import Wikipedia
import Wikipedia.Types
import Wire
import Workers
import WorldMap
import WorldMap.Api
import WorldMap.Types
import YouTube
import YouTube.Types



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
      -- How far the mouse moved while its cursor is captured (Effect.CapturePointer).
    | MouseMotion Int Int
    | Button Int Bool
    | Wheel Int -- clicks, positive is up
    | Scroll Float Float Float -- touchpad scrolling: UI pixels across and down (positive is right and down), and the pinch ratio
    | ScrollMomentum Float -- the fingers lifted: keep going at this many UI pixels a second, 0 stops
    | Key Int Bool Bool -- code, down, autorepeat
    | Renderer SystemInfo.Types.RendererInfo
    | Stats SystemInfo.Types.SystemStats (List SystemInfo.Types.FrameTiming)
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
    | UpdateRefused { build : String, why : String }
      -- WebSockets (Effect.WebSocketOpen): the ids of the ones open now, after a
      -- restart (Persist.elm); one has opened, with the server's headers; a message
      -- on one; one has closed, and why.
    | WebSocketsOpen (List Effect.SocketId)
    | WebSocketOpened Effect.SocketId (List ( String, String ))
    | WebSocketMessage Effect.SocketId Bytes
    | WebSocketClosed Effect.SocketId String
      -- TLS connections (Effect.TlsOpen), the email and Chess apps'.
    | TlsOpened Effect.TlsId
    | TlsData Effect.TlsId Bytes
    | TlsClosed Effect.TlsId String
      -- Syncthing's: the certificate it asked for, a connection open to the device with this
      -- certificate, what that sent, a file put together, and a packet from the local network.
    | CertificateMade { certificate : Bytes, key : Bytes }
    | TlsPeerOpened Effect.TlsId Bytes
    | PeerMessage Effect.TlsId Syncthing.Protocol.Received
    | PartsJoined String (Result String (LargeData Bytes))
    | UdpPacket { portNumber : Int, from : String, data : Bytes }
      -- at-chat's, in a call: the next 20 ms from the microphone, and why there is no more.
    | MicrophoneSound { sampleRate : Int, samples : Bytes }
    | MicrophoneFailed String
    | MicrophoneUsed String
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
    | Sleeps SystemInfo.Types.Sleeps
      -- The MIDI inputs (USB piano keyboards) now, and bytes one sent: its id, when.
    | MidiDevices (List MidiViewer.Types.Device)
    | MidiInput Int Time.Posix Bytes
      -- A file the host read: no app asks for one now.
    | UnaskedFile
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

        HostMessage.MouseMotion dx dy ->
            Ok (MouseMotion dx dy)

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
                    , elmMemory = stats.elmMemory
                    , dataDisk = stats.dataDisk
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

        HostMessage.UpdateRefused refused ->
            Ok (UpdateRefused refused)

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

        HostMessage.Certificate made ->
            Ok (CertificateMade made)

        HostMessage.TlsPeerOpened id certificate ->
            Ok (TlsPeerOpened id certificate)

        HostMessage.PeerMessage id received ->
            Ok (PeerMessage id received)

        HostMessage.PartsJoined id result ->
            Ok (PartsJoined id result)

        HostMessage.UdpPacket portNumber from data ->
            Ok (UdpPacket { portNumber = portNumber, from = from, data = data })

        HostMessage.MicrophoneSound sound ->
            Ok (MicrophoneSound sound)

        HostMessage.MicrophoneFailed reason ->
            Ok (MicrophoneFailed reason)

        HostMessage.MicrophoneUsed name ->
            Ok (MicrophoneUsed name)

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

        HostMessage.MicrophoneHeard _ ->
            Err "sound with echo is for the audio process (Persist.elm)"

        HostMessage.AudioRestarted ->
            Err "Persist.elm handles AudioRestarted"

        HostMessage.MidiDevices devices ->
            Ok (MidiDevices devices)

        HostMessage.Midi device time data ->
            Ok (MidiInput device time data)

        HostMessage.File _ _ ->
            Ok UnaskedFile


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
    , -- Where the window of each app was on its display when an app last opened or closed.
      -- Apps not in it get a place (Layout.elm).
      windowSlots : SeqDict UiId.App Layout.Slot
    , mouse : Coord Units.DevicePixels
    , colorIndex : Int
    , pressed : Bool
    , renderer : Maybe SystemInfo.Types.RendererInfo
    , stats : Maybe SystemInfo.Types.SystemStats
    , lastFrame : Maybe Float
    , frameIntervals : List Float -- milliseconds, newest first
    , frames : Int
    , -- The host's timings of the last few frames (`frameTimingWindow`), newest first.
      frameTimings : List SystemInfo.Types.FrameTiming
    , -- Last frame's `Ui.lazy` elements: never saved (tools/wire saves it as empty).
      lazyCache : Ui.LazyCache UiId
    , -- Where the image chunks on screen are in the texture atlas: never saved (tools/wire
      -- saves it as empty).
      imageCache : ImageCache
    , -- The videos on screen, and what the host has of them: never saved (tools/wire saves it as empty).
      videoStreams : VideoStream.VideoStreams
    , -- The Code app's type check: never saved (tools/wire saves it as empty)...
      typeCheck : TypeCheck.TypeCheckCache
    , -- ...but what it found is (TypeCheck.toSave), for after a restart or a switch.
      typeCheckSaved : Maybe TypeCheck.Saved.Saved
    , shift : Bool
    , ctrl : Bool
    , alt : Bool
    , capsLock : Bool
    , lastPressedKeys : List Int
    , clipboard : String

    -- Where Ctrl+click put a cursor in text that isn't a text box, to select and copy it.
    , textCursor : Maybe { display : Int, cursor : TextCursor.Cursor UiId }
    , selectingText : Bool -- the mouse went down in the focused element (a text box, scroll bar or slider) and is still down
    , network : Network
    , weather : Weather.WeatherState
    , lastSnapshot : Maybe { bytes : Int, time : Maybe Time.Posix } -- the newest snapshot: its size, and when it was written
    , time : Maybe Time.Posix -- the wall clock, from each Frame and the host's Tick each second
    , utcOffsetMinutes : Maybe Int -- where this computer is, from the forecast; kept when the weather goes
    , timeZone : Maybe String -- its name, such as "Europe/Stockholm", from the forecast too
    , geoUrl : String
    , weatherUrl : String
    , system : Maybe About.Types.SystemInfo

    -- How the computer slept since boot (the System info app).
    , sleeps : SystemInfo.Types.Sleeps
    , -- How long the user has been active in each app (the System info app's Time in apps tab).
      activeTime : ActiveTime UiId.App
    , systemInfo : SystemInfo.Model
    , bootInfo : BootInfo.Model
    , brightness : Brightness.Model
    , volume : SoundVolume.Model
    , -- The volume of each app's own sound (App.AppAudio), under `volume`. An app that isn't here
      -- is as loud as it gets.
      appVolumes : SeqDict UiId.App SoundVolume.Model
    , news : News.Types.NewsState
    , hackerNews : HackerNews.Model
    , email : Email.Model
    , webViewer : WebViewer.Model
    , asciiCollab : AsciiCollab.Model
    , calculator : Calculator.Model
    , ticTacToe : TicTacToe.Model
    , paint : Paint.Model
    , vectorEditor : VectorEditor.Model
    , editor : Editor.Model
    , confirmPower : Maybe PowerAction
    , code : Code.Model
    , upgradingTo : Maybe String -- the build the host is switching to, from "switching"
    , reflashNeeded : Maybe String -- the deployed build this computer can't switch to

    -- The notices in the corner of the screen.
    , notifications : Notifications.Model
    , uiState : Ui.Model UiId
    , showUiBorders : Bool

    -- The element clicked in the outline mode, and the ones it is in (innermost first),
    -- listed in the corner of the display it is on.
    , uiSourceMap : Maybe { display : Int, sources : List Ui.Source }
    , mediaViewer : MediaViewer.Model
    , install : Install.Model
    , git : Git.Types.Model
    , modelViewer : ModelViewer.Model
    , midiViewer : MidiViewer.Model
    , screenCapture : Maybe ScreenCapture

    -- What the Media viewer shows, newest first: screenshots and screen recordings (a
    -- screenshot is a recording of one frame), and pictures saved from other apps.
    , media : List MediaViewer.Item

    -- What the pictures' Save buttons are doing, in every app.
    , savedPictures : SavedPictures.Model
    , -- The picture that fills an app's window, if any.
      pictureZoom : PictureZoom.Model
    , -- The file picker, over the window of an app that asked for a file (FilePicker.elm).
      filePicker : FilePicker.Model

    -- With ELMOS_TEST=1 on the kernel's command line, the facts the QEMU tests check, as
    -- last written to the log (see `testFacts`); Nothing otherwise.
    , testFacts : Maybe (List ( String, String ))

    -- When the test sound (the System info app's button, and the QEMU tests) started playing.
    , testSoundAt : Maybe Time.Posix
    , -- A laptop's sound goes through the kernel's older driver, without its microphones (Effect.SoundDriver).
      olderSoundDriver : Bool
    , startupSound : StartupSound.Model

    -- A laptop's lid is closed. A calendar reminder then plays a sound, as nobody sees it.
    , lidClosed : Bool

    -- When the last such sound started.
    , notificationSoundAt : Maybe Time.Posix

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

    -- The key that opens the app list, besides the left Windows key.
    , appListShortcut : AppList.Shortcut
    , chess : Chess.Model
    , bluesky : Bluesky.Model
    , blogs : Blogs.Model
    , reddit : Reddit.Model
    , gameBoy : GameBoy.Model
    , worldMap : WorldMap.Model
    , wikipedia : Wikipedia.Model
    , music : Music.Model
    , spreadsheet : Spreadsheet.Model
    , syncthing : Syncthing.Model
    , atChat : AtChat.Model
    , replay : Replay.Model
    , -- The last msgs, for the Code app's Msgs tab: never saved (tools/wire saves it as empty).
      msgHistory : MsgHistory
    , -- What was done for months, in words, for the same tab.
      auditLog : AuditLog
    , calendar : Calendar.Model
    , youTube : YouTube.Model
    , goGame : GoGame.Model
    , doom : Doom.Model
    , -- What the last Effect.CapturePointer said.
      pointerCaptured : Bool
    }


{-| What Print Screen is doing.
-}
type ScreenCapture
    = -- It is held down: the screenshot taken when it went down, which letting go within a
      -- second keeps. Holding it for a second starts a recording instead.
      PrintScreenHeld { display : Display, screenshot : Ui.Screenshot, since : Time.Posix }
      -- Recording the display, a frame each frame, until Print Screen is pressed again.
    | Recording { display : Display, recording : Ui.ScreenRecording }


type PowerAction
    = PowerOff
    | Restart


{-| Every app, in the order the ones open at start are laid out.
-}
allApps : List UiId.App
allApps =
    [ UiId.SystemInfoApp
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
    , UiId.MediaViewerApp
    , UiId.InstallApp
    , UiId.GitApp
    , UiId.ModelViewerApp
    , UiId.MidiViewerApp
    , UiId.ChessApp
    , UiId.BlueskyApp
    , UiId.BlogsApp
    , UiId.RedditApp
    , UiId.GameBoyApp
    , UiId.WorldMapApp
    , UiId.WikipediaApp
    , UiId.MusicApp
    , UiId.SpreadsheetApp
    , UiId.SyncthingApp
    , UiId.AtChatApp
    , UiId.CalendarApp
    , UiId.YouTubeApp
    , UiId.GoGameApp
    , UiId.DoomApp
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
    , windowSlots = SeqDict.empty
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
    , videoStreams = VideoStream.noStreams
    , typeCheck = TypeCheck.emptyCache
    , typeCheckSaved = Nothing
    , shift = False
    , ctrl = False
    , alt = False
    , capsLock = False
    , lastPressedKeys = []
    , clipboard = ""
    , textCursor = Nothing
    , selectingText = False
    , network = Network.init
    , weather = Weather.NoWeather
    , lastSnapshot = Nothing
    , time = Nothing
    , utcOffsetMinutes = Nothing
    , timeZone = Nothing
    , geoUrl = Weather.defaultGeoUrl
    , weatherUrl = Weather.defaultWeatherUrl
    , system = Nothing
    , sleeps = SystemInfo.Types.noSleeps
    , activeTime = ActiveTime.empty
    , systemInfo = SystemInfo.init
    , bootInfo = BootInfo.init
    , brightness = Brightness.init
    , volume = SoundVolume.init
    , appVolumes = SeqDict.empty
    , news = News.Types.NewsNotRequested
    , hackerNews = HackerNews.init
    , email = Email.init
    , webViewer = WebViewer.init
    , asciiCollab = AsciiCollab.init
    , calculator = Calculator.init
    , ticTacToe = TicTacToe.init
    , paint = Paint.init
    , vectorEditor = VectorEditor.init
    , editor = Editor.init
    , confirmPower = Nothing
    , code = Code.init
    , upgradingTo = Nothing
    , reflashNeeded = Nothing
    , notifications = Notifications.init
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
    , mediaViewer = MediaViewer.init
    , install = Install.init
    , git = Git.Types.init
    , modelViewer = ModelViewer.init
    , midiViewer = MidiViewer.init
    , screenCapture = Nothing
    , media = []
    , savedPictures = SavedPictures.init
    , pictureZoom = PictureZoom.init
    , filePicker = FilePicker.init
    , testFacts = Nothing
    , testSoundAt = Nothing
    , olderSoundDriver = False
    , startupSound = StartupSound.init
    , lidClosed = False
    , notificationSoundAt = Nothing
    , asyncJobs = SeqDict.empty
    , outOfMemory = []
    , memoryLow = False
    , storage = { low = False, freeMiB = 0, notSaving = Nothing }
    , showAppList = True
    , appListShortcut = AppList.shortcutInit
    , chess = Chess.init
    , bluesky = Bluesky.init
    , blogs = Blogs.init
    , reddit = Reddit.init
    , gameBoy = GameBoy.init
    , worldMap = WorldMap.init
    , wikipedia = Wikipedia.init
    , music = Music.init
    , spreadsheet = Spreadsheet.init
    , syncthing = Syncthing.init
    , atChat = AtChat.init
    , replay = Replay.init
    , msgHistory = MsgHistory.empty
    , auditLog = AuditLog.empty
    , calendar = Calendar.init
    , youTube = YouTube.init
    , goGame = GoGame.init
    , doom = Doom.init
    , pointerCaptured = False
    }


{-| How many frame intervals the average and maximum are over.
-}
frameWindow : Int
frameWindow =
    60


{-| How many frames' timings the System info app keeps: two seconds at 60 frames a second.
-}
frameTimingWindow : Int
frameTimingWindow =
    120


update : Msg -> Model -> ( Model, List Effect )
update msg model =
    let
        ( updated, effects ) =
            updateModel msg model
    in
    ( { updated | msgHistory = remember msg model updated, auditLog = audit msg model updated effects }, effects )


{-| The msgs so far, for the Code app's Msgs tab (Replay.elm), with `msg`, which made `after` of `before`. What the Models
keep only for drawing is left out, as are the game Doom plays and the msgs before them: each would keep all those
before it in memory. A frame that is slow to replay changes too much to keep one of each.
-}
remember : Msg -> Model -> Model -> MsgHistory
remember msg before after =
    if MsgHistory.isRecording before.msgHistory && not (isSlowToReplay msg before) then
        let
            kept : Model -> Model
            kept model =
                { model
                    | msgHistory = MsgHistory.empty
                    , lazyCache = Ui.noLazyCache
                    , replay = Replay.init
                    , doom = Doom.withoutMachine model.doom
                }

            keptBefore : Model
            keptBefore =
                kept before

            keptAfter : Model
            keptAfter =
                kept after
        in
        MsgHistory.record
            { time = before.time
            , isRoutine = isRoutine msg
            , msg = Inspect.Lazy (\() -> inspectMsg msg |> withoutWrapper)
            , note =
                case msg of
                    GotInput (Ok (Key code _ _)) ->
                        case Keyboard.fromCode { shift = before.shift, capsLock = before.capsLock } code of
                            Keyboard.Character character ->
                                character

                            key ->
                                Inspect.preview (inspectKey key)

                    _ ->
                        ""
            , changes = \() -> modelChanges keptBefore keptAfter
            , updateMsg = Inspect.Lazy (\() -> inspectMsg msg)
            , before = Inspect.Lazy (\() -> inspectModel keptBefore)
            , after = Inspect.Lazy (\() -> inspectModel keptAfter)
            , callsBefore = callsFor keptBefore
            , callsAfter = callsFor keptAfter
            }
            after.msgHistory

    else
        after.msgHistory


{-| The log of what was done, with `msg`, which made `after` of `before`, and the effects it gave.
-}
audit : Msg -> Model -> Model -> List Effect -> AuditLog
audit msg before after effects =
    let
        told : List AuditLog.Line
        told =
            case auditMsg msg before of
                Just line ->
                    [ line ]

                Nothing ->
                    []
    in
    AuditLog.record { time = after.time, isNow = tellsTime msg }
        (told ++ List.filterMap AuditLog.asked effects)
        (if startsProgram msg then
            AuditLog.starts after.auditLog

         else
            after.auditLog
        )


tellsTime : Msg -> Bool
tellsTime msg =
    case msg of
        GotInput (Ok (Frame _ _)) ->
            True

        GotInput _ ->
            False

        Tick _ ->
            True

        SnapshotWritten _ ->
            False


{-| The host's first msg to a program.
-}
startsProgram : Msg -> Bool
startsProgram msg =
    case msg of
        GotInput (Ok (Displays _)) ->
            True

        GotInput _ ->
            False

        Tick _ ->
            False

        SnapshotWritten _ ->
            False


{-| What the audit log says of a msg. Nothing for those that come all the time while nothing happens; AuditLog.elm
says what else is left out.
-}
auditMsg : Msg -> Model -> Maybe AuditLog.Line
auditMsg msg model =
    case msg of
        Tick _ ->
            Nothing

        SnapshotWritten _ ->
            Nothing

        GotInput (Err error) ->
            Just (AuditLog.line AuditLog.Host ("A message that couldn't be read: " ++ error))

        GotInput (Ok input) ->
            auditInput input model


auditInput : Input -> Model -> Maybe AuditLog.Line
auditInput input model =
    let
        user : String -> Maybe AuditLog.Line
        user text =
            Just (AuditLog.line AuditLog.User text)

        host : String -> Maybe AuditLog.Line
        host text =
            Just (AuditLog.line AuditLog.Host text)

        received : String -> Int -> Maybe AuditLog.Line
        received text bytes =
            Just { source = AuditLog.Host, text = text, bytes = bytes }

        -- What the input says, for one that has nothing big or secret in it.
        itself : Maybe AuditLog.Line
        itself =
            host (Inspect.preview (withoutWrapper (inspectMsg (GotInput (Ok input)))))

        socket : Effect.SocketId -> String
        socket (Effect.SocketId id) =
            id

        tls : Effect.TlsId -> String
        tls (Effect.TlsId id) =
            id
    in
    case input of
        Displays _ ->
            host "Elm OS started"

        DisplaysChanged displays ->
            host ("The displays now: " ++ String.join ", " (List.map .name displays))

        Frame _ _ ->
            Nothing

        HttpResponse id (Ok response) ->
            received ("Answer " ++ String.fromInt response.status ++ " to " ++ id) (LargeData.width response.body)

        HttpResponse id (Err error) ->
            host ("No answer to " ++ id ++ ": " ++ Effect.httpErrorToString error)

        Mouse _ _ ->
            Nothing

        MouseMotion _ _ ->
            Nothing

        Button button True ->
            user
                ((case button of
                    0 ->
                        "Click"

                    1 ->
                        "Right click"

                    2 ->
                        "Middle click"

                    _ ->
                        "Click of button " ++ String.fromInt button
                 )
                    ++ (case hover model of
                            ( id, _ ) :: _ ->
                                " on " ++ Inspect.preview (inspectUiId id)

                            [] ->
                                " on nothing"
                       )
                )

        Button _ False ->
            Nothing

        Wheel _ ->
            Nothing

        Scroll _ _ _ ->
            Nothing

        ScrollMomentum _ ->
            Nothing

        Key code True False ->
            auditKey code model |> Maybe.andThen user

        Key _ True True ->
            Nothing

        Key _ False _ ->
            Nothing

        Renderer _ ->
            itself

        Stats _ _ ->
            Nothing

        WifiDevice _ ->
            itself

        WifiScan networks ->
            -- How strong each is changes all the time.
            host ("Found " ++ String.fromInt (List.length networks) ++ " wifi networks")

        WifiStatus _ ->
            itself

        WiredLinks _ ->
            itself

        NetConfig _ ->
            itself

        System _ ->
            itself

        BootInfo _ ->
            Nothing

        Brightness _ ->
            Nothing

        Switching build ->
            host ("Switching to the build " ++ build)

        ReflashNeeded _ ->
            itself

        UpdateRefused _ ->
            itself

        WebSocketsOpen ids ->
            if List.isEmpty ids then
                Nothing

            else
                host ("The WebSockets that are open: " ++ String.join ", " (List.map socket ids))

        WebSocketOpened id _ ->
            host ("The WebSocket " ++ socket id ++ " opened")

        WebSocketMessage id data ->
            received ("Message on the WebSocket " ++ socket id) (Bytes.width data)

        WebSocketClosed id why ->
            host ("The WebSocket " ++ socket id ++ " closed: " ++ why)

        TlsOpened id ->
            host ("The connection " ++ tls id ++ " opened")

        TlsData id data ->
            received ("Data on the connection " ++ tls id) (Bytes.width data)

        TlsClosed id why ->
            host ("The connection " ++ tls id ++ " closed: " ++ why)

        CertificateMade _ ->
            host "A certificate was made"

        TlsPeerOpened id _ ->
            host ("The connection " ++ tls id ++ " to a device opened")

        PeerMessage id _ ->
            host ("Message from the device on the connection " ++ tls id)

        PartsJoined id (Ok file) ->
            received ("The file " ++ id ++ " was put together") (LargeData.width file)

        PartsJoined id (Err why) ->
            host ("The file " ++ id ++ " couldn't be put together: " ++ why)

        UdpPacket { portNumber, from, data } ->
            received ("UDP packet from " ++ from ++ " to port " ++ String.fromInt portNumber) (Bytes.width data)

        MicrophoneSound { samples } ->
            received "Sound from the microphone" (Bytes.width samples)

        MicrophoneFailed _ ->
            itself

        MicrophoneUsed _ ->
            itself

        BuildUpdate _ ->
            itself

        BuildMigrationNeeded _ ->
            host "The build needs a migration"

        BuildLocalTypes _ ->
            Nothing

        DisksListed disks ->
            host ("Found " ++ String.fromInt (List.length disks) ++ " disks")

        InstallUpdate (Install.Types.Running running) ->
            host ("Installing: " ++ running.step)

        InstallUpdate (Install.Types.Failed _) ->
            itself

        InstallUpdate (Install.Types.Installed _) ->
            itself

        RandomBytes _ ->
            host "Got random bytes"

        CommandLine _ ->
            itself

        Lid _ ->
            itself

        Sleeps _ ->
            itself

        MidiDevices _ ->
            itself

        MidiInput device _ data ->
            received ("Notes from the MIDI input " ++ String.fromInt device) (Bytes.width data)

        UnaskedFile ->
            itself

        AsyncResponse id (Ok _) ->
            host ("The worker " ++ id ++ " answered")

        AsyncResponse id (Err why) ->
            host ("The worker " ++ id ++ " failed: " ++ why)

        AsyncOutOfMemory _ ->
            itself

        MemoryLow _ ->
            itself

        StorageChanged _ ->
            itself


{-| A key that went down. Of a character that is typed, only where: it can be part of a password.
Nothing for Shift, Ctrl and the like alone.
-}
auditKey : Int -> Model -> Maybe String
auditKey code model =
    let
        place : String
        place =
            case model.uiState.focus of
                Just id ->
                    " in " ++ Inspect.preview (inspectUiId id)

                Nothing ->
                    ""

        pressed : String -> Maybe String
        pressed name =
            Just
                ("Pressed "
                    ++ (if model.ctrl then
                            "Ctrl+"

                        else
                            ""
                       )
                    ++ (if model.alt then
                            "Alt+"

                        else
                            ""
                       )
                    ++ (if model.shift then
                            "Shift+"

                        else
                            ""
                       )
                    ++ name
                    ++ place
                )
    in
    if Keyboard.isShift code || Keyboard.isCtrl code || Keyboard.isAlt code || Keyboard.isCapsLock code then
        Nothing

    else
        case Keyboard.fromCode { shift = False, capsLock = False } code of
            Keyboard.Character character ->
                if model.ctrl || model.alt then
                    pressed (String.toUpper character)

                else
                    Just ("Typed" ++ place)

            Keyboard.Spacebar ->
                if model.ctrl || model.alt then
                    pressed "Space"

                else
                    Just ("Typed" ++ place)

            Keyboard.Other ->
                pressed ("key " ++ String.fromInt code)

            key ->
                pressed (Inspect.preview (inspectKey key))


{-| Written by tools/wire.
-}
inspectUiId : UiId -> Inspect.Value
inspectUiId =
    Inspect.byWire


{-| What the Msgs tab of the Code app calls instead of going through its code step by step, unless it is stepped into:
laying out the windows is nearly all the work of a click, as `update` does it to find what is under the mouse. Of what
is left, measuring text is the most in many views.
`model` is the Model that the msg came to or made: only what isn't as in it is made again from the interpreter's values.
-}
callsFor : Model -> Inspect.Calls
callsFor model =
    Dict.fromList
        [ ( "Main.displayUi"
          , \arguments ->
                case arguments of
                    [ changed, display ] ->
                        Maybe.map2 displayUi
                            (readModel model changed)
                            (readDisplay display)
                            |> Maybe.map inspectElement

                    _ ->
                        Nothing
          )
        , ( "Main.windowView"
          , \arguments ->
                case arguments of
                    [ app, changed, size ] ->
                        Maybe.map3 windowView
                            (readApp app)
                            (readModel model changed)
                            (readSize size)
                            |> Maybe.map inspectElement

                    _ ->
                        Nothing
          )
        , ( "Sprite.customTextSize"
          , \arguments ->
                case arguments of
                    [ fontSize, segments ] ->
                        Maybe.map2 Sprite.customTextSize
                            (readFontSize fontSize)
                            (readSegments segments)
                            |> Maybe.map inspectSize

                    _ ->
                        Nothing
          )
        ]


{-| Written by tools/wire.
-}
readModel : Model -> Inspect.Value -> Maybe Model
readModel =
    Inspect.rereadByWire


{-| Written by tools/wire.
-}
readDisplay : Inspect.Value -> Maybe Display
readDisplay =
    Inspect.readByWire


{-| Written by tools/wire.
-}
readApp : Inspect.Value -> Maybe UiId.App
readApp =
    Inspect.readByWire


{-| Written by tools/wire.
-}
readSize : Inspect.Value -> Maybe (Coord Units.UiPixels)
readSize =
    Inspect.readByWire


{-| Written by tools/wire.
-}
readFontSize : Inspect.Value -> Maybe Sprite.FontSize
readFontSize =
    Inspect.readByWire


{-| Written by tools/wire.
-}
readSegments : Inspect.Value -> Maybe (List Sprite.Segment)
readSegments =
    Inspect.readByWire


{-| Written by tools/wire.
-}
inspectSize : Coord Units.UiPixels -> Inspect.Value
inspectSize =
    Inspect.byWire


{-| Written by tools/wire.
-}
inspectElement : Ui.Element UiId -> Inspect.Value
inspectElement =
    Inspect.byWire


{-| Written by tools/wire.
-}
inspectMsg : Msg -> Inspect.Value
inspectMsg =
    Inspect.byWire


{-| Written by tools/wire.
-}
inspectModel : Model -> Inspect.Value
inspectModel =
    Inspect.byWire


{-| Written by tools/wire.
-}
inspectKey : Keyboard.Key -> Inspect.Value
inspectKey =
    Inspect.byWire


{-| Written by tools/wire.
-}
modelChanges : Model -> Model -> List Inspect.Change
modelChanges =
    Inspect.changesByWire


{-| `Key 30 True False` rather than `GotInput (Ok (Key 30 True False))`.
-}
withoutWrapper : Inspect.Value -> Inspect.Value
withoutWrapper msg =
    case msg of
        Inspect.VariantValue "GotInput" [ input ] ->
            case Inspect.force input of
                Inspect.VariantValue "Ok" [ event ] ->
                    event

                _ ->
                    msg

        _ ->
            msg


{-| A msg that comes many times while nothing much happens, which the Msgs tab of the Code app hides at first.
-}
isRoutine : Msg -> Bool
isRoutine msg =
    case msg of
        GotInput (Ok (Frame _ _)) ->
            True

        GotInput (Ok (Mouse _ _)) ->
            True

        GotInput (Ok (MouseMotion _ _)) ->
            True

        GotInput (Ok (Stats _ _)) ->
            True

        GotInput (Ok (BootInfo _)) ->
            True

        GotInput _ ->
            False

        Tick _ ->
            True

        SnapshotWritten _ ->
            True


updateModel : Msg -> Model -> ( Model, List Effect )
updateModel msg model =
    let
        ( handled, handledEffects ) =
            updateHelp msg model

        ( withTiles, mapEffects ) =
            fetchWorldMapTiles handled

        ( updated, pointerEffects ) =
            capturePointer (showPaintSize (scrollToChessMove model (countActiveTime msg withTiles)))

        effects =
            handledEffects ++ mapEffects ++ pointerEffects
    in
    -- A module's check also depends on the modules it imports: when one of them is saved
    -- (or reverted), the shown module is checked again. (The same SeqDict when nothing
    -- was saved, which == sees at once.)
    ( if Code.Module.sameTexts updated.code.saved model.code.saved then
        { updated | asyncJobs = trackJobs msg effects updated.asyncJobs }

      else
        { updated
            | typeCheck = TypeCheck.forgetResults updated.typeCheck
            , asyncJobs = trackJobs msg effects updated.asyncJobs
        }
    , effects
    )


{-| Keeps how long the user is active in each app (ActiveTime.elm): an input is noted, and at each second's Tick
the app it was in is worked out, with the ones that play a video.
-}
countActiveTime : Msg -> Model -> Model
countActiveTime msg model =
    case msg of
        GotInput (Ok input) ->
            case activeTimeInput input of
                Just used ->
                    { model | activeTime = ActiveTime.noteInput used model.activeTime }

                Nothing ->
                    model

        GotInput (Err _) ->
            model

        Tick time ->
            { model
                | activeTime =
                    ActiveTime.tick
                        { now = time
                        , utcOffsetMinutes = model.utcOffsetMinutes
                        , used = Maybe.map (usedApp model) (ActiveTime.pendingInput model.activeTime)
                        , playing = appsPlaying model
                        }
                        model.activeTime
            }

        SnapshotWritten _ ->
            model


{-| The inputs that are the user doing something.
-}
activeTimeInput : Input -> Maybe ActiveTime.Input
activeTimeInput input =
    case input of
        Mouse _ _ ->
            Just ActiveTime.PointedAt

        Wheel _ ->
            Just ActiveTime.PointedAt

        Scroll _ _ _ ->
            Just ActiveTime.PointedAt

        Button _ _ ->
            Just ActiveTime.TypedOrClicked

        Key _ _ _ ->
            Just ActiveTime.TypedOrClicked

        -- The mouse is captured, by the app with the focus.
        MouseMotion _ _ ->
            Just ActiveTime.TypedOrClicked

        MidiInput _ _ _ ->
            Just ActiveTime.PlayedPiano

        ScrollMomentum _ ->
            Nothing

        Displays _ ->
            Nothing

        DisplaysChanged _ ->
            Nothing

        Frame _ _ ->
            Nothing

        HttpResponse _ _ ->
            Nothing

        Renderer _ ->
            Nothing

        Stats _ _ ->
            Nothing

        WifiDevice _ ->
            Nothing

        WifiScan _ ->
            Nothing

        WifiStatus _ ->
            Nothing

        WiredLinks _ ->
            Nothing

        NetConfig _ ->
            Nothing

        System _ ->
            Nothing

        BootInfo _ ->
            Nothing

        Brightness _ ->
            Nothing

        Switching _ ->
            Nothing

        ReflashNeeded _ ->
            Nothing

        UpdateRefused _ ->
            Nothing

        WebSocketsOpen _ ->
            Nothing

        WebSocketOpened _ _ ->
            Nothing

        WebSocketMessage _ _ ->
            Nothing

        WebSocketClosed _ _ ->
            Nothing

        TlsOpened _ ->
            Nothing

        TlsData _ _ ->
            Nothing

        TlsClosed _ _ ->
            Nothing

        CertificateMade _ ->
            Nothing

        TlsPeerOpened _ _ ->
            Nothing

        PeerMessage _ _ ->
            Nothing

        PartsJoined _ _ ->
            Nothing

        UdpPacket _ ->
            Nothing

        MicrophoneSound _ ->
            Nothing

        MicrophoneFailed _ ->
            Nothing

        MicrophoneUsed _ ->
            Nothing

        BuildUpdate _ ->
            Nothing

        BuildMigrationNeeded _ ->
            Nothing

        BuildLocalTypes _ ->
            Nothing

        DisksListed _ ->
            Nothing

        InstallUpdate _ ->
            Nothing

        RandomBytes _ ->
            Nothing

        CommandLine _ ->
            Nothing

        Lid _ ->
            Nothing

        Sleeps _ ->
            Nothing

        MidiDevices _ ->
            Nothing

        UnaskedFile ->
            Nothing

        AsyncResponse _ _ ->
            Nothing

        AsyncOutOfMemory _ ->
            Nothing

        MemoryLow _ ->
            Nothing

        StorageChanged _ ->
            Nothing


{-| The app an input was in, if it was in one.
-}
usedApp : Model -> ActiveTime.Input -> Maybe UiId.App
usedApp model input =
    case input of
        ActiveTime.PointedAt ->
            windowUnderMouse model |> Maybe.map Tuple.first

        ActiveTime.TypedOrClicked ->
            keyTarget model

        ActiveTime.PlayedPiano ->
            if appIsOpen UiId.MidiViewerApp model then
                Just UiId.MidiViewerApp

            else
                Nothing


{-| The apps that show a video that is playing, or are in a call: the user is active in these without doing
anything.
-}
appsPlaying : Model -> List UiId.App
appsPlaying model =
    if model.lidClosed then
        []

    else
        List.filterMap
            (\( app, playing ) ->
                if playing && appIsOpen app model then
                    Just app

                else
                    Nothing
            )
            [ ( UiId.MediaViewerApp, MediaViewer.isPlayingAt MediaViewer.Types.ImageArea model.mediaViewer )
            , ( UiId.YouTubeApp, YouTube.isShowingVideo model.youTube )
            , ( UiId.AtChatApp, AtChat.isInCall model.atChat )
            ]


{-| Paint's canvas size box says how big the canvas is, except while it is being typed in: the
size changes without it (undo, opening a picture), and what was typed and not applied goes.
-}
showPaintSize : Model -> Model
showPaintSize model =
    let
        id : UiId
        id =
            UiId.Paint Paint.Types.SizeInput

        text : String
        text =
            Paint.sizeText model.paint
    in
    if
        not (appIsOpen UiId.PaintApp model)
            || model.uiState.focus
            == Just id
            || (Ui.getTextInput id model.uiState).current.text
            == text
    then
        model

    else
        { model | uiState = Ui.insertElement id (Ui.TextInputState (TextInput.withText text)) model.uiState }


{-| Hides the mouse cursor, and has only how far the mouse moves come from then on, or lets it go, when an app
wants the other.
-}
capturePointer : Model -> ( Model, List Effect )
capturePointer model =
    let
        isWanted : Bool
        isWanted =
            doomIsPlayed model && Doom.hasMouse model.doom
    in
    if isWanted == model.pointerCaptured then
        ( model, [] )

    else
        ( { model | pointerCaptured = isWanted }, [ Effect.CapturePointer isWanted ] )


{-| The Doom app's window has the focus, so keys and the mouse are its.
-}
doomIsPlayed : Model -> Bool
doomIsPlayed model =
    appIsOpen UiId.DoomApp model && hasFocus UiId.DoomApp model && not model.showAppList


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

                ( atChat, atChatEffects ) =
                    AtChat.tick (appIsOpen UiId.AtChatApp model) time model.atChat

                ( email, emailEffects ) =
                    Email.tick (Time.posixToMillis time) model.email

                ( chess, chessEffects ) =
                    Chess.tick (appIsOpen UiId.ChessApp model) (Time.posixToMillis time) model.chess

                ( synced, syncthingEffects ) =
                    Syncthing.tick { diskLow = model.storage.low } (Time.posixToMillis time) model.syncthing
                        |> syncthingActions model

                ( weatherModel, weatherEffects ) =
                    refreshWeather time synced

                ( calendar, reminders, calendarOutMsg ) =
                    Calendar.tick
                        { time = time
                        , utcOffsetMinutes = model.utcOffsetMinutes
                        , timeZone = model.timeZone
                        , online = Network.isOnline model.network
                        }
                        model.calendar

                ( calendarModel, calendarEffects ) =
                    (calendarApp weatherModel).perform calendarOutMsg
                        { weatherModel
                            | calendar = calendar
                            , notifications = List.foldl Notifications.notify weatherModel.notifications reminders
                        }
            in
            ( { calendarModel
                | bootInfo = bootInfo
                , time = Just time
                , midiViewer = MidiViewer.expire time model.midiViewer
                , asciiCollab = asciiCollab
                , atChat = atChat
                , email = email
                , chess = chess
                , startupSound = StartupSound.at time model.startupSound
                , notificationSoundAt =
                    if model.lidClosed && noOtherScreen model && not (List.isEmpty reminders) then
                        Just (Duration.addTo time StartupSound.notificationHeadStart)

                    else
                        model.notificationSoundAt
                , testSoundAt =
                    case model.testSoundAt of
                        Just _ ->
                            model.testSoundAt

                        Nothing ->
                            case model.testFacts of
                                Just _ ->
                                    -- The QEMU tests record it (make test), after the startup sound.
                                    Just (Time.millisToPosix (Time.posixToMillis time + 5000))

                                Nothing ->
                                    Nothing
              }
            , bootEffects
                ++ asciiEffects
                ++ atChatEffects
                ++ emailEffects
                ++ chessEffects
                ++ syncthingEffects
                ++ weatherEffects
                ++ calendarEffects
                ++ (case Code.awaitedCommit model.code of
                        Just commit ->
                            -- Every five minutes: is what runs here in the deployed builds yet?
                            if modBy 300 (Time.posixToMillis time // 1000) == 0 then
                                [ Effect.Http (Code.GitHub.containsCheck model.code.githubApiKey commit) ]

                            else
                                []

                        Nothing ->
                            []
                   )
            )
                -- Once a second too: the conversation can go on scrolling after the last
                -- event (a flick of the touchpad, the keyboard).
                |> thenAtChatScrolled

        SnapshotWritten bytes ->
            let
                msgHistory : MsgHistory
                msgHistory =
                    MsgHistory.snapshotSaved model.msgHistory
            in
            ( { model
                | lastSnapshot = Just { bytes = bytes, time = model.time }
                , msgHistory = msgHistory
                , replay = Replay.snapshotSaved { before = model.msgHistory, after = msgHistory } model.replay
              }
            , []
            )

        GotInput value ->
            case value of
                Ok event ->
                    step event model
                        |> Tuple.mapFirst
                            (\next ->
                                { next
                                    | code = Code.afterEvent next.uiState next.code
                                    , uiState =
                                        Code.syncSearch next.code next.uiState
                                            |> Code.syncChanges next.code
                                            |> (if appIsOpen UiId.CodeApp next then
                                                    Code.syncDeclarations next.code

                                                else
                                                    identity
                                               )
                                }
                            )

                Err error ->
                    ( model, [ Effect.Log ("couldn't read a message from the host: " ++ error) ] )


{-| Print Screen went down: takes a picture of the display the mouse is on, or stops the
recording in progress and keeps it.
-}
printScreenDown : Model -> Model
printScreenDown model =
    case ( model.screenCapture, model.time ) of
        ( Just (Recording { recording }), Just time ) ->
            addScreenshot (Ui.stopRecording time recording) { model | screenCapture = Nothing }

        ( Just (Recording { recording }), Nothing ) ->
            addScreenshot recording { model | screenCapture = Nothing }

        ( Just (PrintScreenHeld _), _ ) ->
            model

        ( Nothing, Just time ) ->
            let
                display : Display
                display =
                    mouseDisplay model
            in
            { model
                | screenCapture =
                    Just
                        (PrintScreenHeld
                            { display = display
                            , screenshot =
                                Ui.elementToScreenshot
                                    time
                                    (Display.uiScale display)
                                    model.uiState
                                    (capturedUi model display)
                            , since = time
                            }
                        )
            }

        ( Nothing, Nothing ) ->
            model


{-| Print Screen came up: within a second of going down, keeps the picture taken then. After
that a recording has started, which goes on.
-}
printScreenUp : Model -> Model
printScreenUp model =
    case model.screenCapture of
        Just (PrintScreenHeld { screenshot }) ->
            addScreenshot
                { nodes = screenshot.nodes, frames = NonemptyArray.singleton screenshot.frame }
                { model | screenCapture = Nothing }

        Just (Recording _) ->
            model

        Nothing ->
            model


{-| A frame: holding Print Screen for a second starts a recording, and a recording gets the
display as it is now.
-}
captureFrame : Model -> Model
captureFrame model =
    case ( model.screenCapture, model.time ) of
        ( Just (PrintScreenHeld held), Just time ) ->
            if Time.posixToMillis time - Time.posixToMillis held.since >= recordAfterMs then
                { model
                    | screenCapture =
                        Just
                            (Recording
                                { display = held.display
                                , recording =
                                    Ui.startRecording
                                        time
                                        (Display.uiScale held.display)
                                        model.uiState
                                        (capturedUi model held.display)
                                }
                            )
                }

            else
                model

        ( Just (Recording { display, recording }), Just time ) ->
            { model
                | screenCapture =
                    Just
                        (Recording
                            { display = display
                            , recording =
                                Ui.addFrame
                                    time
                                    (Display.uiScale display)
                                    model.uiState
                                    (capturedUi model display)
                                    recording
                            }
                        )
            }

        _ ->
            model


{-| How long Print Screen is held before it starts a recording, in milliseconds.
-}
recordAfterMs : Int
recordAfterMs =
    1000


{-| A display's UI as a screenshot or recording keeps it: without the recording icon.
-}
capturedUi : Model -> Display -> Ui.Element UiId
capturedUi model display =
    displayUi { model | screenCapture = Nothing } display


addScreenshot : Ui.ScreenRecording -> Model -> Model
addScreenshot recording model =
    addMedia (MediaViewer.Recording (LargeData.set recording)) model


{-| Puts a screenshot, recording or saved picture at the front of the Media viewer's list, and
shows it if nothing is shown.
-}
addMedia : MediaViewer.Item -> Model -> Model
addMedia item model =
    let
        media : List MediaViewer.Item
        media =
            item :: model.media
    in
    { model
        | media = media
        , mediaViewer =
            MediaViewer.itemAdded
                { isOpen = appIsOpen UiId.MediaViewerApp model
                , scale = Display.uiScale (displayOf UiId.MediaViewerApp model)
                , window = appUiSize UiId.MediaViewerApp model
                }
                media
                model.mediaViewer
    }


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

                -- The Model may come from another computer (a USB stick), with its notice.
                notifications : Notifications.Model
                notifications =
                    Notifications.dismiss FloatCheck.notice (dismissBuildNotices model)

                wrongFloats : List String
                wrongFloats =
                    FloatCheck.failed ()
            in
            ( { next
                | mouse = Coord.plus main_.position (Coord.xy (Coord.xRaw main_.size // 2) (Coord.yRaw main_.size // 2))
                , upgradingTo = Nothing
                , reflashNeeded = Nothing
                , notifications =
                    if List.isEmpty wrongFloats then
                        notifications

                    else
                        Notifications.notify FloatCheck.notice notifications
                , testFacts = Nothing
              }
            , (if List.isEmpty wrongFloats then
                []

               else
                [ Effect.Log ("float math differs from what it should be: " ++ String.join ", " wrongFloats) ]
              )
                ++ Effect.ReadFiles { id = commandLineId, paths = [ "/proc/cmdline" ] }
                -- A keyboard's lights start off at each boot.
                :: Effect.KeyboardLights { capsLock = model.capsLock }
                :: BootInfo.start
                ++ Brightness.start
            )

        CommandLine text ->
            if List.member "ELMOS_TEST=1" (String.words (Maybe.withDefault "" text)) then
                ( { model | testFacts = Just [] }
                , -- To see that worker processes work (the "worker" fact).
                  [ Async.run (asyncRequestIdToString SelfTestJob) (Workers.SelfTest (List.range 1 1000))
                  , Effect.Log
                        ("test floatMath "
                            ++ Json.Encode.encode 0 (Json.Encode.list Json.Encode.string (FloatCheck.failed ()))
                        )
                  ]
                )

            else
                ( { model | testFacts = Nothing }, [] )

        DisplaysChanged displays ->
            -- The host sends where the mouse is next.
            ( { model | displays = displays }, [] )

        Lid closed ->
            ( { model | lidClosed = closed }, lidEffects closed model )

        Sleeps sleeps ->
            ( { model | sleeps = sleeps }, [] )

        MidiDevices devices ->
            ( { model | midiViewer = MidiViewer.devicesChanged devices model.midiViewer }, [] )

        MidiInput device time data ->
            ( { model | midiViewer = MidiViewer.received device time data model.midiViewer }, [] )

        UnaskedFile ->
            ( model, [] )

        AsyncResponse id result ->
            asyncAnswered id result model

        AsyncOutOfMemory id ->
            if SeqDict.member id model.asyncJobs then
                showSystemInfo { model | outOfMemory = List.filter ((/=) id) model.outOfMemory ++ [ id ] }

            else
                -- Not one the Model keeps (a Code app type check, which `draw` starts):
                -- the type check takes it as failed, and starts it again when it can.
                asyncAnswered id (Err "the computer ran out of memory") model

        MemoryLow low ->
            if low && not model.memoryLow then
                let
                    -- Saved LargeData values wait in their files until `get` reads them again.
                    droppedMiB =
                        Wire.evict 0 // 1048576
                in
                ( { model
                    | memoryLow = low
                    , msgHistory = MsgHistory.shorten model.msgHistory
                    , notifications = Notifications.notify SystemInfo.memoryLowNotice model.notifications
                  }
                , if droppedMiB > 0 then
                    [ Effect.Log
                        ("low on memory: dropped "
                            ++ String.fromInt droppedMiB
                            ++ " MiB of LargeData values from memory"
                        )
                    ]

                  else
                    []
                )

            else if low then
                -- Said already.
                ( model, [] )

            else
                ( { model
                    | memoryLow = low
                    , notifications = Notifications.dismiss SystemInfo.memoryLowNotice model.notifications
                  }
                , []
                )

        StorageChanged storage ->
            if
                (storage.low && not model.storage.low)
                    || (storage.notSaving /= Nothing && model.storage.notSaving == Nothing)
            then
                showSystemInfo { model | storage = storage }

            else
                ( { model | storage = storage }, [] )

        Frame time posix ->
            newFrame time posix model

        HttpResponse id result ->
            httpResponse id result model

        Mouse x y ->
            let
                modelOld =
                    model

                ( model2, asciiEffects ) =
                    dragScreenshot model { model | mouse = Coord.xy x y }
                        |> dragZoom model
                        |> paintStroke model
                        |> dragMap model
                        |> dragChessPiece model
                        |> vectorEditorMoved model
                        |> asciiCollabMoved model
            in
            case ( model2.selectingText, model2.uiState.focus ) of
                ( True, Just focus ) ->
                    case findInput focus modelOld of
                        Just ( display, Ui.TextInputType { position } ) ->
                            -- The mouse in that display's UI pixels, even once it has left it.
                            ( dragSelect focus (uiMouseOn display model2.mouse) position model2, asciiEffects )

                        Just ( display, Ui.TextInputMultilineType { position, style } ) ->
                            ( dragSelectMultiline focus style (uiMouseOn display model2.mouse) position model2
                            , asciiEffects
                            )

                        Just ( _, Ui.ButtonType _ ) ->
                            ( model2, asciiEffects )

                        Just ( display, Ui.SliderType slider ) ->
                            slide display focus slider model2 |> Tuple.mapSecond (\effects -> asciiEffects ++ effects)

                        Just ( display, Ui.ViewportType viewport ) ->
                            let
                                dragged : Model
                                dragged =
                                    { model2
                                        | uiState =
                                            Ui.dragScrollbar
                                                focus
                                                (uiMouseOn display model2.mouse)
                                                viewport
                                                model2.uiState
                                    }
                            in
                            if focus == UiId.AtChat AtChat.Types.MessagesViewport then
                                atChatScrolled dragged |> Tuple.mapSecond (\effects -> asciiEffects ++ effects)

                            else
                                ( dragged, asciiEffects )

                        Nothing ->
                            ( model2, asciiEffects )

                _ ->
                    ( model2, asciiEffects )

        MouseMotion dx dy ->
            ( { model | doom = Doom.onMouseMoved { right = dx, down = dy } model.doom }, [] )

        Button button down ->
            if doomIsPlayed model && Doom.takesMouseButtons model.doom then
                ( { model | doom = Doom.onMouseButton { button = button, isDown = down } model.doom }, [] )

            else
                mouseButton button down model

        Wheel clicks ->
            case zoomUnderMouse model of
                Just { window, mouse } ->
                    ( { model | pictureZoom = PictureZoom.wheel window mouse clicks model.pictureZoom }, [] )

                Nothing ->
                    wheelTurned clicks model

        Scroll across pixels pinch ->
            case zoomUnderMouse model of
                Just { window, mouse } ->
                    ( { model
                        | pictureZoom = PictureZoom.scrolledBy window mouse ( across, pixels ) pinch model.pictureZoom
                      }
                    , []
                    )

                Nothing ->
                    touchpadScrolled across pixels pinch model

        ScrollMomentum velocity ->
            if velocity == 0 then
                ( { model | uiState = Ui.stopMomentum model.uiState }, [] )

            else if zoomUnderMouse model /= Nothing then
                -- The page behind a zoomed picture stays where it is.
                ( model, [] )

            else
                scrollUnderMouse (hover model) (Scroll.Momentum velocity) model

        Key code down repeat ->
            keyPressed code down repeat model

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
            whenOnline model { model | network = Network.gotStatus status model.network }

        WiredLinks links ->
            whenOnline model { model | network = Network.gotWired links model.network }

        System info ->
            -- The host says this as a program starts.
            let
                ( started, codeUiState ) =
                    Code.programStarted info.build model.uiState model.code

                -- Pictures that are committed and in this build are in elm/assets now.
                paint =
                    model.paint

                vectorEditor =
                    model.vectorEditor

                kept : Model
                kept =
                    { model
                        | paint =
                            { paint
                                | saved =
                                    Drawing.uncommitted
                                        Drawing.Painted
                                        Drawing.builtIn
                                        (Code.headDrawings started)
                                        paint.saved
                            }
                        , vectorEditor =
                            { vectorEditor
                                | saved =
                                    Drawing.uncommitted
                                        Drawing.Vector
                                        Drawing.builtIn
                                        (Code.headDrawings started)
                                        vectorEditor.saved
                            }
                    }

                code =
                    Code.withPictures (drawingEntries kept) started

                ( withCommits, gitEffects ) =
                    refreshCommits { kept | code = code }
            in
            ( { withCommits
                | system = Just info
                , uiState = Code.reloadShown codeUiState code
                , pointerCaptured = False
                , doom = Doom.programStarted model.doom
                , install = Install.programStarted model.install
                , network = Network.programStarted model.network
                , notifications =
                    case model.system of
                        Just before ->
                            if before.build == info.build then
                                model.notifications

                            else
                                Notifications.notifyFor
                                    (Duration.seconds 6)
                                    ("Now running " ++ info.build)
                                    model.notifications

                        Nothing ->
                            model.notifications
              }
            , -- Also to know whether Elm OS started from the USB stick (Install.fromUsbStick).
              Effect.ListDisks :: gitEffects
            )

        BootInfo bootInput ->
            let
                ( bootInfo, effects ) =
                    BootInfo.update bootInput model.bootInfo

                next =
                    { model
                        | bootInfo = bootInfo
                        , startupSound = StartupSound.booted model.bootInfo.boot bootInfo.boot model.startupSound

                        -- The host only says when it closes or opens.
                        , lidClosed = model.lidClosed && bootInfo.boot == model.bootInfo.boot
                    }

                -- The kernel starts with the older one each time.
                soundDriver : List Effect
                soundDriver =
                    if bootInfo.boot /= model.bootInfo.boot then
                        [ Effect.SoundDriver { older = model.olderSoundDriver } ]

                    else
                        []
            in
            if BootInfo.batteryLow bootInfo && not (BootInfo.batteryLow model.bootInfo) then
                showSystemInfo next |> Tuple.mapSecond (\more -> effects ++ soundDriver ++ more)

            else
                ( next, effects ++ soundDriver )

        Brightness brightnessInput ->
            Brightness.update brightnessInput model.brightness
                |> Tuple.mapFirst (\brightness -> { model | brightness = brightness })

        Switching build ->
            -- Persist writes the snapshot before SwitchReady goes to the host. The
            -- notice shows on the frame the host asks for after it.
            ( { model
                | upgradingTo = Just build
                , notifications = Notifications.notify (SystemInfo.upgradingNotice build) model.notifications
              }
            , [ Effect.SwitchReady ]
            )

        ReflashNeeded build ->
            if model.reflashNeeded == Just build then
                -- The host says it again at each check: a closed notice stays closed.
                ( model, [] )

            else
                ( { model
                    | reflashNeeded = Just build
                    , notifications = Notifications.notify (SystemInfo.reflashNotice build) (dismissBuildNotices model)
                  }
                , []
                )

        UpdateRefused refused ->
            ( { model
                | notifications =
                    Notifications.notify
                        (SystemInfo.updateRefusedNotice refused)
                        (dismissBuildNotices model)
              }
            , []
            )

        WebSocketsOpen ids ->
            webSocketInput (WebSocketsOpen ids) model

        WebSocketOpened id headers ->
            webSocketInput (WebSocketOpened id headers) model

        WebSocketMessage id data ->
            webSocketInput (WebSocketMessage id data) model

        WebSocketClosed id reason ->
            webSocketInput (WebSocketClosed id reason) model

        TlsOpened id ->
            Chess.tlsOpened id model.chess
                |> Tuple.mapFirst (\chess -> { model | chess = chess, email = Email.tlsOpened id model.email })

        TlsData id data ->
            let
                ( email, emailEffects ) =
                    Email.tlsData id data model.email

                ( chess, chessEffects ) =
                    Chess.tlsData (timeMillis model) id data model.chess
            in
            ( { model | email = email, chess = chess }, emailEffects ++ chessEffects )

        TlsClosed id reason ->
            Chess.tlsClosed (timeMillis model) id reason model.chess
                |> Tuple.mapFirst
                    (\chess ->
                        { model
                            | chess = chess
                            , email = Email.tlsClosed id reason model.email
                            , syncthing = Syncthing.tlsClosed (timeMillis model) id reason model.syncthing
                        }
                    )

        CertificateMade made ->
            ( { model | syncthing = Syncthing.certificateMade made model.syncthing }, [] )

        TlsPeerOpened id certificate ->
            Syncthing.tlsPeerOpened (timeMillis model) id certificate model.syncthing |> syncthingActions model

        PeerMessage id message ->
            Syncthing.peerMessage (timeMillis model) id message model.syncthing |> syncthingActions model

        PartsJoined id result ->
            Syncthing.partsJoined (timeMillis model) id result model.syncthing |> syncthingActions model

        UdpPacket packet ->
            ( { model | syncthing = Syncthing.udpPacket (timeMillis model) packet model.syncthing }, [] )

        MicrophoneSound sound ->
            let
                ( atChat, effects ) =
                    AtChat.microphoneSound sound model.atChat
            in
            ( { model | atChat = atChat }, effects )

        MicrophoneUsed name ->
            ( { model | atChat = AtChat.microphoneUsed name model.atChat }, [] )

        MicrophoneFailed reason ->
            let
                ( atChat, outMsg ) =
                    AtChat.microphoneFailed reason model.atChat
            in
            (atChatApp model).perform outMsg { model | atChat = atChat }

        BuildUpdate status ->
            let
                model2 =
                    { model | code = Code.buildUpdate status model.code }
            in
            case status of
                Code.Types.BuildFailed _ _ ->
                    -- The errors show at once.
                    openCodeEditor model2

                Code.Types.BuildRunning _ ->
                    ( model2, [] )

                Code.Types.Built _ ->
                    ( model2, [] )

        BuildMigrationNeeded need ->
            openCodeEditor { model | code = Code.migrationNeeded need model.code }

        BuildLocalTypes modules ->
            ( { model | code = Code.localTypes modules model.code }, [] )

        DisksListed disks ->
            let
                listed =
                    { model | install = Install.disksListed disks model.install }
            in
            if not (Install.fromUsbStick listed.install) then
                let
                    ( closed, effects ) =
                        closeApp UiId.InstallApp listed
                in
                -- A disk installed to starts with the data of the stick, where Install was
                -- open and the app list closed: show the list rather than an empty screen.
                ( { closed
                    | showAppList =
                        closed.showAppList
                            || (appIsOpen UiId.InstallApp listed && SeqDict.isEmpty closed.appDisplays)
                  }
                , effects
                )

            else if Install.neverListed model.install then
                -- A new Model on a USB stick: it is most likely there to be installed. The
                -- app list would cover the window.
                openApp UiId.InstallApp (mainDisplay listed) { listed | showAppList = False }

            else
                ( listed, [] )

        InstallUpdate status ->
            ( { model | install = Install.statusUpdate status model.install }, [] )

        RandomBytes hex ->
            let
                ( asciiCollab, asciiEffects ) =
                    AsciiCollab.gotRandomBytes hex model.asciiCollab

                ( atChat, atChatEffects ) =
                    AtChat.gotRandomBytes hex model.atChat
            in
            ( { model | asciiCollab = asciiCollab, atChat = atChat }, asciiEffects ++ atChatEffects )

        NetConfig urls ->
            ( { model
                | geoUrl = nonEmpty urls.geoUrl Weather.defaultGeoUrl
                , weatherUrl = nonEmpty urls.weatherUrl Weather.defaultWeatherUrl
              }
            , []
            )


{-| A new frame is to be drawn. `step` is in pieces because the JVM build allows a function 64 KB of code.
-}
newFrame : Float -> Time.Posix -> Model -> ( Model, List Effect )
newFrame time posix model =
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

        ( chess, chessEffects ) =
            if appIsOpen UiId.ChessApp model then
                Chess.onFrame (Time.posixToMillis posix) model.chess

            else
                ( model.chess, [] )

        ( youTube, youTubeEffects ) =
            if appIsOpen UiId.YouTubeApp model then
                YouTube.onFrame posix model.youTube |> Tuple.mapSecond (List.map youTubeEffect)

            else
                ( model.youTube, [] )

        next =
            { model
                | lastFrame = Just time
                , time = Just posix
                , startupSound = StartupSound.at posix model.startupSound
                , frames = model.frames + 1
                , frameIntervals =
                    case model.lastFrame of
                        Just last ->
                            List.take frameWindow ((time - last) :: model.frameIntervals)

                        Nothing ->
                            model.frameIntervals
                , uiState =
                    (if
                        model.uiState.focus
                            == Just (UiId.MediaViewer MediaViewer.Types.AddressInput)
                            && not model.mediaViewer.videos.isOpen
                     then
                        -- The panel the box is in went away, as the video came: keys are for the video now.
                        Ui.setFocus (Just (UiId.AppFrame UiId.MediaViewerApp)) model.uiState

                     else
                        model.uiState
                    )
                        |> Ui.onAnimationFrame elapsedTime (uiMouse model)
                , mediaViewer =
                    if appIsOpen UiId.MediaViewerApp model then
                        MediaViewer.onFrame (Just posix) model.media model.mediaViewer
                            |> MediaViewer.refit
                                (Display.uiScale (displayOf UiId.MediaViewerApp model))
                                (appUiSize UiId.MediaViewerApp model)
                                model.media

                    else
                        model.mediaViewer
                , notifications = Notifications.onFrame elapsedTime model.notifications
                , pictureZoom = PictureZoom.onFrame (Duration.inMilliseconds elapsedTime) model.pictureZoom
                , gameBoy =
                    if appIsOpen UiId.GameBoyApp model then
                        GameBoy.onFrame elapsedTime posix model.gameBoy

                    else
                        model.gameBoy
                , doom =
                    if appIsOpen UiId.DoomApp model then
                        Doom.onFrame
                            { elapsed = elapsedTime
                            , now = posix
                            , isFocused = doomIsPlayed model
                            , windowSize = appUiSize UiId.DoomApp model
                            }
                            model.doom

                    else
                        model.doom
                , youTube = youTube
                , chess = chess
                , code =
                    if appIsOpen UiId.CodeApp model then
                        Code.readModules model.code

                    else
                        model.code
            }
    in
    -- `draw` draws it, unless the message is being replayed.
    case Code.startCheckedBuild next.typeCheck next.code of
        Just ( code, buildEffects ) ->
            let
                ( shown, openEffects ) =
                    if List.isEmpty buildEffects then
                        -- It has problems: they show at once.
                        openCodeEditor { next | code = code }

                    else
                        ( { next | code = code }, [] )
            in
            ( captureFrame shown, chessEffects ++ youTubeEffects ++ buildEffects ++ openEffects )

        Nothing ->
            ( captureFrame next, chessEffects ++ youTubeEffects )


{-| The answer to an HTTP request goes to the app that made it. `step` is in pieces because the JVM build allows a function 64 KB of code.
-}
httpResponse : String -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
httpResponse id result model =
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
                                    gotForecast place forecast model

                                Err error ->
                                    { model | weather = Weather.WeatherFailed error }

                        Weather.GotWeather place _ ->
                            -- A newer one for the same place (refreshWeather). Without it
                            -- the last one stays.
                            case decoded Weather.decodeForecast of
                                Ok forecast ->
                                    gotForecast place forecast model

                                Err _ ->
                                    model

                        Weather.NoWeather ->
                            model

                        Weather.FindingPlace ->
                            model

                        Weather.WeatherFailed _ ->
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

                ChessRequest tag ->
                    Chess.httpResponse tag result model.chess
                        |> Tuple.mapFirst (\chess -> { model | chess = chess })

                HackerNewsRequest request2 ->
                    ( { model | hackerNews = HackerNews.gotHttpRequest request2 result model.hackerNews }
                    , []
                    )

                CalendarRequest linkId ->
                    ( { model | calendar = Calendar.httpResponse linkId result model.calendar }, [] )

                MusicRequest request ->
                    ( { model | music = Music.gotHttpRequest model.time request result model.music }, [] )

                VideoRequest number ->
                    let
                        mediaViewer : MediaViewer.Model
                        mediaViewer =
                            model.mediaViewer

                        ( videos, maybeVideo ) =
                            MediaViewer.Videos.gotHttpRequest number result mediaViewer.videos

                        model2 : Model
                        model2 =
                            { model | mediaViewer = { mediaViewer | videos = videos } }
                    in
                    ( case maybeVideo of
                        Just video ->
                            addMedia (MediaViewer.Video video) model2

                        Nothing ->
                            model2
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

                RedditRequest request ->
                    let
                        ( reddit, effects ) =
                            Reddit.gotHttpRequest request result model.reddit
                    in
                    performReddit effects { model | reddit = reddit }

                WorldMapRequest request ->
                    let
                        ( worldMap, effects ) =
                            WorldMap.gotHttpRequest
                                (model.time |> Maybe.map Time.posixToMillis |> Maybe.withDefault 0)
                                request
                                result
                                model.worldMap
                    in
                    ( { model | worldMap = worldMap }, List.map worldMapEffect effects )

                BlueskyRequest request ->
                    let
                        ( bluesky, effects ) =
                            Bluesky.gotHttpRequest request result model.bluesky
                    in
                    ( { model | bluesky = bluesky }
                    , List.map blueskyEffect effects
                    )

                YouTubeRequest request ->
                    let
                        ( youTube, effects ) =
                            YouTube.gotHttpRequest model.time request result model.youTube
                    in
                    ( { model | youTube = youTube }
                    , List.map youTubeEffect effects
                    )

                AtChatPictureRequest number ->
                    let
                        ( atChat, outMsg ) =
                            AtChat.gotPictureResponse number result model.atChat
                    in
                    (atChatApp model).perform outMsg { model | atChat = atChat }

                AtChatUploadRequest upload ->
                    let
                        ( atChat, outMsg ) =
                            AtChat.gotUploadResponse upload result model.atChat
                    in
                    (atChatApp model).perform outMsg { model | atChat = atChat }

                ZoomPictureRequest number ->
                    let
                        ( pictureZoom, effects ) =
                            PictureZoom.gotHttpRequest number result model.pictureZoom
                    in
                    ( { model | pictureZoom = pictureZoom }, List.map pictureZoomEffect effects )

                SavePictureRequest number ->
                    let
                        ( savedPictures, effects ) =
                            SavedPictures.gotHttpRequest number result model.savedPictures
                    in
                    ( { model | savedPictures = savedPictures }, List.map savedPicturesEffect effects )

                WikipediaRequest request ->
                    let
                        ( wikipedia, effects ) =
                            Wikipedia.gotHttpRequest request result model.wikipedia
                    in
                    ( { model | wikipedia = wikipedia }, List.map wikipediaEffect effects )

                BlogsRequest request ->
                    let
                        ( blogs, effects ) =
                            Blogs.gotHttpRequest request result model.blogs
                    in
                    ( { model | blogs = blogs }, List.map blogsEffect effects )

                GameBoyRequest request ->
                    let
                        ( gameBoy, effects ) =
                            GameBoy.gotHttpRequest request result model.gameBoy
                    in
                    ( { model | gameBoy = gameBoy }, List.map gameBoyEffect effects )

                DoomRequest number ->
                    Doom.gotDownload number result model.doom
                        |> Tuple.mapBoth (\doom -> { model | doom = doom }) (List.map doomEffect)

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
                        model.uiState
                        model.code
                        |> (\( code, uiState, effects ) -> ( { model | code = code, uiState = uiState }, effects ))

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

                GitDetailRequest sha ->
                    ( { model | git = Git.gotDetail sha result model.git }, [] )

                GitBaseRequest generation i ->
                    ( { model | git = Git.gotBase generation i result model.git }, [] )

                GitTreeRequest generation ->
                    let
                        ( git, gitEffects ) =
                            Git.gotCheckoutTree generation result model.git
                    in
                    takeCheckout { model | git = git }
                        |> Tuple.mapSecond (\checkoutEffects -> gitEffects ++ checkoutEffects)

                GitFileRequest generation i ->
                    let
                        ( git, gitEffects ) =
                            Git.gotCheckoutFile generation i result model.git
                    in
                    takeCheckout { model | git = git }
                        |> Tuple.mapSecond (\checkoutEffects -> gitEffects ++ checkoutEffects)

                GitRequest generation i ->
                    ( { model | git = Git.gotResponse generation i result model.git }, [] )

        Nothing ->
            ( model, [] )


{-| A key went down or up, or is held down. `step` is in pieces because the JVM build allows a function 64 KB of code.
-}
keyPressed : Int -> Bool -> Bool -> Model -> ( Model, List Effect )
keyPressed code down repeat model =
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

        typed : Model
        typed =
            if down && not repeat then
                { model | lastPressedKeys = code :: List.take 4 model.lastPressedKeys }

            else
                model

        -- What goes up does so for the game while its window is open, whatever has the focus, so no key stays pressed.
        model2 : Model
        model2 =
            if doomIsPlayed model || (not down && appIsOpen UiId.DoomApp model) then
                { typed
                    | doom =
                        Doom.onLinuxKey
                            { code = code, isDown = down, isRepeat = repeat, alt = typed.alt }
                            typed.doom
                }

            else
                typed
    in
    if choosingAppListKey model2 && down && not (isModifier code) then
        if repeat then
            ( model2, [] )

        else
            ( chooseAppListKey code model2, [] )

    else if AppList.opens code model2.appListShortcut && down then
        if repeat then
            ( model2, [] )

        else if model2.showAppList then
            closeAppList model2

        else
            ( { model2 | showAppList = True, textCursor = Nothing }
                |> setAppListText ""
                |> setAppListChooser AppList.NotChoosing
            , []
            )

    else if key == Keyboard.PrintScreen then
        if repeat then
            ( model2, [] )

        else if down then
            ( printScreenDown model2, [] )

        else
            ( printScreenUp model2, [] )

    else if model2.ctrl && model2.shift && key == Keyboard.Character "Q" && down then
        ( { model2 | showUiBorders = not model2.showUiBorders, uiSourceMap = Nothing }, [] )

    else if model2.showUiBorders && key == Keyboard.Escape && down then
        ( { model2 | showUiBorders = False, uiSourceMap = Nothing }, [] )

    else if Keyboard.isShift code then
        if down && not repeat && appIsOpen UiId.CodeApp model2 && shiftIsForCode model2 then
            let
                ( shifted, uiState ) =
                    Code.shiftPressed
                        (Time.posixToMillis (Maybe.withDefault (Time.millisToPosix 0) model2.time))
                        model2.uiState
                        model2.code
            in
            ( { model2 | shift = down, code = shifted, uiState = uiState }, [] )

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
        ( { model2 | ctrl = down, vectorEditor = VectorEditor.setCtrl down model2.vectorEditor }, [] )

    else if Keyboard.isAlt code then
        ( { model2 | alt = down }, [] )

    else if not down then
        ( { model2 | gameBoy = GameBoy.onKeyUp key model2.gameBoy }, [] )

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

    else if isPickingColor model2 && key == Keyboard.Escape then
        ( stopPickingColor model2, [] )

    else if key == Keyboard.Escape && isPrintScreenHeld model2 then
        -- Print Screen is let go without keeping the picture.
        ( { model2 | screenCapture = Nothing }, [] )

    else
        case textCursorKey key model2 of
            Just moved ->
                ( moved, [] )

            Nothing ->
                if model2.showAppList then
                    -- The list covers the apps, so keys don't go to them.
                    if model2.ctrl || model2.alt then
                        ( model2, [] )

                    else
                        appListKey key model2

                else
                    case keyTarget model2 of
                        Just app ->
                            if PictureZoom.holding app model2.pictureZoom then
                                -- The picture covers the app, so keys don't go to it.
                                if key == Keyboard.Escape then
                                    ( { model2 | pictureZoom = PictureZoom.closeIn app model2.pictureZoom }, [] )

                                else
                                    ( model2, [] )

                            else
                                signalApp (AppKey { key = key, repeat = repeat }) app model2

                        Nothing ->
                            ( model2, [] )


{-| After a scan, join a saved network if there is reason to (`Network.reconnect`).
-}
reconnect : Model -> ( Model, List Effect )
reconnect model =
    case Network.reconnect model.network of
        Just ( network, effect ) ->
            ( { model | network = network, weather = weatherWithoutWifi model }, [ effect ] )

        Nothing ->
            ( model, [] )


{-| Fetches the weather when the computer has just got onto a network, by cable or wifi, and
the commits an open Git app lacks.
-}
whenOnline : Model -> Model -> ( Model, List Effect )
whenOnline before after =
    if Network.isOnline after.network && not (Network.isOnline before.network) then
        let
            ( withWeather, weatherEffects ) =
                fetchWeather after
        in
        refreshCommits withWeather |> Tuple.mapSecond (\gitEffects -> weatherEffects ++ gitEffects)

    else
        ( after, [] )


{-| A Git app left open while Elm OS changed to a newer version (an install, an update) has
a list from before that version's commit: this loads it again.
-}
refreshCommits : Model -> ( Model, List Effect )
refreshCommits model =
    if
        appIsOpen UiId.GitApp model
            && Network.isOnline model.network
            && Git.lacksRunning (gitContext model) model.git
    then
        Git.refresh (gitRequest model) model.git
            |> Tuple.mapFirst (\git -> { model | git = git })

    else
        ( model, [] )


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


gotForecast : Weather.Place -> Weather.Forecast -> Model -> Model
gotForecast place forecast model =
    { model
        | weather = Weather.GotWeather place forecast
        , utcOffsetMinutes =
            case forecast.utcOffsetSeconds of
                Just seconds ->
                    Just (seconds // 60)

                Nothing ->
                    model.utcOffsetMinutes
        , timeZone =
            case forecast.timeZone of
                Just name ->
                    Just name

                Nothing ->
                    model.timeZone
    }


{-| Fetches the forecast again every half hour while online, for the same place, showing
the last one until it comes. Without a forecast, it starts from the beginning.
-}
refreshWeather : Time.Posix -> Model -> ( Model, List Effect )
refreshWeather now model =
    if Network.isOnline model.network && Weather.refreshDue model.time now then
        case model.weather of
            Weather.GotWeather place _ ->
                ( model, [ httpGet ForecastRequest (Weather.forecastUrl model.weatherUrl place) ] )

            Weather.NoWeather ->
                fetchWeather model

            Weather.FindingPlace ->
                fetchWeather model

            Weather.LoadingForecast _ ->
                fetchWeather model

            Weather.WeatherFailed _ ->
                fetchWeather model

    else
        ( model, [] )


{-| A click on an app's button in the app list opens the app on that list's display, or moves
it there if it is open on another one.
-}
click : Model -> UiId -> ( Model, List Effect )
click model id =
    case id of
        UiId.Network appId ->
            elementApp (networkApp model) Clicked appId model

        UiId.Weather appId ->
            elementApp (weatherApp model) Clicked appId model

        UiId.Editor appId ->
            elementApp (editorApp model) Clicked appId model

        UiId.Code appId ->
            elementApp (codeApp model) Clicked appId model

        UiId.SystemInfo appId ->
            elementApp (systemInfoApp model) Clicked appId model

        UiId.Calculator appId ->
            elementApp (calculatorApp model) Clicked appId model

        UiId.TicTacToe appId ->
            elementApp (ticTacToeApp model) Clicked appId model

        UiId.News appId ->
            elementApp (newsApp model) Clicked appId model

        UiId.AsciiCollab appId ->
            elementApp (asciiCollabApp model) Clicked appId model

        UiId.HackerNews appId ->
            elementApp (hackerNewsApp model) Clicked appId model

        UiId.Email appId ->
            elementApp (emailApp model) Clicked appId model

        UiId.WebViewer appId ->
            elementApp (webViewerApp model) Clicked appId model

        UiId.Paint appId ->
            elementApp (paintApp model) Clicked appId model

        UiId.VectorEditor appId ->
            elementApp (vectorEditorApp model) Clicked appId model

        UiId.Install appId ->
            elementApp (installApp model) Clicked appId model

        UiId.Git appId ->
            elementApp (gitApp model) Clicked appId model

        UiId.ModelViewer appId ->
            elementApp (modelViewerApp model) Clicked appId model

        UiId.MidiViewer appId ->
            elementApp (midiViewerApp model) Clicked appId model

        UiId.MediaViewer appId ->
            elementApp (mediaViewerApp model) Clicked appId model

        UiId.Chess appId ->
            elementApp (chessApp model) Clicked appId model

        UiId.Bluesky appId ->
            elementApp (blueskyApp model) Clicked appId model

        UiId.Blogs appId ->
            elementApp (blogsApp model) Clicked appId model

        UiId.Reddit appId ->
            elementApp (redditApp model) Clicked appId model

        UiId.GameBoy appId ->
            elementApp (gameBoyApp model) Clicked appId model

        UiId.WorldMap appId ->
            elementApp (worldMapApp model) Clicked appId model

        UiId.Wikipedia appId ->
            elementApp (wikipediaApp model) Clicked appId model

        UiId.Music appId ->
            elementApp (musicApp model) Clicked appId model

        UiId.Spreadsheet appId ->
            elementApp (spreadsheetApp model) Clicked appId model

        UiId.Syncthing appId ->
            elementApp (syncthingApp model) Clicked appId model

        UiId.AtChat appId ->
            elementApp (atChatApp model) Clicked appId model

        UiId.Replay appId ->
            elementApp (replayApp model) Clicked appId model

        UiId.Calendar appId ->
            elementApp (calendarApp model) Clicked appId model

        UiId.SaveablePicture source ->
            clickZoom source model

        UiId.SavePictureButton source ->
            clickSave source model

        UiId.PictureZoomOverlay ->
            ( model, [] )

        UiId.FilePicker filePickerId ->
            clickFilePicker filePickerId model

        UiId.YouTube appId ->
            elementApp (youTubeApp model) Clicked appId model

        UiId.GoGame appId ->
            elementApp (goGameApp model) Clicked appId model

        UiId.Doom appId ->
            elementApp (doomApp model) Clicked appId model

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

        UiId.NotificationButton text ->
            ( { model | notifications = Notifications.dismiss text model.notifications }, [] )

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

        UiId.OlderSoundDriverButton ->
            ( { model | olderSoundDriver = not model.olderSoundDriver }
            , [ Effect.SoundDriver { older = not model.olderSoundDriver } ]
            )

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

        UiId.Lazy _ ->
            ( model, [] )

        UiId.UiSourceMapLine _ ->
            -- Its click goes to `openSource`, before any element's.
            ( model, [] )

        UiId.AppFrame _ ->
            ( model, [] )

        UiId.AppListOverlay ->
            closeAppList model

        UiId.AppListText ->
            ( model, [] )

        UiId.AppListChooseKey ->
            ( setAppListChooser
                (if choosingAppListKey model then
                    AppList.NotChoosing

                 else
                    AppList.Choosing
                )
                model
            , []
            )

        UiId.AppListPanel ->
            ( model, [] )

        UiId.WindowCloseButton app ->
            closeApp app model

        UiId.WindowCloseOthersButton app ->
            closeApps (otherAppsOnDisplay app model) ( model, [] )

        UiId.WindowMuteButton app ->
            ( changeAppVolume app (SoundVolume.toggleMute model.time) model, [] )

        UiId.WindowVolumeSlider _ ->
            ( model, [] )

        UiId.AppListStart app ->
            let
                display =
                    mouseDisplay model
            in
            if shownOn display app model then
                closeApp app model

            else
                openFromList app model


{-| A text box of an app's has new text (typed, pasted...), or the mouse moved one of its sliders.
-}
elementChanged : ElementEvent -> UiId -> Model -> ( Model, List Effect )
elementChanged elementEvent id model =
    case id of
        UiId.Network appId ->
            elementApp (networkApp model) elementEvent appId model

        UiId.Weather appId ->
            elementApp (weatherApp model) elementEvent appId model

        UiId.Editor appId ->
            elementApp (editorApp model) elementEvent appId model

        UiId.Code appId ->
            elementApp (codeApp model) elementEvent appId model

        UiId.SystemInfo appId ->
            elementApp (systemInfoApp model) elementEvent appId model

        UiId.Calculator appId ->
            elementApp (calculatorApp model) elementEvent appId model

        UiId.TicTacToe appId ->
            elementApp (ticTacToeApp model) elementEvent appId model

        UiId.News appId ->
            elementApp (newsApp model) elementEvent appId model

        UiId.AsciiCollab appId ->
            elementApp (asciiCollabApp model) elementEvent appId model

        UiId.HackerNews appId ->
            elementApp (hackerNewsApp model) elementEvent appId model

        UiId.Email appId ->
            elementApp (emailApp model) elementEvent appId model

        UiId.WebViewer appId ->
            elementApp (webViewerApp model) elementEvent appId model

        UiId.Paint appId ->
            elementApp (paintApp model) elementEvent appId model

        UiId.VectorEditor appId ->
            elementApp (vectorEditorApp model) elementEvent appId model

        UiId.Install appId ->
            elementApp (installApp model) elementEvent appId model

        UiId.Git appId ->
            elementApp (gitApp model) elementEvent appId model

        UiId.ModelViewer appId ->
            elementApp (modelViewerApp model) elementEvent appId model

        UiId.MidiViewer appId ->
            elementApp (midiViewerApp model) elementEvent appId model

        UiId.MediaViewer appId ->
            elementApp (mediaViewerApp model) elementEvent appId model

        UiId.Chess appId ->
            elementApp (chessApp model) elementEvent appId model

        UiId.Bluesky appId ->
            elementApp (blueskyApp model) elementEvent appId model

        UiId.Blogs appId ->
            elementApp (blogsApp model) elementEvent appId model

        UiId.Reddit appId ->
            elementApp (redditApp model) elementEvent appId model

        UiId.GameBoy appId ->
            elementApp (gameBoyApp model) elementEvent appId model

        UiId.WorldMap appId ->
            elementApp (worldMapApp model) elementEvent appId model

        UiId.Wikipedia appId ->
            elementApp (wikipediaApp model) elementEvent appId model

        UiId.Music appId ->
            elementApp (musicApp model) elementEvent appId model

        UiId.Spreadsheet appId ->
            elementApp (spreadsheetApp model) elementEvent appId model

        UiId.Syncthing appId ->
            elementApp (syncthingApp model) elementEvent appId model

        UiId.AtChat appId ->
            elementApp (atChatApp model) elementEvent appId model

        UiId.Replay appId ->
            elementApp (replayApp model) elementEvent appId model

        UiId.Calendar appId ->
            elementApp (calendarApp model) elementEvent appId model

        UiId.SaveablePicture _ ->
            ( model, [] )

        UiId.SavePictureButton _ ->
            ( model, [] )

        UiId.PictureZoomOverlay ->
            ( model, [] )

        UiId.FilePicker _ ->
            ( model, [] )

        UiId.YouTube appId ->
            elementApp (youTubeApp model) elementEvent appId model

        UiId.GoGame appId ->
            elementApp (goGameApp model) elementEvent appId model

        UiId.Doom appId ->
            elementApp (doomApp model) elementEvent appId model

        UiId.PowerOffButton ->
            ( model, [] )

        UiId.RestartButton ->
            ( model, [] )

        UiId.CancelPowerButton ->
            ( model, [] )

        UiId.RetryJobButton _ ->
            ( model, [] )

        UiId.StopJobButton _ ->
            ( model, [] )

        UiId.NotificationButton _ ->
            ( model, [] )

        UiId.BrightnessDownButton ->
            ( model, [] )

        UiId.BrightnessUpButton ->
            ( model, [] )

        UiId.VolumeDownButton ->
            ( model, [] )

        UiId.VolumeUpButton ->
            ( model, [] )

        UiId.MuteButton ->
            ( model, [] )

        UiId.TestSoundButton ->
            ( model, [] )

        UiId.OlderSoundDriverButton ->
            ( model, [] )

        UiId.ConfirmPowerButton ->
            ( model, [] )

        UiId.Lazy _ ->
            ( model, [] )

        UiId.UiSourceMapLine _ ->
            ( model, [] )

        UiId.AppFrame _ ->
            ( model, [] )

        UiId.AppListOverlay ->
            ( model, [] )

        UiId.AppListText ->
            ( model, [] )

        UiId.AppListChooseKey ->
            ( model, [] )

        UiId.AppListPanel ->
            ( model, [] )

        UiId.WindowCloseButton _ ->
            ( model, [] )

        UiId.WindowCloseOthersButton _ ->
            ( model, [] )

        UiId.WindowMuteButton _ ->
            ( model, [] )

        UiId.WindowVolumeSlider app ->
            case elementEvent of
                Slid level ->
                    ( changeAppVolume app (SoundVolume.setLevel model.time level) model, [] )

                Clicked ->
                    ( model, [] )

                TextChanged _ ->
                    ( model, [] )

        UiId.AppListStart _ ->
            ( model, [] )


{-| Opens an app on a display, as the newest window there, and lets it know
(`onAppOpen`). An app that is open already only moves. The other windows there make room for
it, and the apps there is no room for any more close.
-}
openApp : UiId.App -> Display -> Model -> ( Model, List Effect )
openApp app display model =
    let
        moved : Model
        moved =
            keepWindowSlots
                { model
                    | appDisplays = SeqDict.remove app model.appDisplays |> SeqDict.insert app display.name
                    , windowSlots = SeqDict.remove app model.windowSlots
                }

        noRoomFor : List UiId.App
        noRoomFor =
            SeqDict.keys moved.appDisplays
                |> List.filter (\other -> (displayOf other moved).id == display.id && not (shownOn display other moved))
    in
    closeApps noRoomFor
        (if appIsOpen app model then
            ( moved, [] )

         else
            onAppOpen app moved
        )


{-| `closeApp` for each of `apps`, adding what they ask for to the effects so far.
-}
closeApps : List UiId.App -> ( Model, List Effect ) -> ( Model, List Effect )
closeApps apps start =
    let
        closeNext : UiId.App -> ( Model, List Effect ) -> ( Model, List Effect )
        closeNext app ( soFar, effects ) =
            closeApp app soFar |> Tuple.mapSecond (\more -> effects ++ more)
    in
    List.foldl closeNext start apps


{-| The open apps on the display `app` shows on, without `app`.
-}
otherAppsOnDisplay : UiId.App -> Model -> List UiId.App
otherAppsOnDisplay app model =
    let
        display : Display
        display =
            displayOf app model
    in
    SeqDict.keys model.appDisplays
        |> List.filter (\other -> other /= app && (displayOf other model).id == display.id)


{-| Closes an app, if it is open, and lets it know (`onAppClose`). Keys stop going to it.
-}
closeApp : UiId.App -> Model -> ( Model, List Effect )
closeApp app model =
    if appIsOpen app model then
        onAppClose
            app
            ({ model
                | appDisplays = SeqDict.remove app model.appDisplays
                , pictureZoom = PictureZoom.closeIn app model.pictureZoom
                , filePicker = FilePicker.closeIn app model.filePicker
                , uiState =
                    if hasFocus app model then
                        Ui.setFocus Nothing model.uiState

                    else
                        model.uiState
             }
                |> keepWindowSlots
            )

    else
        ( model, [] )


{-| What an app does as it opens. It is in appDisplays already.
-}
onAppOpen : UiId.App -> Model -> ( Model, List Effect )
onAppOpen app model =
    signalApp AppOpened app model


{-| What an app does as it closes. It is out of appDisplays already.
-}
onAppClose : UiId.App -> Model -> ( Model, List Effect )
onAppClose app model =
    signalApp AppClosed app model


{-| The app an element belongs to, if any.
-}
appOf : UiId -> Maybe UiId.App
appOf id =
    case id of
        UiId.SystemInfo _ ->
            Just UiId.SystemInfoApp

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

        UiId.NotificationButton _ ->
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

        UiId.OlderSoundDriverButton ->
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

        UiId.MediaViewer _ ->
            Just UiId.MediaViewerApp

        UiId.Install _ ->
            Just UiId.InstallApp

        UiId.Git _ ->
            Just UiId.GitApp

        UiId.ModelViewer _ ->
            Just UiId.ModelViewerApp

        UiId.MidiViewer _ ->
            Just UiId.MidiViewerApp

        UiId.VectorEditor _ ->
            Just UiId.VectorEditorApp

        UiId.Chess _ ->
            Just UiId.ChessApp

        UiId.Bluesky _ ->
            Just UiId.BlueskyApp

        UiId.Blogs _ ->
            Just UiId.BlogsApp

        UiId.Reddit _ ->
            Just UiId.RedditApp

        UiId.GameBoy _ ->
            Just UiId.GameBoyApp

        UiId.WorldMap _ ->
            Just UiId.WorldMapApp

        UiId.Wikipedia _ ->
            Just UiId.WikipediaApp

        UiId.Music _ ->
            Just UiId.MusicApp

        UiId.Spreadsheet _ ->
            Just UiId.SpreadsheetApp

        UiId.Syncthing _ ->
            Just UiId.SyncthingApp

        UiId.AtChat _ ->
            Just UiId.AtChatApp

        UiId.Replay _ ->
            Just UiId.CodeApp

        UiId.Calendar _ ->
            Just UiId.CalendarApp

        UiId.SaveablePicture _ ->
            -- Any app's that shows pictures.
            Nothing

        UiId.SavePictureButton _ ->
            Nothing

        UiId.PictureZoomOverlay ->
            Nothing

        UiId.FilePicker _ ->
            Nothing

        UiId.YouTube _ ->
            Just UiId.YouTubeApp

        UiId.GoGame _ ->
            Just UiId.GoGameApp

        UiId.Doom _ ->
            Just UiId.DoomApp

        UiId.UiSourceMapLine _ ->
            Nothing

        UiId.Lazy _ ->
            Nothing

        UiId.AppFrame app ->
            Just app

        UiId.AppListOverlay ->
            Nothing

        UiId.AppListText ->
            Nothing

        UiId.AppListChooseKey ->
            Nothing

        UiId.AppListPanel ->
            Nothing

        UiId.WindowCloseButton _ ->
            Nothing

        UiId.WindowCloseOthersButton _ ->
            Nothing

        UiId.WindowMuteButton _ ->
            Nothing

        UiId.WindowVolumeSlider _ ->
            Nothing

        UiId.AppListStart _ ->
            Nothing


{-| Whether an app has the focus: one of its elements does. Its window is outlined then, and keys
go to it (`keyTarget`).
-}
hasFocus : UiId.App -> Model -> Bool
hasFocus app model =
    Maybe.andThen appOf model.uiState.focus == Just app


{-| Opens an app that was picked in the app list, and gives it the focus. An app that opens in
another way doesn't get it, as something else may be being typed in then.
-}
openFromList : UiId.App -> Model -> ( Model, List Effect )
openFromList app model =
    let
        ( opened, effects ) =
            openApp app (mouseDisplay model) model
    in
    signalApp AppFocused app opened |> Tuple.mapSecond (\more -> effects ++ more)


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


{-| Whether a press of Shift counts towards the Code app's double Shift: the focus is in the
app, or nowhere (as after a button is pressed) with the mouse or the list of modules there.
-}
shiftIsForCode : Model -> Bool
shiftIsForCode model =
    if Replay.isShown model.replay then
        False

    else
        case model.uiState.focus of
            Just focus ->
                appOf focus == Just UiId.CodeApp

            Nothing ->
                Code.modulesListAsked model.code
                    || (case hover model of
                            ( id, _ ) :: _ ->
                                appOf id == Just UiId.CodeApp

                            [] ->
                                False
                       )


{-| A link that is not to Hacker News opens in the website viewer, which opens if it
isn't already. One to a video opens in the Media viewer (WebViewer.OpenVideo), and one to a video
or a channel on YouTube, Vimeo or bilibili in the YouTube app.
-}
openInWebViewer : String -> Model -> ( Model, List Effect )
openInWebViewer url model =
    case YouTube.openLink model.time url model.youTube of
        Just ( youTube, outMsg ) ->
            let
                ( opened, openEffects ) =
                    ensureOpen UiId.YouTubeApp { model | youTube = youTube }

                ( model2, effects ) =
                    (youTubeApp opened).perform outMsg opened
            in
            ( model2, openEffects ++ effects )

        Nothing ->
            openPage url model


openPage : String -> Model -> ( Model, List Effect )
openPage url model =
    let
        ( opened, openEffects ) =
            if VideoFile.isVideoAddress url then
                ( model, [] )

            else
                ensureOpen UiId.WebViewerApp model

        ( webViewer, outMsg ) =
            WebViewer.go model.time url opened.webViewer

        ( model2, effects ) =
            performWebViewer outMsg { opened | webViewer = webViewer }
    in
    ( model2, openEffects ++ effects )


performWebViewer : WebViewer.OutMsg -> Model -> ( Model, List Effect )
performWebViewer outMsg model =
    let
        showAddress : String -> Model
        showAddress url =
            { model
                | -- The new page goes where a zoomed picture of the old one would cover it.
                  pictureZoom = PictureZoom.closeIn UiId.WebViewerApp model.pictureZoom
                , uiState =
                    Ui.insertElement
                        (UiId.WebViewer WebViewer.Types.UrlInput)
                        (Ui.TextInputState (TextInput.withText url))
                        model.uiState
            }
    in
    case outMsg of
        WebViewer.NoOutMsg ->
            ( model, [] )

        WebViewer.Load request url ->
            ( showAddress url, [ webViewerNext (WebViewer.Fetch request url) ] )

        WebViewer.ShowAddress url ->
            ( showAddress url, [] )

        WebViewer.OpenVideo url ->
            let
                ( opened, effects ) =
                    ensureOpen UiId.MediaViewerApp model

                ( mediaViewer, viewerOut ) =
                    MediaViewer.openVideo
                        (Display.uiScale (displayOf UiId.MediaViewerApp opened))
                        (appUiSize UiId.MediaViewerApp opened)
                        opened.time
                        opened.media
                        url
                        opened.mediaViewer
            in
            (mediaViewerApp opened).perform viewerOut { opened | mediaViewer = mediaViewer }
                |> Tuple.mapSecond (\more -> effects ++ more)


{-| The Save button on a picture (SavedPictures.saveable). Once it is saved, the button shows it
in the Media viewer.
-}
clickSave : { address : String, description : String } -> Model -> ( Model, List Effect )
clickSave source model =
    let
        isIt : ( Int, MediaViewer.Item ) -> Bool
        isIt ( _, item ) =
            case item of
                MediaViewer.SavedPicture saved ->
                    saved.shownAt == source.address

                MediaViewer.Recording _ ->
                    False

                MediaViewer.Video _ ->
                    False
    in
    case List.indexedMap Tuple.pair model.media |> List.filter isIt of
        ( index, _ ) :: _ ->
            showMedia index model

        [] ->
            let
                ( savedPictures, effects ) =
                    SavedPictures.save source model.savedPictures
            in
            ( { model | savedPictures = savedPictures }, List.map savedPicturesEffect effects )


{-| Shows the item at this place in `media` in the Media viewer.
-}
showMedia : Int -> Model -> ( Model, List Effect )
showMedia index model =
    let
        ( opened, effects ) =
            ensureOpen UiId.MediaViewerApp model
    in
    ( { opened
        | mediaViewer =
            MediaViewer.selectItem
                (Display.uiScale (displayOf UiId.MediaViewerApp opened))
                (appUiSize UiId.MediaViewerApp opened)
                opened.time
                opened.media
                index
                opened.mediaViewer
      }
    , effects
    )


{-| Where a picture or video in the Media viewer came from.
-}
mediaAddress : MediaViewer.Item -> Maybe String
mediaAddress item =
    case item of
        MediaViewer.SavedPicture saved ->
            Just saved.shownAt

        MediaViewer.Video video ->
            Just video.url

        MediaViewer.Recording _ ->
            Nothing


{-| A click on a picture (SavedPictures.saveable): it fills the window it is in.
-}
clickZoom : { address : String, description : String } -> Model -> ( Model, List Effect )
clickZoom source model =
    case windowUnderMouse model of
        Just ( app, _ ) ->
            let
                ( pictureZoom, effects ) =
                    PictureZoom.open app source model.pictureZoom
            in
            ( { model | pictureZoom = pictureZoom, uiState = Ui.setFocus Nothing model.uiState }
            , List.map pictureZoomEffect effects
            )

        Nothing ->
            ( model, [] )


uiScaleOf : UiId.App -> Model -> Float
uiScaleOf app model =
    toFloat (Quantity.unwrap (Display.uiScale (displayOf app model)))


pictureZoomEffect : PictureZoom.Effect -> Effect
pictureZoomEffect effect =
    case effect of
        PictureZoom.Fetch number url ->
            Effect.Http
                { id = httpRequestIdToString (ZoomPictureRequest number)
                , method = "GET"
                , url = url
                , headers =
                    [ ( "User-Agent", SavedPictures.userAgent )
                    , ( "Accept", "image/jpeg,image/png,*/*;q=0.1" )
                    ]
                , body = Effect.noBody

                -- A full-size photo is several MB, which takes a while on slow wifi.
                , timeoutMs = Just (Duration.minutes 2)
                , maxBytes = Nothing
                }

        PictureZoom.Decode number body ->
            Async.run (asyncRequestIdToString (ZoomPictureJob number)) (Workers.DecodePicture PictureZoom.maxSize body)


savedPicturesEffect : SavedPictures.Effect -> Effect
savedPicturesEffect effect =
    case effect of
        SavedPictures.Fetch number url ->
            Effect.Http
                { id = httpRequestIdToString (SavePictureRequest number)
                , method = "GET"
                , url = url
                , headers =
                    [ ( "User-Agent", SavedPictures.userAgent )
                    , ( "Accept", "image/jpeg,image/png,*/*;q=0.1" )
                    ]
                , body = Effect.noBody

                -- A full-size photo is several MB, which takes a while on slow wifi.
                , timeoutMs = Just (Duration.minutes 2)
                , maxBytes = Nothing
                }

        SavedPictures.Study number body ->
            Async.run (asyncRequestIdToString (SavePictureJob number)) (Workers.StudyPicture body)


{-| Does what the Reddit app asked for, given the model after the change that asked.
-}
performReddit : List Reddit.Effect -> Model -> ( Model, List Effect )
performReddit asked model =
    ( List.foldl scrollReddit model asked, List.filterMap redditEffect asked )


scrollReddit : Reddit.Effect -> Model -> Model
scrollReddit effect model =
    case effect of
        Reddit.ScrollToEnd number ->
            let
                viewportId : UiId
                viewportId =
                    UiId.Reddit (Reddit.Types.PostsViewport number)

                size : Coord Units.UiPixels
                size =
                    appUiSize UiId.RedditApp model
            in
            case
                Ui.viewportScroll
                    viewportId
                    (Reddit.view model.savedPictures size model.time model.utcOffsetMinutes model.reddit)
                    model.uiState
            of
                Just { maxScroll } ->
                    { model | uiState = Ui.scrollViewportTo viewportId (ceiling maxScroll) model.uiState }

                Nothing ->
                    model

        Reddit.Fetch _ _ _ ->
            model

        Reddit.Send _ _ _ _ ->
            model

        Reddit.Decode _ _ _ ->
            model


{-| What the host is asked to do for it.
-}
redditEffect : Reddit.Effect -> Maybe Effect
redditEffect effect =
    case effect of
        Reddit.Fetch request url headers ->
            Just (redditHttp request "GET" url headers Effect.noBody)

        Reddit.Send request url headers body ->
            Just (redditHttp request "POST" url headers (Bytes.Encode.encode (Bytes.Encode.string body)))

        Reddit.Decode request maxSize body ->
            Just (Async.run (asyncRequestIdToString (RedditJob request)) (Workers.DecodePicture maxSize body))

        Reddit.ScrollToEnd _ ->
            Nothing


redditHttp : Reddit.RequestId -> String -> String -> List ( String, String ) -> Bytes -> Effect
redditHttp request method url headers body =
    Effect.Http
        { id = httpRequestIdToString (RedditRequest request)
        , method = method
        , url = url
        , headers = headers
        , body = body
        , timeoutMs = Just (Duration.seconds 30)
        , maxBytes = Nothing
        }


worldMapEffect : WorldMap.Effect -> Effect
worldMapEffect effect =
    case effect of
        WorldMap.Fetch request url ->
            Effect.Http
                { id = httpRequestIdToString (WorldMapRequest request)
                , method = "GET"
                , url = url
                , headers = [ ( "User-Agent", WorldMap.Api.userAgent ) ]
                , body = Effect.noBody
                , timeoutMs = Just (Duration.seconds 30)
                , maxBytes = Nothing
                }

        WorldMap.Decode request body ->
            Async.run (asyncRequestIdToString (WorldMapJob request)) (Workers.DecodePicture 256 body)


{-| While the World map app is open, asks for the tiles in sight after whatever just happened
moved, resized or filled in the map.
-}
fetchWorldMapTiles : Model -> ( Model, List Effect )
fetchWorldMapTiles model =
    case ( SeqDict.member UiId.WorldMapApp model.appDisplays, model.time ) of
        ( True, Just time ) ->
            let
                ( worldMap, effects ) =
                    WorldMap.fetchTiles (Time.posixToMillis time) (appUiSize UiId.WorldMapApp model) model.worldMap
            in
            ( { model | worldMap = worldMap }, List.map worldMapEffect effects )

        ( True, Nothing ) ->
            ( model, [] )

        ( False, _ ) ->
            ( model, [] )


blueskyEffect : Bluesky.Effect -> Effect
blueskyEffect effect =
    case effect of
        Bluesky.Fetch request url ->
            httpGet (BlueskyRequest request) url

        Bluesky.Decode request maxSize body ->
            Async.run (asyncRequestIdToString (BlueskyJob request)) (Workers.DecodePicture maxSize body)


youTubeEffect : YouTube.Effect -> Effect
youTubeEffect effect =
    case effect of
        YouTube.Fetch request { url, headers, body } ->
            Effect.Http
                { id = httpRequestIdToString (YouTubeRequest request)
                , method =
                    case body of
                        Just _ ->
                            "POST"

                        Nothing ->
                            "GET"
                , url = url
                , headers = headers
                , body = Maybe.withDefault Effect.noBody body
                , timeoutMs = Just (Duration.seconds 30)
                , maxBytes = Nothing
                }

        YouTube.Decode request body ->
            Async.run
                (asyncRequestIdToString (YouTubeJob request))
                (Workers.DecodePicture WebViewer.Picture.maxSize body)


performBlogs : Blogs.OutMsg -> Model -> ( Model, List Effect )
performBlogs outMsg model =
    case outMsg of
        Blogs.NoOutMsg ->
            ( model, [] )

        Blogs.Requests effects ->
            ( model, List.map blogsEffect effects )


blogsEffect : Blogs.Effect -> Effect
blogsEffect effect =
    case effect of
        Blogs.Get request url ->
            httpGet (BlogsRequest request) url

        Blogs.PostJson request url body ->
            Effect.Http
                { id = httpRequestIdToString (BlogsRequest request)
                , method = "POST"
                , url = url
                , headers = [ ( "Content-Type", "application/json" ) ]
                , body = Bytes.Encode.encode (Bytes.Encode.string body)
                , timeoutMs = Just (Duration.seconds 30)
                , maxBytes = Nothing
                }

        Blogs.Decode request body ->
            Async.run (asyncRequestIdToString (BlogsJob request)) (Workers.DecodePicture WebViewer.Picture.maxSize body)


performWikipedia : Wikipedia.OutMsg -> Model -> ( Model, List Effect )
performWikipedia outMsg model =
    case outMsg of
        Wikipedia.NoOutMsg ->
            ( model, [] )

        Wikipedia.FocusSearch ->
            focusOn (Just (UiId.Wikipedia Wikipedia.Types.SearchInput)) model

        Wikipedia.Requests effects ->
            ( model, List.map wikipediaEffect effects )


wikipediaEffect : Wikipedia.Effect -> Effect
wikipediaEffect effect =
    case effect of
        Wikipedia.Get request url ->
            Effect.Http
                { id = httpRequestIdToString (WikipediaRequest request)
                , method = "GET"
                , url = url
                , headers =
                    -- Wikimedia asks every program to say who it is and how to reach its authors.
                    [ ( "User-Agent", SavedPictures.userAgent ) ]
                , body = Effect.noBody
                , timeoutMs = Just (Duration.seconds 30)
                , maxBytes = Nothing
                }

        Wikipedia.Decode request body ->
            Async.run
                (asyncRequestIdToString (WikipediaJob request))
                (Workers.DecodePicture WebViewer.Picture.maxSize body)


hackerNewsEffect : HackerNews.Effect -> Effect
hackerNewsEffect effect =
    case effect of
        HackerNews.HttpRequest requestId url ->
            httpGet (HackerNewsRequest requestId) url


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
                                (Email.fieldStyle field)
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


{-| What the Git app shows besides its own Model.
-}
gitContext : Model -> Git.Types.Context
gitContext model =
    { running =
        case Code.runningCommit model.code of
            Just commit ->
                commit

            Nothing ->
                Git.uncommittedSha
    , base = model.code.head.commit
    , uncommitted = Code.uncommittedChanges model.code
    , stashes = model.code.stashes
    , now = model.time
    }


{-| What the Git app needs to ask GitHub for the branches.
-}
gitRequest : Model -> Git.Request
gitRequest model =
    { branches = gitBranches model
    , token = model.code.githubApiKey
    , base = model.code.head.commit
    , uncommitted = Code.uncommittedModules model.code
    }


{-| The branches the Git app lists besides the usual ones: the one the Code app pushed
its edits to.
-}
gitBranches : Model -> List String
gitBranches model =
    [ model.code.head.branch ]


{-| What a job for a worker (Async.run) is for: the id its answer comes back with.
-}
type AsyncRequestId
    = -- The QEMU tests' check that workers work (`CommandLine`).
      SelfTestJob
      -- A Code app type check (TypeCheck.elm's id for it, "typecheck_<n>").
    | TypeCheckJob String
      -- A picture the web viewer fetched, to decode.
    | WebViewerJob WebViewer.RequestId
      -- A tile the World map app fetched, to decode.
    | WorldMapJob WorldMap.RequestId
      -- A picture the Bluesky app fetched, to decode.
    | BlueskyJob Bluesky.RequestId
      -- A picture the YouTube app fetched, to decode.
    | YouTubeJob YouTube.RequestId
    | AtChatJob Int
      -- A file for an encrypted at-chat message, to encrypt (by its upload's number).
    | AtChatShieldJob Int
      -- A picture the Reddit app fetched, to decode.
    | RedditJob Reddit.RequestId
      -- A game's picture in the Game Boy app, to decode.
    | GameBoyJob GameBoy.RequestId
      -- A download of the Doom app's, to unpack.
    | DoomJob Int
      -- The computer's move in the Chess app (Chess.Computer's id for it).
    | ChessJob Chess.Computer.JobId
      -- The Go app's look at a position, by its neural network.
    | GoGameJob GoGame.Types.JobId
      -- A picture in a blog post, to decode.
    | BlogsJob Blogs.RequestId
    | WikipediaJob Wikipedia.RequestId
      -- A picture to fill a window, to decode (PictureZoom.elm).
    | ZoomPictureJob Int
      -- A picture being saved, to decode and read (SavedPictures.elm).
    | SavePictureJob Int
      -- A list of files from a Syncthing device, to read (Syncthing.ListNumber).
    | SyncthingListJob Int
      -- A file from a Syncthing device, to read (Syncthing.FileNumber).
    | SyncthingFileJob Int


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

        WorldMapJob tile ->
            "async_worldMap_" ++ WorldMap.requestIdToString tile

        BlueskyJob picture ->
            "async_bluesky_" ++ Bluesky.requestIdToString picture

        YouTubeJob picture ->
            "async_youTube_" ++ YouTube.requestIdToString picture

        AtChatJob number ->
            "async_atchat_" ++ String.fromInt number

        AtChatShieldJob upload ->
            "async_atchatshield_" ++ String.fromInt upload

        RedditJob picture ->
            "async_reddit_" ++ Reddit.requestIdToString picture

        GameBoyJob picture ->
            "async_gameboy_" ++ GameBoy.requestIdToString picture

        DoomJob number ->
            "async_doom_" ++ String.fromInt number

        ChessJob job ->
            "async_" ++ Chess.Computer.jobIdToString job

        GoGameJob (GoGame.Types.JobId number) ->
            "async_gogame_" ++ String.fromInt number

        BlogsJob picture ->
            "async_blogs_" ++ Blogs.requestIdToString picture

        WikipediaJob picture ->
            "async_wikipedia_" ++ Wikipedia.requestIdToString picture

        SavePictureJob number ->
            "async_savepicture_" ++ String.fromInt number

        ZoomPictureJob number ->
            "async_zoompicture_" ++ String.fromInt number

        SyncthingListJob number ->
            "async_syncthinglist_" ++ String.fromInt number

        SyncthingFileJob number ->
            "async_syncthingfile_" ++ String.fromInt number


{-| A worker's answer, or why there is none.
-}
asyncAnswered : String -> Result String Workers.Answer -> Model -> ( Model, List Effect )
asyncAnswered id result model =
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
                                    Json.Encode.object
                                        [ ( "count", Json.Encode.int answer.count )
                                        , ( "sum", Json.Encode.int answer.sum )
                                        ]

                                Ok (Workers.TypeChecked _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a type check's answer" ) ]

                                Ok (Workers.TypeCheckedRules _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a type check's answer" ) ]

                                Ok (Workers.PictureDecoded _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a picture's answer" ) ]

                                Ok (Workers.ChessMoved _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a chess move's answer" ) ]

                                Ok (Workers.GoAnalysed _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a Go analysis's answer" ) ]

                                Ok (Workers.ShieldedFile _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "an encrypted file" ) ]

                                Ok (Workers.StudiedPicture _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a chess move's answer" ) ]

                                Ok (Workers.SyncthingListRead _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a chess move's answer" ) ]

                                Ok (Workers.SyncthingFileRead _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a chess move's answer" ) ]

                                Ok (Workers.WadUnpacked _) ->
                                    Json.Encode.object [ ( "error", Json.Encode.string "a WAD" ) ]

                                Err error ->
                                    Json.Encode.object [ ( "error", Json.Encode.string error ) ]
                            )
                    )
              ]
            )

        Just (TypeCheckJob job) ->
            let
                typeChecked : Result String TypeCheck.Run.Checked -> TypeCheck.TypeCheckCache
                typeChecked checked =
                    Code.typeCheckAnswer job checked model.uiState model.code model.typeCheck
            in
            ( { model
                | typeCheck =
                    case result of
                        Ok (Workers.TypeChecked checked) ->
                            typeChecked (Ok checked)

                        Ok (Workers.TypeCheckedRules checked) ->
                            Code.rulesAnswer job (Ok checked) model.typeCheck

                        Ok (Workers.SelfTestDone _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.PictureDecoded _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.ChessMoved _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.GoAnalysed _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.ShieldedFile _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.StudiedPicture _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.WadUnpacked _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.SyncthingListRead _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Ok (Workers.SyncthingFileRead _) ->
                            typeChecked (Err "the answer wasn't a type check's")

                        Err error ->
                            typeChecked (Err error)
              }
            , []
            )

        Just (RedditJob picture) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    ( { model | reddit = Reddit.gotPicture picture decoded model.reddit }, [] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    -- The picture is shown as its description, and fetched again by Refresh.
                    ( { model | reddit = Reddit.gotPicture picture (Err error) model.reddit }
                    , [ asyncBug id error ]
                    )

        Just (DoomJob number) ->
            let
                got : Result String Bytes -> List Effect -> ( Model, List Effect )
                got wad bugs =
                    ( { model | doom = Doom.gotWad number wad model.doom }, bugs )

                wrongAnswer : ( Model, List Effect )
                wrongAnswer =
                    got (Err "it couldn't be unpacked.") [ asyncBug id "the answer wasn't a WAD" ]
            in
            case result of
                Ok (Workers.WadUnpacked wad) ->
                    got wad []

                Ok (Workers.SelfTestDone _) ->
                    wrongAnswer

                Ok (Workers.TypeChecked _) ->
                    wrongAnswer

                Ok (Workers.TypeCheckedRules _) ->
                    wrongAnswer

                Ok (Workers.PictureDecoded _) ->
                    wrongAnswer

                Ok (Workers.StudiedPicture _) ->
                    wrongAnswer

                Ok (Workers.ChessMoved _) ->
                    wrongAnswer

                Ok (Workers.ShieldedFile _) ->
                    wrongAnswer

                Ok (Workers.GoAnalysed _) ->
                    wrongAnswer

                Ok (Workers.SyncthingListRead _) ->
                    wrongAnswer

                Ok (Workers.SyncthingFileRead _) ->
                    wrongAnswer

                Err error ->
                    got (Err "it couldn't be unpacked.") [ asyncBug id error ]

        Just (GameBoyJob picture) ->
            let
                got : Result String WebViewer.Picture.Picture -> List Effect -> ( Model, List Effect )
                got decoded bugs =
                    let
                        ( gameBoy, effects ) =
                            GameBoy.gotPicture picture decoded model.gameBoy
                    in
                    ( { model | gameBoy = gameBoy }, bugs ++ List.map gameBoyEffect effects )

                wrongAnswer : ( Model, List Effect )
                wrongAnswer =
                    got (Err "not a picture") [ asyncBug id "the answer wasn't a picture's" ]
            in
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    got decoded []

                Ok (Workers.SelfTestDone _) ->
                    wrongAnswer

                Ok (Workers.TypeChecked _) ->
                    wrongAnswer

                Ok (Workers.TypeCheckedRules _) ->
                    wrongAnswer

                Ok (Workers.ChessMoved _) ->
                    wrongAnswer

                Ok (Workers.GoAnalysed _) ->
                    wrongAnswer

                Ok (Workers.ShieldedFile _) ->
                    wrongAnswer

                Ok (Workers.StudiedPicture _) ->
                    wrongAnswer

                Ok (Workers.WadUnpacked _) ->
                    wrongAnswer

                Ok (Workers.SyncthingListRead _) ->
                    wrongAnswer

                Ok (Workers.SyncthingFileRead _) ->
                    wrongAnswer

                Err error ->
                    got (Err error) [ asyncBug id error ]

        Just (WorldMapJob tile) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    ( { model | worldMap = WorldMap.gotTile tile decoded model.worldMap }, [] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    ( { model | worldMap = WorldMap.gotTile tile (Err error) model.worldMap }, [ asyncBug id error ] )

        Just (AtChatShieldJob upload) ->
            let
                wrong : Result String (Maybe (LargeData Bytes))
                wrong =
                    Err "the answer wasn't an encrypted file"

                shielded : Result String (Maybe (LargeData Bytes))
                shielded =
                    case result of
                        Ok (Workers.ShieldedFile file) ->
                            Ok (Maybe.map LargeData.set file)

                        Ok (Workers.SelfTestDone _) ->
                            wrong

                        Ok (Workers.TypeChecked _) ->
                            wrong

                        Ok (Workers.TypeCheckedRules _) ->
                            wrong

                        Ok (Workers.PictureDecoded _) ->
                            wrong

                        Ok (Workers.StudiedPicture _) ->
                            wrong

                        Ok (Workers.WadUnpacked _) ->
                            wrong

                        Ok (Workers.SyncthingListRead _) ->
                            wrong

                        Ok (Workers.SyncthingFileRead _) ->
                            wrong

                        Ok (Workers.ChessMoved _) ->
                            wrong

                        Ok (Workers.GoAnalysed _) ->
                            wrong

                        Err error ->
                            Err error

                ( atChat, outMsg ) =
                    AtChat.gotShieldedFile upload (Result.withDefault Nothing shielded) model.atChat

                ( model2, effects ) =
                    (atChatApp model).perform outMsg { model | atChat = atChat }
            in
            ( model2
            , case shielded of
                Ok _ ->
                    effects

                Err error ->
                    asyncBug id error :: effects
            )

        Just (AtChatJob number) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    let
                        ( atChat, outMsg ) =
                            AtChat.gotPicture number decoded model.atChat
                    in
                    (atChatApp model).perform outMsg { model | atChat = atChat }

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    let
                        ( atChat, outMsg ) =
                            AtChat.gotPicture number (Err error) model.atChat
                    in
                    (atChatApp model).perform outMsg { model | atChat = atChat }
                        |> Tuple.mapSecond ((::) (asyncBug id error))

        Just (BlueskyJob picture) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    ( { model | bluesky = Bluesky.gotPicture picture decoded model.bluesky }, [] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    -- The picture is shown as its description, and fetched again by Refresh.
                    ( { model | bluesky = Bluesky.gotPicture picture (Err error) model.bluesky }
                    , [ asyncBug id error ]
                    )

        Just (YouTubeJob picture) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    ( { model | youTube = YouTube.gotPicture picture decoded model.youTube }, [] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    -- Its place stays empty, and Refresh fetches it again.
                    ( { model | youTube = YouTube.gotPicture picture (Err error) model.youTube }
                    , [ asyncBug id error ]
                    )

        Just (WebViewerJob picture) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    ( { model | webViewer = WebViewer.gotPicture picture decoded model.webViewer }, [] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    ( model, [ asyncBug id error ] )

        Just (ChessJob job) ->
            case result of
                Ok (Workers.ChessMoved move) ->
                    ( { model | chess = Chess.computerMoved job move model.chess }, [] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.PictureDecoded _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a chess move" ] )

                Err error ->
                    ( model, [ asyncBug id error ] )

        Just (GoGameJob job) ->
            case result of
                Ok (Workers.GoAnalysed analysis) ->
                    goGameAnswered job analysis model

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.PictureDecoded _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a Go analysis" ] )

                Err error ->
                    goGameAnswered job Nothing model
                        |> Tuple.mapSecond (\effects -> asyncBug id error :: effects)

        Just (ZoomPictureJob number) ->
            let
                ( pictureZoom, effects ) =
                    case result of
                        Ok (Workers.PictureDecoded decoded) ->
                            PictureZoom.gotDecoded number decoded model.pictureZoom
                                |> Tuple.mapSecond (List.map pictureZoomEffect)

                        Ok (Workers.SelfTestDone _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.TypeChecked _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.TypeCheckedRules _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.StudiedPicture _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.WadUnpacked _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.SyncthingListRead _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.SyncthingFileRead _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.ChessMoved _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.GoAnalysed _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Ok (Workers.ShieldedFile _) ->
                            ( model.pictureZoom, [ asyncBug id "the answer wasn't a picture's" ] )

                        Err error ->
                            PictureZoom.gotDecoded number (Err error) model.pictureZoom
                                |> Tuple.mapSecond (\more -> asyncBug id error :: List.map pictureZoomEffect more)
            in
            ( { model | pictureZoom = pictureZoom }, effects )

        Just (SavePictureJob number) ->
            let
                studied : Result String WebViewer.Picture.Studied -> ( Model, List Effect )
                studied answer =
                    let
                        ( savedPictures, effects, maybeSaved ) =
                            SavedPictures.gotStudied
                                (Maybe.withDefault (Time.millisToPosix 0) model.time)
                                number
                                answer
                                model.savedPictures

                        withSaved : Model
                        withSaved =
                            { model | savedPictures = savedPictures }

                        ( model2, syncthingEffects ) =
                            (case maybeSaved of
                                Just saved ->
                                    addMedia (MediaViewer.SavedPicture saved) withSaved

                                Nothing ->
                                    withSaved
                            )
                                |> tellSyncthing (Result.map (\_ -> ()) answer)
                    in
                    ( model2, List.map savedPicturesEffect effects ++ syncthingEffects )

                -- If the picture is one of its files.
                tellSyncthing : Result String () -> Model -> ( Model, List Effect )
                tellSyncthing outcome model2 =
                    case SavedPictures.addressOf number model.savedPictures of
                        Just address ->
                            Syncthing.pictureStudied (timeMillis model2) address outcome model2.syncthing
                                |> syncthingActions model2

                        Nothing ->
                            ( model2, [] )
            in
            case result of
                Ok (Workers.StudiedPicture answer) ->
                    studied answer

                Ok (Workers.PictureDecoded _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Err error ->
                    -- The full-size file may be too much for the worker's memory: the
                    -- small one is tried next.
                    studied (Err error)
                        |> Tuple.mapSecond (\effects -> asyncBug id error :: effects)

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a saved picture's" ] )

        Just (SyncthingListJob number) ->
            let
                read : Result String Syncthing.Protocol.FileList -> ( Model, List Effect )
                read answer =
                    Syncthing.listRead (timeMillis model) (Syncthing.ListNumber number) answer model.syncthing
                        |> syncthingActions model
            in
            case result of
                Ok (Workers.SyncthingListRead maybeList) ->
                    read (Result.fromMaybe "it is broken" maybeList)

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.PictureDecoded _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a list of files" ] )

                Err error ->
                    read (Err error) |> Tuple.mapSecond (\effects -> asyncBug id error :: effects)

        Just (SyncthingFileJob number) ->
            let
                read : Result String Workers.SyncthingFile -> ( Model, List Effect )
                read answer =
                    let
                        syncthing :
                            { model : Syncthing.Model
                            , file : Maybe Syncthing.File
                            , actions : List Syncthing.Action
                            }
                        syncthing =
                            Syncthing.fileRead
                                (timeMillis model)
                                (Syncthing.FileNumber number)
                                (Result.map (\_ -> ()) answer)
                                model.syncthing

                        given : Model
                        given =
                            case ( syncthing.file, answer ) of
                                ( Just file, Ok content ) ->
                                    addSyncthingFile file content model

                                ( Just _, Err _ ) ->
                                    model

                                ( Nothing, _ ) ->
                                    model
                    in
                    syncthingActions given ( syncthing.model, syncthing.actions )
            in
            case result of
                Ok (Workers.SyncthingFileRead answer) ->
                    read answer

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.PictureDecoded _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a file's" ] )

                Err error ->
                    read (Err error) |> Tuple.mapSecond (\effects -> asyncBug id error :: effects)

        Just (WikipediaJob picture) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    ( { model | wikipedia = Wikipedia.gotPicture picture decoded model.wikipedia }, [] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    ( model, [ asyncBug id error ] )

        Just (BlogsJob picture) ->
            case result of
                Ok (Workers.PictureDecoded decoded) ->
                    ( { model | blogs = Blogs.gotPicture picture decoded model.blogs }, [] )

                Ok (Workers.SelfTestDone _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeChecked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.TypeCheckedRules _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ChessMoved _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.GoAnalysed _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.ShieldedFile _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.StudiedPicture _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.WadUnpacked _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingListRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Ok (Workers.SyncthingFileRead _) ->
                    ( model, [ asyncBug id "the answer wasn't a picture's" ] )

                Err error ->
                    ( model, [ asyncBug id error ] )

        Nothing ->
            ( model, [] )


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

        "async" :: "worldMap" :: rest ->
            WorldMap.stringToRequestId rest |> Maybe.map WorldMapJob

        "async" :: "bluesky" :: rest ->
            Bluesky.stringToRequestId rest |> Maybe.map BlueskyJob

        "async" :: "youTube" :: rest ->
            YouTube.stringToRequestId rest |> Maybe.map YouTubeJob

        [ "async", "atchat", number ] ->
            String.toInt number |> Maybe.map AtChatJob

        [ "async", "atchatshield", upload ] ->
            String.toInt upload |> Maybe.map AtChatShieldJob

        "async" :: "reddit" :: rest ->
            Reddit.stringToRequestId rest |> Maybe.map RedditJob

        "async" :: "gameboy" :: rest ->
            GameBoy.stringToRequestId rest |> Maybe.map GameBoyJob

        [ "async", "doom", number ] ->
            String.toInt number |> Maybe.map DoomJob

        [ "async", "chess", n ] ->
            Just (ChessJob (Chess.Computer.jobId ("chess_" ++ n)))

        [ "async", "gogame", number ] ->
            String.toInt number |> Maybe.map (\n -> GoGameJob (GoGame.Types.JobId n))

        [ "async", "savepicture", number ] ->
            String.toInt number |> Maybe.map SavePictureJob

        [ "async", "zoompicture", number ] ->
            String.toInt number |> Maybe.map ZoomPictureJob

        [ "async", "syncthinglist", number ] ->
            String.toInt number |> Maybe.map SyncthingListJob

        [ "async", "syncthingfile", number ] ->
            String.toInt number |> Maybe.map SyncthingFileJob

        "async" :: "wikipedia" :: rest ->
            Wikipedia.stringToRequestId rest |> Maybe.map WikipediaJob

        "async" :: "blogs" :: rest ->
            Blogs.stringToRequestId rest |> Maybe.map BlogsJob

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
            Async.run
                (asyncRequestIdToString (WebViewerJob request))
                (Workers.DecodePicture WebViewer.Picture.maxSize body)


{-| The wall clock in milliseconds, 0 before the host has said it.
-}
timeMillis : Model -> Int
timeMillis model =
    Maybe.map Time.posixToMillis model.time |> Maybe.withDefault 0


httpGet : HttpRequestId -> String -> Effect
httpGet id url =
    Effect.Http
        { id = httpRequestIdToString id
        , method = "GET"
        , url = url
        , headers = []
        , body = Effect.noBody
        , timeoutMs = Just (Duration.seconds 30)
        , maxBytes = Nothing
        }


type HttpRequestId
    = GeoRequest
    | ForecastRequest
    | NewsRequest
    | HackerNewsRequest HackerNews.HttpRequestId
    | WebViewerRequest WebViewer.RequestId
    | BlueskyRequest Bluesky.RequestId
    | YouTubeRequest YouTube.RequestId
    | AtChatPictureRequest Int
      -- A file sent to at-chat's server, by its upload's number.
    | AtChatUploadRequest Int
    | WorldMapRequest WorldMap.RequestId
    | RedditRequest Reddit.RequestId
    | BlogsRequest Blogs.RequestId
    | WikipediaRequest Wikipedia.RequestId
      -- A picture to fill a window (PictureZoom.elm).
    | ZoomPictureRequest Int
      -- A picture being saved (SavedPictures.elm).
    | SavePictureRequest Int
    | GameBoyRequest GameBoy.RequestId
      -- A game for the Doom app, by the download's number.
    | DoomRequest Int
    | MusicRequest Music.RequestId
    | VideoRequest Int
      -- The Code app's commits (Code.GitHub.requestId).
    | CodeRequest Int
      -- Whether the deployed builds have the commit the Code app pushed (Code.GitHub.containsCheck).
    | CodeDeployedCheck
      -- What a commit changed (Git.detailRequestId), and the texts of the changed modules
      -- in the commit the uncommitted changes are on top of.
    | GitDetailRequest Git.CommitHash.CommitHash
    | GitBaseRequest Int Int
    | GitTreeRequest Int
    | GitFileRequest Int Int
      -- The Git app's commits: which refresh, and which branch of it.
    | GitRequest Int Int
      -- The Chess app's (Chess.httpResponse), by its tag.
    | ChessRequest String
      -- One of the Calendar app's online calendars, by its link's id.
    | CalendarRequest Calendar.LinkId.LinkId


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

        WorldMapRequest request2 ->
            "worldMap_" ++ WorldMap.requestIdToString request2

        BlueskyRequest request2 ->
            "bluesky_" ++ Bluesky.requestIdToString request2

        YouTubeRequest request2 ->
            "youTube_" ++ YouTube.requestIdToString request2

        AtChatPictureRequest number ->
            "atchat_picture_" ++ String.fromInt number

        AtChatUploadRequest upload ->
            "atchat_upload_" ++ String.fromInt upload

        RedditRequest request2 ->
            "reddit_" ++ Reddit.requestIdToString request2

        WikipediaRequest request2 ->
            "wikipedia_" ++ Wikipedia.requestIdToString request2

        SavePictureRequest number ->
            "savepicture_" ++ String.fromInt number

        ZoomPictureRequest number ->
            "zoompicture_" ++ String.fromInt number

        BlogsRequest request2 ->
            "blogs_" ++ Blogs.requestIdToString request2

        GameBoyRequest request2 ->
            "gameboy_" ++ GameBoy.requestIdToString request2

        DoomRequest number ->
            "doom_" ++ String.fromInt number

        MusicRequest request2 ->
            "music_" ++ Music.requestIdToString request2

        VideoRequest number ->
            "video_" ++ String.fromInt number

        CodeRequest n ->
            Code.GitHub.requestId n

        CodeDeployedCheck ->
            Code.GitHub.containsCheckId

        GitDetailRequest sha ->
            Git.detailRequestId sha

        GitBaseRequest generation i ->
            Git.baseRequestId generation i

        GitTreeRequest generation ->
            Git.checkoutTreeRequestId generation

        GitFileRequest generation i ->
            Git.checkoutFileRequestId generation i

        GitRequest generation i ->
            Git.requestId generation i

        ChessRequest tag ->
            "chess_" ++ tag

        CalendarRequest linkId ->
            "calendar_" ++ String.fromInt (Calendar.LinkId.toInt linkId)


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

        "bluesky" :: rest ->
            Bluesky.stringToRequestId rest |> Maybe.map BlueskyRequest

        "youTube" :: rest ->
            YouTube.stringToRequestId rest |> Maybe.map YouTubeRequest

        [ "atchat", "picture", number ] ->
            String.toInt number |> Maybe.map AtChatPictureRequest

        [ "atchat", "upload", upload ] ->
            String.toInt upload |> Maybe.map AtChatUploadRequest

        "worldMap" :: rest ->
            WorldMap.stringToRequestId rest |> Maybe.map WorldMapRequest

        "reddit" :: rest ->
            Reddit.stringToRequestId rest |> Maybe.map RedditRequest

        [ "savepicture", number ] ->
            String.toInt number |> Maybe.map SavePictureRequest

        [ "zoompicture", number ] ->
            String.toInt number |> Maybe.map ZoomPictureRequest

        "wikipedia" :: rest ->
            Wikipedia.stringToRequestId rest |> Maybe.map WikipediaRequest

        [ "music", rest ] ->
            Music.stringToRequestId rest |> Maybe.map MusicRequest

        [ "video", number ] ->
            String.toInt number |> Maybe.map VideoRequest

        [ "calendar", number ] ->
            String.toInt number |> Maybe.map (\id -> CalendarRequest (Calendar.LinkId.fromInt id))

        "blogs" :: rest ->
            Blogs.stringToRequestId rest |> Maybe.map BlogsRequest

        "gameboy" :: rest ->
            GameBoy.stringToRequestId rest |> Maybe.map GameBoyRequest

        [ "doom", number ] ->
            String.toInt number |> Maybe.map DoomRequest

        [ "code", n ] ->
            String.toInt n |> Maybe.map CodeRequest

        [ "codecheck" ] ->
            Just CodeDeployedCheck

        [ "chess", tag ] ->
            Just (ChessRequest tag)

        [ "gitdetail", sha ] ->
            Just (GitDetailRequest (Git.CommitHash.fromString sha))

        [ "gitbase", generation, i ] ->
            Maybe.map2 GitBaseRequest (String.toInt generation) (String.toInt i)

        [ "gittree", generation ] ->
            Maybe.map GitTreeRequest (String.toInt generation)

        [ "gitfile", generation, i ] ->
            Maybe.map2 GitFileRequest (String.toInt generation) (String.toInt i)

        [ "git", generation, i ] ->
            Maybe.map2 GitRequest (String.toInt generation) (String.toInt i)

        _ ->
            Nothing


{-| Once the Git app has all of a commit's modules (its "Go to this commit"), the Code
app takes them as its edits, to build with Build and run.
-}
takeCheckout : Model -> ( Model, List Effect )
takeCheckout model =
    case Git.checkedOut model.git of
        Just { sha, files, forStash } ->
            let
                ( checkedOut, uiState ) =
                    case forStash of
                        Just id ->
                            Code.applyStashOn id files model.uiState model.code

                        Nothing ->
                            Code.checkoutCommit sha files model.uiState model.code

                code =
                    Code.withPictures (drawingEntries model) checkedOut
            in
            openCodeEditor
                { model
                    | git = Git.clearCheckout model.git
                    , code = code
                    , uiState = Code.reloadShown uiState code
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


{-| Opens the picture a function of Assets.Drawings draws, in Paint or the Vector editor (whichever
saved it), which then list where code uses it. Nothing if neither has it saved.
-}
openDrawing : String -> Model -> Maybe ( Model, List Effect )
openDrawing function model =
    let
        named : Drawing.Kind -> Maybe String
        named kind =
            listedDrawings kind model
                |> List.filter (\picture -> Drawing.identifier picture.name == function)
                |> List.head
                |> Maybe.map .name
    in
    case ( named Drawing.Painted, named Drawing.Vector ) of
        ( Just name, _ ) ->
            let
                ( opened, openEffects ) =
                    openApp UiId.PaintApp (mouseDisplay model) model

                ( shown, effects ) =
                    elementApp (paintApp opened) Clicked (Paint.Types.SavedButton name) opened
            in
            Just ( shown, openEffects ++ effects )

        ( Nothing, Just name ) ->
            let
                ( opened, openEffects ) =
                    openApp UiId.VectorEditorApp (mouseDisplay model) model

                ( shown, effects ) =
                    elementApp (vectorEditorApp opened) Clicked (VectorEditor.Types.SavedButton name) opened
            in
            Just ( shown, openEffects ++ effects )

        ( Nothing, Nothing ) ->
            Nothing


{-| Shows a place where the open picture is used, in the Code app.
-}
openUsage : Drawing.Kind -> Int -> Model -> ( Model, List Effect )
openUsage kind index model =
    case
        shownDrawing kind model
            |> Maybe.andThen
                (\name ->
                    Code.drawingUsages (Drawing.identifier name) (Code.filesOf model.code)
                        |> List.drop index
                        |> List.head
                )
    of
        Just usage ->
            let
                ( opened, effects ) =
                    openApp UiId.CodeApp (mouseDisplay model) (showCodeEditor model)

                ( code, uiState ) =
                    Code.goToUsage (appUiSize UiId.CodeApp opened) usage opened.uiState opened.code
            in
            ( { opened | code = code, uiState = uiState }, effects )

        Nothing ->
            ( model, [] )


{-| The box of where code uses a picture, found only when the picture or the code changes.
-}
usagesBox : Drawing.Kind -> String -> Code.Types.Files -> Ui.Element UiId
usagesBox kind name files =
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
        , found = Code.drawingUsages (Drawing.identifier name) files
        }


{-| The picture an editor has "open": the one saved under the name in its name box (opening
a saved picture puts its name there, and so does Save), if there is one.
-}
shownDrawing : Drawing.Kind -> Model -> Maybe String
shownDrawing kind model =
    let
        nameId : UiId
        nameId =
            case kind of
                Drawing.Painted ->
                    UiId.Paint Paint.Types.NameInput

                Drawing.Vector ->
                    UiId.VectorEditor VectorEditor.Types.NameInput

        typed : String
        typed =
            String.trim (Ui.getTextInput nameId model.uiState |> .current |> .text)
    in
    if List.any (\picture -> picture.name == typed) (listedDrawings kind model) then
        Just typed

    else
        Nothing


{-| The pictures an editor of this kind lists.
-}
listedDrawings : Drawing.Kind -> Model -> List Drawing.Listed
listedDrawings kind model =
    let
        ( saved, elsewhere ) =
            case kind of
                Drawing.Painted ->
                    ( model.paint.saved, model.vectorEditor.saved )

                Drawing.Vector ->
                    ( model.vectorEditor.saved, model.paint.saved )
    in
    Drawing.listed kind
        { saved = saved
        , elsewhere = elsewhere
        , assets = Drawing.builtIn
        , current = Code.currentDrawings model.code
        , head = Code.headDrawings model.code
        }


{-| What an editor's view needs of the pictures: `deleting` is the one whose delete button was
pressed once.
-}
editorPictures : Drawing.Kind -> Maybe String -> Model -> { listed : List Drawing.Listed, deletingUsed : Bool }
editorPictures kind deleting model =
    { listed = listedDrawings kind model
    , deletingUsed =
        case deleting of
            Just name ->
                Code.drawingUsed (Drawing.identifier name) model.code

            Nothing ->
                False
    }


{-| An editor deleted the picture with this name: Assets.Drawings has it no longer, so the next
commit takes its file out of elm/assets. (A picture of the same function name that the other
editor saved takes its place.)
-}
deletedDrawing : String -> Model -> Model
deletedDrawing name model =
    let
        function : String
        function =
            Drawing.identifier name
    in
    showDrawings
        (\entries ->
            List.take 1 (List.filter (\entry -> entry.function == function) (drawingEntries model))
                ++ List.filter (\entry -> entry.function /= function) entries
        )
        model


{-| Goes back to the picture as the last commit has it.
-}
revertDrawing : String -> Model -> Model
revertDrawing name model =
    let
        function : String
        function =
            Drawing.identifier name
    in
    case List.filter (\entry -> entry.function == function) (Code.headDrawings model.code) of
        committed :: _ ->
            let
                keep : List Drawing.Saved -> List Drawing.Saved
                keep =
                    List.filter (\saved -> Drawing.identifier saved.name /= function || saved.key == committed.key)

                paint =
                    model.paint

                vectorEditor =
                    model.vectorEditor
            in
            showDrawings (Drawing.withSaved committed)
                { model
                    | paint = { paint | saved = keep paint.saved }
                    , vectorEditor = { vectorEditor | saved = keep vectorEditor.saved }
                }

        [] ->
            model


{-| Changes the pictures of Assets.Drawings, and shows it again if the Code app is open on it.
-}
showDrawings : (List Drawing.Entry -> List Drawing.Entry) -> Model -> Model
showDrawings change model =
    let
        code : Code.Model
        code =
            Code.changeDrawings change model.code
    in
    { model | code = code, uiState = Code.reloadShown model.uiState code }


{-| What an editor of this kind lists: where code uses the picture it has open.
-}
shownUsages : Drawing.Kind -> Model -> Maybe (Ui.Element UiId)
shownUsages kind model =
    shownDrawing kind model
        |> Maybe.map (\name -> Ui.lazy3 model.lazyCache usagesBox kind name (Code.filesOf model.code))


{-| The pictures saved in Paint and the Vector editor, as Assets.Drawings has them.
-}
drawingEntries : Model -> List Drawing.Entry
drawingEntries model =
    List.map (Drawing.entryOf Drawing.Painted) (Drawing.firstByName model.paint.saved)
        ++ List.map (Drawing.entryOf Drawing.Vector) (Drawing.firstByName model.vectorEditor.saved)


{-| After Paint or the Vector editor saved or deleted pictures (`before` to `after`): the
module Assets.Drawings has a function for each saved one (Code.changeDrawings), and the Code app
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
        in
        showDrawings change model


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


{-| The mouse moved with its button down after going down in the text box `focus` (with one line, or the
Code app's), at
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
                        Network.passwordId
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
                                |> Ui.TextInputState
                                |> Just
                        )
                        model.uiState
            }

        UiId.Editor Editor.Types.Input ->
            -- Boxes with many lines are `dragSelectMultiline`'s.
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

        UiId.Network Network.Types.ForgetButton ->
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

        UiId.NotificationButton _ ->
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

        UiId.OlderSoundDriverButton ->
            model

        UiId.Calculator _ ->
            model

        UiId.TicTacToe _ ->
            model

        UiId.Editor Editor.Types.AroundText ->
            model

        UiId.Editor Editor.Types.PreviewButton ->
            model

        UiId.Editor Editor.Types.Preview ->
            model

        UiId.Editor Editor.Types.PreviewText ->
            model

        UiId.Editor Editor.Types.NameInput ->
            dragSelectSingleLine Editor.nameStyle focus mouse position model

        UiId.Editor (Editor.Types.FormattingButton _) ->
            model

        UiId.Editor Editor.Types.SaveButton ->
            model

        UiId.Editor Editor.Types.LoadButton ->
            model

        UiId.Editor Editor.Types.NewButton ->
            model

        UiId.Editor Editor.Types.FilesViewport ->
            model

        UiId.Editor (Editor.Types.FileButton _) ->
            model

        UiId.Editor (Editor.Types.DeleteButton _) ->
            model

        UiId.Editor Editor.Types.SaveChangesButton ->
            model

        UiId.Editor Editor.Types.DiscardButton ->
            model

        UiId.Editor Editor.Types.ReplaceButton ->
            model

        UiId.Editor Editor.Types.CancelButton ->
            model

        UiId.SystemInfo _ ->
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

        UiId.MediaViewer MediaViewer.Types.AddressInput ->
            dragSelectSingleLine MediaViewer.Videos.textInputStyle focus mouse position model

        UiId.MediaViewer _ ->
            model

        UiId.Paint Paint.Types.NameInput ->
            dragSelectSingleLine Paint.nameStyle focus mouse position model

        UiId.Paint Paint.Types.SizeInput ->
            dragSelectSingleLine Paint.sizeStyle focus mouse position model

        UiId.Paint _ ->
            model

        UiId.VectorEditor VectorEditor.Types.NameInput ->
            dragSelectSingleLine VectorEditor.nameStyle focus mouse position model

        UiId.VectorEditor _ ->
            model

        UiId.Install _ ->
            model

        UiId.Git _ ->
            model

        UiId.ModelViewer _ ->
            model

        UiId.MidiViewer MidiViewer.Types.SearchBox ->
            dragSelectSingleLine MidiViewer.searchStyle focus mouse position model

        UiId.MidiViewer MidiViewer.Types.TempoInput ->
            dragSelectMidi focus mouse position model

        UiId.MidiViewer MidiViewer.Types.DelayInput ->
            dragSelectMidi focus mouse position model

        UiId.MidiViewer _ ->
            model

        UiId.Chess Chess.Types.TokenBox ->
            dragSelectSingleLine Chess.tokenStyle focus mouse position model

        UiId.Chess Chess.Types.ChallengeBox ->
            dragSelectSingleLine Chess.challengeStyle focus mouse position model

        UiId.Chess (Chess.Types.Computer Chess.Types.MinutesBox) ->
            dragSelectSingleLine Chess.Computer.numberStyle focus mouse position model

        UiId.Chess (Chess.Types.Computer Chess.Types.IncrementBox) ->
            dragSelectSingleLine Chess.Computer.numberStyle focus mouse position model

        UiId.Chess _ ->
            model

        UiId.Bluesky Bluesky.Types.HandleInput ->
            dragSelectSingleLine Bluesky.textInputStyle focus mouse position model

        UiId.Bluesky _ ->
            model

        UiId.Blogs Blogs.Types.AddressInput ->
            dragSelectSingleLine (Blogs.textInputStyle (appUiSize UiId.BlogsApp model)) focus mouse position model

        UiId.Blogs _ ->
            model

        UiId.Reddit Reddit.Types.SubredditInput ->
            dragSelectSingleLine Reddit.textInputStyle focus mouse position model

        UiId.Reddit Reddit.Types.CookieInput ->
            dragSelectSingleLine Reddit.cookieStyle focus mouse position model

        UiId.Reddit _ ->
            model

        UiId.GameBoy GameBoy.Types.AddressInput ->
            dragSelectSingleLine GameBoy.textInputStyle focus mouse position model

        UiId.GameBoy GameBoy.Types.TitleInput ->
            dragSelectSingleLine GameBoy.searchStyle focus mouse position model

        UiId.GameBoy GameBoy.Types.AuthorInput ->
            dragSelectSingleLine GameBoy.searchStyle focus mouse position model

        UiId.GameBoy _ ->
            model

        UiId.WorldMap WorldMap.Types.SearchInput ->
            dragSelectSingleLine WorldMap.textInputStyle focus mouse position model

        UiId.WorldMap _ ->
            model

        UiId.Wikipedia Wikipedia.Types.SearchInput ->
            dragSelectSingleLine
                (Wikipedia.textInputStyle (appUiSize UiId.WikipediaApp model))
                focus
                mouse
                position
                model

        UiId.Wikipedia _ ->
            model

        UiId.Music Music.Types.AddressInput ->
            dragSelectSingleLine Music.textInputStyle focus mouse position model

        UiId.Music Music.Types.SearchInput ->
            dragSelectSingleLine Music.textInputStyle focus mouse position model

        UiId.Music _ ->
            model

        UiId.Spreadsheet Spreadsheet.Types.FormulaBar ->
            dragSelectSingleLine Spreadsheet.textInputStyle focus mouse position model

        UiId.Spreadsheet _ ->
            model

        UiId.Syncthing Syncthing.Types.AddressInput ->
            dragSelectSingleLine Syncthing.textInputStyle focus mouse position model

        UiId.Syncthing Syncthing.Types.SearchInput ->
            dragSelectSingleLine Syncthing.textInputStyle focus mouse position model

        UiId.Syncthing _ ->
            model

        UiId.AtChat AtChat.Types.EmailInput ->
            dragSelectSingleLine AtChat.formInputStyle focus mouse position model

        UiId.AtChat AtChat.Types.SearchInput ->
            dragSelectSingleLine
                (AtChat.searchInputStyle (AtChat.sidebarWidthFor (appUiSize UiId.AtChatApp model)))
                focus
                mouse
                position
                model

        UiId.AtChat AtChat.Types.CodeInput ->
            dragSelectSingleLine AtChat.formInputStyle focus mouse position model

        UiId.AtChat AtChat.Types.NameInput ->
            dragSelectSingleLine AtChat.formInputStyle focus mouse position model

        UiId.AtChat AtChat.Types.PrivateKeyInput ->
            dragSelectSingleLine AtChat.privateKeyInputStyle focus mouse position model

        UiId.AtChat _ ->
            model

        UiId.Replay Replay.Types.LogSearchInput ->
            dragSelectSingleLine Replay.logSearchStyle focus mouse position model

        UiId.Replay _ ->
            model

        UiId.Calendar Calendar.Types.EventInput ->
            dragSelectSingleLine Calendar.eventInputStyle focus mouse position model

        UiId.Calendar Calendar.Types.LinkInput ->
            dragSelectSingleLine Calendar.linkInputStyle focus mouse position model

        UiId.Calendar _ ->
            model

        UiId.SaveablePicture _ ->
            model

        UiId.SavePictureButton _ ->
            model

        UiId.PictureZoomOverlay ->
            model

        UiId.FilePicker _ ->
            model

        UiId.YouTube YouTube.Types.SearchInput ->
            dragSelectSingleLine YouTube.textInputStyle focus mouse position model

        UiId.YouTube _ ->
            model

        UiId.Doom Doom.Types.AddressInput ->
            dragSelectSingleLine Doom.textInputStyle focus mouse position model

        UiId.Doom _ ->
            model

        UiId.GoGame _ ->
            model

        UiId.UiSourceMapLine _ ->
            model

        UiId.Lazy _ ->
            model

        UiId.AppFrame _ ->
            model

        UiId.AppListOverlay ->
            model

        UiId.AppListText ->
            model

        UiId.AppListChooseKey ->
            model

        UiId.AppListPanel ->
            model

        UiId.WindowCloseButton _ ->
            model

        UiId.WindowCloseOthersButton _ ->
            model

        UiId.WindowMuteButton _ ->
            model

        UiId.WindowVolumeSlider _ ->
            model

        UiId.AppListStart _ ->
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


cursorColor : Model -> Color
cursorColor model =
    if model.pressed then
        Color.focusedUiColor

    else
        Color.white


{-| How long the cursor stays over a video that plays after it moved: as long as YouTube's controls.
-}
cursorShownFor : Duration
cursorShownFor =
    Duration.seconds 2


isVideoPlayingAt : UiId -> Model -> Bool
isVideoPlayingAt uiId model =
    case uiId of
        UiId.YouTube id ->
            YouTube.isPlayingAt id model.youTube

        UiId.MediaViewer id ->
            MediaViewer.isPlayingAt id model.mediaViewer

        _ ->
            False


{-| The mouse cursor's shape: a crosshair while picking what to screenshot, otherwise
whatever the UI under the mouse asks for (`Ui.cursorAt`). `uis` is each display's UI, as
`draw` built them.
-}
cursorShape : Model -> List ( Display, Ui.Element UiId ) -> Cursor
cursorShape model uis =
    if model.pointerCaptured then
        Cursor.Hidden

    else if isPickingColor model then
        Cursor.Crosshair

    else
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
                    let
                        mouse : Coord Units.UiPixels
                        mouse =
                            uiMouseOn display (mousePosition model)
                    in
                    if model.ctrl && Ui.textUnder model.uiState mouse ui /= Nothing then
                        -- A click puts a cursor in it (`ctrlClickText`).
                        Cursor.Text

                    else
                        case Ui.hoverIdOnly model.uiState mouse ui of
                            ( UiId.SaveablePicture _, _ ) :: _ ->
                                -- A click zooms it.
                                Cursor.Pointer

                            ( UiId.AsciiCollab AsciiCollab.Types.GridArea, _ ) :: _ ->
                                AsciiCollab.mouseCursor (appUiSize UiId.AsciiCollabApp model) model.asciiCollab

                            ( id, _ ) :: _ ->
                                if
                                    isVideoPlayingAt id model
                                        && (model.uiState.mouseStill.seconds
                                                |> Quantity.greaterThanOrEqualTo cursorShownFor
                                           )
                                then
                                    Cursor.Hidden

                                else
                                    Ui.cursorAt model.uiState mouse ui

                            [] ->
                                Cursor.Arrow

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
        (case model.textCursor of
            Just textCursor ->
                if textCursor.display == display.id then
                    Ui.withTextCursor model.uiState textCursor.cursor ui

                else
                    ui

            Nothing ->
                ui
        )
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
                Just
                    (Ui.bottomRight
                        { size = Display.uiSize display }
                        (uiSourceMapList
                            (Code.wrongSourceLinks model.uiState model.code clicked.sources)
                            clicked.sources
                        )
                    )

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
Code app there. Those that would open the wrong place (`wrong`, one for each source, see
Code.wrongSourceLinks) are marked, with a warning under the list.
-}
uiSourceMapList : List Bool -> List Ui.Source -> Ui.Element UiId
uiSourceMapList wrong sources =
    let
        shown : List Ui.Source
        shown =
            List.take uiSourceMapLines sources

        functionWidth : Int
        functionWidth =
            List.map (\source -> String.length source.function) shown |> List.maximum |> Maybe.withDefault 0

        lines : List String
        lines =
            List.map2
                (\isWrong source ->
                    String.padRight (functionWidth + 5) ' ' ("Ui." ++ source.function)
                        ++ source.module_
                        ++ ":"
                        ++ String.fromInt source.line
                        ++ (if isWrong then
                                " *"

                            else
                                ""
                           )
                )
                wrong
                shown

        warning : List (Ui.Element UiId)
        warning =
            if List.any identity (List.take uiSourceMapLines wrong) then
                [ Ui.colorText Color.errorColor "* The Code app's code differs from the running program's here,"
                , Ui.colorText Color.errorColor "  so these links open the wrong line."
                ]

            else
                []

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
                ++ warning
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
            openCodeEditor model

        ( code, uiState ) =
            Code.goToLine (appUiSize UiId.CodeApp opened) source.module_ source.line opened.uiState opened.code
    in
    ( { opened | code = code, uiState = uiState, showUiBorders = False, uiSourceMap = Nothing }, effects )


{-| Closing a laptop's lid puts it to sleep, unless a screen other than its own is
connected: then the laptop is likely used closed, on a desk with that screen. Opening
the lid wakes it (the firmware does that), so nothing needs doing then. The calendar's next
reminder wakes it too, for a few seconds.
-}
lidEffects : Bool -> Model -> List Effect
lidEffects closed model =
    if closed && noOtherScreen model then
        [ Effect.Power (Effect.Sleep { wakeAt = nextReminderAt model }) ]

    else
        []


{-| Whether nothing can be seen with the lid closed.
-}
noOtherScreen : Model -> Bool
noOtherScreen model =
    List.all Display.builtIn model.displays


{-| When the calendar's next reminder is due. From a minute ago, as one due just now may not
have been given yet (they are looked for once a second); those given don't count.
-}
nextReminderAt : Model -> Maybe Time.Posix
nextReminderAt model =
    Maybe.andThen
        (\time ->
            Calendar.nextReminder
                (Duration.subtractFrom time Duration.minute)
                { utcOffsetMinutes = model.utcOffsetMinutes, timeZone = model.timeZone }
                model.calendar
        )
        model.time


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


{-| Where the mouse is in an app's window, in UI pixels from its top left corner, if it is over it.
-}
mouseInWindow : UiId.App -> Model -> Maybe (Coord Units.UiPixels)
mouseInWindow app model =
    case windowUnderMouse model of
        Just ( under, mouse ) ->
            if under == app then
                Just mouse

            else
                Nothing

        Nothing ->
            Nothing


{-| The app whose window the mouse is over, and where it is in it.
-}
windowUnderMouse : Model -> Maybe ( UiId.App, Coord Units.UiPixels )
windowUnderMouse model =
    if model.showAppList then
        -- The list of apps is over the windows.
        Nothing

    else
        let
            mouse : Coord Units.UiPixels
            mouse =
                uiMouse model
        in
        List.filter (\( _, bounds ) -> Bounds.contains mouse bounds) (windows model (mouseDisplay model))
            |> List.head
            |> Maybe.map (\( app, bounds ) -> ( app, Coord.minus bounds.topLeft mouse ))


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


{-| The window the mouse is over, if a zoomed picture has it: its size, and where the mouse is in it.
-}
zoomUnderMouse : Model -> Maybe { window : Coord Units.UiPixels, mouse : Coord Units.UiPixels }
zoomUnderMouse model =
    case windowUnderMouse model of
        Just ( app, mouse ) ->
            if PictureZoom.holding app model.pictureZoom then
                Just { window = appUiSize app model, mouse = mouse }

            else
                Nothing

        Nothing ->
            Nothing


{-| The mouse moved from where `before` has it to where `after` has it: moves a zoomed picture
being dragged with it.
-}
dragZoom : Model -> Model -> Model
dragZoom before after =
    case after.pictureZoom.zoom of
        Just zoom ->
            let
                display : Display
                display =
                    displayOf zoom.app after
            in
            { after
                | pictureZoom =
                    PictureZoom.dragged
                        (appUiSize zoom.app after)
                        (Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse))
                        after.pictureZoom
            }

        Nothing ->
            after


{-| The wheel turned: what is under the mouse takes it.
-}
wheelTurned : Int -> Model -> ( Model, List Effect )
wheelTurned clicks model =
    let
        -- Found once: `hover` builds every window's elements.
        hovered : Hovered
        hovered =
            hover model
    in
    case canvasIn (UiId.Paint Paint.Types.Canvas) hovered model of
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
            case canvasIn (UiId.VectorEditor VectorEditor.Types.Canvas) hovered model of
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
                    case canvasIn (UiId.WorldMap WorldMap.Types.Canvas) hovered model of
                        Just mouse ->
                            ( { model
                                | worldMap =
                                    WorldMap.wheel
                                        (appUiSize UiId.WorldMapApp model)
                                        mouse
                                        clicks
                                        model.worldMap
                              }
                            , []
                            )

                        Nothing ->
                            scrollUnderMouse hovered (Scroll.WheelClicks clicks) model


{-| Two fingers moved on the touchpad, or pinched: what is under the mouse takes it.
-}
touchpadScrolled : Float -> Float -> Float -> Model -> ( Model, List Effect )
touchpadScrolled across pixels pinch model =
    let
        -- Found once: `hover` builds every window's elements.
        hovered : Hovered
        hovered =
            hover model
    in
    case canvasIn (UiId.Paint Paint.Types.Canvas) hovered model of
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
            case canvasIn (UiId.VectorEditor VectorEditor.Types.Canvas) hovered model of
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
                    case canvasIn (UiId.WorldMap WorldMap.Types.Canvas) hovered model of
                        Just mouse ->
                            ( { model
                                | worldMap =
                                    WorldMap.scrolledBy
                                        (appUiSize UiId.WorldMapApp model)
                                        mouse
                                        model.ctrl
                                        ( across, pixels )
                                        pinch
                                        model.worldMap
                              }
                            , []
                            )

                        Nothing ->
                            case canvasIn (UiId.MediaViewer MediaViewer.Types.ImageArea) hovered model of
                                Just mouse ->
                                    ( updateMediaViewer (MediaViewer.scrolledBy mouse ( across, pixels ) pinch) model
                                    , []
                                    )

                                Nothing ->
                                    scrollUnderMouse hovered (Scroll.ScrollPixels (Units.ui pixels)) model


{-| The mouse moved from where `before` has it to where `after` has it: moves a screenshot
being dragged with it.
-}
dragScreenshot : Model -> Model -> Model
dragScreenshot before after =
    let
        display : Display
        display =
            displayOf UiId.MediaViewerApp after
    in
    if after.mediaViewer.dragging then
        updateMediaViewer
            (MediaViewer.dragged (Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse)))
            after

    else
        after


{-| Whether Print Screen is held down and hasn't started a recording yet.
-}
isPrintScreenHeld : Model -> Bool
isPrintScreenHeld model =
    case model.screenCapture of
        Just (PrintScreenHeld _) ->
            True

        Just (Recording _) ->
            False

        Nothing ->
            False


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
            if after.paint.panning then
                { after
                    | paint =
                        Paint.panBy
                            (appUiSize UiId.PaintApp after)
                            (Coord.toTuple by |> Tuple.mapBoth toFloat toFloat)
                            after.paint
                }

            else
                after


{-| The mouse pressed a square of the chess board (`copy` is as in Chess.Types.SquareCopy).
-}
pressChessSquare : { square : Int, copy : Int, within : Coord Units.UiPixels } -> Model -> ( Model, List Effect )
pressChessSquare { square, copy, within } model =
    let
        ( clicked, effects ) =
            click { model | uiState = Ui.setFocus Nothing model.uiState } (UiId.Chess (Chess.Types.Square square))
    in
    ( { clicked
        | chess =
            Chess.mouseDown
                { before = model.chess
                , square = square
                , copy = copy
                , windowSize = appUiSize UiId.ChessApp model
                , within = within
                }
                clicked.chess
      }
    , effects
    )


{-| When another move of the chess game is shown than `before`, or the app has just opened, its
list of moves scrolls to it.
-}
scrollToChessMove : Model -> Model -> Model
scrollToChessMove before after =
    if
        appIsOpen UiId.ChessApp after
            && (not (appIsOpen UiId.ChessApp before) || Chess.shownMove before.chess /= Chess.shownMove after.chess)
    then
        case Chess.shownMoveSpan (chessScreen after) (appUiSize UiId.ChessApp after) after.time after.chess of
            Just span ->
                { after | uiState = Ui.scrollToShow (UiId.Chess Chess.Types.MovesViewport) span after.uiState }

            Nothing ->
                after

    else
        after


chessScreen : Model -> Chess.Board.Screen
chessScreen model =
    { lazyCache = model.lazyCache, uiScale = Display.uiScale (displayOf UiId.ChessApp model) }


{-| The mouse moved from where `before` has it to where `after` has it: moves the chess piece it
holds.
-}
dragChessPiece : Model -> Model -> Model
dragChessPiece before after =
    case after.chess.drag of
        Just _ ->
            let
                display : Display
                display =
                    displayOf UiId.ChessApp after
            in
            { after
                | chess =
                    Chess.dragBy
                        (Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse))
                        after.chess
            }

        Nothing ->
            after


{-| The colour the screen shows under the mouse, which the colour pickers take (see
Sprite.colorAt: not text), or `otherwise` if there's nothing to see.
-}
colorUnderMouse : Color -> Model -> Color
colorUnderMouse otherwise model =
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
        |> Maybe.withDefault otherwise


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
                (appUiSize UiId.VectorEditorApp after)
                { ctrl = after.ctrl, shift = after.shift }
                { over = vectorCanvasUnderMouse after
                , by = Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse)
                }
                after.vectorEditor
    }


{-| Where the mouse is on the vector editor's canvas, if it is over it.
-}
vectorCanvasUnderMouse : Model -> Maybe (Coord Units.UiPixels)
vectorCanvasUnderMouse model =
    mouseInWindow UiId.VectorEditorApp model
        |> Maybe.andThen (VectorEditor.onCanvas (appUiSize UiId.VectorEditorApp model) model.vectorEditor)


{-| Which of ascii-collab's elements the mouse is over, and where on it.
-}
asciiCollabUnderMouse : Model -> Maybe ( AsciiCollab.Types.UiId, Coord Units.UiPixels )
asciiCollabUnderMouse model =
    -- Not while it's closed: this lays out every window.
    if appIsOpen UiId.AsciiCollabApp model then
        case hover model of
            ( UiId.AsciiCollab id, { relativePositionToUi } ) :: _ ->
                Just ( id, Coord.minus relativePositionToUi (uiMouse model) )

            _ ->
                Nothing

    else
        Nothing


{-| A mouse button went down on ascii-collab's grid, here on it.
-}
pressAsciiCollab :
    (App.Event AsciiCollab.Types.UiId -> Coord Units.UiPixels -> AsciiCollab.Model -> AsciiCollab.Model)
    -> Coord Units.UiPixels
    -> Model
    -> ( Model, List Effect )
pressAsciiCollab press position model =
    focusOn
        (Just (UiId.AsciiCollab AsciiCollab.Types.GridArea))
        { model | asciiCollab = press (appEvent (asciiCollabApp model) model) position model.asciiCollab }


{-| A button of the mouse (0 left, 1 right, 2 middle) went down or up.
-}
mouseButton : Int -> Bool -> Model -> ( Model, List Effect )
mouseButton button down model =
    case ( button, down ) of
        ( 0, True ) ->
            pressLeft model

        ( 0, False ) ->
            let
                ( chess, chessEffects ) =
                    Chess.mouseUp (timeMillis model) model.chess

                ( model2, asciiEffects ) =
                    releaseAsciiCollab AsciiCollab.mouseUp
                        { model
                            | pressed = False
                            , selectingText = False
                            , uiState = Ui.onMouseUp model.uiState
                            , mediaViewer = MediaViewer.stopDragging model.mediaViewer
                            , pictureZoom = PictureZoom.release model.pictureZoom
                            , paint = Paint.endStroke model.paint
                            , worldMap = WorldMap.endDrag model.worldMap
                            , vectorEditor =
                                VectorEditor.mouseUp
                                    (appUiSize UiId.VectorEditorApp model)
                                    { ctrl = model.ctrl, shift = model.shift }
                                    model.vectorEditor
                            , chess = chess
                        }
            in
            ( model2, chessEffects ++ asciiEffects )

        ( 1, True ) ->
            -- The right button on the paint canvas, or the Vector editor's, picks up the
            -- colour there.
            case paintCanvasUnderMouse model |> Maybe.andThen (\mouse -> Paint.pickAt mouse model.paint) of
                Just paint ->
                    ( { model | paint = paint }, [] )

                Nothing ->
                    case vectorColorUnderMouse model of
                        Just color ->
                            ( { model | vectorEditor = VectorEditor.chooseColor color model.vectorEditor }, [] )

                        Nothing ->
                            case asciiCollabUnderMouse model of
                                Just ( AsciiCollab.Types.GridArea, position ) ->
                                    -- The right button on ascii-collab's grid asks who wrote what is there.
                                    pressAsciiCollab AsciiCollab.rightMouseDown position model

                                _ ->
                                    ( { model | pressed = True }, [] )

        ( 2, True ) ->
            -- The middle button over the paint canvas, or ascii-collab's grid, moves it with the mouse.
            case ( paintCanvasUnderMouse model, vectorCanvasUnderMouse model ) of
                ( Just _, _ ) ->
                    ( { model | paint = Paint.startPan model.paint }, [] )

                ( Nothing, Just _ ) ->
                    ( { model | vectorEditor = VectorEditor.startPan model.vectorEditor }, [] )

                ( Nothing, Nothing ) ->
                    case asciiCollabUnderMouse model of
                        Just ( AsciiCollab.Types.GridArea, position ) ->
                            pressAsciiCollab AsciiCollab.middleMouseDown position model

                        _ ->
                            ( model, [] )

        ( 2, False ) ->
            releaseAsciiCollab AsciiCollab.middleMouseUp
                { model
                    | paint = Paint.endPan model.paint
                    , vectorEditor = VectorEditor.endPan model.vectorEditor
                }

        _ ->
            ( { model | pressed = down }, [] )


{-| The left mouse button went down. The app whose window that was in has the focus then, unless the
press moved the focus somewhere else.
-}
pressLeft : Model -> ( Model, List Effect )
pressLeft before =
    case ctrlClickText before of
        Just inText ->
            ( inText, [] )

        Nothing ->
            pressLeftHelper before


pressLeftHelper : Model -> ( Model, List Effect )
pressLeftHelper before =
    let
        -- A click takes the cursor out of the text it was in.
        model : Model
        model =
            { before | textCursor = Nothing }

        ( pressed, effects ) =
            pressElement model
    in
    case windowUnderMouse model of
        Just ( app, _ ) ->
            if
                -- These clicks only point at something, and don't press it.
                not (isPickingColor model)
                    && not model.showUiBorders
                    && (pressed.uiState.focus == Nothing || pressed.uiState.focus == model.uiState.focus)
                    && appIsOpen app pressed
            then
                signalApp AppFocused app pressed |> Tuple.mapSecond (\more -> effects ++ more)

            else
                ( pressed, effects )

        Nothing ->
            ( pressed, effects )


{-| Ctrl+click on text that isn't a text box: puts a cursor in it, and doesn't press what is there.
With Shift too, it selects from the cursor there already is, if that is in the same app.
The focus goes to the app itself, so that no text box shows a cursor too.
-}
ctrlClickText : Model -> Maybe Model
ctrlClickText model =
    -- These clicks only point at something.
    if model.ctrl && not (isPickingColor model) && not model.showUiBorders then
        let
            display : Display
            display =
                mouseDisplay model

            ui : Ui.Element UiId
            ui =
                displayUi model display

            selected : Maybe (TextCursor.Cursor UiId)
            selected =
                case model.textCursor of
                    Just before ->
                        if model.shift && before.display == display.id then
                            Ui.textCursorTo model.uiState (uiMouse model) before.cursor ui

                        else
                            Nothing

                    Nothing ->
                        Nothing

            clicked : Maybe (TextCursor.Cursor UiId)
            clicked =
                case selected of
                    Just _ ->
                        selected

                    Nothing ->
                        Ui.textCursorAt model.uiState (uiMouse model) ui
        in
        case clicked of
            Just cursor ->
                Just
                    { model
                        | textCursor = Just { display = display.id, cursor = cursor }
                        , uiState =
                            case windowUnderMouse model of
                                Just ( app, _ ) ->
                                    Ui.setFocus (Just (UiId.AppFrame app)) model.uiState

                                Nothing ->
                                    model.uiState
                    }

            Nothing ->
                Nothing

    else
        Nothing


{-| A key while there is a cursor in the text of the UI (`ctrlClickText`): the ones that move it,
Ctrl+A, Ctrl+C, which copies what is selected and takes the cursor away, and Escape, which only takes
it away. Nothing for any other key, or when what it was in
isn't shown any more.
-}
textCursorKey : Keyboard.Key -> Model -> Maybe Model
textCursorKey key model =
    case model.textCursor of
        Just { display, cursor } ->
            let
                texts : Array (TextCursor.Placed UiId)
                texts =
                    List.filter (\shown -> shown.id == display) model.displays
                        |> List.head
                        |> Maybe.map (\shown -> Ui.placedTexts model.uiState cursor (displayUi model shown))
                        |> Maybe.withDefault Array.empty
            in
            if Array.isEmpty texts || model.alt then
                Nothing

            else if key == Keyboard.Escape then
                Just { model | textCursor = Nothing }

            else if model.ctrl && key == Keyboard.Character "a" then
                Just { model | textCursor = Just { display = display, cursor = TextCursor.selectAll texts cursor } }

            else if model.ctrl && key == Keyboard.Character "c" then
                case TextCursor.copied texts cursor of
                    Just copied ->
                        Just { model | clipboard = copied, textCursor = Nothing }

                    Nothing ->
                        -- Nothing is selected yet.
                        Just model

            else
                case TextCursor.move { ctrl = model.ctrl } key texts cursor of
                    Just moved ->
                        Just
                            { model
                                | textCursor = Just { display = display, cursor = moved }
                                , uiState =
                                    case TextCursor.shownLine texts moved of
                                        Just { id, line } ->
                                            Ui.scrollToShow id line model.uiState

                                        Nothing ->
                                            model.uiState
                            }

                    Nothing ->
                        Nothing

        Nothing ->
            Nothing


{-| Presses what is under the mouse.
-}
pressElement : Model -> ( Model, List Effect )
pressElement model =
    let
        cursor =
            uiMouse model
    in
    if isPickingColor model then
        -- A colour picker of Paint or the Vector editor: this click, wherever it is, only
        -- chooses.
        ( pickColor model, [] )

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

    else if zoomUnderMouse model /= Nothing then
        ( case zoomUnderMouse model of
            Just { window, mouse } ->
                { model
                    | pictureZoom = PictureZoom.press window mouse model.pictureZoom
                    , pressed = True
                    , uiState = Ui.setFocus Nothing model.uiState
                }

            Nothing ->
                model
        , []
        )

    else
        pressHovered cursor model


{-| Paint or the Vector editor waits for a click to take the colour of.
-}
isPickingColor : Model -> Bool
isPickingColor model =
    model.paint.pickingColor || model.vectorEditor.pickingColor


stopPickingColor : Model -> Model
stopPickingColor model =
    let
        paint =
            model.paint

        vectorEditor =
            model.vectorEditor
    in
    { model
        | paint = { paint | pickingColor = False }
        , vectorEditor = { vectorEditor | pickingColor = False }
    }


{-| Gives whoever is picking a colour the one under the mouse.
-}
pickColor : Model -> Model
pickColor model =
    let
        painted : Model
        painted =
            if model.paint.pickingColor then
                { model
                    | paint =
                        case paintCanvasUnderMouse model |> Maybe.andThen (\mouse -> Paint.pickAt mouse model.paint) of
                            Just paint ->
                                paint

                            Nothing ->
                                Paint.chooseColor (colorUnderMouse model.paint.color model) model.paint
                }

            else
                model
    in
    if model.vectorEditor.pickingColor then
        { painted
            | vectorEditor =
                VectorEditor.chooseColor
                    (case vectorColorUnderMouse model of
                        Just color ->
                            color

                        Nothing ->
                            colorUnderMouse Color.white model
                    )
                    model.vectorEditor
        }

    else
        painted


{-| The colour of the Vector editor's shape under the mouse, if it is over one.
-}
vectorColorUnderMouse : Model -> Maybe Color
vectorColorUnderMouse model =
    vectorCanvasUnderMouse model
        |> Maybe.andThen
            (\mouse ->
                VectorEditor.colorAt (appUiSize UiId.VectorEditorApp model) mouse model.vectorEditor
            )


{-| Presses what the mouse is over. Apart from `pressElement` because the JVM build allows a function
64 KB of code.
-}
pressHovered : Coord Units.UiPixels -> Model -> ( Model, List Effect )
pressHovered cursor model =
    case hover model of
        ( UiId.MediaViewer MediaViewer.Types.ImageArea, _ ) :: _ ->
            ( { model
                | mediaViewer = MediaViewer.startDragging model.mediaViewer
                , uiState = Ui.setFocus Nothing model.uiState
              }
            , []
            )

        ( UiId.WorldMap WorldMap.Types.Canvas, _ ) :: _ ->
            ( { model | worldMap = WorldMap.startDrag model.worldMap, uiState = Ui.setFocus Nothing model.uiState }
            , []
            )

        ( UiId.Paint Paint.Types.Canvas, { relativePositionToUi } ) :: _ ->
            ( { model
                | paint =
                    Paint.press
                        { ctrl = model.ctrl, shift = model.shift }
                        (Coord.minus relativePositionToUi cursor)
                        model.paint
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

        ( UiId.Chess (Chess.Types.Square square), { relativePositionToUi } ) :: _ ->
            pressChessSquare { square = square, copy = 0, within = Coord.minus relativePositionToUi cursor } model

        ( UiId.Chess (Chess.Types.SquareCopy square copy), { relativePositionToUi } ) :: _ ->
            pressChessSquare { square = square, copy = copy, within = Coord.minus relativePositionToUi cursor } model

        ( UiId.AsciiCollab AsciiCollab.Types.GridArea, { relativePositionToUi } ) :: _ ->
            pressAsciiCollab AsciiCollab.mouseDown (Coord.minus relativePositionToUi cursor) model

        ( id, element ) :: _ ->
            case linkOpener id of
                Just open ->
                    case Ui.linkAt (Coord.minus element.relativePositionToUi cursor) element.ui of
                        Just link ->
                            open link model

                        Nothing ->
                            ( model, [] )

                Nothing ->
                    pressInput cursor id element model

        [] ->
            ( { model | pressed = True, uiState = Ui.setFocus Nothing model.uiState }, [] )


{-| What pressing a link inside this element's text does with the link, or Nothing if the element's text
has no links to press.
-}
linkOpener : UiId -> Maybe (String -> Model -> ( Model, List Effect ))
linkOpener id =
    case id of
        UiId.HackerNews HackerNews.Types.CommentLink ->
            Just
                (\url model ->
                    case HackerNews.linkedPost url of
                        Just postId ->
                            click model (UiId.HackerNews (HackerNews.Types.PostButton postId))

                        Nothing ->
                            if HackerNews.isExternalLink url then
                                openInWebViewer url model

                            else
                                ( model, [] )
                )

        UiId.Wikipedia Wikipedia.Types.Link ->
            Just
                (\url model ->
                    case Wikipedia.openLink url model.wikipedia of
                        Just ( wikipedia, outMsg ) ->
                            performWikipedia outMsg { model | wikipedia = wikipedia }

                        Nothing ->
                            openInWebViewer url model
                )

        UiId.Blogs Blogs.Types.Link ->
            Just
                (\url model ->
                    case Blogs.openLink url model.blogs of
                        Just ( blogs, outMsg ) ->
                            performBlogs outMsg { model | blogs = blogs }

                        Nothing ->
                            openInWebViewer url model
                )

        UiId.GameBoy GameBoy.Types.AuthorLink ->
            Just
                (\author model ->
                    let
                        ( gameBoy, outMsg ) =
                            GameBoy.searchAuthor author model.gameBoy
                    in
                    (gameBoyApp model).perform outMsg { model | gameBoy = gameBoy }
                )

        UiId.GameBoy GameBoy.Types.Link ->
            Just openInWebViewer

        UiId.Doom Doom.Types.Link ->
            Just openInWebViewer

        UiId.AtChat (AtChat.Types.MessageLink _) ->
            Just
                (\url model ->
                    case AtChat.openLink url model.atChat of
                        Just ( atChat, outMsg ) ->
                            (atChatApp model).perform outMsg { model | atChat = atChat }

                        Nothing ->
                            openInWebViewer url model
                )

        UiId.Email Email.Types.MessageLink ->
            Just openInWebViewer

        UiId.Bluesky Bluesky.Types.PostLink ->
            Just
                (\url model ->
                    case Bluesky.openLink url model.bluesky of
                        Just ( bluesky, Bluesky.Requests effects ) ->
                            ( { model | bluesky = bluesky }, List.map blueskyEffect effects )

                        Just ( bluesky, Bluesky.NoOutMsg ) ->
                            ( { model | bluesky = bluesky }, [] )

                        Nothing ->
                            openInWebViewer url model
                )

        UiId.YouTube YouTube.Types.TextLink ->
            Just openInWebViewer

        UiId.Reddit Reddit.Types.PostLink ->
            Just
                (\url model ->
                    case Reddit.openLink url model.reddit of
                        Just ( reddit, Reddit.Requests effects ) ->
                            performReddit effects { model | reddit = reddit }

                        Just ( reddit, Reddit.NoOutMsg ) ->
                            ( { model | reddit = reddit }, [] )

                        Nothing ->
                            openInWebViewer url model
                )

        UiId.Editor Editor.Types.PreviewText ->
            Just openInWebViewer

        UiId.WebViewer WebViewer.Types.PageLink ->
            Just openInWebViewer

        _ ->
            Nothing


{-| The left button went down on an element that isn't a canvas or a link: a button, a text box, a slider.
-}
pressInput :
    Coord Units.UiPixels
    -> UiId
    -> { relativePositionToUi : Coord Units.UiPixels, ui : Ui.Element UiId }
    -> Model
    -> ( Model, List Effect )
pressInput cursor id { relativePositionToUi, ui } model =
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
            case findInput id model2 of
                Just ( display, Ui.SliderType slider ) ->
                    slide display id slider model2

                Just ( _, Ui.ButtonType _ ) ->
                    click model2 id

                Just ( _, Ui.TextInputType _ ) ->
                    click model2 id

                Just ( _, Ui.TextInputMultilineType _ ) ->
                    click model2 id

                Just ( _, Ui.ViewportType _ ) ->
                    click model2 id

                Nothing ->
                    click model2 id
    in
    case ( id, model3.ctrl ) of
        ( UiId.Code Code.Types.Input, True ) ->
            -- Ctrl+click on a name goes to its definition (or from
            -- its definition to where it is used), and on a picture of
            -- Assets.Drawings opens it in Paint or the Vector editor.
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


{-| A mouse button went up, wherever the mouse is.
-}
releaseAsciiCollab :
    (App.Event AsciiCollab.Types.UiId -> AsciiCollab.Model -> ( AsciiCollab.Model, AsciiCollab.OutMsg ))
    -> Model
    -> ( Model, List Effect )
releaseAsciiCollab release model =
    let
        ( asciiCollab, outMsg ) =
            release (appEvent (asciiCollabApp model) model) model.asciiCollab
    in
    (asciiCollabApp model).perform outMsg { model | asciiCollab = asciiCollab }


{-| The mouse moved from where `before` has it to where `after` has it.
-}
asciiCollabMoved : Model -> Model -> ( Model, List Effect )
asciiCollabMoved before after =
    if appIsOpen UiId.AsciiCollabApp after then
        let
            display : Display
            display =
                displayOf UiId.AsciiCollabApp after
        in
        AsciiCollab.mouseMoved
            (appEvent (asciiCollabApp after) after)
            { over = asciiCollabUnderMouse after
            , by = Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse)
            }
            after.asciiCollab
            |> Tuple.mapFirst (\asciiCollab -> { after | asciiCollab = asciiCollab })

    else
        ( after, [] )


{-| The mouse moved from where `before` has it to where `after` has it: a map being
dragged follows it.
-}
dragMap : Model -> Model -> Model
dragMap before after =
    if after.worldMap.dragging then
        let
            display : Display
            display =
                displayOf UiId.WorldMapApp after
        in
        { after
            | worldMap =
                WorldMap.dragBy
                    (Coord.minus (uiMouseOn display before.mouse) (uiMouseOn display after.mouse))
                    after.worldMap
        }

    else
        after


{-| Where the mouse is on the paint canvas, if it is over it.
-}
paintCanvasUnderMouse : Model -> Maybe (Coord Units.UiPixels)
paintCanvasUnderMouse model =
    canvasIn (UiId.Paint Paint.Types.Canvas) (hover model) model


{-| Moves or zooms the picture shown, some of it staying in sight.
-}
updateMediaViewer : (MediaViewer.Model -> MediaViewer.Model) -> Model -> Model
updateMediaViewer change model =
    { model
        | mediaViewer =
            change model.mediaViewer
                |> MediaViewer.keepInSight
                    (Display.uiScale (displayOf UiId.MediaViewerApp model))
                    (appUiSize UiId.MediaViewerApp model)
                    model.media
    }


{-| The wheel or a touchpad scrolled: the grid or the innermost scrolling element under
the mouse scrolls.
-}
scrollUnderMouse : Hovered -> Scroll.By -> Model -> ( Model, List Effect )
scrollUnderMouse hovered scrollBy model =
    case canvasIn (UiId.MediaViewer MediaViewer.Types.ImageArea) hovered model of
        Just mouse ->
            ( case scrollBy of
                Scroll.WheelClicks clicks ->
                    updateMediaViewer (MediaViewer.wheel mouse clicks) model

                Scroll.ScrollPixels _ ->
                    -- `Scroll` moves it, both ways at once.
                    model

                Scroll.Momentum _ ->
                    model
            , []
            )

        Nothing ->
            case List.filter (\( id, _ ) -> id == UiId.MidiViewer MidiViewer.Types.RollArea) hovered of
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
                    scrollUnderMouseOutsideViewer hovered scrollBy model


{-| How far a click of the wheel moves the MIDI roll, in UI pixels.
-}
wheelClickPixels : Int
wheelClickPixels =
    60


scrollUnderMouseOutsideViewer : Hovered -> Scroll.By -> Model -> ( Model, List Effect )
scrollUnderMouseOutsideViewer hovered scrollBy model =
    case List.filter (\( _, { ui } ) -> Ui.scrolls ui) hovered of
        ( id, { ui } ) :: _ ->
            let
                wheeled : Model
                wheeled =
                    { model | uiState = Ui.onWheel id scrollBy ui model.uiState }
            in
            if id == UiId.AtChat AtChat.Types.MessagesViewport then
                atChatScrolled wheeled

            else
                ( wheeled, [] )

        [] ->
            ( model, [] )


{-| What `hover` found.
-}
type alias Hovered =
    List ( UiId, { relativePositionToUi : Coord Units.UiPixels, ui : Ui.Element UiId } )


{-| Where the mouse is on the element `id` (from its top left corner), if it is what's on top
there.
-}
canvasIn : UiId -> Hovered -> Model -> Maybe (Coord Units.UiPixels)
canvasIn id hovered model =
    case List.filter (\( other, _ ) -> other == id) hovered of
        ( _, { relativePositionToUi } ) :: _ ->
            Just (Coord.minus relativePositionToUi (uiMouse model))

        [] ->
            Nothing


{-| What is under the mouse, innermost first.
-}
hover : Model -> Hovered
hover model =
    let
        display =
            mouseDisplay model
    in
    Ui.hoverIdOnly model.uiState (uiMouseOn display (mousePosition model)) (displayUi model display)
        |> upToAppList


{-| The app list covers the windows, so nothing under it is under the mouse.
-}
upToAppList : List ( UiId, a ) -> List ( UiId, a )
upToAppList hovered =
    case hovered of
        ( id, element ) :: rest ->
            if id == UiId.AppListOverlay then
                [ ( id, element ) ]

            else
                ( id, element ) :: upToAppList rest

        [] ->
            []


{-| The text box or button `id`, and the display it is on.
-}
findInput : UiId -> Model -> Maybe ( Display, Ui.InputType UiId )
findInput id model =
    List.filterMap
        (\display -> Ui.findInput model.uiState id (displayUi model display) |> Maybe.map (Tuple.pair display))
        model.displays
        |> List.head


{-| Everything the UI framework draws on a display: each app open on this display in the
window `windows` gives it, the app list over them (`appList`), the brightness or volume
slider, and on the main display the notifications.
-}
displayUi : Model -> Display -> Ui.Element UiId
displayUi model display =
    let
        displaySize =
            Display.uiSize display

        panel : Ui.Element UiId
        panel =
            if model.showAppList then
                appListPanel display model

            else
                Ui.empty

        -- The part of the display above the app list.
        popupArea : Coord Units.UiPixels
        popupArea =
            Coord.xy (Coord.xRaw displaySize) (Coord.yRaw displaySize - Coord.yRaw (Ui.size panel))

        -- What is in the top right corner goes under the controls of the window there.
        top : Int
        top =
            if model.showAppList then
                Coord.yRaw (Ui.size (windowControls UiId.SystemInfoApp (Coord.x displaySize) model)) + 8

            else
                8

        recording : ( Coord Units.UiPixels, Ui.Element UiId )
        recording =
            case model.screenCapture of
                Just (Recording capture) ->
                    if capture.display.id == display.id then
                        recordingIcon top displaySize

                    else
                        ( Coord.origin, Ui.empty )

                Just (PrintScreenHeld _) ->
                    ( Coord.origin, Ui.empty )

                Nothing ->
                    ( Coord.origin, Ui.empty )

        wallpaper : Drawing.Painting
        wallpaper =
            LargeData.get Assets.Drawings.sprite_treehouse

        wallpaperScale : Float
        wallpaperScale =
            toFloat (Coord.yRaw displaySize) / toFloat wallpaper.height

        wallpaperX : Float
        wallpaperX =
            (wallpaperScale * toFloat -wallpaper.width + toFloat (Coord.xRaw displaySize)) / 2
    in
    ( Coord.xy (round wallpaperX) 0
    , Drawing.painting wallpaperScale Assets.Drawings.sprite_treehouse
    )
        :: List.map
            (\( app, bounds ) ->
                ( bounds.topLeft
                , windowView app model (Coord.minus bounds.topLeft bounds.bottomRight)
                    |> (if hasFocus app model then
                            Ui.withOutlineColor Color.focusedWindowColor

                        else
                            identity
                       )
                    |> warnIfWrongSize (Coord.minus bounds.topLeft bounds.bottomRight)
                )
            )
            (windows model display)
        ++ [ if model.showAppList then
                ( Coord.origin, appList model display panel )

             else
                ( Coord.origin, Ui.empty )
           , -- The brightness or the volume slider, whichever changed last: they go in the same place.
             if adjustedAt model.volume.lastAdjusted > adjustedAt model.brightness.lastAdjusted then
                SoundVolume.view
                    popupArea
                    (Maybe.withDefault (Time.millisToPosix 0) model.time)
                    model.volume

             else
                Brightness.view
                    popupArea
                    (Maybe.withDefault (Time.millisToPosix 0) model.time)
                    model.brightness
           , recording
           , if display.id == (mainDisplay model).id then
                Notifications.view
                    { displayWidth = Coord.xRaw displaySize
                    , -- Under the recording icon, when there is one.
                      top =
                        case model.screenCapture of
                            Just (Recording _) ->
                                Coord.yRaw (Coord.plus (Tuple.first recording) (Ui.size (Tuple.second recording))) + 8

                            Just (PrintScreenHeld _) ->
                                top

                            Nothing ->
                                top
                    }
                    model.notifications

             else
                ( Coord.origin, Ui.empty )
           ]
        |> Ui.inFront


{-| In the top right corner of the display being recorded, until Print Screen stops it. It isn't
in the recording (`capturedUi`).
-}
recordingIcon : Int -> Coord Units.UiPixels -> ( Coord Units.UiPixels, Ui.Element UiId )
recordingIcon top displaySize =
    let
        icon : Ui.Element UiId
        icon =
            Ui.el
                { pad = Ui.padXY 6 3, style = Ui.FillOnly Color.recordingBackgroundColor }
                (Ui.row 6
                    [ Ui.el { pad = Ui.padXY 5 5, style = Ui.FillOnly Color.recordingColor } Ui.empty
                    , Ui.colorText Color.recordingColor "REC (Print Screen stops)"
                    ]
                )
    in
    ( Coord.xy (Coord.xRaw displaySize - Coord.xRaw (Ui.size icon) - 8) top, icon )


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


{-| The notifications without those about a build other than the running one.
-}
dismissBuildNotices : Model -> Notifications.Model
dismissBuildNotices model =
    List.foldl
        Notifications.dismiss
        (List.filter (\notification -> not (SystemInfo.isUpdateRefusedNotice notification.text)) model.notifications)
        (List.filterMap identity
            [ Maybe.map SystemInfo.upgradingNotice model.upgradingTo
            , Maybe.map SystemInfo.reflashNotice model.reflashNeeded
            ]
        )


{-| Opens the System info app on the main display as the newest window, for a problem with the
computer in `notices` or `outOfMemory`.
-}
showSystemInfo : Model -> ( Model, List Effect )
showSystemInfo model =
    openApp UiId.SystemInfoApp (mainDisplay model) model



-- WINDOW LAYOUT


{-| Where each app open on a display goes, in UI pixels from the display's top left
corner, in the order they were opened. An app only is without a window when a display was
unplugged and the one its apps show on instead has no room for them all.
-}
windows : Model -> Display -> List ( UiId.App, Bounds Units.UiPixels )
windows model display =
    slotsOn display model
        |> List.map (\( app, slot ) -> ( app, Layout.bounds windowGap (Display.uiSize display) slot ))


slotsOn : Display -> Model -> List ( UiId.App, Layout.Slot )
slotsOn display model =
    SeqDict.keys model.appDisplays
        |> List.filter (\app -> (displayOf app model).id == display.id)
        |> List.map
            (\app -> { app = app, sizes = (appConfig app model).sizes, slot = SeqDict.get app model.windowSlots })
        |> Layout.arrange


{-| Notes where the windows are now, so they stay there when an app opens or closes. The
windows of a display that isn't connected keep the place they had on it.
-}
keepWindowSlots : Model -> Model
keepWindowSlots model =
    let
        now : SeqDict UiId.App Layout.Slot
        now =
            List.concatMap (\display -> slotsOn display model) model.displays
                |> List.filter (\( app, _ ) -> SeqDict.get app model.appDisplays == Just (displayOf app model).name)
                |> SeqDict.fromList
    in
    { model
        | windowSlots =
            SeqDict.union now (SeqDict.filter (\app _ -> appIsOpen app model) model.windowSlots)
    }


{-| Whether an app has a window on a display: it is open there, and there was room for it.
-}
shownOn : Display -> UiId.App -> Model -> Bool
shownOn display app model =
    List.any (\( windowApp, _ ) -> windowApp == app) (windows model display)


{-| Space between windows.
-}
windowGap : Int
windowGap =
    0



-- APPS' EVENTS


{-| How Main reaches an app: where its Model is in Main's, its event handlers
(App.Handlers), and what to do with the `OutMsg` they give. Each app has one, made the same
way: a new app needs its own, and a line in `signalApp`, `appAudio`, `click` and `elementChanged`, which
Code.NewApp writes (the Code app's "New app" button, or `make new-app NAME=...`).
-}
type alias AppWiring appModel id outMsg =
    { app : UiId.App
    , -- The app's own id, if this is one of its elements.
      ownId : UiId -> Maybe id
    , get : Model -> appModel
    , set : appModel -> Model -> Model
    , -- What the app plays, if it is one that makes sound.
      audio : App.AppAudio appModel
    , -- The app's OutMsg that asks for nothing. After a key, it also means the key goes
      -- to the focused text box.
      noOutMsg : outMsg
    , -- Does what the app asks.
      perform : outMsg -> Model -> ( Model, List Effect )
    , handlers : App.Handlers appModel id outMsg
    }


{-| The events that every app's handlers take the same way, whichever its element ids are.
-}
type AppSignal
    = AppOpened
    | AppClosed
    | AppKey App.KeyPress
      -- Something in the app should have the focus: it was clicked, or opened from the app list.
    | AppFocused


{-| What happened to one of an app's elements.
-}
type ElementEvent
    = Clicked
    | -- A text box's text is now this.
      TextChanged String
    | -- The mouse put a slider at this level, 0 to 1.
      Slid Float


{-| A key while the app list is shown: typing finds an app by its name, Enter opens the
first one found (on the display with the mouse) and Escape closes the list.
-}
appListKey : Keyboard.Key -> Model -> ( Model, List Effect )
appListKey key model =
    case AppList.key key (appListText model) of
        AppList.Typed text ->
            ( setAppListText text model, [] )

        AppList.OpenFirst ->
            case appsFound model of
                ( app, _ ) :: _ ->
                    openFromList app { model | showAppList = False }

                [] ->
                    ( model, [] )

        AppList.Close ->
            closeAppList model

        AppList.Ignored ->
            ( model, [] )


{-| With only one app open, it gets the focus: keys can only be for that one.
-}
closeAppList : Model -> ( Model, List Effect )
closeAppList model =
    let
        closed : Model
        closed =
            { model | showAppList = False }
    in
    case SeqDict.keys model.appDisplays of
        [ app ] ->
            signalApp AppFocused app closed

        _ ->
            ( closed, [] )


isModifier : Int -> Bool
isModifier code =
    Keyboard.isShift code || Keyboard.isCtrl code || Keyboard.isAlt code || Keyboard.isCapsLock code


choosingAppListKey : Model -> Bool
choosingAppListKey model =
    model.showAppList
        && (case model.appListShortcut.chooser of
                AppList.NotChoosing ->
                    False

                AppList.Choosing ->
                    True

                AppList.Refused _ ->
                    True
           )


setAppListChooser : AppList.Chooser -> Model -> Model
setAppListChooser chooser model =
    let
        shortcut : AppList.Shortcut
        shortcut =
            model.appListShortcut
    in
    { model | appListShortcut = { shortcut | chooser = chooser } }


chooseAppListKey : Int -> Model -> Model
chooseAppListKey code model =
    case AppList.choose code of
        AppList.Chosen chosen ->
            { model | appListShortcut = { code = chosen, chooser = AppList.NotChoosing } }

        AppList.Cancelled ->
            setAppListChooser AppList.NotChoosing model

        AppList.NotUsable reason ->
            setAppListChooser (AppList.Refused reason) model


{-| Which key opens the app list, and the button to choose another.
-}
appListKeyChooser : AppList.Shortcut -> Ui.Element UiId
appListKeyChooser shortcut =
    let
        status : Ui.Element UiId
        status =
            case shortcut.chooser of
                AppList.NotChoosing ->
                    Ui.colorText Color.dimTextColor ("This list opens with: " ++ AppList.keyName shortcut.code)

                AppList.Choosing ->
                    Ui.text "Press the key to open this list with (Escape cancels)"

                AppList.Refused reason ->
                    Ui.colorText Color.errorColor ("That key " ++ reason ++ ". Press another (Escape cancels)")
    in
    Ui.row
        12
        [ status
        , Ui.elWithId
            UiId.AppListChooseKey
            { pad = Ui.padXY 12 4, style = Ui.defaultElBorderAndFill }
            (Ui.text
                (case shortcut.chooser of
                    AppList.NotChoosing ->
                        "Change key"

                    AppList.Choosing ->
                        "Cancel"

                    AppList.Refused _ ->
                        "Cancel"
                )
            )
        ]


appListText : Model -> String
appListText model =
    (Ui.getTextInput UiId.AppListText model.uiState).current.text


setAppListText : String -> Model -> Model
setAppListText text model =
    { model
        | uiState = Ui.insertElement UiId.AppListText (Ui.TextInputState (TextInput.withText text)) model.uiState
    }


{-| The apps the app list shows, with their names: the ones what is typed in it finds.
-}
appsFound : Model -> List ( UiId.App, String )
appsFound model =
    List.filter (\app -> app /= UiId.InstallApp || Install.fromUsbStick model.install) allApps
        |> List.map (\app -> ( app, (appConfig app model).name ))
        |> AppList.matching (appListText model)


{-| SkipHaltCheck: an app that opens can open another, but only one that isn't open yet, and closing one opens none.

Lets an app know about an event.

-}
signalApp : AppSignal -> UiId.App -> Model -> ( Model, List Effect )
signalApp signal app model =
    case app of
        UiId.AboutApp ->
            runSignal (aboutApp model) signal model

        UiId.NewsApp ->
            runSignal (newsApp model) signal model

        UiId.HackerNewsApp ->
            runSignal (hackerNewsApp model) signal model

        UiId.EmailApp ->
            runSignal (emailApp model) signal model

        UiId.WebViewerApp ->
            runSignal (webViewerApp model) signal model

        UiId.AsciiCollabApp ->
            runSignal (asciiCollabApp model) signal model

        UiId.CalculatorApp ->
            runSignal (calculatorApp model) signal model

        UiId.TicTacToeApp ->
            runSignal (ticTacToeApp model) signal model

        UiId.PaintApp ->
            runSignal (paintApp model) signal model

        UiId.VectorEditorApp ->
            runSignal (vectorEditorApp model) signal model

        UiId.EditorApp ->
            runSignal (editorApp model) signal model

        UiId.CodeApp ->
            case signal of
                AppOpened ->
                    runSignal (codeApp model) signal model

                AppClosed ->
                    let
                        ( closed, effects ) =
                            runSignal (codeApp model) signal model

                        ( next, moreEffects ) =
                            runSignal (replayApp closed) signal closed
                    in
                    ( next, effects ++ moreEffects )

                AppKey _ ->
                    runSignal (codeApp model) signal model

                AppFocused ->
                    runSignal (codeApp model) signal model

        UiId.MediaViewerApp ->
            runSignal (mediaViewerApp model) signal model

        UiId.InstallApp ->
            runSignal (installApp model) signal model

        UiId.GitApp ->
            runSignal (gitApp model) signal model

        UiId.ModelViewerApp ->
            runSignal (modelViewerApp model) signal model

        UiId.MidiViewerApp ->
            runSignal (midiViewerApp model) signal model

        UiId.SystemInfoApp ->
            runSignal (systemInfoApp model) signal model

        UiId.NetworkApp ->
            runSignal (networkApp model) signal model

        UiId.WeatherApp ->
            runSignal (weatherApp model) signal model

        UiId.ChessApp ->
            runSignal (chessApp model) signal model

        UiId.BlueskyApp ->
            runSignal (blueskyApp model) signal model

        UiId.BlogsApp ->
            runSignal (blogsApp model) signal model

        UiId.RedditApp ->
            runSignal (redditApp model) signal model

        UiId.GameBoyApp ->
            runSignal (gameBoyApp model) signal model

        UiId.WorldMapApp ->
            runSignal (worldMapApp model) signal model

        UiId.WikipediaApp ->
            runSignal (wikipediaApp model) signal model

        UiId.MusicApp ->
            runSignal (musicApp model) signal model

        UiId.SpreadsheetApp ->
            runSignal (spreadsheetApp model) signal model

        UiId.SyncthingApp ->
            runSignal (syncthingApp model) signal model

        UiId.AtChatApp ->
            runSignal (atChatApp model) signal model

        UiId.CalendarApp ->
            runSignal (calendarApp model) signal model

        UiId.YouTubeApp ->
            runSignal (youTubeApp model) signal model

        UiId.GoGameApp ->
            runSignal (goGameApp model) signal model

        UiId.DoomApp ->
            runSignal (doomApp model) signal model


{-| What an app plays, if it is one that makes sound.
-}
appAudio : UiId.App -> Model -> App.AppAudio Model
appAudio app model =
    case app of
        UiId.AboutApp ->
            wiringAudio (aboutApp model)

        UiId.NewsApp ->
            wiringAudio (newsApp model)

        UiId.HackerNewsApp ->
            wiringAudio (hackerNewsApp model)

        UiId.EmailApp ->
            wiringAudio (emailApp model)

        UiId.WebViewerApp ->
            wiringAudio (webViewerApp model)

        UiId.AsciiCollabApp ->
            wiringAudio (asciiCollabApp model)

        UiId.CalculatorApp ->
            wiringAudio (calculatorApp model)

        UiId.TicTacToeApp ->
            wiringAudio (ticTacToeApp model)

        UiId.PaintApp ->
            wiringAudio (paintApp model)

        UiId.VectorEditorApp ->
            wiringAudio (vectorEditorApp model)

        UiId.CodeApp ->
            wiringAudio (codeApp model)

        UiId.EditorApp ->
            wiringAudio (editorApp model)

        UiId.MediaViewerApp ->
            wiringAudio (mediaViewerApp model)

        UiId.InstallApp ->
            wiringAudio (installApp model)

        UiId.GitApp ->
            wiringAudio (gitApp model)

        UiId.ModelViewerApp ->
            wiringAudio (modelViewerApp model)

        UiId.MidiViewerApp ->
            wiringAudio (midiViewerApp model)

        UiId.SystemInfoApp ->
            wiringAudio (systemInfoApp model)

        UiId.NetworkApp ->
            wiringAudio (networkApp model)

        UiId.WeatherApp ->
            wiringAudio (weatherApp model)

        UiId.ChessApp ->
            wiringAudio (chessApp model)

        UiId.BlueskyApp ->
            wiringAudio (blueskyApp model)

        UiId.BlogsApp ->
            wiringAudio (blogsApp model)

        UiId.RedditApp ->
            wiringAudio (redditApp model)

        UiId.GameBoyApp ->
            wiringAudio (gameBoyApp model)

        UiId.WorldMapApp ->
            wiringAudio (worldMapApp model)

        UiId.WikipediaApp ->
            wiringAudio (wikipediaApp model)

        UiId.MusicApp ->
            wiringAudio (musicApp model)

        UiId.SpreadsheetApp ->
            wiringAudio (spreadsheetApp model)

        UiId.SyncthingApp ->
            wiringAudio (syncthingApp model)

        UiId.AtChatApp ->
            wiringAudio (atChatApp model)

        UiId.CalendarApp ->
            wiringAudio (calendarApp model)

        UiId.YouTubeApp ->
            wiringAudio (youTubeApp model)

        UiId.GoGameApp ->
            wiringAudio (goGameApp model)

        UiId.DoomApp ->
            wiringAudio (doomApp model)


wiringAudio : AppWiring appModel id outMsg -> App.AppAudio Model
wiringAudio wiring =
    case wiring.audio of
        App.NoAppAudio ->
            App.NoAppAudio

        App.AppAudio soundNow ->
            App.AppAudio (\model -> soundNow (wiring.get model))


{-| The volume of an app's own sound, under the computer's.
-}
appVolume : UiId.App -> Model -> SoundVolume.Model
appVolume app model =
    SeqDict.get app model.appVolumes |> Maybe.withDefault (SoundVolume.initAt 1)


changeAppVolume : UiId.App -> (SoundVolume.Model -> SoundVolume.Model) -> Model -> Model
changeAppVolume app change model =
    { model | appVolumes = SeqDict.insert app (change (appVolume app model)) model.appVolumes }


runSignal : AppWiring appModel id outMsg -> AppSignal -> Model -> ( Model, List Effect )
runSignal wiring signal model =
    case signal of
        AppOpened ->
            runApp wiring .onAppOpen noEffects model

        AppClosed ->
            runApp wiring .onAppClose noEffects model

        AppKey press ->
            let
                ( after, effects ) =
                    runApp wiring (\handlers event -> handlers.onKey event press) (typeKey wiring.app press.key) model
            in
            if hasFocus wiring.app model && after.uiState.focus == Nothing && appIsOpen wiring.app after then
                -- The key left a text box (Escape does): the app still has the focus.
                focusOn (Just (UiId.AppFrame wiring.app)) after |> Tuple.mapSecond (\_ -> effects)

            else
                ( after, effects )

        AppFocused ->
            if hasFocus wiring.app model then
                noEffects model

            else
                focusOn (Just (UiId.AppFrame wiring.app)) model


{-| Lets an app know about something that happened to one of its elements.
-}
elementApp : AppWiring appModel id outMsg -> ElementEvent -> id -> Model -> ( Model, List Effect )
elementApp wiring elementEvent id model =
    case elementEvent of
        Clicked ->
            runApp wiring (\handlers event -> handlers.onClick event id) noEffects model

        TextChanged text ->
            runApp wiring (\handlers event -> handlers.onTextInput event id text) noEffects model

        Slid level ->
            runApp wiring (\handlers event -> handlers.onSlide event id level) noEffects model


{-| The mouse holds this slider: its app puts it where the mouse is.
-}
slide :
    Display
    -> UiId
    -> { position : Coord Units.UiPixels, size : Coord Units.UiPixels }
    -> Model
    -> ( Model, List Effect )
slide display id slider model =
    elementChanged (Slid (Ui.sliderLevel slider (uiMouseOn display model.mouse))) id model


{-| Runs one of an app's event handlers, and does what its OutMsg asks: `orElse` when it
asks for nothing.
-}
runApp :
    AppWiring appModel id outMsg
    -> (App.Handlers appModel id outMsg -> App.Event id -> appModel -> ( appModel, outMsg ))
    -> (Model -> ( Model, List Effect ))
    -> Model
    -> ( Model, List Effect )
runApp wiring handler orElse model =
    let
        ( appModel, outMsg ) =
            handler wiring.handlers (appEvent wiring model) (wiring.get model)

        handled : Model
        handled =
            wiring.set appModel model
    in
    if outMsg == wiring.noOutMsg then
        orElse handled

    else
        wiring.perform outMsg handled


noEffects : Model -> ( Model, List Effect )
noEffects model =
    ( model, [] )


{-| A key the app didn't use goes to its text box that has the focus, if one has it.
-}
typeKey : UiId.App -> Keyboard.Key -> Model -> ( Model, List Effect )
typeKey app key model =
    let
        -- The box typed in (Escape takes the focus away from it).
        focusBefore : Maybe UiId
        focusBefore =
            model.uiState.focus
    in
    case
        Ui.typeKey
            { ctrl = model.ctrl
            , shift = model.shift
            , time = Maybe.withDefault (Time.millisToPosix 0) model.time
            , clipboard = model.clipboard
            }
            key
            (windowView app model (appUiSize app model))
            model.uiState
    of
        Just result ->
            let
                typed : Model
                typed =
                    { model | uiState = result.model, clipboard = Maybe.withDefault model.clipboard result.copied }
            in
            case result.changedText of
                Just text ->
                    case focusBefore of
                        Just focus ->
                            elementChanged (TextChanged text) focus typed

                        Nothing ->
                            ( typed, [] )

                Nothing ->
                    ( typed, [] )

        Nothing ->
            ( model, [] )


{-| What an app is told with every event. An app only gets ids of its own: another app's would let it
look up that element's state.
-}
appEvent : AppWiring appModel id outMsg -> Model -> App.Event id
appEvent wiring model =
    { ctrl = model.ctrl
    , shift = model.shift
    , alt = model.alt
    , time = model.time
    , size = appUiSize wiring.app model
    , hasFocus = hasFocus wiring.app model
    , focus = Maybe.andThen wiring.ownId model.uiState.focus
    , uiState = model.uiState.uiState
    }


{-| The Ui.Model an app gives back, which it made from its `appEvent`. That doesn't say when the focus
is elsewhere, or on the app's window, so the focus stays there unless the app moved it to an element.
-}
changeUiState : UiId.App -> Ui.Model UiId -> Model -> Model
changeUiState app changed model =
    { model
        | uiState =
            { focus =
                if
                    changed.focus
                        == Nothing
                        && (not (hasFocus app model) || model.uiState.focus == Just (UiId.AppFrame app))
                then
                    model.uiState.focus

                else
                    changed.focus
            , uiState = changed.uiState
            , mouseStill = model.uiState.mouseStill
            }
    }


{-| The app keys go to: the one an element of has the focus, or with nothing focused, the
one under the mouse. None if there is no room for its window (`windows`).
-}
keyTarget : Model -> Maybe UiId.App
keyTarget model =
    (case model.uiState.focus of
        Just focus ->
            appOf focus

        Nothing ->
            windowUnderMouse model |> Maybe.map Tuple.first
    )
        |> Maybe.andThen
            (\app ->
                if shownOn (displayOf app model) app model then
                    Just app

                else
                    Nothing
            )


focusOn : Maybe UiId -> Model -> ( Model, List Effect )
focusOn focus model =
    ( { model | uiState = Ui.setFocus focus model.uiState }, [] )


{-| Puts `text` in a text box (as if it was typed there) and gives it the focus.
-}
showText : UiId -> String -> Model -> ( Model, List Effect )
showText id text model =
    focusOn
        (Just id)
        { model | uiState = Ui.insertElement id (Ui.TextInputState (TextInput.withText text)) model.uiState }


aboutApp : Model -> AppWiring () Never About.OutMsg
aboutApp _ =
    { app = UiId.AboutApp
    , ownId = \_ -> Nothing
    , get = \_ -> ()
    , set = \() model -> model
    , audio = About.audio
    , noOutMsg = About.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                About.NoOutMsg ->
                    ( model, [] )
    , handlers =
        { onAppOpen = About.onAppOpen
        , onAppClose = About.onAppClose
        , onClick = About.onClick
        , onKey = About.onKey
        , onSlide = About.onSlide
        , onTextInput = About.onTextInput
        }
    }


systemInfoApp : Model -> AppWiring SystemInfo.Model SystemInfo.Types.UiId SystemInfo.OutMsg
systemInfoApp current =
    { app = UiId.SystemInfoApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.SystemInfo appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .systemInfo
    , set = \systemInfo model -> { model | systemInfo = systemInfo }
    , audio = SystemInfo.audio
    , noOutMsg = SystemInfo.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                SystemInfo.NoOutMsg ->
                    ( model, [] )
    , handlers =
        { onAppOpen = SystemInfo.onAppOpen
        , onAppClose = SystemInfo.onAppClose
        , onClick = \event id -> SystemInfo.onClick (SystemInfo.days current) event id
        , onKey = \event press -> SystemInfo.onKey (SystemInfo.days current) event press
        , onSlide = SystemInfo.onSlide
        , onTextInput = SystemInfo.onTextInput
        }
    }


editorApp : Model -> AppWiring Editor.Model Editor.Types.UiId Editor.OutMsg
editorApp _ =
    { app = UiId.EditorApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Editor appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .editor
    , set = \editor model -> { model | editor = editor }
    , audio = Editor.audio
    , noOutMsg = Editor.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Editor.NoOutMsg ->
                    ( model, [] )

                Editor.Focus keysGoTo ->
                    focusOn (Just (editorFocus keysGoTo)) model

                Editor.FocusName ->
                    let
                        nameId : UiId
                        nameId =
                            UiId.Editor Editor.Types.NameInput

                        selectAll : TextInput.State -> TextInput.State
                        selectAll state =
                            { state
                                | cursorPosition = String.length state.text
                                , cursorSize = -(String.length state.text)
                            }
                    in
                    focusOn
                        (Just nameId)
                        { model
                            | uiState =
                                Ui.insertElement
                                    nameId
                                    (Ui.TextInputState
                                        (TextInput.replaceState selectAll (Ui.getTextInput nameId model.uiState))
                                    )
                                    model.uiState
                        }

                Editor.Show shown ->
                    let
                        withName : Ui.Model UiId
                        withName =
                            Ui.insertElement
                                (UiId.Editor Editor.Types.NameInput)
                                (Ui.TextInputState (TextInput.withText shown.name))
                                model.uiState
                    in
                    focusOn
                        (Just (editorFocus shown.focus))
                        { model
                            | uiState =
                                case shown.text of
                                    Just text ->
                                        Ui.insertElement
                                            (UiId.Editor Editor.Types.Input)
                                            (Ui.TextInputMultilineState (TextInputMultiline.withText text))
                                            withName

                                    Nothing ->
                                        withName
                        }

                Editor.ShowRow span ->
                    focusOn
                        (Just (UiId.AppFrame UiId.EditorApp))
                        { model
                            | uiState = Ui.scrollToShow (UiId.Editor Editor.Types.FilesViewport) span model.uiState
                        }

                Editor.KeyUsed ->
                    ( model, [] )
    , handlers =
        { onAppOpen = Editor.onAppOpen
        , onAppClose = Editor.onAppClose
        , onClick = Editor.onClick
        , onKey = Editor.onKey
        , onSlide = Editor.onSlide
        , onTextInput = Editor.onTextInput
        }
    }


editorFocus : Editor.KeysGoTo -> UiId
editorFocus keysGoTo =
    case keysGoTo of
        Editor.TextBox ->
            UiId.Editor Editor.Types.Input

        Editor.Window ->
            UiId.AppFrame UiId.EditorApp


newsApp : Model -> AppWiring News.Types.NewsState News.Types.UiId News.OutMsg
newsApp _ =
    { app = UiId.NewsApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.News appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .news
    , set = \news model -> { model | news = news }
    , audio = News.audio
    , noOutMsg = News.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                News.NoOutMsg ->
                    ( model, [] )

                News.Fetch effect ->
                    ( model, [ effect ] )
    , handlers =
        { onAppOpen = News.onAppOpen (httpRequestIdToString NewsRequest)
        , onAppClose = News.onAppClose
        , onClick = News.onClick
        , onKey = News.onKey
        , onSlide = News.onSlide
        , onTextInput = News.onTextInput
        }
    }


weatherApp : Model -> AppWiring Weather.WeatherState Weather.Types.UiId Weather.OutMsg
weatherApp _ =
    { app = UiId.WeatherApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Weather appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .weather
    , set = \weather model -> { model | weather = weather }
    , audio = Weather.audio
    , noOutMsg = Weather.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Weather.NoOutMsg ->
                    ( model, [] )

                Weather.Refresh ->
                    fetchWeather model
    , handlers =
        { onAppOpen = Weather.onAppOpen
        , onAppClose = Weather.onAppClose
        , onClick = Weather.onClick
        , onKey = Weather.onKey
        , onSlide = Weather.onSlide
        , onTextInput = Weather.onTextInput
        }
    }


networkApp : Model -> AppWiring Network Network.Types.UiId Network.OutMsg
networkApp _ =
    { app = UiId.NetworkApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Network appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .network
    , set = \network model -> { model | network = network }
    , audio = Network.audio
    , noOutMsg = Network.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Network.NoOutMsg ->
                    ( model, [] )

                Network.Scan ->
                    ( model, [ Effect.WifiScan ] )

                Network.Disconnect ->
                    ( { model | weather = weatherWithoutWifi model }, [ Effect.WifiDisconnect ] )

                Network.Connect effects ->
                    ( { model | weather = weatherWithoutWifi model }, effects )

                Network.TypePassword ->
                    showText Network.passwordId "" model

                Network.LeavePassword ->
                    focusOn Nothing model
    , handlers =
        { onAppOpen = Network.onAppOpen
        , onAppClose = Network.onAppClose
        , onClick = Network.onClick
        , onKey = Network.onKey
        , onSlide = Network.onSlide
        , onTextInput = Network.onTextInput
        }
    }


hackerNewsApp : Model -> AppWiring HackerNews.Model HackerNews.Types.UiId HackerNews.OutMsg
hackerNewsApp _ =
    { app = UiId.HackerNewsApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.HackerNews appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .hackerNews
    , set = \hackerNews model -> { model | hackerNews = hackerNews }
    , audio = HackerNews.audio
    , noOutMsg = HackerNews.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                HackerNews.NoOutMsg ->
                    ( model, [] )

                HackerNews.Requests effects ->
                    ( model, List.map hackerNewsEffect effects )
    , handlers =
        { onAppOpen = HackerNews.onAppOpen
        , onAppClose = HackerNews.onAppClose
        , onClick = HackerNews.onClick
        , onKey = HackerNews.onKey
        , onSlide = HackerNews.onSlide
        , onTextInput = HackerNews.onTextInput
        }
    }


emailApp : Model -> AppWiring Email.Model Email.Types.UiId Email.OutMsg
emailApp _ =
    { app = UiId.EmailApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Email appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .email
    , set = \email model -> { model | email = email }
    , audio = Email.audio
    , noOutMsg = Email.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Email.NoOutMsg ->
                    ( model, [] )

                Email.Host effects ->
                    ( model, effects )

                Email.FocusField field ->
                    focusOn (Just (UiId.Email (Email.Types.InputField field))) model
    , handlers =
        { onAppOpen = Email.onAppOpen
        , onAppClose = Email.onAppClose
        , onClick = Email.onClick
        , onKey = Email.onKey
        , onSlide = Email.onSlide
        , onTextInput = Email.onTextInput
        }
    }


webViewerApp : Model -> AppWiring WebViewer.Model WebViewer.Types.UiId WebViewer.OutMsg
webViewerApp _ =
    { app = UiId.WebViewerApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.WebViewer appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .webViewer
    , set = \webViewer model -> { model | webViewer = webViewer }
    , audio = WebViewer.audio
    , noOutMsg = WebViewer.NoOutMsg
    , perform = performWebViewer
    , handlers =
        { onAppOpen = WebViewer.onAppOpen
        , onAppClose = WebViewer.onAppClose
        , onClick = WebViewer.onClick
        , onKey = WebViewer.onKey
        , onSlide = WebViewer.onSlide
        , onTextInput = WebViewer.onTextInput
        }
    }


asciiCollabApp : Model -> AppWiring AsciiCollab.Model AsciiCollab.Types.UiId AsciiCollab.OutMsg
asciiCollabApp main_ =
    { app = UiId.AsciiCollabApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.AsciiCollab appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .asciiCollab
    , set = \asciiCollab model -> { model | asciiCollab = asciiCollab }
    , audio = AsciiCollab.audio
    , noOutMsg = AsciiCollab.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                AsciiCollab.NoOutMsg ->
                    ( model, [] )

                AsciiCollab.Host effects ->
                    ( model, effects )

                AsciiCollab.FocusGrid effects ->
                    focusOn (Just (UiId.AsciiCollab AsciiCollab.Types.GridArea)) model
                        |> Tuple.mapSecond (\_ -> effects)

                AsciiCollab.Copy text ->
                    ( { model | clipboard = text }, [] )

                AsciiCollab.OpenPage url ->
                    openInWebViewer url model

                AsciiCollab.FocusEmail ->
                    showText (UiId.AsciiCollab AsciiCollab.Types.EmailInput) "" model
    , handlers =
        { onAppOpen = AsciiCollab.onAppOpen
        , onAppClose = AsciiCollab.onAppClose
        , onClick = AsciiCollab.onClick
        , onKey = AsciiCollab.onKey main_.clipboard
        , onSlide = AsciiCollab.onSlide
        , onTextInput = AsciiCollab.onTextInput
        }
    }


calculatorApp : Model -> AppWiring Calculator.Model Calculator.Types.UiId Calculator.OutMsg
calculatorApp main_ =
    { app = UiId.CalculatorApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Calculator appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .calculator
    , set = \calculator model -> { model | calculator = calculator }
    , audio = Calculator.audio
    , noOutMsg = Calculator.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Calculator.NoOutMsg ->
                    ( model, [] )

                Calculator.TakeFocus ->
                    focusOn (Just (UiId.AppFrame UiId.CalculatorApp)) model

                Calculator.Copy text ->
                    ( { model | clipboard = text }, [] )
    , handlers =
        { onAppOpen = Calculator.onAppOpen
        , onAppClose = Calculator.onAppClose
        , onClick = Calculator.onClick
        , onKey = Calculator.onKey main_.clipboard
        , onSlide = Calculator.onSlide
        , onTextInput = Calculator.onTextInput
        }
    }


ticTacToeApp : Model -> AppWiring TicTacToe.Model TicTacToe.Types.UiId TicTacToe.OutMsg
ticTacToeApp _ =
    { app = UiId.TicTacToeApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.TicTacToe appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .ticTacToe
    , set = \ticTacToe model -> { model | ticTacToe = ticTacToe }
    , audio = TicTacToe.audio
    , noOutMsg = TicTacToe.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                TicTacToe.NoOutMsg ->
                    ( model, [] )

                TicTacToe.TakeFocus ->
                    focusOn (Just (UiId.AppFrame UiId.TicTacToeApp)) model
    , handlers =
        { onAppOpen = TicTacToe.onAppOpen
        , onAppClose = TicTacToe.onAppClose
        , onClick = TicTacToe.onClick
        , onKey = TicTacToe.onKey
        , onSlide = TicTacToe.onSlide
        , onTextInput = TicTacToe.onTextInput
        }
    }


{-| Paint. What it saves becomes functions of the module Assets.Drawings, which the Code app
shows (`drawingsChanged`).
-}
paintApp : Model -> AppWiring Paint.Model Paint.Types.UiId Paint.OutMsg
paintApp _ =
    { app = UiId.PaintApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Paint appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .paint
    , set =
        \paint model ->
            drawingsChanged Drawing.Painted
                model.paint.saved
                paint.saved
                { model
                    | paint =
                        { paint
                            | saved =
                                Drawing.keepCommitted
                                    Drawing.Painted
                                    (Code.headDrawings model.code)
                                    model.paint.saved
                                    paint.saved
                        }
                }
    , audio = Paint.audio
    , noOutMsg = Paint.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Paint.NoOutMsg ->
                    ( model, [] )

                Paint.Deleted name ->
                    ( deletedDrawing name model, [] )

                Paint.Revert name ->
                    ( revertDrawing name model, [] )

                Paint.OpenUsage index ->
                    openUsage Drawing.Painted index model

                Paint.ShowName name ->
                    showText (UiId.Paint Paint.Types.NameInput) name model

                Paint.LeaveBox ->
                    focusOn Nothing model
    , handlers =
        { onAppOpen = Paint.onAppOpen
        , onAppClose = Paint.onAppClose
        , onClick = Paint.onClick
        , onKey = Paint.onKey
        , onSlide = Paint.onSlide
        , onTextInput = Paint.onTextInput
        }
    }


{-| The Vector editor, like Paint.
-}
vectorEditorApp : Model -> AppWiring VectorEditor.Model VectorEditor.Types.UiId VectorEditor.OutMsg
vectorEditorApp _ =
    { app = UiId.VectorEditorApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.VectorEditor appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .vectorEditor
    , set =
        \vectorEditor model ->
            drawingsChanged Drawing.Vector
                model.vectorEditor.saved
                vectorEditor.saved
                { model
                    | vectorEditor =
                        { vectorEditor
                            | saved =
                                Drawing.keepCommitted
                                    Drawing.Vector
                                    (Code.headDrawings model.code)
                                    model.vectorEditor.saved
                                    vectorEditor.saved
                        }
                }
    , audio = VectorEditor.audio
    , noOutMsg = VectorEditor.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                VectorEditor.NoOutMsg ->
                    ( model, [] )

                VectorEditor.Deleted name ->
                    ( deletedDrawing name model, [] )

                VectorEditor.Revert name ->
                    ( revertDrawing name model, [] )

                VectorEditor.OpenUsage index ->
                    openUsage Drawing.Vector index model

                VectorEditor.ShowName name ->
                    showText (UiId.VectorEditor VectorEditor.Types.NameInput) name model

                VectorEditor.LeaveName ->
                    focusOn Nothing model
    , handlers =
        { onAppOpen = VectorEditor.onAppOpen
        , onAppClose = VectorEditor.onAppClose
        , onClick = VectorEditor.onClick
        , onKey = VectorEditor.onKey
        , onSlide = VectorEditor.onSlide
        , onTextInput = VectorEditor.onTextInput
        }
    }


codeApp : Model -> AppWiring Code.Model Code.Types.UiId Code.OutMsg
codeApp model =
    { app = UiId.CodeApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Code appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .code
    , set = \code model2 -> { model2 | code = code }
    , audio = Code.audio
    , noOutMsg = Code.NoOutMsg
    , perform =
        \outMsg model2 ->
            case outMsg of
                Code.NoOutMsg ->
                    ( model2, [] )

                Code.KeyUsed ->
                    ( model2, [] )

                Code.Changed uiState effects ->
                    ( changeUiState UiId.CodeApp uiState model2, effects )

                Code.FindCalls function ->
                    focusOn Nothing
                        { model2
                            | replay = Replay.findCalls function model2.replay
                            , msgHistory = MsgHistory.setRecording False model2.msgHistory
                        }
    , handlers =
        { onAppOpen = Code.onAppOpen
        , onAppClose = Code.onAppClose
        , onClick = Code.onClick (model.paint.saved ++ model.vectorEditor.saved) model.typeCheck
        , onKey = Code.onKey model.typeCheck
        , onSlide = Code.onSlide
        , onTextInput = Code.onTextInput model.typeCheck
        }
    }


mediaViewerApp : Model -> AppWiring MediaViewer.Model MediaViewer.Types.UiId MediaViewer.OutMsg
mediaViewerApp model =
    { app = UiId.MediaViewerApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.MediaViewer appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .mediaViewer
    , set = \mediaViewer model2 -> { model2 | mediaViewer = mediaViewer }
    , audio = MediaViewer.audio model.media
    , noOutMsg = MediaViewer.NoOutMsg
    , perform =
        \outMsg model2 ->
            case outMsg of
                MediaViewer.NoOutMsg ->
                    ( model2, [] )

                MediaViewer.DeleteItem index ->
                    ( { model2
                        | media = List.take index model2.media ++ List.drop (index + 1) model2.media
                        , syncthing =
                            case List.drop index model2.media |> List.head |> Maybe.andThen mediaAddress of
                                Just address ->
                                    Syncthing.fileRemoved address model2.syncthing

                                Nothing ->
                                    model2.syncthing
                        , savedPictures =
                            case List.head (List.drop index model2.media) of
                                Just (MediaViewer.SavedPicture saved) ->
                                    SavedPictures.deleted saved model2.savedPictures

                                Just (MediaViewer.Recording _) ->
                                    model2.savedPictures

                                Just (MediaViewer.Video _) ->
                                    model2.savedPictures

                                Nothing ->
                                    model2.savedPictures
                      }
                    , []
                    )

                MediaViewer.Download number url ->
                    ( model2
                    , [ Effect.Http
                            { id = httpRequestIdToString (VideoRequest number)
                            , method = "GET"
                            , url = url
                            , headers = []
                            , body = Effect.noBody

                            -- A film can take long on slow wifi.
                            , timeoutMs = Just (Duration.hours 2)
                            , maxBytes = Just (1024 * 1024 * 1024)
                            }
                      ]
                    )

                MediaViewer.ShowOnMap saved { lat, lon } ->
                    let
                        ( withMap, effects ) =
                            ensureOpen UiId.WorldMapApp
                                { model2
                                    | worldMap =
                                        WorldMap.showPicture
                                            { name = saved.name, lat = lat, lon = lon, picture = saved.preview }
                                            model2.worldMap
                                }
                    in
                    case withMap.mediaViewer.selected of
                        Just index ->
                            -- The map takes some of the viewer's room: fit the picture to what is left.
                            ( { withMap
                                | mediaViewer =
                                    MediaViewer.selectItem
                                        (Display.uiScale (displayOf UiId.MediaViewerApp withMap))
                                        (appUiSize UiId.MediaViewerApp withMap)
                                        withMap.time
                                        withMap.media
                                        index
                                        withMap.mediaViewer
                              }
                            , effects
                            )

                        Nothing ->
                            ( withMap, effects )

                MediaViewer.ShowInList part ->
                    ( { model2
                        | uiState = Ui.scrollToShow (UiId.MediaViewer MediaViewer.Types.PreviewList) part model2.uiState
                      }
                    , []
                    )
    , handlers =
        { onAppOpen = MediaViewer.onAppOpen (Display.uiScale (displayOf UiId.MediaViewerApp model)) model.media
        , onAppClose = MediaViewer.onAppClose model.media
        , onClick = MediaViewer.onClick (Display.uiScale (displayOf UiId.MediaViewerApp model)) model.media
        , onKey = MediaViewer.onKey (Display.uiScale (displayOf UiId.MediaViewerApp model)) model.media
        , onSlide = MediaViewer.onSlide model.media
        , onTextInput = MediaViewer.onTextInput
        }
    }


installApp : Model -> AppWiring Install.Model Install.Types.UiId Install.OutMsg
installApp _ =
    { app = UiId.InstallApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Install appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .install
    , set = \install model -> { model | install = install }
    , audio = Install.audio
    , noOutMsg = Install.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Install.NoOutMsg ->
                    ( model, [] )

                Install.Host effects ->
                    ( model, effects )
    , handlers =
        { onAppOpen = Install.onAppOpen
        , onAppClose = Install.onAppClose
        , onClick = Install.onClick
        , onKey = Install.onKey
        , onSlide = Install.onSlide
        , onTextInput = Install.onTextInput
        }
    }


gitApp : Model -> AppWiring Git.Types.Model Git.Types.UiId Git.OutMsg
gitApp model =
    { app = UiId.GitApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Git appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .git
    , set = \git model2 -> { model2 | git = git }
    , audio = Git.audio
    , noOutMsg = Git.NoOutMsg
    , perform =
        \outMsg model2 ->
            case outMsg of
                Git.NoOutMsg ->
                    ( model2, [] )

                Git.Changed uiState effects ->
                    ( changeUiState UiId.GitApp uiState model2, effects )

                Git.ApplyStash id uiState ->
                    case Code.stashBaseCommit id model2.code of
                        Just commit ->
                            -- A stash from before stashes: its commit's text comes first.
                            let
                                ( git, effects ) =
                                    Git.startCheckout model2.code.githubApiKey (Just id) commit model2.git
                            in
                            ( changeUiState UiId.GitApp uiState { model2 | git = git }, effects )

                        Nothing ->
                            let
                                ( code, codeUiState ) =
                                    Code.applyStash id uiState model2.code
                            in
                            openCodeEditor (changeUiState UiId.GitApp codeUiState { model2 | code = code })

                Git.DropStash id uiState ->
                    ( changeUiState UiId.GitApp uiState { model2 | code = Code.dropStash id model2.code }, [] )
    , handlers =
        { onAppOpen = Git.onAppOpen (gitRequest model)
        , onAppClose = Git.onAppClose
        , onClick = Git.onClick (gitRequest model)
        , onKey = Git.onKey (gitRequest model)
        , onSlide = Git.onSlide
        , onTextInput = Git.onTextInput
        }
    }


{-| The Model viewer shows and edits the whole Model.
-}
modelViewerApp : Model -> AppWiring ModelViewer.Model ModelViewer.Types.UiId (ModelViewer.OutMsg EditedModel)
modelViewerApp model =
    { app = UiId.ModelViewerApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.ModelViewer appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .modelViewer
    , set = \modelViewer model2 -> { model2 | modelViewer = modelViewer }
    , audio = ModelViewer.audio
    , noOutMsg = ModelViewer.NoOutMsg
    , perform =
        \outMsg current ->
            case outMsg of
                ModelViewer.NoOutMsg ->
                    ( current, [] )

                ModelViewer.Replace (EditedModel changed) ->
                    ( replaceModel changed current, [] )

                ModelViewer.StartEditing text ->
                    showText (UiId.ModelViewer ModelViewer.Types.EditInput) text current

                ModelViewer.StopEditing ->
                    focusOn Nothing current

                ModelViewer.Saved (EditedModel changed) ->
                    focusOn Nothing (replaceModel changed current)
    , handlers =
        { onAppOpen = ModelViewer.onAppOpen
        , onAppClose = ModelViewer.onAppClose
        , onClick = ModelViewer.onClick (modelTree model)
        , onKey = ModelViewer.onKey (modelTree model)
        , onSlide = ModelViewer.onSlide
        , onTextInput = ModelViewer.onTextInput
        }
    }


{-| The Model the Model viewer edited. It was made from the Model before the viewer's own
state and the focus changed.
-}
replaceModel : Model -> Model -> Model
replaceModel changed current =
    { changed
        | modelViewer = current.modelViewer
        , uiState = Ui.setFocus current.uiState.focus changed.uiState
    }


midiViewerApp : Model -> AppWiring MidiViewer.Model MidiViewer.Types.UiId MidiViewer.OutMsg
midiViewerApp main_ =
    { app = UiId.MidiViewerApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.MidiViewer appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .midiViewer
    , set = \midiViewer model -> { model | midiViewer = midiViewer }
    , audio = MidiViewer.audio main_.time
    , noOutMsg = MidiViewer.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                MidiViewer.NoOutMsg ->
                    ( model, [] )

                MidiViewer.SearchMuseScore url ->
                    openInWebViewer url model

                MidiViewer.OpenSyncthing ->
                    ensureOpen UiId.SyncthingApp model

                MidiViewer.LeaveBox ->
                    focusOn Nothing model
    , handlers =
        { onAppOpen = MidiViewer.onAppOpen
        , onAppClose = MidiViewer.onAppClose
        , onClick = MidiViewer.onClick
        , onKey = MidiViewer.onKey
        , onSlide = MidiViewer.onSlide
        , onTextInput = MidiViewer.onTextInput
        }
    }


chessApp : Model -> AppWiring Chess.Model Chess.Types.UiId Chess.OutMsg
chessApp _ =
    { app = UiId.ChessApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Chess appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .chess
    , set = \chess model -> { model | chess = chess }
    , audio = Chess.audio
    , noOutMsg = Chess.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Chess.NoOutMsg ->
                    ( model, [] )

                Chess.Host effects ->
                    ( model, effects )

                Chess.TakeFocus ->
                    focusOn (Just (UiId.AppFrame UiId.ChessApp)) model

                Chess.ClearTokenBox effects ->
                    ( { model
                        | uiState =
                            Ui.updateElement (UiId.Chess Chess.Types.TokenBox) (\_ -> Nothing) model.uiState
                      }
                    , effects
                    )
    , handlers =
        { onAppOpen = Chess.onAppOpen
        , onAppClose = Chess.onAppClose
        , onClick = Chess.onClick
        , onKey = Chess.onKey
        , onSlide = Chess.onSlide
        , onTextInput = Chess.onTextInput
        }
    }


blueskyApp : Model -> AppWiring Bluesky.Model Bluesky.Types.UiId Bluesky.OutMsg
blueskyApp _ =
    { app = UiId.BlueskyApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Bluesky appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .bluesky
    , set = \bluesky model -> { model | bluesky = bluesky }
    , audio = Bluesky.audio
    , noOutMsg = Bluesky.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Bluesky.NoOutMsg ->
                    ( model, [] )

                Bluesky.Requests effects ->
                    ( model, List.map blueskyEffect effects )
    , handlers =
        { onAppOpen = Bluesky.onAppOpen
        , onAppClose = Bluesky.onAppClose
        , onClick = Bluesky.onClick
        , onKey = Bluesky.onKey
        , onSlide = Bluesky.onSlide
        , onTextInput = Bluesky.onTextInput
        }
    }


blogsApp : Model -> AppWiring Blogs.Model Blogs.Types.UiId Blogs.OutMsg
blogsApp _ =
    { app = UiId.BlogsApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Blogs appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .blogs
    , set = \blogs model -> { model | blogs = blogs }
    , audio = Blogs.audio
    , noOutMsg = Blogs.NoOutMsg
    , perform = performBlogs
    , handlers =
        { onAppOpen = Blogs.onAppOpen
        , onAppClose = Blogs.onAppClose
        , onClick = Blogs.onClick
        , onKey = Blogs.onKey
        , onSlide = Blogs.onSlide
        , onTextInput = Blogs.onTextInput
        }
    }


redditApp : Model -> AppWiring Reddit.Model Reddit.Types.UiId Reddit.OutMsg
redditApp _ =
    { app = UiId.RedditApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Reddit appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .reddit
    , set = \reddit model -> { model | reddit = reddit }
    , audio = Reddit.audio
    , noOutMsg = Reddit.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Reddit.NoOutMsg ->
                    ( model, [] )

                Reddit.Requests effects ->
                    performReddit effects model
    , handlers =
        { onAppOpen = Reddit.onAppOpen
        , onAppClose = Reddit.onAppClose
        , onClick = Reddit.onClick
        , onKey = Reddit.onKey
        , onSlide = Reddit.onSlide
        , onTextInput = Reddit.onTextInput
        }
    }


gameBoyEffect : GameBoy.Effect -> Effect
gameBoyEffect effect =
    case effect of
        GameBoy.HttpGet request url ->
            httpGet (GameBoyRequest request) url

        GameBoy.Decode request maxSize body ->
            Async.run (asyncRequestIdToString (GameBoyJob request)) (Workers.DecodePicture maxSize body)


doomEffect : Doom.Effect -> Effect
doomEffect effect =
    case effect of
        Doom.HttpGet number url ->
            Effect.Http
                { id = httpRequestIdToString (DoomRequest number)
                , method = "GET"
                , url = url
                , headers = []
                , body = Effect.noBody
                , timeoutMs = Just (Duration.minutes 10)
                , maxBytes = Just Doom.Wads.maxBytes
                }

        Doom.Unpack number packed ->
            Async.run (asyncRequestIdToString (DoomJob number)) (Workers.UnpackWad packed)


gameBoyApp : Model -> AppWiring GameBoy.Model GameBoy.Types.UiId GameBoy.OutMsg
gameBoyApp _ =
    { app = UiId.GameBoyApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.GameBoy appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .gameBoy
    , set = \gameBoy model -> { model | gameBoy = gameBoy }
    , audio = GameBoy.audio
    , noOutMsg = GameBoy.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                GameBoy.NoOutMsg ->
                    ( model, [] )

                GameBoy.GameRemoved address ->
                    ( { model | syncthing = Syncthing.fileRemoved address model.syncthing }, [] )

                GameBoy.TakeFocus ->
                    focusOn (Just (UiId.AppFrame UiId.GameBoyApp)) model

                GameBoy.Requests effects ->
                    ( model, List.map gameBoyEffect effects )

                GameBoy.ShowSearch { title, author } effects ->
                    ( { model
                        | uiState =
                            model.uiState
                                |> Ui.insertElement
                                    (UiId.GameBoy GameBoy.Types.TitleInput)
                                    (Ui.TextInputState (TextInput.withText title))
                                |> Ui.insertElement
                                    (UiId.GameBoy GameBoy.Types.AuthorInput)
                                    (Ui.TextInputState (TextInput.withText author))
                      }
                    , List.map gameBoyEffect effects
                    )
    , handlers =
        { onAppOpen = GameBoy.onAppOpen
        , onAppClose = GameBoy.onAppClose
        , onClick = GameBoy.onClick
        , onKey = GameBoy.onKey
        , onSlide = GameBoy.onSlide
        , onTextInput = GameBoy.onTextInput
        }
    }


worldMapApp : Model -> AppWiring WorldMap.Model WorldMap.Types.UiId WorldMap.OutMsg
worldMapApp _ =
    { app = UiId.WorldMapApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.WorldMap appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .worldMap
    , set = \worldMap model -> { model | worldMap = worldMap }
    , audio = WorldMap.audio
    , noOutMsg = WorldMap.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                WorldMap.NoOutMsg ->
                    ( model, [] )

                WorldMap.Requests effects ->
                    ( model, List.map worldMapEffect effects )
    , handlers =
        { onAppOpen = WorldMap.onAppOpen
        , onAppClose = WorldMap.onAppClose
        , onClick = WorldMap.onClick
        , onKey = WorldMap.onKey
        , onSlide = WorldMap.onSlide
        , onTextInput = WorldMap.onTextInput
        }
    }


wikipediaApp : Model -> AppWiring Wikipedia.Model Wikipedia.Types.UiId Wikipedia.OutMsg
wikipediaApp _ =
    { app = UiId.WikipediaApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Wikipedia appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .wikipedia
    , set = \wikipedia model -> { model | wikipedia = wikipedia }
    , audio = Wikipedia.audio
    , noOutMsg = Wikipedia.NoOutMsg
    , perform = performWikipedia
    , handlers =
        { onAppOpen = Wikipedia.onAppOpen
        , onAppClose = Wikipedia.onAppClose
        , onClick = Wikipedia.onClick
        , onKey = Wikipedia.onKey
        , onSlide = Wikipedia.onSlide
        , onTextInput = Wikipedia.onTextInput
        }
    }


musicGet : Music.RequestId -> String -> Effect
musicGet request url =
    Effect.Http
        { id = httpRequestIdToString (MusicRequest request)
        , method = "GET"
        , url = url
        , headers = []
        , body = Effect.noBody

        -- A song is up to 16 MB, which takes a while on slow wifi.
        , timeoutMs = Just (Duration.minutes 5)
        , maxBytes = Nothing
        }


musicApp : Model -> AppWiring Music.Model Music.Types.UiId Music.OutMsg
musicApp _ =
    { app = UiId.MusicApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Music appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .music
    , set = \music model -> { model | music = music }
    , audio = Music.audio
    , noOutMsg = Music.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Music.NoOutMsg ->
                    ( model, [] )

                Music.SongRemoved address ->
                    ( { model | syncthing = Syncthing.fileRemoved address model.syncthing }, [] )

                Music.HttpGet request url ->
                    ( model, [ musicGet request url ] )

                Music.HttpGetAll requests ->
                    ( model, List.map (\( request, url ) -> musicGet request url) requests )
    , handlers =
        { onAppOpen = Music.onAppOpen
        , onAppClose = Music.onAppClose
        , onClick = Music.onClick
        , onKey = Music.onKey
        , onSlide = Music.onSlide
        , onTextInput = Music.onTextInput
        }
    }


spreadsheetApp : Model -> AppWiring Spreadsheet.Model Spreadsheet.Types.UiId Spreadsheet.OutMsg
spreadsheetApp main_ =
    let
        selectCell : { cell : Int, text : String } -> Model -> ( Model, List Effect )
        selectCell { cell, text } model =
            let
                uiState : Ui.Model UiId
                uiState =
                    model.uiState
                        |> Ui.insertElement
                            (UiId.Spreadsheet Spreadsheet.Types.FormulaBar)
                            (Ui.TextInputState (TextInput.withText text))
                        |> Ui.setFocus (Just (UiId.Spreadsheet (Spreadsheet.Types.Cell cell)))
                        |> Ui.scrollToShow
                            (UiId.Spreadsheet Spreadsheet.Types.Rows)
                            (Spreadsheet.rowSpan (appUiSize UiId.SpreadsheetApp model) cell)
            in
            ( { model | uiState = uiState }, [] )
    in
    { app = UiId.SpreadsheetApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Spreadsheet appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .spreadsheet
    , set = \spreadsheet model -> { model | spreadsheet = spreadsheet }
    , audio = Spreadsheet.audio
    , noOutMsg = Spreadsheet.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Spreadsheet.NoOutMsg ->
                    ( model, [] )

                Spreadsheet.KeyUsed ->
                    ( model, [] )

                Spreadsheet.Select selection ->
                    selectCell selection model

                Spreadsheet.TypeInBar text ->
                    showText (UiId.Spreadsheet Spreadsheet.Types.FormulaBar) text model

                Spreadsheet.Copy selection ->
                    selectCell selection { model | clipboard = selection.text }
    , handlers =
        { onAppOpen = Spreadsheet.onAppOpen
        , onAppClose = Spreadsheet.onAppClose
        , onClick = Spreadsheet.onClick
        , onKey = Spreadsheet.onKey main_.clipboard
        , onSlide = Spreadsheet.onSlide
        , onTextInput = Spreadsheet.onTextInput
        }
    }


{-| What an app's window shows: the app's own view (`appConfig`) in the window's border and fill, with a zoomed picture over it
if there is one (PictureZoom.elm).
-}
windowView : UiId.App -> Model -> Coord Units.UiPixels -> Ui.Element UiId
windowView app model size =
    let
        -- The border is drawn behind the view, so a video that fills the window covers it.
        framed : Ui.Element UiId
        framed =
            Ui.elWithId
                (UiId.AppFrame app)
                { pad = Ui.noPadding, style = Ui.windowBorderAndFill }
                ((appConfig app model).view size)
    in
    case PictureZoom.zoomedIn app model.pictureZoom of
        Just zoom ->
            Ui.inFront
                [ ( Coord.origin, framed )
                , ( Coord.origin, PictureZoom.view (uiScaleOf app model) size zoom )
                ]

        Nothing ->
            case FilePicker.openIn app model.filePicker of
                Just picking ->
                    Ui.inFront
                        [ ( Coord.origin, framed )
                        , ( Coord.origin, FilePicker.view model.lazyCache size (filePickerSources model) picking )
                        ]

                Nothing ->
                    framed


{-| Where the file picker finds files: what the apps keep.
-}
filePickerSources : Model -> FilePicker.Sources
filePickerSources model =
    { media = model.media
    , paintings = model.paint.saved
    , vectorDrawings = model.vectorEditor.saved
    , songs = model.music.songs
    , textFiles = model.editor.files
    , syncthing = model.syncthing
    }


{-| A click in the file picker: a file picked goes to the app that asked for it.
-}
clickFilePicker : FilePicker.Types.UiId -> Model -> ( Model, List Effect )
clickFilePicker id model =
    let
        ( filePicker, picked ) =
            FilePicker.click id (filePickerSources model) model.filePicker

        model2 : Model
        model2 =
            { model | filePicker = filePicker }
    in
    case picked of
        Just ( app, file ) ->
            case app of
                UiId.AtChatApp ->
                    let
                        ( atChat, outMsg ) =
                            AtChat.filePicked file model2.atChat
                    in
                    (atChatApp model2).perform outMsg { model2 | atChat = atChat }

                _ ->
                    ( model2, [] )

        Nothing ->
            ( model2, [] )


{-| What the Syncthing app asks for, with its new Model: the files that came go to their apps.
-}
syncthingActions : Model -> ( Syncthing.Model, List Syncthing.Action ) -> ( Model, List Effect )
syncthingActions model ( syncthing, actions ) =
    List.foldl
        (\action ( sofar, effects ) ->
            syncthingAction action sofar |> Tuple.mapSecond (\more -> effects ++ more)
        )
        ( { model | syncthing = syncthing }, [] )
        actions


syncthingAction : Syncthing.Action -> Model -> ( Model, List Effect )
syncthingAction action model =
    case action of
        Syncthing.Do effect ->
            ( model, [ effect ] )

        Syncthing.ReadList (Syncthing.ListNumber number) body ->
            ( model, [ Async.run (asyncRequestIdToString (SyncthingListJob number)) (Workers.SyncthingList body) ] )

        Syncthing.ReadFile (Syncthing.FileNumber number) kind bytes ->
            ( model
            , [ Async.run (asyncRequestIdToString (SyncthingFileJob number)) (Workers.SyncthingRead kind bytes) ]
            )

        Syncthing.PictureArrived file bytes ->
            let
                without : Model
                without =
                    removePicture file.address model

                ( savedPictures, effects ) =
                    SavedPictures.add file.address bytes without.savedPictures
            in
            ( { without | savedPictures = savedPictures }, List.map savedPicturesEffect effects )

        Syncthing.Gone kind file ->
            case kind of
                Syncthing.Types.Song ->
                    ( { model | music = Music.removeFile model.time file.address model.music }, [] )

                Syncthing.Types.Video ->
                    ( removeVideo file.address model, [] )

                Syncthing.Types.Picture ->
                    ( removePicture file.address model, [] )

                Syncthing.Types.Game ->
                    ( { model | gameBoy = GameBoy.removeFile file.address model.gameBoy }, [] )

                Syncthing.Types.Midi ->
                    ( model, [] )

                Syncthing.Types.Text ->
                    ( model, [] )

        Syncthing.FolderGone addresses ->
            ( removeSyncthingFiles addresses model, [] )

        Syncthing.OpenFile kind file ->
            openSyncthingFile kind file model

        Syncthing.OpenMidi file bytes ->
            case MidiViewer.loadSong file.name (LargeData.get bytes) model.midiViewer of
                Ok loaded ->
                    ensureOpen UiId.MidiViewerApp { model | midiViewer = { loaded | songList = Nothing } }

                Err problem ->
                    ( { model | syncthing = Syncthing.rejected file problem model.syncthing }, [] )

        Syncthing.OpenText file bytes ->
            case Effect.bodyToString bytes of
                Just text ->
                    let
                        ( editor, outMsg ) =
                            Editor.openText
                                { name = file.name, text = String.replace "\u{000D}" "" text }
                                (Ui.getTextInputMultiline
                                    (UiId.Editor Editor.Types.Input)
                                    model.uiState
                                ).input.current.text
                                model.editor

                        ( opened, openEffects ) =
                            ensureOpen UiId.EditorApp { model | editor = editor }

                        ( shown, showEffects ) =
                            (editorApp opened).perform outMsg opened
                    in
                    ( shown, openEffects ++ showEffects )

                Nothing ->
                    ( { model | syncthing = Syncthing.rejected file "It isn't text" model.syncthing }, [] )


{-| Shows a file that came from another device in its app: a song plays there, and a game starts. If the app doesn't have
it any more, the Syncthing app offers to fetch it again.
-}
openSyncthingFile : Syncthing.Types.Kind -> Syncthing.File -> Model -> ( Model, List Effect )
openSyncthingFile kind file model =
    let
        -- The place of the first of these that is this file.
        find : (a -> Bool) -> List a -> Maybe Int
        find isIt list =
            List.indexedMap Tuple.pair list
                |> List.filter (\( _, item ) -> isIt item)
                |> List.head
                |> Maybe.map Tuple.first

        inMediaViewer : Maybe ( Model, List Effect )
        inMediaViewer =
            find (\item -> mediaAddress item == Just file.address) model.media
                |> Maybe.map (\index -> showMedia index model)

        clickIn : UiId.App -> (Model -> ( Model, List Effect )) -> ( Model, List Effect )
        clickIn app pressed =
            let
                ( opened, effects ) =
                    ensureOpen app model
            in
            pressed opened |> Tuple.mapSecond (\more -> effects ++ more)

        shown : Maybe ( Model, List Effect )
        shown =
            case kind of
                Syncthing.Types.Picture ->
                    inMediaViewer

                Syncthing.Types.Video ->
                    inMediaViewer

                Syncthing.Types.Song ->
                    List.filter (\song -> song.url == file.address) model.music.songs
                        |> List.head
                        |> Maybe.map
                            (\song ->
                                clickIn
                                    UiId.MusicApp
                                    (\opened ->
                                        elementApp (musicApp opened) Clicked (Music.Types.SongButton song.id) opened
                                    )
                            )

                Syncthing.Types.Game ->
                    find (\game -> game.address == file.address) model.gameBoy.games
                        |> Maybe.map
                            (\index ->
                                clickIn
                                    UiId.GameBoyApp
                                    (\opened ->
                                        elementApp (gameBoyApp opened) Clicked (GameBoy.Types.PlayButton index) opened
                                    )
                            )

                Syncthing.Types.Midi ->
                    Just ( model, [] )

                Syncthing.Types.Text ->
                    -- `OpenText`'s.
                    Just ( model, [] )
    in
    case shown of
        Just result ->
            result

        Nothing ->
            ( { model | syncthing = Syncthing.fileRemoved file.address model.syncthing }, [] )


{-| Takes the files with these addresses out of their apps. There can be 10,000s.
-}
removeSyncthingFiles : SeqSet String -> Model -> Model
removeSyncthingFiles addresses model =
    let
        isGone : MediaViewer.Item -> Bool
        isGone item =
            case mediaAddress item of
                Just address ->
                    SeqSet.member address addresses

                Nothing ->
                    False

        media : List MediaViewer.Item
        media =
            List.filter (\item -> not (isGone item)) model.media
    in
    { model
        | media = media
        , mediaViewer =
            MediaViewer.itemsRemoved
                { scale = Display.uiScale (displayOf UiId.MediaViewerApp model)
                , window = appUiSize UiId.MediaViewerApp model
                , before = model.media
                , items = media
                }
                isGone
                model.mediaViewer
        , savedPictures = SeqSet.foldl SavedPictures.cancel model.savedPictures addresses
        , music =
            List.filter (\song -> SeqSet.member song.url addresses) model.music.songs
                |> List.foldl (\song music -> Music.removeFile model.time song.url music) model.music
        , gameBoy =
            List.filter (\game -> SeqSet.member game.address addresses) model.gameBoy.games
                |> List.foldl (\game gameBoy -> GameBoy.removeFile game.address gameBoy) model.gameBoy
    }


{-| Takes a picture that was saved from this address out of the Media viewer.
-}
removePicture : String -> Model -> Model
removePicture address model =
    removeMedia
        (\item ->
            case item of
                MediaViewer.SavedPicture saved ->
                    saved.shownAt == address

                MediaViewer.Recording _ ->
                    False

                MediaViewer.Video _ ->
                    False
        )
        { model | savedPictures = SavedPictures.cancel address model.savedPictures }


{-| The same for the video with this address.
-}
removeVideo : String -> Model -> Model
removeVideo address model =
    removeMedia
        (\item ->
            case item of
                MediaViewer.Video video ->
                    video.url == address

                MediaViewer.Recording _ ->
                    False

                MediaViewer.SavedPicture _ ->
                    False
        )
        model


{-| Takes the first item like this out of the Media viewer.
-}
removeMedia : (MediaViewer.Item -> Bool) -> Model -> Model
removeMedia isIt model =
    case List.indexedMap Tuple.pair model.media |> List.filter (\( _, item ) -> isIt item) of
        ( index, _ ) :: _ ->
            { model
                | media = List.take index model.media ++ List.drop (index + 1) model.media
                , mediaViewer =
                    MediaViewer.itemRemoved
                        { scale = Display.uiScale (displayOf UiId.MediaViewerApp model)
                        , window = appUiSize UiId.MediaViewerApp model
                        }
                        model.media
                        index
                        model.mediaViewer
            }

        [] ->
            model


{-| Gives a file from another device to the app for it, instead of the one that came before.
-}
addSyncthingFile : Syncthing.File -> Workers.SyncthingFile -> Model -> Model
addSyncthingFile file content model =
    case content of
        Workers.Song song ->
            { model | music = Music.addFile model.time { url = file.address, name = file.name } song model.music }

        Workers.Video video ->
            removeVideo file.address model
                |> addMedia
                    (MediaViewer.Video (MediaViewer.Videos.fromFile { url = file.address, name = file.name } video))

        Workers.Game rom ->
            { model | gameBoy = GameBoy.addFile { address = file.address, title = file.name } rom model.gameBoy }


syncthingApp : Model -> AppWiring Syncthing.Model Syncthing.Types.UiId Syncthing.OutMsg
syncthingApp _ =
    { app = UiId.SyncthingApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Syncthing appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .syncthing
    , set = \syncthing model -> { model | syncthing = syncthing }
    , audio = Syncthing.audio
    , noOutMsg = Syncthing.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Syncthing.NoOutMsg ->
                    ( model, [] )

                Syncthing.Actions actions ->
                    syncthingActions model ( model.syncthing, actions )
    , handlers =
        { onAppOpen = Syncthing.onAppOpen
        , onAppClose = Syncthing.onAppClose
        , onClick = Syncthing.onClick
        , onKey = Syncthing.onKey
        , onSlide = Syncthing.onSlide
        , onTextInput = Syncthing.onTextInput
        }
    }


atChatApp : Model -> AppWiring AtChat.Model AtChat.Types.UiId AtChat.OutMsg
atChatApp main_ =
    { app = UiId.AtChatApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.AtChat appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .atChat
    , set = \atChat model -> { model | atChat = atChat }
    , audio = AtChat.audio
    , noOutMsg = AtChat.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                AtChat.NoOutMsg ->
                    ( model, [] )

                AtChat.Do actions ->
                    let
                        -- The boxes the app puts text in.
                        withText : Model
                        withText =
                            List.foldl
                                (\( id, state ) built ->
                                    { built
                                        | uiState =
                                            Ui.insertElement
                                                (UiId.AtChat id)
                                                (AtChat.textBoxState
                                                    (appUiSize UiId.AtChatApp built)
                                                    built.atChat
                                                    id
                                                    state
                                                )
                                                built.uiState
                                    }
                                )
                                model
                                actions.setText

                        -- Only when nothing else has the focus: what the server says mustn't
                        -- move it out of another app.
                        focused : Model
                        focused =
                            case actions.focus of
                                Just id ->
                                    if model.uiState.focus == Nothing || hasFocus UiId.AtChatApp model then
                                        { withText | uiState = Ui.setFocus (Just (UiId.AtChat id)) withText.uiState }

                                    else
                                        withText

                                Nothing ->
                                    withText

                        ( opened, linkEffects ) =
                            case actions.openLink of
                                Just url ->
                                    openInWebViewer url focused

                                Nothing ->
                                    ( focused, [] )
                    in
                    ( { opened
                        | uiState = atChatScroll actions.scroll opened
                        , clipboard = Maybe.withDefault opened.clipboard actions.copy
                        , filePicker =
                            if List.member AtChat.PickFile actions.requests then
                                FilePicker.open UiId.AtChatApp opened.filePicker

                            else
                                opened.filePicker
                      }
                    , actions.effects ++ List.concatMap atChatRequest actions.requests ++ linkEffects
                    )
    , handlers =
        { onAppOpen = AtChat.onAppOpen
        , onAppClose = AtChat.onAppClose
        , onClick = AtChat.onClick main_.utcOffsetMinutes
        , onKey = AtChat.onKey main_.utcOffsetMinutes
        , onSlide = AtChat.onSlide
        , onTextInput = AtChat.onTextInput
        }
    }


{-| The id if it is of the Msgs tab.
-}
replayId : UiId -> Maybe Replay.Types.UiId
replayId id =
    case id of
        UiId.Replay replay ->
            Just replay

        _ ->
            Nothing


{-| The Code app's msgs (Replay.elm): a part of it with its own Model and ids, as it needs what only Main has.
-}
replayApp : Model -> AppWiring Replay.Model Replay.Types.UiId Replay.OutMsg
replayApp main_ =
    { app = UiId.CodeApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Replay appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .replay
    , set = \replay model -> { model | replay = replay }
    , audio = Replay.audio
    , noOutMsg = Replay.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Replay.NoOutMsg ->
                    ( model, [] )

                Replay.SetRecording recording ->
                    -- What is typed goes nowhere, rather than into the code that isn't shown now.
                    focusOn Nothing { model | msgHistory = MsgHistory.setRecording recording model.msgHistory }

                Replay.Copy text ->
                    ( { model | clipboard = text }, [] )

                Replay.BackToEditing ->
                    focusOn (Just (UiId.Code Code.Types.Input)) (showCodeEditor model)

                Replay.EditFunction place ->
                    let
                        ( code, uiState ) =
                            Code.editRunning (appUiSize UiId.CodeApp model) place model.uiState model.code
                    in
                    ( showCodeEditor { model | code = code, uiState = uiState }, [] )
    , handlers =
        { onAppOpen = Replay.onAppOpen
        , onAppClose = Replay.onAppClose
        , onClick = Replay.onClick main_.utcOffsetMinutes main_.msgHistory
        , onKey = Replay.onKey
        , onSlide = Replay.onSlide
        , onTextInput = Replay.onTextInput main_.utcOffsetMinutes
        }
    }


{-| The Code app shows its own code rather than the msgs, which are recorded again.
-}
showCodeEditor : Model -> Model
showCodeEditor model =
    { model | replay = Replay.leave model.replay, msgHistory = MsgHistory.setRecording True model.msgHistory }


{-| Opens the Code app, if it isn't open yet, on its own code.
-}
openCodeEditor : Model -> ( Model, List Effect )
openCodeEditor model =
    ensureOpen UiId.CodeApp (showCodeEditor model)


calendarApp : Model -> AppWiring Calendar.Model Calendar.Types.UiId Calendar.OutMsg
calendarApp main_ =
    { app = UiId.CalendarApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Calendar appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .calendar
    , set = \calendar model -> { model | calendar = calendar }
    , audio = Calendar.audio
    , noOutMsg = Calendar.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Calendar.NoOutMsg ->
                    ( model, [] )

                Calendar.ClearTextBox id ->
                    ( { model
                        | uiState =
                            Ui.insertElement
                                (UiId.Calendar id)
                                (Ui.TextInputState (TextInput.withText ""))
                                model.uiState
                      }
                    , []
                    )

                Calendar.LinkAdded linkId url ->
                    ( { model
                        | uiState =
                            Ui.insertElement
                                (UiId.Calendar Calendar.Types.LinkInput)
                                (Ui.TextInputState (TextInput.withText ""))
                                model.uiState
                      }
                    , [ httpGet (CalendarRequest linkId) url ]
                    )

                Calendar.Fetch links ->
                    ( model, List.map (\( linkId, url ) -> httpGet (CalendarRequest linkId) url) links )
    , handlers =
        { onAppOpen = Calendar.onAppOpen
        , onAppClose = Calendar.onAppClose
        , onClick = Calendar.onClick main_.utcOffsetMinutes
        , onKey = Calendar.onKey main_.utcOffsetMinutes
        , onSlide = Calendar.onSlide
        , onTextInput = Calendar.onTextInput
        }
    }


youTubeApp : Model -> AppWiring YouTube.Model YouTube.Types.UiId YouTube.OutMsg
youTubeApp _ =
    { app = UiId.YouTubeApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.YouTube appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .youTube
    , set = \youTube model -> { model | youTube = youTube }
    , audio = YouTube.audio
    , noOutMsg = YouTube.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                YouTube.NoOutMsg ->
                    ( model, [] )

                YouTube.Requests effects ->
                    ( model, List.map youTubeEffect effects )

                YouTube.SetVolume level ->
                    ( changeAppVolume UiId.YouTubeApp (SoundVolume.setLevel model.time level) model, [] )

                YouTube.ToggleMute ->
                    ( changeAppVolume UiId.YouTubeApp (SoundVolume.toggleMute model.time) model, [] )

                YouTube.Copy text ->
                    ( { model | clipboard = text }, [] )
    , handlers =
        { onAppOpen = YouTube.onAppOpen
        , onAppClose = YouTube.onAppClose
        , onClick = YouTube.onClick
        , onKey = YouTube.onKey
        , onSlide = YouTube.onSlide
        , onTextInput = YouTube.onTextInput
        }
    }


goGameApp : Model -> AppWiring GoGame.Model GoGame.Types.UiId GoGame.OutMsg
goGameApp _ =
    { app = UiId.GoGameApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.GoGame appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .goGame
    , set = \goGame model -> { model | goGame = goGame }
    , audio = GoGame.audio
    , noOutMsg = GoGame.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                GoGame.NoOutMsg ->
                    ( model, [] )

                GoGame.Judge jobId job ->
                    ( model, [ goGameJudge jobId job ] )
    , handlers =
        { onAppOpen = GoGame.onAppOpen
        , onAppClose = GoGame.onAppClose
        , onClick = GoGame.onClick
        , onKey = GoGame.onKey
        , onSlide = GoGame.onSlide
        , onTextInput = GoGame.onTextInput
        }
    }


doomApp : Model -> AppWiring Doom.Model Doom.Types.UiId Doom.OutMsg
doomApp _ =
    { app = UiId.DoomApp
    , ownId =
        \uiId ->
            case uiId of
                UiId.Doom appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .doom
    , set = \doom model -> { model | doom = doom }
    , audio = Doom.audio
    , noOutMsg = Doom.NoOutMsg
    , perform =
        \outMsg model ->
            case outMsg of
                Doom.NoOutMsg ->
                    ( model, [] )

                Doom.KeyUsed ->
                    ( model, [] )

                Doom.TakeFocus ->
                    focusOn (Just (UiId.AppFrame UiId.DoomApp)) model

                Doom.Requests effects ->
                    ( model, List.map doomEffect effects )
    , handlers =
        { onAppOpen = Doom.onAppOpen
        , onAppClose = Doom.onAppClose
        , onClick = Doom.onClick
        , onKey = Doom.onKey
        , onSlide = Doom.onSlide
        , onTextInput = Doom.onTextInput
        }
    }


goGameJudge : GoGame.Types.JobId -> GoGame.Bot.Job -> Effect
goGameJudge jobId job =
    Async.run (asyncRequestIdToString (GoGameJob jobId)) (Workers.WorkOutGoMove job)


{-| A worker's look at a position, for the Go app, which may ask for another.
-}
goGameAnswered : GoGame.Types.JobId -> Maybe GoGame.Bot.Analysis -> Model -> ( Model, List Effect )
goGameAnswered jobId analysis model =
    case GoGame.judged (timeMillis model) jobId analysis model.goGame of
        ( goGame, GoGame.NoOutMsg ) ->
            ( { model | goGame = goGame }, [] )

        ( goGame, GoGame.Judge next job ) ->
            ( { model | goGame = goGame }, [ goGameJudge next job ] )


goGameScreen : Model -> GoGame.Screen
goGameScreen model =
    { lazyCache = model.lazyCache, uiScale = Display.uiScale (displayOf UiId.GoGameApp model) }


thenAtChatScrolled : ( Model, List Effect ) -> ( Model, List Effect )
thenAtChatScrolled ( model, effects ) =
    atChatScrolled model |> Tuple.mapSecond (\more -> effects ++ more)


atChatScreen : Model -> { lazyCache : Ui.LazyCache UiId, uiScale : Units.UiScale }
atChatScreen model =
    { lazyCache = model.lazyCache, uiScale = Display.uiScale (displayOf UiId.AtChatApp model) }


{-| Tells the at-chat app where its conversation is scrolled to, after it was scrolled: near
the top it gets older messages, and at the bottom the new ones count as seen.
-}
atChatScrolled : Model -> ( Model, List Effect )
atChatScrolled model =
    let
        viewportId : UiId
        viewportId =
            UiId.AtChat AtChat.Types.MessagesViewport
    in
    if appIsOpen UiId.AtChatApp model then
        case
            Ui.viewportScroll
                viewportId
                (AtChat.view (atChatScreen model) (appUiSize UiId.AtChatApp model) model.utcOffsetMinutes model.atChat)
                model.uiState
        of
            Just { maxScroll } ->
                let
                    ( atChat, outMsg ) =
                        AtChat.messagesScrolled
                            { scrolled = negate (Quantity.unwrap (Ui.getViewport viewportId model.uiState).target)
                            , maxScroll = maxScroll
                            }
                            model.atChat
                in
                (atChatApp model).perform outMsg { model | atChat = atChat }

            Nothing ->
                ( model, [] )

    else
        ( model, [] )


{-| Where the at-chat app's conversation is scrolled to after a change: the model before the
change is drawn too, to see how its height changed.
-}
atChatScroll : AtChat.Scroll -> Model -> Ui.Model UiId
atChatScroll scroll model =
    let
        viewportId : UiId
        viewportId =
            UiId.AtChat AtChat.Types.MessagesViewport

        scrollOf : AtChat.Model -> Maybe { scrolled : Float, maxScroll : Float }
        scrollOf atChat =
            Ui.viewportScroll
                viewportId
                (AtChat.view (atChatScreen model) (appUiSize UiId.AtChatApp model) model.utcOffsetMinutes atChat)
                model.uiState

        toBottom : Ui.Model UiId
        toBottom =
            case scrollOf model.atChat of
                Just after ->
                    Ui.scrollViewportTo viewportId (ceiling after.maxScroll) model.uiState

                Nothing ->
                    model.uiState
    in
    case scroll of
        AtChat.NoScroll ->
            model.uiState

        AtChat.ScrollToBottom ->
            toBottom

        AtChat.FollowNewMessages before ->
            case scrollOf before of
                Just { scrolled, maxScroll } ->
                    if scrolled >= maxScroll - 8 then
                        toBottom

                    else
                        model.uiState

                Nothing ->
                    model.uiState

        AtChat.KeepNewestInPlace before ->
            case ( scrollOf before, scrollOf model.atChat ) of
                ( Just old, Just new ) ->
                    Ui.scrollViewportTo viewportId (round (old.scrolled + new.maxScroll - old.maxScroll)) model.uiState

                _ ->
                    model.uiState

        AtChat.ScrollBy pixels ->
            case scrollOf model.atChat of
                Just { scrolled } ->
                    Ui.scrollViewportTo viewportId (round scrolled + pixels) model.uiState

                Nothing ->
                    model.uiState

        AtChat.ScrollTo pixels ->
            Ui.scrollViewportTo viewportId pixels model.uiState

        AtChat.ScrollToShow place ->
            Ui.scrollToShow viewportId place model.uiState


atChatRequest : AtChat.Request -> List Effect
atChatRequest request =
    case request of
        AtChat.FetchPicture number url ->
            [ httpGet (AtChatPictureRequest number) url ]

        AtChat.DecodePicture number maybeKey body ->
            [ Async.run
                (asyncRequestIdToString (AtChatJob number))
                (case maybeKey of
                    Just key ->
                        Workers.UnlockPicture AtChat.picturePixels key body

                    Nothing ->
                        Workers.DecodePicture AtChat.picturePixels body
                )
            ]

        AtChat.PickFile ->
            -- `atChatApp` opens the file picker.
            []

        AtChat.ShieldFile upload keys file ->
            [ Async.run (asyncRequestIdToString (AtChatShieldJob upload)) (Workers.ShieldFile keys file) ]

        AtChat.Upload upload { url, headers, body } ->
            [ Effect.Http
                { id = httpRequestIdToString (AtChatUploadRequest upload)
                , method = "POST"
                , url = url
                , headers = headers
                , body = LargeData.get body
                , timeoutMs = Just (Duration.minutes 5)
                , maxBytes = Nothing
                }
            ]


{-| SkipHaltCheck: only an app's `view` needs `windows`, which doesn't call it.

What the OS needs of an app: its name, the sizes its window can be, and a view that takes the
size of its App.

-}
appConfig : UiId.App -> Model -> App
appConfig app model =
    case app of
        UiId.AboutApp ->
            { name = "About"
            , view =
                \size ->
                    About.view
                        size
                        { commit = Maybe.map .commit model.system
                        , kernel = Maybe.map .kernel model.system
                        , cpu = Maybe.map .cpu model.system
                        , memTotalMb = Maybe.map .memTotal model.stats
                        , graphics = Maybe.map .name model.renderer
                        }
            , sizes = About.windowSizes
            }

        UiId.NewsApp ->
            { name = "News"
            , view = \size -> News.view model.lazyCache (Coord.x size) (Coord.y size) model.news
            , sizes = News.windowSizes
            }

        UiId.HackerNewsApp ->
            { name = "Hacker News"
            , view = \size -> HackerNews.view model.lazyCache size model.hackerNews
            , sizes = HackerNews.windowSizes
            }

        UiId.EmailApp ->
            { name = "Email"
            , view = \size -> Email.view size model.email
            , sizes = Email.windowSizes
            }

        UiId.WebViewerApp ->
            { name = "Web viewer"
            , view = \size -> WebViewer.view model.lazyCache model.savedPictures size model.time model.webViewer
            , sizes = WebViewer.windowSizes
            }

        UiId.AsciiCollabApp ->
            { name = "Ascii collab"
            , view =
                \size ->
                    AsciiCollab.view
                        model.lazyCache
                        size
                        (case model.uiState.focus of
                            Just (UiId.AsciiCollab _) ->
                                True

                            _ ->
                                False
                        )
                        model.time
                        model.asciiCollab
            , sizes = AsciiCollab.windowSizes
            }

        UiId.CalculatorApp ->
            { name = "Calculator"
            , view =
                \size ->
                    Calculator.view
                        (hasFocus UiId.CalculatorApp model)
                        size
                        model.calculator
            , sizes = Calculator.windowSizes
            }

        UiId.TicTacToeApp ->
            { name = "Tic Tac Toe"
            , view = \size -> TicTacToe.view size model.ticTacToe
            , sizes = TicTacToe.windowSizes
            }

        UiId.PaintApp ->
            { name = "Paint"
            , view =
                \size ->
                    Paint.view
                        model.lazyCache
                        size
                        (if model.selectingText || model.ctrl then
                            -- It is dragging something, or a click would pick up a colour, so it
                            -- doesn't show the brush.
                            Nothing

                         else
                            mouseInWindow UiId.PaintApp model
                        )
                        (shownUsages Drawing.Painted model)
                        (Ui.getTextInput (UiId.Paint Paint.Types.SizeInput) model.uiState).current.text
                        (editorPictures Drawing.Painted model.paint.deleting model)
                        model.paint
            , sizes = Paint.windowSizes
            }

        UiId.VectorEditorApp ->
            { name = "Vector editor"
            , view =
                \size ->
                    VectorEditor.view
                        { lazyCache = model.lazyCache
                        , uiScale = Display.uiScale (displayOf UiId.VectorEditorApp model)
                        }
                        size
                        (shownUsages Drawing.Vector model)
                        (editorPictures Drawing.Vector model.vectorEditor.deleting model)
                        model.vectorEditor
            , sizes = VectorEditor.windowSizes
            }

        UiId.EditorApp ->
            { name = "Text editor"
            , view =
                \size ->
                    Editor.view
                        size
                        (Ui.getTextInputMultiline (UiId.Editor Editor.Types.Input) model.uiState)
                        model.editor
            , sizes = Editor.windowSizes
            }

        UiId.CodeApp ->
            { name = "Code"
            , view =
                \size ->
                    if Replay.isShown model.replay then
                        Replay.view
                            { size = size
                            , versionHere = Code.versionHere model.uiState model.code
                            , utcOffsetMinutes = model.utcOffsetMinutes
                            }
                            model.msgHistory
                            model.replay

                    else
                        Code.view
                            model.lazyCache
                            (Replay.tabs model.replay)
                            size
                            (Ui.getCodeEditor (UiId.Code Code.Types.Input) model.uiState)
                            (Code.moveTargetText model.uiState)
                            (Code.moduleSearchText model.uiState)
                            (Code.tokenText model.uiState)
                            (Maybe.map .build model.system |> Maybe.withDefault "")
                            model.upgradingTo
                            (model.uiState.focus == Just (UiId.Code Code.Types.Input))
                            model.typeCheck
                            model.code
            , sizes = Code.windowSizes
            }

        UiId.SystemInfoApp ->
            { name = "System info"
            , view = SystemInfo.view (\other -> (appConfig other model).name) model
            , sizes = SystemInfo.windowSizes
            }

        UiId.NetworkApp ->
            { name = "Network"
            , view =
                Network.view
                    (String.length (Maybe.withDefault "" (Network.typedPassword model.uiState)) <= 63)
                    model.network
            , sizes = Network.windowSizes
            }

        UiId.WeatherApp ->
            { name = "Weather"
            , view = Weather.view (Network.isOnline model.network) model.weather
            , sizes = Weather.windowSizes
            }

        UiId.InstallApp ->
            { name = "Install"
            , view = Install.view model.install
            , sizes = Install.windowSizes
            }

        UiId.ModelViewerApp ->
            { name = "Model viewer"
            , view = ModelViewer.view (modelTree model) model.modelViewer
            , sizes = ModelViewer.windowSizes
            }

        UiId.MidiViewerApp ->
            { name = "MIDI viewer"
            , view = \size -> MidiViewer.view size model.time model.midiViewer
            , sizes = MidiViewer.windowSizes
            }

        UiId.GitApp ->
            { name = "Git"
            , view = Git.view model.lazyCache (gitContext model) model.git
            , sizes = Git.windowSizes
            }

        UiId.MediaViewerApp ->
            { name = "Media viewer"
            , view =
                \size ->
                    MediaViewer.view
                        model.lazyCache
                        model.utcOffsetMinutes
                        (Display.uiScale (displayOf UiId.MediaViewerApp model))
                        model.time
                        size
                        model.media
                        model.mediaViewer
            , sizes = MediaViewer.windowSizes
            }

        UiId.ChessApp ->
            { name = "Chess"
            , view = \size -> Chess.view (chessScreen model) size model.time model.chess
            , sizes = Chess.windowSizes
            }

        UiId.BlueskyApp ->
            { name = "Bluesky"
            , view = \size -> Bluesky.view model.savedPictures size model.time model.bluesky
            , sizes = Bluesky.windowSizes
            }

        UiId.BlogsApp ->
            { name = "Blogs"
            , view = \size -> Blogs.view model.lazyCache model.savedPictures size model.blogs
            , sizes = Blogs.windowSizes
            }

        UiId.RedditApp ->
            { name = "Reddit"
            , view = \size -> Reddit.view model.savedPictures size model.time model.utcOffsetMinutes model.reddit
            , sizes = Reddit.windowSizes
            }

        UiId.GameBoyApp ->
            { name = "Game Boy"
            , view = \size -> GameBoy.view size model.gameBoy
            , sizes = GameBoy.windowSizes
            }

        UiId.WorldMapApp ->
            { name = "World map"
            , view = \size -> WorldMap.view size model.worldMap
            , sizes = WorldMap.windowSizes
            }

        UiId.WikipediaApp ->
            { name = "Wikipedia"
            , view = \size -> Wikipedia.view model.lazyCache model.savedPictures size model.wikipedia
            , sizes = Wikipedia.windowSizes
            }

        UiId.MusicApp ->
            { name = "Music"
            , view = \size -> Music.view model.time size model.music
            , sizes = Music.windowSizes
            }

        UiId.SpreadsheetApp ->
            { name = "Spreadsheet"
            , view = \size -> Spreadsheet.view size model.spreadsheet
            , sizes = Spreadsheet.windowSizes
            }

        UiId.SyncthingApp ->
            { name = "Syncthing"
            , view = \size -> Syncthing.view model.lazyCache size model.syncthing
            , sizes = Syncthing.windowSizes
            }

        UiId.AtChatApp ->
            { name = "at-chat"
            , view = \size -> AtChat.view (atChatScreen model) size model.utcOffsetMinutes model.atChat
            , sizes = AtChat.windowSizes
            }

        UiId.CalendarApp ->
            { name = "Calendar"
            , view = \size -> Calendar.view model.time model.utcOffsetMinutes model.timeZone size model.calendar
            , sizes = Calendar.windowSizes
            }

        UiId.YouTubeApp ->
            { name = "YouTube"
            , view =
                \size ->
                    YouTube.view
                        size
                        model.time
                        model.uiState.mouseStill.seconds
                        (appVolume UiId.YouTubeApp model)
                        model.youTube
            , sizes = YouTube.windowSizes
            }

        UiId.DoomApp ->
            { name = "Doom"
            , view = \size -> Doom.view size model.doom
            , sizes = Doom.windowSizes
            }

        UiId.GoGameApp ->
            { name = "Go"
            , view = \size -> GoGame.view (goGameScreen model) size model.goGame
            , sizes = GoGame.windowSizes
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
    , restored = \model -> { model | code = Code.restored model.code }
    , restartJobs = restartJobs
    , runJob = Async.runJob
    , audio = audio
    , webSocketsOpen = \ids -> GotInput (Ok (WebSocketsOpen ids))
    , draw = draw
    , isSlowToReplay = isSlowToReplay
    , snapshotWritten = SnapshotWritten
    }


{-| Persist's isSlowToReplay: a frame of a Game Boy game or of Doom takes milliseconds.
-}
isSlowToReplay : Msg -> Model -> Bool
isSlowToReplay msg model =
    case msg of
        GotInput (Ok (Frame _ _)) ->
            (appIsOpen UiId.GameBoyApp model && GameBoy.isRunning model.gameBoy)
                || (appIsOpen UiId.DoomApp model && Doom.isRunning model.doom)

        _ ->
            False


{-| The frame the host asks for with a Frame message: what each display shows, with
last frame's `Ui.lazy` elements, which are kept for the next. Also the texture atlas, as
the program starts. Persist calls it after `update`, except while replaying the log.
-}
draw : Msg -> Model -> ( Model, List Effect )
draw msg beforeDraw =
    case msg of
        GotInput (Ok (System _)) ->
            -- The host's texture atlas is the last program's, or empty: this one's own, made
            -- from elm/assets. Here rather than in `update`, as making it takes a while:
            -- replaying the log would make one for every program start in it.
            ( { beforeDraw | imageCache = ImageCache.empty }
            , List.map Effect.WriteTexture (Atlas.writes ())
            )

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

                        -- The Msgs tab's interpreter goes further here for the same reason.
                        stepped : Model
                        stepped =
                            { beforeDraw
                                | replay = Replay.frame beforeDraw.auditLog beforeDraw.msgHistory beforeDraw.replay
                            }
                    in
                    ( case TypeCheck.toSave checked of
                        Just ( saved, cache ) ->
                            { stepped | typeCheck = cache, typeCheckSaved = Just saved }

                        Nothing ->
                            { stepped | typeCheck = checked }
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
                    { unfaded
                        | uiState = Ui.fadeScrollbars elapsed mouse hovered unfaded.uiState
                        , replay =
                            Replay.hover
                                (List.head hovered |> Maybe.andThen (\( id, _ ) -> replayId id))
                                unfaded.replay
                    }

                cursor =
                    cursorShape model uis

                scenes : List { display : Int, triangles : List (Sprite.Triangle Units.DevicePixels) }
                scenes =
                    List.map
                        (\( display, ui ) -> { display = display.id, triangles = view model cursor display ui })
                        uis

                -- The image chunks on screen, found in the atlas (or put there).
                ( imageCache, placed, imageWrites ) =
                    ImageCache.place model.imageCache (List.map .triangles scenes)

                -- The same for videos, and their next pictures.
                ( videoStreams, withVideos, videoEffects ) =
                    VideoStream.place (videoFiles model) model.videoStreams placed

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
                , videoStreams = videoStreams
                , testFacts = facts
              }
            , Effect.SetCursor
                { image = Cursor.image (uiScale model) cursor, color = cursorColor model, scale = uiScale model }
                :: imageWrites
                ++ videoEffects
                ++ Effect.Render
                    (\() -> List.map2 (\scene triangles -> { scene | triangles = triangles }) scenes withVideos)
                :: factLogs
                ++ typeCheckJobs
            )

        GotInput _ ->
            ( beforeDraw, [] )

        Tick _ ->
            ( beforeDraw, [] )

        SnapshotWritten _ ->
            ( beforeDraw, [] )


{-| The videos that `Sprite.video` can show: those of every app that has any.
-}
videoFiles : Model -> List VideoFile
videoFiles model =
    MediaViewer.videoFiles model.media ++ YouTube.videoFiles model.youTube ++ AtChat.videoFiles model.atChat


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
        , StartupSound.audio model.startupSound
        , case model.notificationSoundAt of
            Just at ->
                Audio.audio StartupSound.notificationSound at

            Nothing ->
                Audio.silence
        , Audio.group (List.map (\app -> appSound app model) allApps)
        ]
        |> SoundVolume.apply model.volume


{-| What an app plays now, at its volume.
-}
appSound : UiId.App -> Model -> Audio
appSound app model =
    case appAudio app model of
        App.AppAudio soundNow ->
            if app == UiId.ChessApp && not (appIsOpen app model) then
                -- The computer can still make its move after the window closes.
                Audio.silence

            else
                soundNow model |> SoundVolume.apply (appVolume app model)

        App.NoAppAudio ->
            Audio.silence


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
            (\display ->
                Json.Encode.list (\( app, _ ) -> Json.Encode.string (appConfig app model).name) (windows model display)
            )
            model.displays
        )
    , json "buttons"
        (Json.Encode.list identity
            (List.concatMap (\( display, ui ) -> List.map (button display) (Ui.buttons model.uiState ui)) uis)
        )
    , json
        "editor"
        (Json.Encode.string
            (Ui.getTextInputMultiline (UiId.Editor Editor.Types.Input) model.uiState).input.current.text
        )
    , json "calculator" (Json.Encode.string (Calculator.display model.calculator))
    , -- Each screenshot's time, read through LargeData: a screenshot whose file is gone
      -- stops the program (scripts/test-persist.py).
      json "screenshots"
        (Json.Encode.list identity
            (List.filterMap
                (\item ->
                    case item of
                        MediaViewer.Recording shot ->
                            Just
                                (Json.Encode.int
                                    (Time.posixToMillis (NonemptyArray.head (LargeData.get shot).frames).time)
                                )

                        MediaViewer.SavedPicture _ ->
                            Nothing

                        MediaViewer.Video _ ->
                            Nothing
                )
                model.media
            )
        )
    , -- The assets' sizes, read from their files: the MIDI app's songs (bytes) and the first
      -- sprite's 2x picture (pixels) (scripts/test-persist.py).
      json "assets"
        (Json.Encode.list Json.Encode.int
            (List.map (\song -> Bytes.width (LargeData.get song.file)) MidiViewer.builtInSongs
                ++ List.map
                    (\( name, _ ) -> String.length (SpritePictures.get 2 name).rgba // 8)
                    (List.take 1 SpritePictures.all)
            )
        )
    , json "code" (Code.testFact model.code)
    , json "typecheck"
        (case TypeCheck.progress model.typeCheck of
            Just working ->
                Json.Encode.object
                    [ ( "done", Json.Encode.int working.done ), ( "total", Json.Encode.int working.total ) ]

            Nothing ->
                case Maybe.andThen (\name -> TypeCheck.latest name model.typeCheck) model.code.module_ of
                    Just checked ->
                        Json.Encode.object
                            [ ( "problems"
                              , Json.Encode.list (\problem -> Json.Encode.string problem.title) checked.problems
                              )
                            ]

                    Nothing ->
                        Json.Encode.null
        )
    , json "install" (Install.testFact model.install)
    , json "git" (Git.testFact model.git)
    , json "midi" (MidiViewer.testFact model.midiViewer)
    , json "wifi"
        (Json.Encode.object
            [ ( "state"
              , Json.Encode.string
                    (case model.network.wifiStatus.state of
                        Network.Idle ->
                            "idle"

                        Network.DisconnectedByUser ->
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
            , ( "ip"
              , Json.Encode.string (Maybe.withDefault "" (Maybe.map Network.Ipv4.toString model.network.wifiStatus.ip))
              )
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
    , json "notice" (Json.Encode.string (String.join "; " (SystemInfo.notices model)))
    , json
        "cornerNotices"
        (Json.Encode.list (\notification -> Json.Encode.string notification.text) model.notifications)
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
(AsciiCollab.elm) or the at-chat app (AtChat.elm), the only things that open one.
-}
webSocketInput : Input -> Model -> ( Model, List Effect )
webSocketInput input model =
    let
        withAsciiCollab ( asciiCollab, effects ) =
            ( { model | asciiCollab = asciiCollab }, effects )

        withAtChat ( atChat, effects ) =
            ( { model | atChat = atChat }, effects )

        performAtChat ( atChat, outMsg ) =
            (atChatApp model).perform outMsg { model | atChat = atChat }
    in
    case input of
        WebSocketsOpen ids ->
            let
                ( asciiCollab, asciiEffects ) =
                    AsciiCollab.webSocketsOpen ids model.asciiCollab

                ( atChat, atChatEffects ) =
                    AtChat.webSocketsOpen ids model.atChat
            in
            ( { model | asciiCollab = asciiCollab, atChat = atChat }, asciiEffects ++ atChatEffects )

        WebSocketOpened id headers ->
            if id == AsciiCollab.socketId then
                AsciiCollab.webSocketOpened (appUiSize UiId.AsciiCollabApp model) headers model.asciiCollab
                    |> withAsciiCollab

            else if id == AtChat.socketId then
                AtChat.webSocketOpened headers model.atChat |> performAtChat

            else
                ( model, [] )

        WebSocketMessage id data ->
            if id == AsciiCollab.socketId then
                AsciiCollab.webSocketMessage (appUiSize UiId.AsciiCollabApp model) data model.asciiCollab
                    |> withAsciiCollab

            else if id == AtChat.socketId then
                AtChat.webSocketMessage data model.atChat |> performAtChat

            else if id == AtChat.callSocketId then
                AtChat.callPacket data model.atChat |> performAtChat

            else
                ( model, [] )

        WebSocketClosed id reason ->
            if id == AsciiCollab.socketId then
                AsciiCollab.webSocketClosed reason model.asciiCollab |> withAsciiCollab

            else if id == AtChat.socketId then
                AtChat.webSocketClosed reason model.atChat |> withAtChat

            else if id == AtChat.callSocketId then
                AtChat.callClosed model.atChat |> withAtChat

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



-- APP LIST


{-| The app list, over the windows: a panel along the bottom (`appListPanel`), and on each
window its controls (`windowControls`). The panel is lower than half of the display, so it
doesn't cover the controls of the windows in the bottom half.
-}
appList : Model -> Display -> Ui.Element UiId -> Ui.Element UiId
appList model display panel =
    let
        displaySize : Coord Units.UiPixels
        displaySize =
            Display.uiSize display

        controls : ( UiId.App, Bounds Units.UiPixels ) -> ( Coord Units.UiPixels, Ui.Element UiId )
        controls ( app, { topLeft, bottomRight } ) =
            let
                element : Ui.Element UiId
                element =
                    windowControls app (Quantity.minus (Coord.x topLeft) (Coord.x bottomRight)) model
            in
            ( Coord.xy (Coord.xRaw bottomRight - Coord.xRaw (Ui.size element)) (Coord.yRaw topLeft), element )
    in
    Ui.elWithSize
        { size = displaySize, pad = Ui.noPadding, style = Ui.FillOnly (Color.rgba255 0 0 0 150) }
        (\_ ->
            Ui.inFrontClipped
                displaySize
                (( Coord.xy 0 (Coord.yRaw displaySize - Coord.yRaw (Ui.size panel)), panel )
                    :: List.map controls (windows model display)
                )
        )
        |> Ui.elWithId UiId.AppListOverlay { pad = Ui.noPadding, style = Ui.NoBorderOrFill }


{-| What is in the top right corner of an open app's window while the app list is shown: its
volume, if it makes sound, a button to close the other apps on its display, if there are
any, and a button to close it. In a window too narrow for all of that beside each other,
the buttons go under the volume.
-}
windowControls : UiId.App -> Quantity Int Units.UiPixels -> Model -> Ui.Element UiId
windowControls app windowWidth model =
    let
        closeButton : Ui.Element UiId
        closeButton =
            Ui.button { id = UiId.WindowCloseButton app, pad = Ui.padXY 16 1 } (Ui.bigText "Close")

        closeButtons : List (Ui.Element UiId)
        closeButtons =
            if List.isEmpty (otherAppsOnDisplay app model) then
                [ closeButton ]

            else
                [ Ui.button
                    { id = UiId.WindowCloseOthersButton app, pad = Ui.padXY 8 1 }
                    (Ui.text "Close others")
                , closeButton
                ]

        panel : Ui.Element UiId -> Ui.Element UiId
        panel contents =
            Ui.elWithId UiId.AppListPanel { pad = Ui.padXY 6 6, style = Ui.defaultElBorderAndFill } contents
    in
    case appAudio app model of
        App.AppAudio _ ->
            let
                volume : Ui.Element UiId
                volume =
                    SoundVolume.controls
                        { muteId = UiId.WindowMuteButton app
                        , sliderId = UiId.WindowVolumeSlider app
                        , sliderWidth = Units.ui 160
                        }
                        (appVolume app model)

                besideEachOther : Ui.Element UiId
                besideEachOther =
                    panel (Ui.row 16 (volume :: closeButtons))
            in
            if Coord.x (Ui.size besideEachOther) |> Quantity.lessThanOrEqualTo windowWidth then
                besideEachOther

            else
                panel
                    (Ui.column
                        6
                        [ volume
                        , Ui.right { width = Coord.x (Ui.size volume) } (Ui.row 16 closeButtons)
                        ]
                    )

        App.NoAppAudio ->
            panel (Ui.row 16 closeButtons)


{-| Along the bottom of the display: a button for each app, what is typed to find one, and
the row of `toolbar`. What is typed is under the buttons, so it stays where it is as fewer
of them are left.
-}
appListPanel : Display -> Model -> Ui.Element UiId
appListPanel display model =
    let
        displayWidth : Int
        displayWidth =
            Coord.xRaw (Display.uiSize display)

        inside : Quantity Int Units.UiPixels
        inside =
            Units.ui (displayWidth - 16)
    in
    Ui.elWithId
        UiId.AppListPanel
        { pad = Ui.padXY 8 8, style = Ui.FillOnly Color.fillColor }
        (Ui.column
            8
            [ appButtons display model inside
            , Ui.centerX inside (appListTyped model)
            , toolbar model inside
            ]
        )


{-| What is typed in the app list, to find an app.
-}
appListTyped : Model -> Ui.Element UiId
appListTyped model =
    let
        typed : String
        typed =
            appListText model
    in
    if typed == "" then
        Ui.colorText Color.dimTextColor "Type to find an app"

    else if List.isEmpty (appsFound model) then
        Ui.colorText Color.errorColor ("No app is called \"" ++ typed ++ "\"")

    else
        Ui.text typed


{-| A button for each app `appsFound` finds, in rows as wide as fit in `width`.
-}
appButtons : Display -> Model -> Quantity Int Units.UiPixels -> Ui.Element UiId
appButtons display model width =
    let
        openHere : List UiId.App
        openHere =
            List.map Tuple.first (windows model display)

        row : List (Ui.Element UiId) -> Ui.Element UiId
        row items =
            Ui.centerX width (Ui.row 4 (List.reverse items))
    in
    List.indexedMap
        (\i ( app, name ) ->
            let
                item : Ui.Element UiId
                item =
                    Ui.checkbox
                        { id = UiId.AppListStart app, pad = Ui.padXY 12 6, isChecked = List.member app openHere }
                        (Ui.bigText name)
            in
            if i == 0 && String.trim (appListText model) /= "" then
                -- The one Enter opens.
                Ui.withOutlineColor Color.focusedUiColor item

            else
                item
        )
        (appsFound model)
        |> List.foldl
            (\item state ->
                let
                    itemWidth : Int
                    itemWidth =
                        Coord.xRaw (Ui.size item) + 4
                in
                if state.width + itemWidth <= Units.inUi width then
                    { rows = state.rows
                    , currentRow = item :: state.currentRow
                    , width = state.width + itemWidth
                    }

                else
                    { rows = row state.currentRow :: state.rows, currentRow = [ item ], width = itemWidth }
            )
            { rows = [], currentRow = [], width = 0 }
        |> (\state -> row state.currentRow :: state.rows |> List.reverse)
        |> Ui.column 4


{-| The bottom row of the app list: the power buttons, the key that opens the list, and the
battery and clock.
-}
toolbar : Model -> Quantity Int Units.UiPixels -> Ui.Element UiId
toolbar model width =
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
    Ui.rowFromLeft
        8
        [ Ui.fixed2 (Ui.row 4 buttons)
        , Ui.fixed2 (appListKeyChooser model.appListShortcut)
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
                            case BootInfo.batteryText model.bootInfo of
                                Just text ->
                                    Ui.row
                                        0
                                        [ Ui.el
                                            { pad = Ui.padXY 6 3
                                            , style =
                                                Ui.BorderAndFill
                                                    { borderWidth = 2
                                                    , borderColor = Color.outlineColor
                                                    , fillColor = Color.fillColor
                                                    }
                                            }
                                            (Ui.colorText
                                                (if BootInfo.batteryLow model.bootInfo then
                                                    Color.errorColor

                                                 else
                                                    Color.textColor
                                                )
                                                text
                                            )
                                        , Ui.lazy2
                                            model.lazyCache
                                            Drawing.smooth
                                            { width = 20, tint = Color.white, uiScale = uiScale model }
                                            (case battery.status of
                                                BootInfo.Charging _ ->
                                                    Assets.Drawings.sprite_battery_full_charing

                                                _ ->
                                                    Assets.Drawings.sprite_battery_full
                                            )
                                        ]

                                Nothing ->
                                    Ui.empty

                        Nothing ->
                            Ui.empty
                    , clock (Units.ui room) model
                    ]
                )
        ]
        { width = Just (Units.inUi width), height = Nothing }


{-| A brightness key or the System info app's - and + buttons: one step brighter (1) or darker (-1).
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


{-| The Model as a tree, for the Model viewer (Generated/ModelTree.elm, which tools/wire
writes from the Model's types).
-}
modelTree : Model -> ModelTree.Node EditedModel
modelTree model =
    Generated.ModelTree.model (ModelTree.Put EditedModel) model


{-| What an edit in the Model viewer makes. It is a type of its own because the thousands
of functions in Generated/ModelTree.elm all have what they make in their types, and eco
writes a type alias out in full in each one: with the Model itself there, the native
compile takes a minute and a half longer.
-}
type EditedModel
    = EditedModel Model
