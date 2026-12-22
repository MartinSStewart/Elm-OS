module Evergreen.V56.UiId exposing (..)

{-| Every id the UI's elements have, for every app: one type, so that an app's Element
is a Main Element as it is, with no `Ui.map`, and one `Ui.LazyCache` serves every app
however its parts are nested. Each app's own ids are a type in its `<App>/Types.elm`,
in a variant named after the app.

So this module imports the modules of the types the ids hold, and of the arguments of
every `Ui.lazy` call (see `LazyKey`), and those modules mustn't import this one: an
app keeps such types in `<App>/Types.elm`, not in `<App>.elm`.

-}

import Evergreen.V51.Calculator.Types
import Evergreen.V51.DebugInfo.Types
import Evergreen.V51.Editor.Types
import Evergreen.V51.Install.Types
import Evergreen.V51.TicTacToe.Types
import Evergreen.V51.Weather.Types
import Evergreen.V55.VectorEditor.Types
import Evergreen.V56.AsciiCollab.Types
import Evergreen.V56.Blogs.Types
import Evergreen.V56.Bluesky.Types
import Evergreen.V56.Code.Types
import Evergreen.V56.DebugInfo.Types
import Evergreen.V56.Email.Types
import Evergreen.V56.GameBoy.Types
import Evergreen.V56.HackerNews.Types
import Evergreen.V56.History.Types
import Evergreen.V56.Lichess.Types
import Evergreen.V56.Map.Types
import Evergreen.V56.MediaViewer.Types
import Evergreen.V56.MidiViewer.Types
import Evergreen.V56.ModelViewer.Types
import Evergreen.V56.Music.Types
import Evergreen.V56.Network.Types
import Evergreen.V56.News.Types
import Evergreen.V56.Paint.Types
import Evergreen.V56.Reddit.Types
import Evergreen.V56.Spreadsheet.Types
import Evergreen.V56.Syncthing.Types
import Evergreen.V56.WebViewer.Types
import Evergreen.V56.Wikipedia.Types


type UiId
    = DebugInfo Evergreen.V51.DebugInfo.Types.UiId
    | Editor Evergreen.V51.Editor.Types.UiId
    | Weather Evergreen.V51.Weather.Types.UiId
    | PowerOffButton
    | RestartButton
    | ConfirmPowerButton
    | CancelPowerButton
      -- The low-memory warning's buttons for a job (Main.outOfMemory), by its id.
    | RetryJobButton String
    | StopJobButton String
    | BrightnessDownButton
    | BrightnessUpButton
    | VolumeDownButton
    | VolumeUpButton
    | MuteButton
    | TestSoundButton
    | Network Evergreen.V56.Network.Types.UiId
    | Calculator Evergreen.V51.Calculator.Types.UiId
    | TicTacToe Evergreen.V51.TicTacToe.Types.UiId
    | Paint Evergreen.V56.Paint.Types.UiId
    | Code Evergreen.V56.Code.Types.UiId
    | News Evergreen.V56.News.Types.UiId
    | HackerNews Evergreen.V56.HackerNews.Types.UiId
    | AsciiCollab Evergreen.V56.AsciiCollab.Types.UiId
    | Email Evergreen.V56.Email.Types.UiId
    | WebViewer Evergreen.V56.WebViewer.Types.UiId
    | MediaViewer Evergreen.V56.MediaViewer.Types.UiId
    | Install Evergreen.V51.Install.Types.UiId
    | History Evergreen.V56.History.Types.UiId
    | ModelViewer Evergreen.V56.ModelViewer.Types.UiId
    | MidiViewer Evergreen.V56.MidiViewer.Types.UiId
    | VectorEditor Evergreen.V55.VectorEditor.Types.UiId
    | Lichess Evergreen.V56.Lichess.Types.UiId
    | Bluesky Evergreen.V56.Bluesky.Types.UiId
    | Blogs Evergreen.V56.Blogs.Types.UiId
    | Reddit Evergreen.V56.Reddit.Types.UiId
    | GameBoy Evergreen.V56.GameBoy.Types.UiId
    | Map Evergreen.V56.Map.Types.UiId
    | Wikipedia Evergreen.V56.Wikipedia.Types.UiId
    | Music Evergreen.V56.Music.Types.UiId
    | Spreadsheet Evergreen.V56.Spreadsheet.Types.UiId
    | Syncthing Evergreen.V56.Syncthing.Types.UiId
      -- A picture that can be saved, and its Save button, by the address it is shown from
      -- (SavedPictures.saveable).
    | SaveablePicture String
    | SavePictureButton { address : String, description : String }
      -- A large one's Zoom button, and the Close button of the zoomed picture (PictureZoom.elm).
    | ZoomPictureButton { address : String, description : String }
    | ClosePictureZoom
      -- A line of the UI Source Map (Ctrl+Shift+Q), by its place in the list.
    | UiSourceMapLine Int
      -- The `Ui.lazy` elements, which nothing clicks or focuses.
    | Lazy LazyKey
    | AppListOverlay
    | AppListStart App
      -- What is typed in the app list, to find an app: nothing to click, only its text's place.
    | AppListText
    | DummyId
    | CloseApp App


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
    | HistoryApp
    | ModelViewerApp
    | MidiViewerApp
    | DebugApp
    | NetworkApp
    | WeatherApp
    | LichessApp
    | BlueskyApp
    | BlogsApp
    | RedditApp
    | GameBoyApp
    | MapApp
    | WikipediaApp
    | MusicApp
    | SpreadsheetApp
    | SyncthingApp


{-| The keys of the `Ui.lazy` elements. The code generator (elm/src/WireGen/Lazy.elm)
replaces this with a variant for each `Ui.lazy` call in any module, holding its
arguments; nothing else matches on it, and it is never saved.
-}
type LazyKey
    = Restored
