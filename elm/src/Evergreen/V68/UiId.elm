module Evergreen.V68.UiId exposing (..)

{-| Every id the UI's elements have, for every app: one type, so that an app's Element
is a Main Element as it is, with no `Ui.map`, and one `Ui.LazyCache` serves every app
however its parts are nested. Each app's own ids are a type in its `<App>/Types.elm`,
in a variant named after the app.

So this module imports the modules of the types the ids hold, and of the arguments of
every `Ui.lazy` call (see `LazyKey`), and those modules mustn't import this one: an
app keeps such types in `<App>/Types.elm`, not in `<App>.elm`.

An app can only make its own ids: the code rule OnlyOwnUiIds checks that.

-}

import Evergreen.V64.About.Types
import Evergreen.V64.AsciiCollab.Types
import Evergreen.V64.Blogs.Types
import Evergreen.V64.Bluesky.Types
import Evergreen.V64.Calculator.Types
import Evergreen.V64.Calendar.Types
import Evergreen.V64.Chess.Types
import Evergreen.V64.Code.Types
import Evergreen.V64.Email.Types
import Evergreen.V64.FilePicker.Types
import Evergreen.V64.Git.Types
import Evergreen.V64.HackerNews.Types
import Evergreen.V64.MediaViewer.Types
import Evergreen.V64.MidiViewer.Types
import Evergreen.V64.ModelViewer.Types
import Evergreen.V64.Music.Types
import Evergreen.V64.Network.Types
import Evergreen.V64.News.Types
import Evergreen.V64.Paint.Types
import Evergreen.V64.Reddit.Types
import Evergreen.V64.Spreadsheet.Types
import Evergreen.V64.TicTacToe.Types
import Evergreen.V64.VectorEditor.Types
import Evergreen.V64.Weather.Types
import Evergreen.V64.WebViewer.Types
import Evergreen.V64.Wikipedia.Types
import Evergreen.V64.WorldMap.Types
import Evergreen.V65.Install.Types
import Evergreen.V66.GameBoy.Types
import Evergreen.V66.Replay.Types
import Evergreen.V66.YouTube.Types
import Evergreen.V67.AtChat.Types
import Evergreen.V68.Editor.Types
import Evergreen.V68.GoGame.Types
import Evergreen.V68.Syncthing.Types
import Evergreen.V68.SystemInfo.Types


type UiId
    = SystemInfo Evergreen.V68.SystemInfo.Types.UiId
    | About Evergreen.V64.About.Types.UiId
    | Editor Evergreen.V68.Editor.Types.UiId
    | Weather Evergreen.V64.Weather.Types.UiId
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
    | Network Evergreen.V64.Network.Types.UiId
    | Calculator Evergreen.V64.Calculator.Types.UiId
    | TicTacToe Evergreen.V64.TicTacToe.Types.UiId
    | Paint Evergreen.V64.Paint.Types.UiId
    | Code Evergreen.V64.Code.Types.UiId
    | News Evergreen.V64.News.Types.UiId
    | HackerNews Evergreen.V64.HackerNews.Types.UiId
    | AsciiCollab Evergreen.V64.AsciiCollab.Types.UiId
    | Email Evergreen.V64.Email.Types.UiId
    | WebViewer Evergreen.V64.WebViewer.Types.UiId
    | MediaViewer Evergreen.V64.MediaViewer.Types.UiId
    | Install Evergreen.V65.Install.Types.UiId
    | Git Evergreen.V64.Git.Types.UiId
    | ModelViewer Evergreen.V64.ModelViewer.Types.UiId
    | MidiViewer Evergreen.V64.MidiViewer.Types.UiId
    | VectorEditor Evergreen.V64.VectorEditor.Types.UiId
    | Chess Evergreen.V64.Chess.Types.UiId
    | Bluesky Evergreen.V64.Bluesky.Types.UiId
    | Blogs Evergreen.V64.Blogs.Types.UiId
    | Reddit Evergreen.V64.Reddit.Types.UiId
    | GameBoy Evergreen.V66.GameBoy.Types.UiId
    | WorldMap Evergreen.V64.WorldMap.Types.UiId
    | Wikipedia Evergreen.V64.Wikipedia.Types.UiId
    | Music Evergreen.V64.Music.Types.UiId
    | Spreadsheet Evergreen.V64.Spreadsheet.Types.UiId
    | Syncthing Evergreen.V68.Syncthing.Types.UiId
    | AtChat Evergreen.V67.AtChat.Types.UiId
    | Replay Evergreen.V66.Replay.Types.UiId
    | Calendar Evergreen.V64.Calendar.Types.UiId
      -- A picture that can be saved, and its Save button, by the address it is shown from
      -- A web picture, which a click zooms, and its Save button (SavedPictures.saveable).
    | SaveablePicture { address : String, description : String }
    | SavePictureButton { address : String, description : String }
      -- What a zoomed picture covers a window with (PictureZoom.elm).
    | PictureZoomOverlay
      -- The file picker, over the window of the app that asked for a file (FilePicker.elm).
    | FilePicker Evergreen.V64.FilePicker.Types.UiId
    | YouTube Evergreen.V66.YouTube.Types.UiId
    | GoGame Evergreen.V68.GoGame.Types.UiId
      -- A line of the UI Source Map (Ctrl+Shift+Q), by its place in the list.
    | UiSourceMapLine Int
      -- The `Ui.lazy` elements, which nothing clicks or focuses.
    | Lazy LazyKey
    | AppListOverlay
    | AppListStart App
      -- The parts of the app list that aren't buttons: a click there doesn't close the list.
    | AppListPanel
      -- The controls on an open app's window while the app list is shown.
    | WindowCloseButton App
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


{-| The keys of the `Ui.lazy` elements. The code generator (elm/src/WireGen/Lazy.elm)
replaces this with a variant for each `Ui.lazy` call in any module, holding its
arguments; nothing else matches on it, and it is never saved.
-}
type LazyKey
    = Restored
