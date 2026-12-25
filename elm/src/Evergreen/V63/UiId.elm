module Evergreen.V63.UiId exposing (..)

{-| Every id the UI's elements have, for every app: one type, so that an app's Element
is a Main Element as it is, with no `Ui.map`, and one `Ui.LazyCache` serves every app
however its parts are nested. Each app's own ids are a type in its `<App>/Types.elm`,
in a variant named after the app.

So this module imports the modules of the types the ids hold, and of the arguments of
every `Ui.lazy` call (see `LazyKey`), and those modules mustn't import this one: an
app keeps such types in `<App>/Types.elm`, not in `<App>.elm`.

An app can only make its own ids: the elm-review rule OnlyOwnUiIds checks that.

-}

import Evergreen.V51.Calculator.Types
import Evergreen.V51.Editor.Types
import Evergreen.V51.Install.Types
import Evergreen.V51.TicTacToe.Types
import Evergreen.V51.Weather.Types
import Evergreen.V56.HackerNews.Types
import Evergreen.V56.MidiViewer.Types
import Evergreen.V56.ModelViewer.Types
import Evergreen.V56.Network.Types
import Evergreen.V56.Reddit.Types
import Evergreen.V56.Spreadsheet.Types
import Evergreen.V56.WebViewer.Types
import Evergreen.V56.Wikipedia.Types
import Evergreen.V59.AsciiCollab.Types
import Evergreen.V59.MediaViewer.Types
import Evergreen.V59.WorldMap.Types
import Evergreen.V60.Paint.Types
import Evergreen.V60.VectorEditor.Types
import Evergreen.V61.DebugInfo.Types
import Evergreen.V61.FilePicker.Types
import Evergreen.V61.Replay.Types
import Evergreen.V63.AtChat.Types
import Evergreen.V63.Blogs.Types
import Evergreen.V63.Bluesky.Types
import Evergreen.V63.Calendar.Types
import Evergreen.V63.Chess.Types
import Evergreen.V63.Code.Types
import Evergreen.V63.Email.Types
import Evergreen.V63.GameBoy.Types
import Evergreen.V63.Git.Types
import Evergreen.V63.Music.Types
import Evergreen.V63.News.Types
import Evergreen.V63.Syncthing.Types
import Evergreen.V63.YouTube.Types


type UiId
    = DebugInfo Evergreen.V61.DebugInfo.Types.UiId
    | Editor Evergreen.V51.Editor.Types.UiId
    | Weather Evergreen.V51.Weather.Types.UiId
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
    | Network Evergreen.V56.Network.Types.UiId
    | Calculator Evergreen.V51.Calculator.Types.UiId
    | TicTacToe Evergreen.V51.TicTacToe.Types.UiId
    | Paint Evergreen.V60.Paint.Types.UiId
    | Code Evergreen.V63.Code.Types.UiId
    | News Evergreen.V63.News.Types.UiId
    | HackerNews Evergreen.V56.HackerNews.Types.UiId
    | AsciiCollab Evergreen.V59.AsciiCollab.Types.UiId
    | Email Evergreen.V63.Email.Types.UiId
    | WebViewer Evergreen.V56.WebViewer.Types.UiId
    | MediaViewer Evergreen.V59.MediaViewer.Types.UiId
    | Install Evergreen.V51.Install.Types.UiId
    | Git Evergreen.V63.Git.Types.UiId
    | ModelViewer Evergreen.V56.ModelViewer.Types.UiId
    | MidiViewer Evergreen.V56.MidiViewer.Types.UiId
    | VectorEditor Evergreen.V60.VectorEditor.Types.UiId
    | Chess Evergreen.V63.Chess.Types.UiId
    | Bluesky Evergreen.V63.Bluesky.Types.UiId
    | Blogs Evergreen.V63.Blogs.Types.UiId
    | Reddit Evergreen.V56.Reddit.Types.UiId
    | GameBoy Evergreen.V63.GameBoy.Types.UiId
    | WorldMap Evergreen.V59.WorldMap.Types.UiId
    | Wikipedia Evergreen.V56.Wikipedia.Types.UiId
    | Music Evergreen.V63.Music.Types.UiId
    | Spreadsheet Evergreen.V56.Spreadsheet.Types.UiId
    | Syncthing Evergreen.V63.Syncthing.Types.UiId
    | AtChat Evergreen.V63.AtChat.Types.UiId
    | Replay Evergreen.V61.Replay.Types.UiId
    | Calendar Evergreen.V63.Calendar.Types.UiId
      -- A picture that can be saved, and its Save button, by the address it is shown from
      -- A web picture, which a click zooms, and its Save button (SavedPictures.saveable).
    | SaveablePicture { address : String, description : String }
    | SavePictureButton { address : String, description : String }
      -- What a zoomed picture covers a window with (PictureZoom.elm).
    | PictureZoomOverlay
      -- The file picker, over the window of the app that asked for a file (FilePicker.elm).
    | FilePicker Evergreen.V61.FilePicker.Types.UiId
    | YouTube Evergreen.V63.YouTube.Types.UiId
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
    | DebugApp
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


{-| The keys of the `Ui.lazy` elements. The code generator (elm/src/WireGen/Lazy.elm)
replaces this with a variant for each `Ui.lazy` call in any module, holding its
arguments; nothing else matches on it, and it is never saved.
-}
type LazyKey
    = Restored
