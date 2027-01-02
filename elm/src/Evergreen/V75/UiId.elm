module Evergreen.V75.UiId exposing (..)

{-| Every id the UI's elements have, for every app: one type, so that an app's Element
is a Main Element as it is, with no `Ui.map`, and one `Ui.LazyCache` serves every app
however its parts are nested. Each app's own ids are a type in its `<App>/Types.elm`,
in a variant named after the app.

So this module imports the modules of the types the ids hold, and of the arguments of
every `Ui.lazy` call (see `LazyKey`), and those modules mustn't import this one: an
app keeps such types in `<App>/Types.elm`, not in `<App>.elm`.

An app can only make its own ids: the code rule OnlyOwnUiIds checks that.

-}

import Evergreen.V64.FilePicker.Types
import Evergreen.V69.AsciiCollab.Types
import Evergreen.V69.Blogs.Types
import Evergreen.V69.Bluesky.Types
import Evergreen.V69.Calculator.Types
import Evergreen.V69.Calendar.Types
import Evergreen.V69.Chess.Types
import Evergreen.V69.Editor.Types
import Evergreen.V69.Email.Types
import Evergreen.V69.GameBoy.Types
import Evergreen.V69.Git.Types
import Evergreen.V69.GoGame.Types
import Evergreen.V69.HackerNews.Types
import Evergreen.V69.Install.Types
import Evergreen.V69.MediaViewer.Types
import Evergreen.V69.ModelViewer.Types
import Evergreen.V69.Music.Types
import Evergreen.V69.Network.Types
import Evergreen.V69.News.Types
import Evergreen.V69.Spreadsheet.Types
import Evergreen.V69.TicTacToe.Types
import Evergreen.V69.Weather.Types
import Evergreen.V69.WebViewer.Types
import Evergreen.V69.Wikipedia.Types
import Evergreen.V69.WorldMap.Types
import Evergreen.V70.Reddit.Types
import Evergreen.V70.Replay.Types
import Evergreen.V71.Doom.Types
import Evergreen.V72.MidiViewer.Types
import Evergreen.V72.Syncthing.Types
import Evergreen.V73.Code.Types
import Evergreen.V73.YouTube.Types
import Evergreen.V74.AtChat.Types
import Evergreen.V74.Paint.Types
import Evergreen.V74.SystemInfo.Types
import Evergreen.V75.VectorEditor.Types


type UiId
    = SystemInfo Evergreen.V74.SystemInfo.Types.UiId
    | Editor Evergreen.V69.Editor.Types.UiId
    | Weather Evergreen.V69.Weather.Types.UiId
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
    | Network Evergreen.V69.Network.Types.UiId
    | Calculator Evergreen.V69.Calculator.Types.UiId
    | TicTacToe Evergreen.V69.TicTacToe.Types.UiId
    | Paint Evergreen.V74.Paint.Types.UiId
    | Code Evergreen.V73.Code.Types.UiId
    | News Evergreen.V69.News.Types.UiId
    | HackerNews Evergreen.V69.HackerNews.Types.UiId
    | AsciiCollab Evergreen.V69.AsciiCollab.Types.UiId
    | Email Evergreen.V69.Email.Types.UiId
    | WebViewer Evergreen.V69.WebViewer.Types.UiId
    | MediaViewer Evergreen.V69.MediaViewer.Types.UiId
    | Install Evergreen.V69.Install.Types.UiId
    | Git Evergreen.V69.Git.Types.UiId
    | ModelViewer Evergreen.V69.ModelViewer.Types.UiId
    | MidiViewer Evergreen.V72.MidiViewer.Types.UiId
    | VectorEditor Evergreen.V75.VectorEditor.Types.UiId
    | Chess Evergreen.V69.Chess.Types.UiId
    | Bluesky Evergreen.V69.Bluesky.Types.UiId
    | Blogs Evergreen.V69.Blogs.Types.UiId
    | Reddit Evergreen.V70.Reddit.Types.UiId
    | GameBoy Evergreen.V69.GameBoy.Types.UiId
    | WorldMap Evergreen.V69.WorldMap.Types.UiId
    | Wikipedia Evergreen.V69.Wikipedia.Types.UiId
    | Music Evergreen.V69.Music.Types.UiId
    | Spreadsheet Evergreen.V69.Spreadsheet.Types.UiId
    | Syncthing Evergreen.V72.Syncthing.Types.UiId
    | AtChat Evergreen.V74.AtChat.Types.UiId
    | Replay Evergreen.V70.Replay.Types.UiId
    | Calendar Evergreen.V69.Calendar.Types.UiId
      -- A picture that can be saved, and its Save button, by the address it is shown from
      -- A web picture, which a click zooms, and its Save button (SavedPictures.saveable).
    | SaveablePicture { address : String, description : String }
    | SavePictureButton { address : String, description : String }
      -- What a zoomed picture covers a window with (PictureZoom.elm).
    | PictureZoomOverlay
      -- The file picker, over the window of the app that asked for a file (FilePicker.elm).
    | FilePicker Evergreen.V64.FilePicker.Types.UiId
    | YouTube Evergreen.V73.YouTube.Types.UiId
    | GoGame Evergreen.V69.GoGame.Types.UiId
    | Doom Evergreen.V71.Doom.Types.UiId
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
    = Restored
