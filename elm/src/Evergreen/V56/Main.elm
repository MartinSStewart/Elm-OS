module Evergreen.V56.Main exposing (..)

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

import Bytes exposing (Bytes)
import Bytes.Encode
import Duration exposing (Duration)
import Evergreen.V29.About.Types
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.ImageCache exposing (ImageCache)
import Evergreen.V29.Network.Ipv4
import Evergreen.V29.TicTacToe
import Evergreen.V34.Brightness
import Evergreen.V36.BootInfo
import Evergreen.V41.SoundVolume
import Evergreen.V46.HostMessage
import Evergreen.V46.WebViewer.Picture
import Evergreen.V51.Calculator.Types
import Evergreen.V51.DebugInfo.Types
import Evergreen.V51.Editor.Types
import Evergreen.V51.Install.Types
import Evergreen.V51.ModelViewer
import Evergreen.V51.TicTacToe.Types
import Evergreen.V51.Weather.Types
import Evergreen.V52.NonemptyArray
import Evergreen.V53.Drawing
import Evergreen.V54.Calculator
import Evergreen.V54.Display exposing (Display)
import Evergreen.V54.Install
import Evergreen.V54.TypeCheck
import Evergreen.V54.Units
import Evergreen.V54.VectorEditor
import Evergreen.V55.VectorEditor.Types
import Evergreen.V56.AsciiCollab
import Evergreen.V56.AsciiCollab.Types
import Evergreen.V56.Audio
import Evergreen.V56.Blogs
import Evergreen.V56.Blogs.Types
import Evergreen.V56.Bluesky
import Evergreen.V56.Bluesky.Types
import Evergreen.V56.BootInfo
import Evergreen.V56.Brightness
import Evergreen.V56.Calculator
import Evergreen.V56.Code
import Evergreen.V56.Code.GitHub
import Evergreen.V56.Code.Types
import Evergreen.V56.CodeEditor
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.DebugInfo.Types
import Evergreen.V56.Effect
import Evergreen.V56.Email
import Evergreen.V56.Email.Types
import Evergreen.V56.GameBoy
import Evergreen.V56.GameBoy.Types
import Evergreen.V56.HackerNews
import Evergreen.V56.HackerNews.Types
import Evergreen.V56.History.Types
import Evergreen.V56.ImageCache
import Evergreen.V56.Install
import Evergreen.V56.Lichess
import Evergreen.V56.Lichess.Computer
import Evergreen.V56.Lichess.Types
import Evergreen.V56.Map
import Evergreen.V56.Map.Api
import Evergreen.V56.Map.Types
import Evergreen.V56.MediaViewer
import Evergreen.V56.MediaViewer.Types
import Evergreen.V56.MidiViewer
import Evergreen.V56.MidiViewer.Types
import Evergreen.V56.ModelViewer
import Evergreen.V56.ModelViewer.Types
import Evergreen.V56.Music
import Evergreen.V56.Music.Types
import Evergreen.V56.Network exposing (Network)
import Evergreen.V56.Network.Types
import Evergreen.V56.News.Types
import Evergreen.V56.Paint
import Evergreen.V56.Paint.Types
import Evergreen.V56.PictureZoom
import Evergreen.V56.Reddit
import Evergreen.V56.Reddit.Types
import Evergreen.V56.SavedPictures
import Evergreen.V56.Scroll
import Evergreen.V56.SoundVolume
import Evergreen.V56.Spreadsheet
import Evergreen.V56.Spreadsheet.Types
import Evergreen.V56.Sprite
import Evergreen.V56.StartupSound
import Evergreen.V56.Syncthing
import Evergreen.V56.Syncthing.Types
import Evergreen.V56.TextInput
import Evergreen.V56.TextInputMultiline
import Evergreen.V56.TicTacToe
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Evergreen.V56.VectorEditor
import Evergreen.V56.Weather
import Evergreen.V56.WebViewer
import Evergreen.V56.WebViewer.Types
import Evergreen.V56.Wikipedia
import Evergreen.V56.Wikipedia.Types
import Evergreen.V56.Workers
import Json.Decode
import Json.Encode
import LargeData
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Time



-- INPUT
-- MODEL


type alias Model =
    { -- Side by side; the first is the main one, with the panels on it.
      displays : List Display
    , -- The apps open, oldest first, and the display each shows on, by Display.name; the
      -- main one if it isn't connected.
      appDisplays : SeqDict Evergreen.V56.UiId.App String
    , mouse : Coord Evergreen.V54.Units.DevicePixels
    , colorIndex : Int
    , pressed : Bool
    , renderer : Maybe Evergreen.V51.DebugInfo.Types.RendererInfo
    , stats : Maybe Evergreen.V51.DebugInfo.Types.SystemStats
    , lastFrame : Maybe Float
    , frameIntervals : List Float -- milliseconds, newest first
    , frames : Int
    , -- The host's timings of the last few frames (`frameTimingWindow`), newest first.
      frameTimings : List Evergreen.V51.DebugInfo.Types.FrameTiming
    , -- Last frame's `Ui.lazy` elements: never saved (tools/wire saves it as empty).
      lazyCache : Evergreen.V56.Ui.LazyCache UiId
    , -- Where the image chunks on screen are in the image texture: never saved (tools/wire
      -- saves it as empty).
      imageCache : ImageCache
    , -- The Code app's type check: never saved (tools/wire saves it as empty)...
      typeCheck : Evergreen.V54.TypeCheck.TypeCheckCache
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
    , weather : Evergreen.V56.Weather.WeatherState
    , lastSnapshot : Maybe { bytes : Int, time : Maybe Time.Posix } -- the newest snapshot: its size, and when it was written
    , time : Maybe Time.Posix -- the wall clock, from each Frame and the host's Tick each second
    , utcOffsetMinutes : Maybe Int -- where this computer is, from the forecast; kept when the weather goes
    , geoUrl : String
    , weatherUrl : String
    , system : Maybe Evergreen.V29.About.Types.SystemInfo

    -- How the computer slept since boot (the Debug app).
    , sleeps : Evergreen.V51.DebugInfo.Types.Sleeps
    , bootInfo : Evergreen.V36.BootInfo.Model
    , brightness : Evergreen.V34.Brightness.Model
    , volume : Evergreen.V41.SoundVolume.Model
    , news : Evergreen.V56.News.Types.NewsState
    , hackerNews : Evergreen.V56.HackerNews.Model
    , email : Evergreen.V56.Email.Model
    , webViewer : Evergreen.V56.WebViewer.Model
    , asciiCollab : Evergreen.V56.AsciiCollab.Model
    , calculator : Evergreen.V54.Calculator.Model
    , ticTacToe : Evergreen.V29.TicTacToe.Model
    , paint : Evergreen.V56.Paint.Model
    , vectorEditor : Evergreen.V54.VectorEditor.Model
    , confirmPower : Maybe PowerAction
    , code : Evergreen.V56.Code.Model
    , upgradingTo : Maybe String -- the build the host is switching to, from "switching"
    , reflashNeeded : Maybe String -- the deployed build this computer can't switch to
    , uiState : Evergreen.V56.Ui.Model UiId
    , showUiBorders : Bool

    -- The element clicked in the outline mode, and the ones it is in (innermost first),
    -- listed in the corner of the display it is on.
    , uiSourceMap : Maybe { display : Int, sources : List Evergreen.V56.Ui.Source }
    , mediaViewer : Evergreen.V56.MediaViewer.Model
    , install : Evergreen.V54.Install.Model
    , history : Evergreen.V56.History.Types.Model
    , modelViewer : Evergreen.V51.ModelViewer.Model
    , midiViewer : Evergreen.V56.MidiViewer.Model
    , screenCapture : Maybe ScreenCapture

    -- What the Media viewer shows, newest first: screenshots and screen recordings (a
    -- screenshot is a recording of one frame), and pictures saved from other apps.
    , media : List Evergreen.V56.MediaViewer.Item

    -- What the pictures' Save buttons are doing, in every app.
    , savedPictures : Evergreen.V56.SavedPictures.Model
    , -- The picture that fills an app's window, if any.
      pictureZoom : Evergreen.V56.PictureZoom.Model

    -- With ELMOS_TEST=1 on the kernel's command line, the facts the QEMU tests check, as
    -- last written to the log (see `testFacts`); Nothing otherwise.
    , testFacts : Maybe (List ( String, String ))

    -- When the test sound (the Debug app's button, and the QEMU tests) started playing.
    , testSoundAt : Maybe Time.Posix
    , startupSound : Evergreen.V56.StartupSound.Model

    -- The jobs for workers (Effect.Async) waiting for their answer, by id. Kept here, so
    -- they are saved with the Model and migrated with it, and started again after a
    -- restart (Persist's restartJobs). `update` keeps it, from the effects and answers.
    , asyncJobs : SeqDict String Evergreen.V56.Workers.Job

    -- Jobs in `asyncJobs` whose worker the computer ran out of memory for, in the order
    -- it happened: the low-memory warning lists them, to run again or stop. Persist
    -- doesn't start them again after a restart.
    , outOfMemory : List String

    -- Whether the computer is low on memory (the host says), which shows the warning.
    , memoryLow : Bool

    -- How the data disk is (the host says): low on space, or not written to.
    , storage : Evergreen.V46.HostMessage.StorageState
    , showAppList : Bool
    , lichess : Evergreen.V56.Lichess.Model
    , bluesky : Evergreen.V56.Bluesky.Model
    , blogs : Evergreen.V56.Blogs.Model
    , reddit : Evergreen.V56.Reddit.Model
    , gameBoy : Evergreen.V56.GameBoy.Model
    , map : Evergreen.V56.Map.Model
    , wikipedia : Evergreen.V56.Wikipedia.Model
    , music : Evergreen.V56.Music.Model
    , spreadsheet : Evergreen.V56.Spreadsheet.Model
    , syncthing : Evergreen.V56.Syncthing.Model
    }


{-| What Print Screen is doing.
-}
type ScreenCapture
    = -- It is held down: the screenshot taken when it went down, which letting go within a
      -- second keeps. Holding it for a second starts a recording instead.
      PrintScreenHeld { display : Display, screenshot : Evergreen.V56.Ui.Screenshot, since : Time.Posix }
      -- Recording the display, a frame each frame, until Print Screen is pressed again.
    | Recording { display : Display, recording : Evergreen.V56.Ui.ScreenRecording }


type PowerAction
    = PowerOff
    | Restart


init : Model
init =
    { displays = []
    , appDisplays = SeqDict.empty
    , mouse = Evergreen.V56.Coord.xy 320 240
    , colorIndex = 0
    , pressed = False
    , renderer = Nothing
    , stats = Nothing
    , lastFrame = Nothing
    , frameIntervals = []
    , frameTimings = []
    , frames = 0
    , lazyCache = Evergreen.V56.Ui.noLazyCache
    , imageCache = Evergreen.V56.ImageCache.empty
    , typeCheck = Evergreen.V54.TypeCheck.emptyCache
    , typeCheckSaved = Bytes.Encode.encode (Bytes.Encode.sequence [])
    , shift = False
    , ctrl = False
    , alt = False
    , capsLock = False
    , lastPressedKeys = []
    , clipboard = ""
    , selectingText = False
    , network = Evergreen.V56.Network.init
    , weather = Evergreen.V56.Weather.NoWeather
    , lastSnapshot = Nothing
    , time = Nothing
    , utcOffsetMinutes = Nothing
    , geoUrl = Evergreen.V56.Weather.defaultGeoUrl
    , weatherUrl = Evergreen.V56.Weather.defaultWeatherUrl
    , system = Nothing
    , sleeps = Evergreen.V56.DebugInfo.Types.noSleeps
    , bootInfo = Evergreen.V56.BootInfo.init
    , brightness = Evergreen.V56.Brightness.init
    , volume = Evergreen.V56.SoundVolume.init
    , news = Evergreen.V56.News.Types.NewsNotRequested
    , hackerNews = Evergreen.V56.HackerNews.init
    , email = Evergreen.V56.Email.init
    , webViewer = Evergreen.V56.WebViewer.init
    , asciiCollab = Evergreen.V56.AsciiCollab.init
    , calculator = Evergreen.V56.Calculator.init
    , ticTacToe = Evergreen.V56.TicTacToe.init
    , paint = Evergreen.V56.Paint.init
    , vectorEditor = Evergreen.V56.VectorEditor.init
    , confirmPower = Nothing
    , code = Evergreen.V56.Code.init
    , upgradingTo = Nothing
    , reflashNeeded = Nothing
    , uiState =
        Evergreen.V56.Ui.init
            |> Evergreen.V56.Ui.insertElement
                (Evergreen.V56.UiId.MidiViewer Evergreen.V56.MidiViewer.Types.TempoInput)
                (Evergreen.V56.Ui.TextInputState (Evergreen.V56.TextInput.paste "100" Evergreen.V56.TextInput.init))
            |> Evergreen.V56.Ui.insertElement
                (Evergreen.V56.UiId.MidiViewer Evergreen.V56.MidiViewer.Types.DelayInput)
                (Evergreen.V56.Ui.TextInputState (Evergreen.V56.TextInput.paste "0" Evergreen.V56.TextInput.init))
    , showUiBorders = False
    , uiSourceMap = Nothing
    , mediaViewer = Evergreen.V56.MediaViewer.init
    , install = Evergreen.V56.Install.init
    , history = Evergreen.V56.History.Types.init
    , modelViewer = Evergreen.V56.ModelViewer.init
    , midiViewer = Evergreen.V56.MidiViewer.init
    , screenCapture = Nothing
    , media = []
    , savedPictures = Evergreen.V56.SavedPictures.init
    , pictureZoom = Evergreen.V56.PictureZoom.init
    , testFacts = Nothing
    , testSoundAt = Nothing
    , startupSound = Evergreen.V56.StartupSound.init
    , asyncJobs = SeqDict.empty
    , outOfMemory = []
    , memoryLow = False
    , storage = { low = False, freeMiB = 0, notSaving = Nothing }
    , showAppList = True
    , lichess = Evergreen.V56.Lichess.init
    , bluesky = Evergreen.V56.Bluesky.init
    , blogs = Evergreen.V56.Blogs.init
    , reddit = Evergreen.V56.Reddit.init
    , gameBoy = Evergreen.V56.GameBoy.init
    , map = Evergreen.V56.Map.init
    , wikipedia = Evergreen.V56.Wikipedia.init
    , music = Evergreen.V56.Music.init
    , spreadsheet = Evergreen.V56.Spreadsheet.init
    , syncthing = Evergreen.V56.Syncthing.init
    }



-- VIEW
-- WINDOW LAYOUT
-- APPS' EVENTS
-- NETWORK AND WEATHER
-- TOOLBAR AND ABOUT PAGE
-- CODE
