module Evergreen.V50.UiId exposing (..)

{-| Every id the UI's elements have, for every app: one type, so that an app's Element
is a Main Element as it is, with no `Ui.map`, and one `Ui.LazyCache` serves every app
however its parts are nested. Each app's own ids are a type in its `<App>/Types.elm`,
in a variant named after the app.

So this module imports the modules of the types the ids hold, and of the arguments of
every `Ui.lazy` call (see `LazyKey`), and those modules mustn't import this one: an
app keeps such types in `<App>/Types.elm`, not in `<App>.elm`.

-}

import Evergreen.V29.About.Types
import Evergreen.V29.AsciiCollab.Types
import Evergreen.V29.Calculator.Types
import Evergreen.V29.Editor.Types
import Evergreen.V29.Email.Types
import Evergreen.V29.HackerNews.Types
import Evergreen.V29.Install.Types
import Evergreen.V29.ModelViewer.Types
import Evergreen.V29.Network.Types
import Evergreen.V29.News.Types
import Evergreen.V29.ScreenshotViewer.Types
import Evergreen.V29.TicTacToe.Types
import Evergreen.V29.Weather.Types
import Evergreen.V29.WebViewer.Types
import Evergreen.V33.History.Types
import Evergreen.V38.Paint.Types
import Evergreen.V41.Code.Types
import Evergreen.V43.MidiViewer.Types
import Evergreen.V47.DebugInfo.Types
import Evergreen.V50.VectorEditor.Types


type UiId
    = About Evergreen.V29.About.Types.UiId
    | DebugInfo Evergreen.V47.DebugInfo.Types.UiId
    | Editor Evergreen.V29.Editor.Types.UiId
    | Weather Evergreen.V29.Weather.Types.UiId
    | NewsButton
    | CalculatorButton
    | TicTacToeButton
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
    | Network Evergreen.V29.Network.Types.UiId
    | Calculator Evergreen.V29.Calculator.Types.UiId
    | TicTacToe Evergreen.V29.TicTacToe.Types.UiId
    | Paint Evergreen.V38.Paint.Types.UiId
    | Code Evergreen.V41.Code.Types.UiId
    | News Evergreen.V29.News.Types.UiId
    | HackerNews Evergreen.V29.HackerNews.Types.UiId
    | AsciiCollab Evergreen.V29.AsciiCollab.Types.UiId
    | Email Evergreen.V29.Email.Types.UiId
    | WebViewer Evergreen.V29.WebViewer.Types.UiId
    | ScreenshotViewer Evergreen.V29.ScreenshotViewer.Types.UiId
    | Install Evergreen.V29.Install.Types.UiId
    | History Evergreen.V33.History.Types.UiId
    | ModelViewer Evergreen.V29.ModelViewer.Types.UiId
    | MidiViewer Evergreen.V43.MidiViewer.Types.UiId
    | VectorEditor Evergreen.V50.VectorEditor.Types.UiId
      -- A line of the UI Source Map (Ctrl+Shift+Q), by its place in the list.
    | UiSourceMapLine Int
      -- The `Ui.lazy` elements, which nothing clicks or focuses.
    | Lazy LazyKey
    | AppListOverlay
    | AppListStart App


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
