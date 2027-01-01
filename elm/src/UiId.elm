module UiId exposing (App(..), LazyKey, UiId(..))

{-| Every id the UI's elements have, for every app: one type, so that an app's Element
is a Main Element as it is, with no `Ui.map`, and one `Ui.LazyCache` serves every app
however its parts are nested. Each app's own ids are a type in its `<App>/Types.elm`,
in a variant named after the app.

So this module imports the modules of the types the ids hold, and of the arguments of
every `Ui.lazy` call (see `LazyKey`), and those modules mustn't import this one: an
app keeps such types in `<App>/Types.elm`, not in `<App>.elm`.

An app can only make its own ids: the code rule OnlyOwnUiIds checks that.

-}

import AsciiCollab.Types
import AtChat.Types
import Blogs.Types
import Bluesky.Types
import Calculator.Types
import Calendar.Types
import Chess.Types
import Code.Types
import Doom.Types
import Editor.Types
import Email.Types
import FilePicker.Types
import GameBoy.Types
import Git.Types
import GoGame.Types
import HackerNews.Types
import Install.Types
import MediaViewer.Types
import MidiViewer.Types
import ModelViewer.Types
import Music.Types
import Network.Types
import News.Types
import Paint.Types
import Reddit.Types
import Replay.Types
import Spreadsheet.Types
import Syncthing.Types
import SystemInfo.Types
import TicTacToe.Types
import VectorEditor.Types
import Weather.Types
import WebViewer.Types
import Wikipedia.Types
import WorldMap.Types
import YouTube.Types


type UiId
    = SystemInfo SystemInfo.Types.UiId
    | Editor Editor.Types.UiId
    | Weather Weather.Types.UiId
    | PowerOffButton
    | RestartButton
    | ConfirmPowerButton
    | CancelPowerButton
      -- The low-memory warning's buttons for a job (Main.outOfMemory), by its id.
    | RetryJobButton String
    | StopJobButton String
      -- A notice in the corner of the screen (Notifications.elm), by its text.
    | NotificationButton String
    | BrightnessDownButton
    | BrightnessUpButton
    | VolumeDownButton
    | VolumeUpButton
    | MuteButton
    | TestSoundButton
    | OlderSoundDriverButton
    | Network Network.Types.UiId
    | Calculator Calculator.Types.UiId
    | TicTacToe TicTacToe.Types.UiId
    | Paint Paint.Types.UiId
    | Code Code.Types.UiId
    | News News.Types.UiId
    | HackerNews HackerNews.Types.UiId
    | AsciiCollab AsciiCollab.Types.UiId
    | Email Email.Types.UiId
    | WebViewer WebViewer.Types.UiId
    | MediaViewer MediaViewer.Types.UiId
    | Install Install.Types.UiId
    | Git Git.Types.UiId
    | ModelViewer ModelViewer.Types.UiId
    | MidiViewer MidiViewer.Types.UiId
    | VectorEditor VectorEditor.Types.UiId
    | Chess Chess.Types.UiId
    | Bluesky Bluesky.Types.UiId
    | Blogs Blogs.Types.UiId
    | Reddit Reddit.Types.UiId
    | GameBoy GameBoy.Types.UiId
    | WorldMap WorldMap.Types.UiId
    | Wikipedia Wikipedia.Types.UiId
    | Music Music.Types.UiId
    | Spreadsheet Spreadsheet.Types.UiId
    | Syncthing Syncthing.Types.UiId
    | AtChat AtChat.Types.UiId
    | Replay Replay.Types.UiId
    | Calendar Calendar.Types.UiId
      -- A picture that can be saved, and its Save button, by the address it is shown from
      -- A web picture, which a click zooms, and its Save button (SavedPictures.saveable).
    | SaveablePicture { address : String, description : String }
    | SavePictureButton { address : String, description : String }
      -- What a zoomed picture covers a window with (PictureZoom.elm).
    | PictureZoomOverlay
      -- The file picker, over the window of the app that asked for a file (FilePicker.elm).
    | FilePicker FilePicker.Types.UiId
    | YouTube YouTube.Types.UiId
    | GoGame GoGame.Types.UiId
    | Doom Doom.Types.UiId
      -- A line of the UI Source Map (Ctrl+Shift+Q), by its place in the list.
    | UiSourceMapLine Int
      -- The `Ui.lazy` elements, which nothing clicks or focuses.
    | Lazy LazyKey
      -- The window of an app, which all of the app's elements are in (Main.windowView). It has the
      -- focus when the app does, but nothing in it that takes keys itself, such as a text box.
    | AppFrame App
    | AppListOverlay
    | AppListStart App
      -- The parts of the app list that aren't buttons: a click there doesn't close the list.
    | AppListPanel
      -- The controls on an open app's window while the app list is shown.
    | WindowCloseButton App
    | WindowCloseOthersButton App
    | WindowMuteButton App
    | WindowVolumeSlider App
    | AppListChooseKey
      -- What is typed in the app list, to find an app: nothing to click, only its text's place.
    | AppListText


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
    | MediaViewerApp
    | InstallApp
    | GitApp
    | ModelViewerApp
    | MidiViewerApp
    | SystemInfoApp
    | NetworkApp
    | WeatherApp
    | ChessApp
    | BlueskyApp
    | BlogsApp
    | RedditApp
    | GameBoyApp
    | WorldMapApp
    | WikipediaApp
    | MusicApp
    | SpreadsheetApp
    | SyncthingApp
    | AtChatApp
    | CalendarApp
    | YouTubeApp
    | GoGameApp
    | DoomApp


{-| The keys of the `Ui.lazy` elements. The code generator (elm/src/WireGen/Lazy.elm)
replaces this with a variant for each `Ui.lazy` call in any module, holding its
arguments; nothing else matches on it, and it is never saved.
-}
type LazyKey
    = LazyKey Never
