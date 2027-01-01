module Evergreen.V73.Main exposing (..)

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

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Encode
import Dict
import Duration exposing (Duration)
import Evergreen.V29.Network.Ipv4
import Evergreen.V46.HostMessage
import Evergreen.V52.NonemptyArray
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V56.Spreadsheet
import Evergreen.V56.StartupSound
import Evergreen.V57.BootInfo
import Evergreen.V57.Brightness
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V57.ModelViewer
import Evergreen.V57.SoundVolume
import Evergreen.V57.TicTacToe
import Evergreen.V58.Notifications
import Evergreen.V59.WorldMap.Api
import Evergreen.V60.AppList
import Evergreen.V60.Code.Module
import Evergreen.V63.Atlas
import Evergreen.V63.Calendar
import Evergreen.V63.Calendar.LinkId
import Evergreen.V63.Chess.Computer
import Evergreen.V63.Effect
import Evergreen.V63.Git.CommitHash
import Evergreen.V63.Weather
import Evergreen.V64.About.Types
import Evergreen.V64.Chess
import Evergreen.V64.Chess.Board
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Display exposing (Display)
import Evergreen.V64.FilePicker.Types
import Evergreen.V64.VectorEditor
import Evergreen.V64.VideoStream
import Evergreen.V65.ImageCache exposing (ImageCache)
import Evergreen.V66.CodeEditor
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V66.TypeCheck
import Evergreen.V66.TypeCheck.Run
import Evergreen.V66.TypeCheck.Saved
import Evergreen.V67.Syncthing.Protocol
import Evergreen.V67.TextInputMultiline
import Evergreen.V68.GoGame.Bot
import Evergreen.V68.Inspect
import Evergreen.V68.MsgHistory exposing (MsgHistory)
import Evergreen.V68.Syncthing
import Evergreen.V69.AsciiCollab
import Evergreen.V69.AsciiCollab.Types
import Evergreen.V69.AtChat.Types
import Evergreen.V69.Blogs.Types
import Evergreen.V69.Bluesky.Types
import Evergreen.V69.Calculator
import Evergreen.V69.Calculator.Types
import Evergreen.V69.Calendar.Types
import Evergreen.V69.Chess.Types
import Evergreen.V69.Editor
import Evergreen.V69.Editor.Types
import Evergreen.V69.Email
import Evergreen.V69.Email.Types
import Evergreen.V69.GameBoy.Types
import Evergreen.V69.Git.Types
import Evergreen.V69.GoGame.Types
import Evergreen.V69.HackerNews
import Evergreen.V69.HackerNews.Types
import Evergreen.V69.Install
import Evergreen.V69.Install.Types
import Evergreen.V69.MediaViewer.Types
import Evergreen.V69.ModelViewer.Types
import Evergreen.V69.Music.Types
import Evergreen.V69.Network exposing (Network)
import Evergreen.V69.Network.Types
import Evergreen.V69.News.Types
import Evergreen.V69.Spreadsheet.Types
import Evergreen.V69.TicTacToe.Types
import Evergreen.V69.VectorEditor.Types
import Evergreen.V69.Weather.Types
import Evergreen.V69.WebViewer.Types
import Evergreen.V69.Wikipedia.Types
import Evergreen.V69.WorldMap.Types
import Evergreen.V70.Audio
import Evergreen.V70.AuditLog exposing (AuditLog)
import Evergreen.V70.Doom.Wads
import Evergreen.V70.GoGame
import Evergreen.V70.MediaViewer.Videos
import Evergreen.V70.Music
import Evergreen.V70.Reddit.Types
import Evergreen.V70.Replay.Types
import Evergreen.V70.TextCursor
import Evergreen.V70.VideoFile exposing (VideoFile)
import Evergreen.V71.ActiveTime exposing (ActiveTime)
import Evergreen.V71.AtChat
import Evergreen.V71.Blogs
import Evergreen.V71.Bluesky
import Evergreen.V71.Doom
import Evergreen.V71.Doom.Types
import Evergreen.V71.GameBoy
import Evergreen.V71.MediaViewer
import Evergreen.V71.Paint
import Evergreen.V71.Paint.Types
import Evergreen.V71.Reddit
import Evergreen.V71.SavedPictures
import Evergreen.V71.Ui
import Evergreen.V71.WebViewer
import Evergreen.V71.WebViewer.Picture
import Evergreen.V71.Wikipedia
import Evergreen.V71.WorldMap
import Evergreen.V72.MidiViewer
import Evergreen.V72.MidiViewer.Types
import Evergreen.V72.Replay
import Evergreen.V72.Syncthing.Types
import Evergreen.V72.Workers
import Evergreen.V73.Code
import Evergreen.V73.Code.Types
import Evergreen.V73.FilePicker
import Evergreen.V73.PictureZoom
import Evergreen.V73.SystemInfo
import Evergreen.V73.SystemInfo.Types
import Evergreen.V73.UiId exposing (UiId)
import Evergreen.V73.YouTube
import Evergreen.V73.YouTube.Types
import Json.Decode
import Json.Encode
import LargeData exposing (LargeData)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time
import Wire



-- INPUT
-- MODEL


type alias Model =
    { -- Side by side; the first is the main one, with the panels on it.
      displays : List Display
    , -- The apps open, oldest first, and the display each shows on, by Display.name; the
      -- main one if it isn't connected.
      appDisplays : SeqDict Evergreen.V73.UiId.App String
    , -- Where the window of each app was on its display when an app last opened or closed.
      -- Apps not in it get a place (Layout.elm).
      windowSlots : SeqDict Evergreen.V73.UiId.App Evergreen.V57.Layout.Slot
    , mouse : Coord Evergreen.V54.Units.DevicePixels
    , colorIndex : Int
    , pressed : Bool
    , renderer : Maybe Evergreen.V73.SystemInfo.Types.RendererInfo
    , stats : Maybe Evergreen.V73.SystemInfo.Types.SystemStats
    , lastFrame : Maybe Float
    , frameIntervals : List Float -- milliseconds, newest first
    , frames : Int
    , -- The host's timings of the last few frames (`frameTimingWindow`), newest first.
      frameTimings : List Evergreen.V73.SystemInfo.Types.FrameTiming
    , -- Last frame's `Ui.lazy` elements: never saved (tools/wire saves it as empty).
      lazyCache : Evergreen.V71.Ui.LazyCache UiId
    , -- Where the image chunks on screen are in the texture atlas: never saved (tools/wire
      -- saves it as empty).
      imageCache : ImageCache
    , -- The videos on screen, and what the host has of them: never saved (tools/wire saves it as empty).
      videoStreams : Evergreen.V64.VideoStream.VideoStreams
    , -- The Code app's type check: never saved (tools/wire saves it as empty)...
      typeCheck : Evergreen.V66.TypeCheck.TypeCheckCache
    , -- ...but what it found is (TypeCheck.toSave), for after a restart or a switch.
      typeCheckSaved : Maybe Evergreen.V66.TypeCheck.Saved.Saved
    , shift : Bool
    , ctrl : Bool
    , alt : Bool
    , capsLock : Bool
    , lastPressedKeys : List Int
    , clipboard : String

    -- Where Ctrl+click put a cursor in text that isn't a text box, to select and copy it.
    , textCursor : Maybe { display : Int, cursor : Evergreen.V70.TextCursor.Cursor UiId }
    , selectingText : Bool -- the mouse went down in the focused element (a text box, scroll bar or slider) and is still down
    , network : Network
    , weather : Evergreen.V63.Weather.WeatherState
    , lastSnapshot : Maybe { bytes : Int, time : Maybe Time.Posix } -- the newest snapshot: its size, and when it was written
    , time : Maybe Time.Posix -- the wall clock, from each Frame and the host's Tick each second
    , utcOffsetMinutes : Maybe Int -- where this computer is, from the forecast; kept when the weather goes
    , timeZone : Maybe String -- its name, such as "Europe/Stockholm", from the forecast too
    , geoUrl : String
    , weatherUrl : String
    , system : Maybe Evergreen.V64.About.Types.SystemInfo

    -- How the computer slept since boot (the System info app).
    , sleeps : Evergreen.V73.SystemInfo.Types.Sleeps
    , -- How long the user has been active in each app (the System info app's Time in apps tab).
      activeTime : ActiveTime Evergreen.V73.UiId.App
    , systemInfo : Evergreen.V73.SystemInfo.Model
    , bootInfo : Evergreen.V57.BootInfo.Model
    , brightness : Evergreen.V57.Brightness.Model
    , volume : Evergreen.V57.SoundVolume.Model
    , -- The volume of each app's own sound (App.AppAudio), under `volume`. An app that isn't here
      -- is as loud as it gets.
      appVolumes : SeqDict Evergreen.V73.UiId.App Evergreen.V57.SoundVolume.Model
    , news : Evergreen.V69.News.Types.NewsState
    , hackerNews : Evergreen.V69.HackerNews.Model
    , email : Evergreen.V69.Email.Model
    , webViewer : Evergreen.V71.WebViewer.Model
    , asciiCollab : Evergreen.V69.AsciiCollab.Model
    , calculator : Evergreen.V69.Calculator.Model
    , ticTacToe : Evergreen.V57.TicTacToe.Model
    , paint : Evergreen.V71.Paint.Model
    , vectorEditor : Evergreen.V64.VectorEditor.Model
    , editor : Evergreen.V69.Editor.Model
    , confirmPower : Maybe PowerAction
    , code : Evergreen.V73.Code.Model
    , upgradingTo : Maybe String -- the build the host is switching to, from "switching"
    , reflashNeeded : Maybe String -- the deployed build this computer can't switch to

    -- The notices in the corner of the screen.
    , notifications : Evergreen.V58.Notifications.Model
    , uiState : Evergreen.V71.Ui.Model UiId
    , showUiBorders : Bool

    -- The element clicked in the outline mode, and the ones it is in (innermost first),
    -- listed in the corner of the display it is on.
    , uiSourceMap : Maybe { display : Int, sources : List Evergreen.V71.Ui.Source }
    , mediaViewer : Evergreen.V71.MediaViewer.Model
    , install : Evergreen.V69.Install.Model
    , git : Evergreen.V69.Git.Types.Model
    , modelViewer : Evergreen.V57.ModelViewer.Model
    , midiViewer : Evergreen.V72.MidiViewer.Model
    , screenCapture : Maybe ScreenCapture

    -- What the Media viewer shows, newest first: screenshots and screen recordings (a
    -- screenshot is a recording of one frame), and pictures saved from other apps.
    , media : List Evergreen.V71.MediaViewer.Item

    -- What the pictures' Save buttons are doing, in every app.
    , savedPictures : Evergreen.V71.SavedPictures.Model
    , -- The picture that fills an app's window, if any.
      pictureZoom : Evergreen.V73.PictureZoom.Model
    , -- The file picker, over the window of an app that asked for a file (FilePicker.elm).
      filePicker : Evergreen.V73.FilePicker.Model

    -- With ELMOS_TEST=1 on the kernel's command line, the facts the QEMU tests check, as
    -- last written to the log (see `testFacts`); Nothing otherwise.
    , testFacts : Maybe (List ( String, String ))

    -- When the test sound (the System info app's button, and the QEMU tests) started playing.
    , testSoundAt : Maybe Time.Posix
    , -- A laptop's sound goes through the kernel's older driver, without its microphones (Effect.SoundDriver).
      olderSoundDriver : Bool
    , startupSound : Evergreen.V56.StartupSound.Model

    -- A laptop's lid is closed. A calendar reminder then plays a sound, as nobody sees it.
    , lidClosed : Bool

    -- When the last such sound started.
    , notificationSoundAt : Maybe Time.Posix

    -- The jobs for workers (Effect.Async) waiting for their answer, by id. Kept here, so
    -- they are saved with the Model and migrated with it, and started again after a
    -- restart (Persist's restartJobs). `update` keeps it, from the effects and answers.
    , asyncJobs : SeqDict String Evergreen.V72.Workers.Job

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
    , chess : Evergreen.V64.Chess.Model
    , bluesky : Evergreen.V71.Bluesky.Model
    , blogs : Evergreen.V71.Blogs.Model
    , reddit : Evergreen.V71.Reddit.Model
    , gameBoy : Evergreen.V71.GameBoy.Model
    , worldMap : Evergreen.V71.WorldMap.Model
    , wikipedia : Evergreen.V71.Wikipedia.Model
    , music : Evergreen.V70.Music.Model
    , spreadsheet : Evergreen.V56.Spreadsheet.Model
    , syncthing : Evergreen.V68.Syncthing.Model
    , atChat : Evergreen.V71.AtChat.Model
    , replay : Evergreen.V72.Replay.Model
    , -- The last msgs, for the Code app's Msgs tab: never saved (tools/wire saves it as empty).
      msgHistory : MsgHistory
    , -- What was done for months, in words, for the same tab.
      auditLog : AuditLog
    , calendar : Evergreen.V63.Calendar.Model
    , youTube : Evergreen.V73.YouTube.Model
    , goGame : Evergreen.V70.GoGame.Model
    , doom : Evergreen.V71.Doom.Model
    , -- What the last Effect.CapturePointer said.
      pointerCaptured : Bool
    }


{-| What Print Screen is doing.
-}
type ScreenCapture
    = -- It is held down: the screenshot taken when it went down, which letting go within a
      -- second keeps. Holding it for a second starts a recording instead.
      PrintScreenHeld { display : Display, screenshot : Evergreen.V71.Ui.Screenshot, since : Time.Posix }
      -- Recording the display, a frame each frame, until Print Screen is pressed again.
    | Recording { display : Display, recording : Evergreen.V71.Ui.ScreenRecording }


type PowerAction
    = PowerOff
    | Restart



-- VIEW
-- WINDOW LAYOUT
-- APPS' EVENTS
-- NETWORK AND WEATHER
-- APP LIST
-- CODE
