module Evergreen.V61.Main exposing (..)

{-| Elm OS: a mouse cursor, a toolbar with a clock, and apps that open from the toolbar,
drawn by the UI framework (Ui.elm, from town-collab). Each open app gets a window, laid
out automatically by the sizes it can be (Layout.elm, `windows`). Among them: the debug app,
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
import Evergreen.V29.Network.Ipv4
import Evergreen.V46.HostMessage
import Evergreen.V51.Calculator.Types
import Evergreen.V51.Editor.Types
import Evergreen.V51.Install.Types
import Evergreen.V51.TicTacToe.Types
import Evergreen.V51.Weather.Types
import Evergreen.V52.NonemptyArray
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V56.Effect
import Evergreen.V56.Email
import Evergreen.V56.Email.Types
import Evergreen.V56.HackerNews
import Evergreen.V56.HackerNews.Types
import Evergreen.V56.MidiViewer.Types
import Evergreen.V56.ModelViewer.Types
import Evergreen.V56.Music.Types
import Evergreen.V56.Network exposing (Network)
import Evergreen.V56.Network.Types
import Evergreen.V56.News.Types
import Evergreen.V56.Reddit.Types
import Evergreen.V56.Spreadsheet
import Evergreen.V56.Spreadsheet.Types
import Evergreen.V56.StartupSound
import Evergreen.V56.Syncthing
import Evergreen.V56.Syncthing.Types
import Evergreen.V56.WebViewer.Types
import Evergreen.V56.Wikipedia.Types
import Evergreen.V57.Blogs.Types
import Evergreen.V57.BootInfo
import Evergreen.V57.Brightness
import Evergreen.V57.Calculator
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.GameBoy.Types
import Evergreen.V57.ImageCache exposing (ImageCache)
import Evergreen.V57.Install
import Evergreen.V57.Layout
import Evergreen.V57.ModelViewer
import Evergreen.V57.Reddit
import Evergreen.V57.SavedPictures
import Evergreen.V57.SoundVolume
import Evergreen.V57.TicTacToe
import Evergreen.V57.WebViewer.Picture
import Evergreen.V58.Bluesky
import Evergreen.V58.Bluesky.Types
import Evergreen.V58.MidiViewer
import Evergreen.V58.Notifications
import Evergreen.V59.AsciiCollab
import Evergreen.V59.AsciiCollab.Types
import Evergreen.V59.Chess
import Evergreen.V59.Chess.Board
import Evergreen.V59.Chess.Computer
import Evergreen.V59.Chess.Types
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Display exposing (Display)
import Evergreen.V59.Git.Types
import Evergreen.V59.MediaViewer.Types
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V59.TextInputMultiline
import Evergreen.V59.VideoStream
import Evergreen.V59.WorldMap
import Evergreen.V59.WorldMap.Api
import Evergreen.V59.WorldMap.Types
import Evergreen.V60.AppList
import Evergreen.V60.Code
import Evergreen.V60.Code.Module
import Evergreen.V60.Code.Types
import Evergreen.V60.CodeEditor
import Evergreen.V60.Inspect
import Evergreen.V60.Paint
import Evergreen.V60.Paint.Types
import Evergreen.V60.TypeCheck
import Evergreen.V60.TypeCheck.Run
import Evergreen.V60.TypeCheck.Saved
import Evergreen.V60.Ui
import Evergreen.V60.VectorEditor
import Evergreen.V60.VectorEditor.Types
import Evergreen.V61.AtChat
import Evergreen.V61.AtChat.Types
import Evergreen.V61.Audio
import Evergreen.V61.Blogs
import Evergreen.V61.Calendar
import Evergreen.V61.Calendar.Types
import Evergreen.V61.DebugInfo.Types
import Evergreen.V61.FilePicker
import Evergreen.V61.FilePicker.Types
import Evergreen.V61.GameBoy
import Evergreen.V61.MediaViewer
import Evergreen.V61.MediaViewer.Videos
import Evergreen.V61.MsgHistory exposing (MsgHistory)
import Evergreen.V61.Music
import Evergreen.V61.PictureZoom
import Evergreen.V61.Replay
import Evergreen.V61.Replay.Types
import Evergreen.V61.UiId exposing (UiId)
import Evergreen.V61.VideoFile exposing (VideoFile)
import Evergreen.V61.Weather
import Evergreen.V61.WebViewer
import Evergreen.V61.Wikipedia
import Evergreen.V61.Workers
import Evergreen.V61.YouTube
import Evergreen.V61.YouTube.Types
import Json.Decode
import Json.Encode
import LargeData exposing (LargeData)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Time
import Wire



-- INPUT
-- MODEL


type alias Model =
    { -- Side by side; the first is the main one, with the panels on it.
      displays : List Display
    , -- The apps open, oldest first, and the display each shows on, by Display.name; the
      -- main one if it isn't connected.
      appDisplays : SeqDict Evergreen.V61.UiId.App String
    , -- Where the window of each app was on its display when an app last opened or closed.
      -- Apps not in it get a place (Layout.elm).
      windowSlots : SeqDict Evergreen.V61.UiId.App Evergreen.V57.Layout.Slot
    , mouse : Coord Evergreen.V54.Units.DevicePixels
    , colorIndex : Int
    , pressed : Bool
    , renderer : Maybe Evergreen.V61.DebugInfo.Types.RendererInfo
    , stats : Maybe Evergreen.V61.DebugInfo.Types.SystemStats
    , lastFrame : Maybe Float
    , frameIntervals : List Float -- milliseconds, newest first
    , frames : Int
    , -- The host's timings of the last few frames (`frameTimingWindow`), newest first.
      frameTimings : List Evergreen.V61.DebugInfo.Types.FrameTiming
    , -- Last frame's `Ui.lazy` elements: never saved (tools/wire saves it as empty).
      lazyCache : Evergreen.V60.Ui.LazyCache UiId
    , -- Where the image chunks on screen are in the image texture: never saved (tools/wire
      -- saves it as empty).
      imageCache : ImageCache
    , -- The videos on screen, and what the host has of them: never saved (tools/wire saves it as empty).
      videoStreams : Evergreen.V59.VideoStream.VideoStreams
    , -- The Code app's type check: never saved (tools/wire saves it as empty)...
      typeCheck : Evergreen.V60.TypeCheck.TypeCheckCache
    , -- ...but what it found is (TypeCheck.toSave), for after a restart or a switch.
      typeCheckSaved : Maybe Evergreen.V60.TypeCheck.Saved.Saved
    , shift : Bool
    , ctrl : Bool
    , alt : Bool
    , capsLock : Bool
    , lastPressedKeys : List Int
    , clipboard : String
    , selectingText : Bool -- the mouse went down in the focused element (a text box, scroll bar or slider) and is still down
    , network : Network
    , weather : Evergreen.V61.Weather.WeatherState
    , lastSnapshot : Maybe { bytes : Int, time : Maybe Time.Posix } -- the newest snapshot: its size, and when it was written
    , time : Maybe Time.Posix -- the wall clock, from each Frame and the host's Tick each second
    , utcOffsetMinutes : Maybe Int -- where this computer is, from the forecast; kept when the weather goes
    , timeZone : Maybe String -- its name, such as "Europe/Stockholm", from the forecast too
    , geoUrl : String
    , weatherUrl : String
    , system : Maybe Evergreen.V29.About.Types.SystemInfo

    -- How the computer slept since boot (the Debug app).
    , sleeps : Evergreen.V61.DebugInfo.Types.Sleeps
    , bootInfo : Evergreen.V57.BootInfo.Model
    , brightness : Evergreen.V57.Brightness.Model
    , volume : Evergreen.V57.SoundVolume.Model
    , news : Evergreen.V56.News.Types.NewsState
    , hackerNews : Evergreen.V56.HackerNews.Model
    , email : Evergreen.V56.Email.Model
    , webViewer : Evergreen.V61.WebViewer.Model
    , asciiCollab : Evergreen.V59.AsciiCollab.Model
    , calculator : Evergreen.V57.Calculator.Model
    , ticTacToe : Evergreen.V57.TicTacToe.Model
    , paint : Evergreen.V60.Paint.Model
    , vectorEditor : Evergreen.V60.VectorEditor.Model
    , confirmPower : Maybe PowerAction
    , code : Evergreen.V60.Code.Model
    , upgradingTo : Maybe String -- the build the host is switching to, from "switching"
    , reflashNeeded : Maybe String -- the deployed build this computer can't switch to

    -- The notices in the corner of the screen.
    , notifications : Evergreen.V58.Notifications.Model
    , uiState : Evergreen.V60.Ui.Model UiId
    , showUiBorders : Bool

    -- The element clicked in the outline mode, and the ones it is in (innermost first),
    -- listed in the corner of the display it is on.
    , uiSourceMap : Maybe { display : Int, sources : List Evergreen.V60.Ui.Source }
    , mediaViewer : Evergreen.V61.MediaViewer.Model
    , install : Evergreen.V57.Install.Model
    , git : Evergreen.V59.Git.Types.Model
    , modelViewer : Evergreen.V57.ModelViewer.Model
    , midiViewer : Evergreen.V58.MidiViewer.Model
    , screenCapture : Maybe ScreenCapture

    -- What the Media viewer shows, newest first: screenshots and screen recordings (a
    -- screenshot is a recording of one frame), and pictures saved from other apps.
    , media : List Evergreen.V61.MediaViewer.Item

    -- What the pictures' Save buttons are doing, in every app.
    , savedPictures : Evergreen.V57.SavedPictures.Model
    , -- The picture that fills an app's window, if any.
      pictureZoom : Evergreen.V61.PictureZoom.Model
    , -- The file picker, over the window of an app that asked for a file (FilePicker.elm).
      filePicker : Evergreen.V61.FilePicker.Model

    -- With ELMOS_TEST=1 on the kernel's command line, the facts the QEMU tests check, as
    -- last written to the log (see `testFacts`); Nothing otherwise.
    , testFacts : Maybe (List ( String, String ))

    -- When the test sound (the Debug app's button, and the QEMU tests) started playing.
    , testSoundAt : Maybe Time.Posix
    , startupSound : Evergreen.V56.StartupSound.Model

    -- A laptop's lid is closed. A calendar reminder then plays a sound, as nobody sees it.
    , lidClosed : Bool

    -- When the last such sound started.
    , notificationSoundAt : Maybe Time.Posix

    -- The jobs for workers (Effect.Async) waiting for their answer, by id. Kept here, so
    -- they are saved with the Model and migrated with it, and started again after a
    -- restart (Persist's restartJobs). `update` keeps it, from the effects and answers.
    , asyncJobs : SeqDict String Evergreen.V61.Workers.Job

    -- Jobs in `asyncJobs` whose worker the computer ran out of memory for, in the order
    -- it happened: the low-memory warning lists them, to run again or stop. Persist
    -- doesn't start them again after a restart.
    , outOfMemory : List String

    -- Whether the computer is low on memory (the host says), which shows the warning.
    , memoryLow : Bool

    -- How the data disk is (the host says): low on space, or not written to.
    , storage : Evergreen.V46.HostMessage.StorageState
    , showAppList : Bool

    -- The key that opens the app list, besides the left Windows key.
    , appListShortcut : Evergreen.V60.AppList.Shortcut
    , chess : Evergreen.V59.Chess.Model
    , bluesky : Evergreen.V58.Bluesky.Model
    , blogs : Evergreen.V61.Blogs.Model
    , reddit : Evergreen.V57.Reddit.Model
    , gameBoy : Evergreen.V61.GameBoy.Model
    , worldMap : Evergreen.V59.WorldMap.Model
    , wikipedia : Evergreen.V61.Wikipedia.Model
    , music : Evergreen.V61.Music.Model
    , spreadsheet : Evergreen.V56.Spreadsheet.Model
    , syncthing : Evergreen.V56.Syncthing.Model
    , atChat : Evergreen.V61.AtChat.Model
    , replay : Evergreen.V61.Replay.Model
    , -- The last msgs, for the Code app's Msgs tab: never saved (tools/wire saves it as empty).
      msgHistory : MsgHistory
    , calendar : Evergreen.V61.Calendar.Model
    , youTube : Evergreen.V61.YouTube.Model
    }


{-| What Print Screen is doing.
-}
type ScreenCapture
    = -- It is held down: the screenshot taken when it went down, which letting go within a
      -- second keeps. Holding it for a second starts a recording instead.
      PrintScreenHeld { display : Display, screenshot : Evergreen.V60.Ui.Screenshot, since : Time.Posix }
      -- Recording the display, a frame each frame, until Print Screen is pressed again.
    | Recording { display : Display, recording : Evergreen.V60.Ui.ScreenRecording }


type PowerAction
    = PowerOff
    | Restart



-- VIEW
-- WINDOW LAYOUT
-- APPS' EVENTS
-- NETWORK AND WEATHER
-- TOOLBAR AND ABOUT PAGE
-- CODE
