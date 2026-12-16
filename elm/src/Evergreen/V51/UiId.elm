module Evergreen.V51.UiId exposing (..)

{-| Every id the UI's elements have, for every app: one type, so that an app's Element
is a Main Element as it is, with no `Ui.map`, and one `Ui.LazyCache` serves every app
however its parts are nested. Each app's own ids are a type in its `<App>/Types.elm`,
in a variant named after the app.

So this module imports the modules of the types the ids hold, and of the arguments of
every `Ui.lazy` call (see `LazyKey`), and those modules mustn't import this one: an
app keeps such types in `<App>/Types.elm`, not in `<App>.elm`.

-}

import Evergreen.V29.News.Types
import Evergreen.V51.AsciiCollab.Types
import Evergreen.V51.Calculator.Types
import Evergreen.V51.Code.Types
import Evergreen.V51.DebugInfo.Types
import Evergreen.V51.Editor.Types
import Evergreen.V51.Email.Types
import Evergreen.V51.HackerNews.Types
import Evergreen.V51.History.Types
import Evergreen.V51.Install.Types
import Evergreen.V51.MidiViewer.Types
import Evergreen.V51.ModelViewer.Types
import Evergreen.V51.Network.Types
import Evergreen.V51.Paint.Types
import Evergreen.V51.ScreenshotViewer.Types
import Evergreen.V51.TicTacToe.Types
import Evergreen.V51.VectorEditor.Types
import Evergreen.V51.Weather.Types
import Evergreen.V51.WebViewer.Types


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
    | Network Evergreen.V51.Network.Types.UiId
    | Calculator Evergreen.V51.Calculator.Types.UiId
    | TicTacToe Evergreen.V51.TicTacToe.Types.UiId
    | Paint Evergreen.V51.Paint.Types.UiId
    | Code Evergreen.V51.Code.Types.UiId
    | News Evergreen.V29.News.Types.UiId
    | HackerNews Evergreen.V51.HackerNews.Types.UiId
    | AsciiCollab Evergreen.V51.AsciiCollab.Types.UiId
    | Email Evergreen.V51.Email.Types.UiId
    | WebViewer Evergreen.V51.WebViewer.Types.UiId
    | ScreenshotViewer Evergreen.V51.ScreenshotViewer.Types.UiId
    | Install Evergreen.V51.Install.Types.UiId
    | History Evergreen.V51.History.Types.UiId
    | ModelViewer Evergreen.V51.ModelViewer.Types.UiId
    | MidiViewer Evergreen.V51.MidiViewer.Types.UiId
    | VectorEditor Evergreen.V51.VectorEditor.Types.UiId
      -- A line of the UI Source Map (Ctrl+Shift+Q), by its place in the list.
    | UiSourceMapLine Int
      -- The `Ui.lazy` elements, which nothing clicks or focuses.
    | Lazy LazyKey
    | AppListOverlay
    | AppListStart App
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
    | ScreenshotViewerApp
    | InstallApp
    | HistoryApp
    | ModelViewerApp
    | MidiViewerApp
    | DebugApp
    | NetworkApp
    | WeatherApp


{-| The keys of the `Ui.lazy` elements. The code generator (elm/src/WireGen/Lazy.elm)
replaces this with a variant for each `Ui.lazy` call in any module, holding its
arguments; nothing else matches on it, and it is never saved.
-}
type LazyKey
    = Restored
