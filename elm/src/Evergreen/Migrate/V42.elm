module Evergreen.Migrate.V42 exposing (model)

{-| How a Model saved by version 41 becomes one of version 42 (changed: MidiViewer.Types.UiId).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 42 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V41.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V41.Code.Types, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V38.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V38.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V32.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types, Evergreen.V39.Workers.
A function of version 42 can still be called as `Evergreen.V42.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V32.Ui
import Evergreen.V40.MidiViewer
import Evergreen.V40.MidiViewer.Types
import Evergreen.V41.Main
import Evergreen.V41.UiId
import Evergreen.V42.Main
import Evergreen.V42.MidiViewer
import Evergreen.V42.MidiViewer.Types
import Evergreen.V42.UiId
import Quantity
import SeqDict


model : Evergreen.V41.Main.Model -> Evergreen.V42.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V41.Main.Model -> Evergreen.V42.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_Main_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , mouse = old.mouse
    , colorIndex = old.colorIndex
    , pressed = old.pressed
    , renderer = old.renderer
    , stats = old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = old.typeCheck
    , typeCheckSaved = old.typeCheckSaved
    , shift = old.shift
    , ctrl = old.ctrl
    , alt = old.alt
    , capsLock = old.capsLock
    , clipboard = old.clipboard
    , selectingText = old.selectingText
    , network = old.network
    , weather = old.weather
    , lastSnapshot = old.lastSnapshot
    , time = old.time
    , utcOffsetMinutes = old.utcOffsetMinutes
    , geoUrl = old.geoUrl
    , weatherUrl = old.weatherUrl
    , system = old.system
    , sleeps = old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , aboutOpen = old.aboutOpen
    , newsOpen = old.newsOpen
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , calculatorOpen = old.calculatorOpen
    , ticTacToe = old.ticTacToe
    , ticTacToeOpen = old.ticTacToeOpen
    , paint = old.paint
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , editorOpen = old.editorOpen
    , code = old.code
    , debugOpen = old.debugOpen
    , networkOpen = old.networkOpen
    , weatherOpen = old.weatherOpen
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , inspected = old.inspected
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , midiViewer = migrate_MidiViewer_Model old.midiViewer
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    }


migrate_Main_App : Evergreen.V41.Main.App -> Evergreen.V42.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V41.Main.AboutApp ->
            Evergreen.V42.Main.AboutApp

        Evergreen.V41.Main.NewsApp ->
            Evergreen.V42.Main.NewsApp

        Evergreen.V41.Main.HackerNewsApp ->
            Evergreen.V42.Main.HackerNewsApp

        Evergreen.V41.Main.EmailApp ->
            Evergreen.V42.Main.EmailApp

        Evergreen.V41.Main.WebViewerApp ->
            Evergreen.V42.Main.WebViewerApp

        Evergreen.V41.Main.AsciiCollabApp ->
            Evergreen.V42.Main.AsciiCollabApp

        Evergreen.V41.Main.CalculatorApp ->
            Evergreen.V42.Main.CalculatorApp

        Evergreen.V41.Main.TicTacToeApp ->
            Evergreen.V42.Main.TicTacToeApp

        Evergreen.V41.Main.PaintApp ->
            Evergreen.V42.Main.PaintApp

        Evergreen.V41.Main.EditorApp ->
            Evergreen.V42.Main.EditorApp

        Evergreen.V41.Main.CodeApp ->
            Evergreen.V42.Main.CodeApp

        Evergreen.V41.Main.ScreenshotViewerApp ->
            Evergreen.V42.Main.ScreenshotViewerApp

        Evergreen.V41.Main.InstallApp ->
            Evergreen.V42.Main.InstallApp

        Evergreen.V41.Main.HistoryApp ->
            Evergreen.V42.Main.HistoryApp

        Evergreen.V41.Main.ModelViewerApp ->
            Evergreen.V42.Main.ModelViewerApp

        Evergreen.V41.Main.MidiViewerApp ->
            Evergreen.V42.Main.MidiViewerApp

        Evergreen.V41.Main.DebugApp ->
            Evergreen.V42.Main.DebugApp

        Evergreen.V41.Main.NetworkApp ->
            Evergreen.V42.Main.NetworkApp

        Evergreen.V41.Main.WeatherApp ->
            Evergreen.V42.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V41.Main.PowerAction -> Evergreen.V42.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V41.Main.PowerOff ->
            Evergreen.V42.Main.PowerOff

        Evergreen.V41.Main.Restart ->
            Evergreen.V42.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V41.Main.ScreenshotPreview -> Evergreen.V42.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_MidiViewer_Model : Evergreen.V40.MidiViewer.Model -> Evergreen.V42.MidiViewer.Model
migrate_MidiViewer_Model old =
    { isOpen = old.isOpen
    , devices = List.map migrate_MidiViewer_Types_Device old.devices
    , parsers = old.parsers
    , held = List.map migrate_MidiViewer_HeldNote old.held
    , played = List.map migrate_MidiViewer_PlayedNote old.played
    , lastEvent = old.lastEvent
    , lastBytes = old.lastBytes
    , song = Maybe.map migrate_MidiViewer_Song old.song
    , muted = old.muted
    , browser = Maybe.map migrate_MidiViewer_Browser old.browser
    }


migrate_Ui_LazyCache : Evergreen.V32.Ui.LazyCache old_id -> Evergreen.V32.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V32.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V32.Ui.Model old_id -> Evergreen.V32.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList old.uiState))
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_UiId : Evergreen.V41.UiId.UiId -> Evergreen.V42.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V41.UiId.About w3_x0 ->
            Evergreen.V42.UiId.About w3_x0

        Evergreen.V41.UiId.DebugInfo w3_x0 ->
            Evergreen.V42.UiId.DebugInfo w3_x0

        Evergreen.V41.UiId.Editor w3_x0 ->
            Evergreen.V42.UiId.Editor w3_x0

        Evergreen.V41.UiId.Weather w3_x0 ->
            Evergreen.V42.UiId.Weather w3_x0

        Evergreen.V41.UiId.NewsButton ->
            Evergreen.V42.UiId.NewsButton

        Evergreen.V41.UiId.CalculatorButton ->
            Evergreen.V42.UiId.CalculatorButton

        Evergreen.V41.UiId.TicTacToeButton ->
            Evergreen.V42.UiId.TicTacToeButton

        Evergreen.V41.UiId.PowerOffButton ->
            Evergreen.V42.UiId.PowerOffButton

        Evergreen.V41.UiId.RestartButton ->
            Evergreen.V42.UiId.RestartButton

        Evergreen.V41.UiId.ConfirmPowerButton ->
            Evergreen.V42.UiId.ConfirmPowerButton

        Evergreen.V41.UiId.CancelPowerButton ->
            Evergreen.V42.UiId.CancelPowerButton

        Evergreen.V41.UiId.BrightnessDownButton ->
            Evergreen.V42.UiId.BrightnessDownButton

        Evergreen.V41.UiId.BrightnessUpButton ->
            Evergreen.V42.UiId.BrightnessUpButton

        Evergreen.V41.UiId.VolumeDownButton ->
            Evergreen.V42.UiId.VolumeDownButton

        Evergreen.V41.UiId.VolumeUpButton ->
            Evergreen.V42.UiId.VolumeUpButton

        Evergreen.V41.UiId.MuteButton ->
            Evergreen.V42.UiId.MuteButton

        Evergreen.V41.UiId.TestSoundButton ->
            Evergreen.V42.UiId.TestSoundButton

        Evergreen.V41.UiId.Network w3_x0 ->
            Evergreen.V42.UiId.Network w3_x0

        Evergreen.V41.UiId.Calculator w3_x0 ->
            Evergreen.V42.UiId.Calculator w3_x0

        Evergreen.V41.UiId.TicTacToe w3_x0 ->
            Evergreen.V42.UiId.TicTacToe w3_x0

        Evergreen.V41.UiId.Paint w3_x0 ->
            Evergreen.V42.UiId.Paint w3_x0

        Evergreen.V41.UiId.Code w3_x0 ->
            Evergreen.V42.UiId.Code w3_x0

        Evergreen.V41.UiId.News w3_x0 ->
            Evergreen.V42.UiId.News w3_x0

        Evergreen.V41.UiId.HackerNews w3_x0 ->
            Evergreen.V42.UiId.HackerNews w3_x0

        Evergreen.V41.UiId.AsciiCollab w3_x0 ->
            Evergreen.V42.UiId.AsciiCollab w3_x0

        Evergreen.V41.UiId.Email w3_x0 ->
            Evergreen.V42.UiId.Email w3_x0

        Evergreen.V41.UiId.WebViewer w3_x0 ->
            Evergreen.V42.UiId.WebViewer w3_x0

        Evergreen.V41.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V42.UiId.ScreenshotViewer w3_x0

        Evergreen.V41.UiId.Install w3_x0 ->
            Evergreen.V42.UiId.Install w3_x0

        Evergreen.V41.UiId.History w3_x0 ->
            Evergreen.V42.UiId.History w3_x0

        Evergreen.V41.UiId.ModelViewer w3_x0 ->
            Evergreen.V42.UiId.ModelViewer w3_x0

        Evergreen.V41.UiId.MidiViewer w3_x0 ->
            Evergreen.V42.UiId.MidiViewer (migrate_MidiViewer_Types_UiId w3_x0)

        Evergreen.V41.UiId.Lazy w3_x0 ->
            Evergreen.V42.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_MidiViewer_Browser : Evergreen.V40.MidiViewer.Browser -> Evergreen.V42.MidiViewer.Browser
migrate_MidiViewer_Browser old =
    { path = old.path
    , entries = old.entries
    , problem = old.problem
    }


migrate_MidiViewer_HeldNote : Evergreen.V40.MidiViewer.HeldNote -> Evergreen.V42.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V40.MidiViewer.PlayedNote -> Evergreen.V42.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V40.MidiViewer.Song -> Evergreen.V42.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = old.song
    , position = old.position
    , playingSince = old.playingSince
    , startPoint = old.startPoint
    }


migrate_MidiViewer_Types_Device : Evergreen.V40.MidiViewer.Types.Device -> Evergreen.V42.MidiViewer.Types.Device
migrate_MidiViewer_Types_Device old =
    { id = old.id
    , name = old.name
    }


migrate_MidiViewer_Types_UiId : Evergreen.V40.MidiViewer.Types.UiId -> Evergreen.V42.MidiViewer.Types.UiId
migrate_MidiViewer_Types_UiId old =
    case old of
        Evergreen.V40.MidiViewer.Types.OpenButton ->
            Evergreen.V42.MidiViewer.Types.OpenButton

        Evergreen.V40.MidiViewer.Types.CloseButton ->
            Evergreen.V42.MidiViewer.Types.CloseButton

        Evergreen.V40.MidiViewer.Types.ClearButton ->
            Evergreen.V42.MidiViewer.Types.ClearButton

        Evergreen.V40.MidiViewer.Types.PlayButton ->
            Evergreen.V42.MidiViewer.Types.PlayButton

        Evergreen.V40.MidiViewer.Types.ToStartButton ->
            Evergreen.V42.MidiViewer.Types.ToStartButton

        Evergreen.V40.MidiViewer.Types.SetStartButton ->
            Evergreen.V42.MidiViewer.Types.SetStartButton

        Evergreen.V40.MidiViewer.Types.BackButton ->
            Evergreen.V42.MidiViewer.Types.BackButton

        Evergreen.V40.MidiViewer.Types.ForwardButton ->
            Evergreen.V42.MidiViewer.Types.ForwardButton

        Evergreen.V40.MidiViewer.Types.MuteButton ->
            Evergreen.V42.MidiViewer.Types.MuteButton

        Evergreen.V40.MidiViewer.Types.OpenFileButton ->
            Evergreen.V42.MidiViewer.Types.OpenFileButton

        Evergreen.V40.MidiViewer.Types.UpButton ->
            Evergreen.V42.MidiViewer.Types.UpButton

        Evergreen.V40.MidiViewer.Types.CancelButton ->
            Evergreen.V42.MidiViewer.Types.CancelButton

        Evergreen.V40.MidiViewer.Types.FileEntry w3_x0 ->
            Evergreen.V42.MidiViewer.Types.FileEntry w3_x0

        Evergreen.V40.MidiViewer.Types.BuiltInSong w3_x0 ->
            Evergreen.V42.MidiViewer.Types.BuiltInSong w3_x0

        Evergreen.V40.MidiViewer.Types.FilesViewport ->
            Evergreen.V42.MidiViewer.Types.FilesViewport


migrate_UiId_LazyKey : Evergreen.V41.UiId.LazyKey -> Evergreen.V42.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V41.UiId.Restored ->
            Evergreen.V42.UiId.Restored
