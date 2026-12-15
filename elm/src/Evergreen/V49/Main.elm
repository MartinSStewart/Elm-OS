module Evergreen.V49.Main exposing (..)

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
import Date
import Duration exposing (Duration)
import Evergreen.V29.About.Types
import Evergreen.V29.AsciiCollab
import Evergreen.V29.AsciiCollab.Types
import Evergreen.V29.Bounds exposing (Bounds)
import Evergreen.V29.Calculator
import Evergreen.V29.Calculator.Types
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Display exposing (Display)
import Evergreen.V29.Editor.Types
import Evergreen.V29.Effect exposing (HttpError(..))
import Evergreen.V29.Email
import Evergreen.V29.Email.Types
import Evergreen.V29.HackerNews
import Evergreen.V29.HackerNews.Types
import Evergreen.V29.ImageCache exposing (ImageCache)
import Evergreen.V29.Install
import Evergreen.V29.Install.Types
import Evergreen.V29.ModelViewer
import Evergreen.V29.ModelViewer.Types
import Evergreen.V29.Network
import Evergreen.V29.Network.Ipv4 as Ipv4
import Evergreen.V29.Network.Types
import Evergreen.V29.News.Types exposing (NewsState(..))
import Evergreen.V29.ScreenshotViewer
import Evergreen.V29.ScreenshotViewer.Types
import Evergreen.V29.TicTacToe
import Evergreen.V29.TicTacToe.Types
import Evergreen.V29.Units exposing (DevicePixels, UiPixels, UiScale)
import Evergreen.V29.Weather exposing (WeatherState(..))
import Evergreen.V29.Weather.Types
import Evergreen.V29.WebViewer.Types
import Evergreen.V33.History.Types
import Evergreen.V34.Brightness
import Evergreen.V36.BootInfo
import Evergreen.V38.Paint.Types
import Evergreen.V39.TypeCheck exposing (TypeCheckCache)
import Evergreen.V41.Code.Types
import Evergreen.V41.SoundVolume
import Evergreen.V43.MidiViewer
import Evergreen.V43.MidiViewer.Types
import Evergreen.V45.CodeEditor
import Evergreen.V45.Paint
import Evergreen.V45.Sprite exposing (Triangle)
import Evergreen.V45.TextInput
import Evergreen.V45.TextInputMultiline
import Evergreen.V46.HostMessage
import Evergreen.V46.Ui exposing (ElementState(..))
import Evergreen.V46.WebViewer
import Evergreen.V46.Workers
import Evergreen.V47.DebugInfo.Types
import Evergreen.V48.Code
import Evergreen.V49.UiId exposing (UiId(..))
import Evergreen.V49.VectorEditor
import Evergreen.V49.VectorEditor.Types
import Json.Decode as D
import Json.Encode as E
import LargeData exposing (LargeData)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Time



-- INPUT
-- MODEL


type alias Model =
    { -- Side by side; the first is the main one, with the panels on it.
      displays : List Display
    , -- Which display each app shows on, by Display.name; the main one if it isn't connected.
      appDisplays : SeqDict App String
    , mouse : Coord DevicePixels
    , colorIndex : Int
    , pressed : Bool
    , renderer : Maybe Evergreen.V47.DebugInfo.Types.RendererInfo
    , stats : Maybe Evergreen.V47.DebugInfo.Types.SystemStats
    , lastFrame : Maybe Float
    , frameIntervals : List Float -- milliseconds, newest first
    , frames : Int
    , -- The host's timings of the last few frames (`frameTimingWindow`), newest first.
      frameTimings : List Evergreen.V47.DebugInfo.Types.FrameTiming
    , -- Last frame's `Ui.lazy` elements: never saved (tools/wire saves it as empty).
      lazyCache : Evergreen.V46.Ui.LazyCache UiId
    , -- Where the image chunks on screen are in the image texture: never saved (tools/wire
      -- saves it as empty).
      imageCache : ImageCache
    , -- The Code app's type check: never saved (tools/wire saves it as empty)...
      typeCheck : TypeCheckCache
    , -- ...but what it found is (TypeCheck.toSave), for after a restart or a switch.
      typeCheckSaved : Bytes
    , shift : Bool
    , ctrl : Bool
    , alt : Bool
    , capsLock : Bool
    , lastPressedKeys : List Int
    , clipboard : String
    , selectingText : Bool -- the mouse went down in the focused text box and is still down
    , network : Evergreen.V29.Network.Network
    , weather : WeatherState
    , lastSnapshot : Maybe { bytes : Int, time : Maybe Time.Posix } -- the newest snapshot: its size, and when it was written
    , time : Maybe Time.Posix -- the wall clock, from each Frame and the host's Tick each second
    , utcOffsetMinutes : Maybe Int -- where this computer is, from the forecast; kept when the weather goes
    , geoUrl : String
    , weatherUrl : String
    , system : Maybe Evergreen.V29.About.Types.SystemInfo

    -- How the computer slept since boot (the Debug app).
    , sleeps : Evergreen.V47.DebugInfo.Types.Sleeps
    , bootInfo : Evergreen.V36.BootInfo.Model
    , brightness : Evergreen.V34.Brightness.Model
    , volume : Evergreen.V41.SoundVolume.Model
    , aboutOpen : Bool
    , newsOpen : Bool
    , news : NewsState
    , hackerNews : Evergreen.V29.HackerNews.Model
    , email : Evergreen.V29.Email.Model
    , webViewer : Evergreen.V46.WebViewer.Model
    , asciiCollab : Evergreen.V29.AsciiCollab.Model
    , calculator : Evergreen.V29.Calculator.Model
    , calculatorOpen : Bool
    , ticTacToe : Evergreen.V29.TicTacToe.Model
    , ticTacToeOpen : Bool
    , paint : Evergreen.V45.Paint.Model
    , vectorEditor : Evergreen.V49.VectorEditor.Model
    , confirmPower : Maybe PowerAction
    , editorOpen : Bool
    , code : Evergreen.V48.Code.Model
    , debugOpen : Bool
    , networkOpen : Bool
    , weatherOpen : Bool
    , upgradingTo : Maybe String -- the build the host is switching to, from "switching"
    , reflashNeeded : Maybe String -- the deployed build this computer can't switch to
    , uiState : Evergreen.V46.Ui.Model UiId
    , showUiBorders : Bool

    -- The element clicked in the outline mode, and the ones it is in (innermost first),
    -- listed in the corner of the display it is on.
    , uiSourceMap : Maybe { display : Int, sources : List Evergreen.V46.Ui.Source }
    , screenshotViewer : Evergreen.V29.ScreenshotViewer.Model
    , install : Evergreen.V29.Install.Model
    , history : Evergreen.V33.History.Types.Model
    , modelViewer : Evergreen.V29.ModelViewer.Model
    , midiViewer : Evergreen.V43.MidiViewer.Model
    , takingScreenshot : Maybe ScreenshotPreview
    , screenshots : List (LargeData Evergreen.V46.Ui.Screenshot)

    -- With ELMOS_TEST=1 on the kernel's command line, the facts the QEMU tests check, as
    -- last written to the log (see `testFacts`); Nothing otherwise.
    , testFacts : Maybe (List ( String, String ))

    -- When the test sound (the Debug app's button, and the QEMU tests) started playing.
    , testSoundAt : Maybe Time.Posix

    -- The jobs for workers (Effect.Async) waiting for their answer, by id. Kept here, so
    -- they are saved with the Model and migrated with it, and started again after a
    -- restart (Persist's restartJobs). `update` keeps it, from the effects and answers.
    , asyncJobs : SeqDict String Evergreen.V46.Workers.Job

    -- Jobs in `asyncJobs` whose worker the computer ran out of memory for, in the order
    -- it happened: the low-memory warning lists them, to run again or stop. Persist
    -- doesn't start them again after a restart.
    , outOfMemory : List String

    -- Whether the computer is low on memory (the host says), which shows the warning.
    , memoryLow : Bool

    -- How the data disk is (the host says): low on space, or not written to.
    , storage : Evergreen.V46.HostMessage.StorageState
    , showAppList : Bool
    }


type alias ScreenshotPreview =
    { mouse : Coord DevicePixels, bounds : Bounds DevicePixels, depth : Int }


type PowerAction
    = PowerOff
    | Restart


{-| The apps the toolbar opens. Each shows on one display: the one whose toolbar opened
it, or moved it there.
-}
type App
    = AboutApp
    | NewsApp
    | HackerNewsApp
    | EmailApp
    | WebViewerApp
    | AsciiCollabApp
    | CalculatorApp
    | TicTacToeApp
    | PaintApp
    | VectorEditorApp
    | EditorApp
    | CodeApp
    | ScreenshotViewerApp
    | InstallApp
    | HistoryApp
    | ModelViewerApp
    | MidiViewerApp
    | DebugApp
    | NetworkApp
    | WeatherApp



-- VIEW
-- WINDOW LAYOUT
-- NETWORK AND WEATHER
-- TOOLBAR AND ABOUT PAGE
-- CODE
