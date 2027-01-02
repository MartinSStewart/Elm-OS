module Evergreen.Migrate.V40 exposing (model)

{-| How a Model saved by version 39 becomes one of version 40 (changed: MidiViewer.Midi.Parser, MidiViewer.Model, MidiViewer.Types.UiId; new: MidiViewer.Browser, MidiViewer.MidiFile.Song, MidiViewer.MidiFile.SongNote, MidiViewer.Song).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 40 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V34.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V34.Code.Types, Evergreen.V32.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V38.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V38.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V29.Sprite, Evergreen.V29.Sprites, Evergreen.V29.TextInput, Evergreen.V29.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V32.Ui, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer, Evergreen.V29.WebViewer.Types, Evergreen.V39.Workers.
A function of version 40 can still be called as `Evergreen.V40.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V32.Ui
import Evergreen.V39.Main
import Evergreen.V39.MidiViewer
import Evergreen.V39.MidiViewer.Midi
import Evergreen.V39.MidiViewer.Types
import Evergreen.V39.UiId
import Evergreen.V40.Main
import Evergreen.V40.MidiViewer
import Evergreen.V40.MidiViewer.Midi
import Evergreen.V40.MidiViewer.Types
import Evergreen.V40.UiId
import Quantity
import SeqDict


model : Evergreen.V39.Main.Model -> Evergreen.V40.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V39.Main.Model -> Evergreen.V40.Main.Model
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


migrate_Main_App : Evergreen.V39.Main.App -> Evergreen.V40.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V39.Main.AboutApp ->
            Evergreen.V40.Main.AboutApp

        Evergreen.V39.Main.NewsApp ->
            Evergreen.V40.Main.NewsApp

        Evergreen.V39.Main.HackerNewsApp ->
            Evergreen.V40.Main.HackerNewsApp

        Evergreen.V39.Main.EmailApp ->
            Evergreen.V40.Main.EmailApp

        Evergreen.V39.Main.WebViewerApp ->
            Evergreen.V40.Main.WebViewerApp

        Evergreen.V39.Main.AsciiCollabApp ->
            Evergreen.V40.Main.AsciiCollabApp

        Evergreen.V39.Main.CalculatorApp ->
            Evergreen.V40.Main.CalculatorApp

        Evergreen.V39.Main.TicTacToeApp ->
            Evergreen.V40.Main.TicTacToeApp

        Evergreen.V39.Main.PaintApp ->
            Evergreen.V40.Main.PaintApp

        Evergreen.V39.Main.EditorApp ->
            Evergreen.V40.Main.EditorApp

        Evergreen.V39.Main.CodeApp ->
            Evergreen.V40.Main.CodeApp

        Evergreen.V39.Main.ScreenshotViewerApp ->
            Evergreen.V40.Main.ScreenshotViewerApp

        Evergreen.V39.Main.InstallApp ->
            Evergreen.V40.Main.InstallApp

        Evergreen.V39.Main.HistoryApp ->
            Evergreen.V40.Main.HistoryApp

        Evergreen.V39.Main.ModelViewerApp ->
            Evergreen.V40.Main.ModelViewerApp

        Evergreen.V39.Main.MidiViewerApp ->
            Evergreen.V40.Main.MidiViewerApp

        Evergreen.V39.Main.DebugApp ->
            Evergreen.V40.Main.DebugApp

        Evergreen.V39.Main.NetworkApp ->
            Evergreen.V40.Main.NetworkApp

        Evergreen.V39.Main.WeatherApp ->
            Evergreen.V40.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V39.Main.PowerAction -> Evergreen.V40.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V39.Main.PowerOff ->
            Evergreen.V40.Main.PowerOff

        Evergreen.V39.Main.Restart ->
            Evergreen.V40.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V39.Main.ScreenshotPreview -> Evergreen.V40.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_MidiViewer_Model : Evergreen.V39.MidiViewer.Model -> Evergreen.V40.MidiViewer.Model
migrate_MidiViewer_Model old =
    { isOpen = old.isOpen
    , devices = List.map migrate_MidiViewer_Types_Device old.devices
    , parsers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_MidiViewer_Midi_Parser w3_t2_1 )) old.parsers
    , held = List.map migrate_MidiViewer_HeldNote old.held
    , played = List.map migrate_MidiViewer_PlayedNote old.played
    , lastEvent = Maybe.map migrate_MidiViewer_Midi_MidiEvent old.lastEvent
    , lastBytes = []

    {- lastBytes is new in version 40 -}
    , song = Nothing

    {- song is new in version 40 -}
    , muted = False

    {- muted is new in version 40 -}
    , browser = Nothing

    {- browser is new in version 40 -}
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


migrate_UiId_UiId : Evergreen.V39.UiId.UiId -> Evergreen.V40.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V39.UiId.About w3_x0 ->
            Evergreen.V40.UiId.About w3_x0

        Evergreen.V39.UiId.DebugInfo w3_x0 ->
            Evergreen.V40.UiId.DebugInfo w3_x0

        Evergreen.V39.UiId.Editor w3_x0 ->
            Evergreen.V40.UiId.Editor w3_x0

        Evergreen.V39.UiId.Weather w3_x0 ->
            Evergreen.V40.UiId.Weather w3_x0

        Evergreen.V39.UiId.NewsButton ->
            Evergreen.V40.UiId.NewsButton

        Evergreen.V39.UiId.CalculatorButton ->
            Evergreen.V40.UiId.CalculatorButton

        Evergreen.V39.UiId.TicTacToeButton ->
            Evergreen.V40.UiId.TicTacToeButton

        Evergreen.V39.UiId.PowerOffButton ->
            Evergreen.V40.UiId.PowerOffButton

        Evergreen.V39.UiId.RestartButton ->
            Evergreen.V40.UiId.RestartButton

        Evergreen.V39.UiId.ConfirmPowerButton ->
            Evergreen.V40.UiId.ConfirmPowerButton

        Evergreen.V39.UiId.CancelPowerButton ->
            Evergreen.V40.UiId.CancelPowerButton

        Evergreen.V39.UiId.BrightnessDownButton ->
            Evergreen.V40.UiId.BrightnessDownButton

        Evergreen.V39.UiId.BrightnessUpButton ->
            Evergreen.V40.UiId.BrightnessUpButton

        Evergreen.V39.UiId.TestSoundButton ->
            Evergreen.V40.UiId.TestSoundButton

        Evergreen.V39.UiId.Network w3_x0 ->
            Evergreen.V40.UiId.Network w3_x0

        Evergreen.V39.UiId.Calculator w3_x0 ->
            Evergreen.V40.UiId.Calculator w3_x0

        Evergreen.V39.UiId.TicTacToe w3_x0 ->
            Evergreen.V40.UiId.TicTacToe w3_x0

        Evergreen.V39.UiId.Paint w3_x0 ->
            Evergreen.V40.UiId.Paint w3_x0

        Evergreen.V39.UiId.Code w3_x0 ->
            Evergreen.V40.UiId.Code w3_x0

        Evergreen.V39.UiId.News w3_x0 ->
            Evergreen.V40.UiId.News w3_x0

        Evergreen.V39.UiId.HackerNews w3_x0 ->
            Evergreen.V40.UiId.HackerNews w3_x0

        Evergreen.V39.UiId.AsciiCollab w3_x0 ->
            Evergreen.V40.UiId.AsciiCollab w3_x0

        Evergreen.V39.UiId.Email w3_x0 ->
            Evergreen.V40.UiId.Email w3_x0

        Evergreen.V39.UiId.WebViewer w3_x0 ->
            Evergreen.V40.UiId.WebViewer w3_x0

        Evergreen.V39.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V40.UiId.ScreenshotViewer w3_x0

        Evergreen.V39.UiId.Install w3_x0 ->
            Evergreen.V40.UiId.Install w3_x0

        Evergreen.V39.UiId.History w3_x0 ->
            Evergreen.V40.UiId.History w3_x0

        Evergreen.V39.UiId.ModelViewer w3_x0 ->
            Evergreen.V40.UiId.ModelViewer w3_x0

        Evergreen.V39.UiId.MidiViewer w3_x0 ->
            Evergreen.V40.UiId.MidiViewer (migrate_MidiViewer_Types_UiId w3_x0)

        Evergreen.V39.UiId.Lazy w3_x0 ->
            Evergreen.V40.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_MidiViewer_HeldNote : Evergreen.V39.MidiViewer.HeldNote -> Evergreen.V40.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = migrate_MidiViewer_Midi_Channel old.channel
    , note = migrate_MidiViewer_Midi_Note old.note
    , velocity = migrate_MidiViewer_Midi_Velocity old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V39.MidiViewer.PlayedNote -> Evergreen.V40.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = migrate_MidiViewer_Midi_Channel old.channel
    , note = migrate_MidiViewer_Midi_Note old.note
    , velocity = migrate_MidiViewer_Midi_Velocity old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Midi_MidiEvent : Evergreen.V39.MidiViewer.Midi.MidiEvent -> Evergreen.V40.MidiViewer.Midi.MidiEvent
migrate_MidiViewer_Midi_MidiEvent old =
    case old of
        Evergreen.V39.MidiViewer.Midi.NoteOn w3_x0 w3_x1 w3_x2 ->
            Evergreen.V40.MidiViewer.Midi.NoteOn
                (migrate_MidiViewer_Midi_Channel w3_x0)
                (migrate_MidiViewer_Midi_Note w3_x1)
                (migrate_MidiViewer_Midi_Velocity w3_x2)

        Evergreen.V39.MidiViewer.Midi.NoteOff w3_x0 w3_x1 w3_x2 ->
            Evergreen.V40.MidiViewer.Midi.NoteOff
                (migrate_MidiViewer_Midi_Channel w3_x0)
                (migrate_MidiViewer_Midi_Note w3_x1)
                (migrate_MidiViewer_Midi_Velocity w3_x2)

        Evergreen.V39.MidiViewer.Midi.NoteAfterTouch w3_x0 w3_x1 w3_x2 ->
            Evergreen.V40.MidiViewer.Midi.NoteAfterTouch
                (migrate_MidiViewer_Midi_Channel w3_x0)
                (migrate_MidiViewer_Midi_Note w3_x1)
                (migrate_MidiViewer_Midi_Velocity w3_x2)

        Evergreen.V39.MidiViewer.Midi.ControlChange w3_x0 w3_x1 w3_x2 ->
            Evergreen.V40.MidiViewer.Midi.ControlChange (migrate_MidiViewer_Midi_Channel w3_x0) w3_x1 w3_x2

        Evergreen.V39.MidiViewer.Midi.ProgramChange w3_x0 w3_x1 ->
            Evergreen.V40.MidiViewer.Midi.ProgramChange (migrate_MidiViewer_Midi_Channel w3_x0) w3_x1

        Evergreen.V39.MidiViewer.Midi.ChannelAfterTouch w3_x0 w3_x1 ->
            Evergreen.V40.MidiViewer.Midi.ChannelAfterTouch
                (migrate_MidiViewer_Midi_Channel w3_x0)
                (migrate_MidiViewer_Midi_Velocity w3_x1)

        Evergreen.V39.MidiViewer.Midi.PitchBend w3_x0 w3_x1 ->
            Evergreen.V40.MidiViewer.Midi.PitchBend (migrate_MidiViewer_Midi_Channel w3_x0) w3_x1

        Evergreen.V39.MidiViewer.Midi.SysEx w3_x0 ->
            Evergreen.V40.MidiViewer.Midi.SysEx w3_x0


migrate_MidiViewer_Midi_Parser : Evergreen.V39.MidiViewer.Midi.Parser -> Evergreen.V40.MidiViewer.Midi.Parser
migrate_MidiViewer_Midi_Parser old =
    { status = old.status
    , data = old.data
    , sysEx = old.sysEx
    , maybeData = Nothing

    {- maybeData is new in version 40 -}
    }


migrate_MidiViewer_Types_Device : Evergreen.V39.MidiViewer.Types.Device -> Evergreen.V40.MidiViewer.Types.Device
migrate_MidiViewer_Types_Device old =
    { id = old.id
    , name = old.name
    }


migrate_MidiViewer_Types_UiId : Evergreen.V39.MidiViewer.Types.UiId -> Evergreen.V40.MidiViewer.Types.UiId
migrate_MidiViewer_Types_UiId old =
    case old of
        Evergreen.V39.MidiViewer.Types.OpenButton ->
            Evergreen.V40.MidiViewer.Types.OpenButton

        Evergreen.V39.MidiViewer.Types.CloseButton ->
            Evergreen.V40.MidiViewer.Types.CloseButton

        Evergreen.V39.MidiViewer.Types.ClearButton ->
            Evergreen.V40.MidiViewer.Types.ClearButton


migrate_UiId_LazyKey : Evergreen.V39.UiId.LazyKey -> Evergreen.V40.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V39.UiId.Restored ->
            Evergreen.V40.UiId.Restored


migrate_MidiViewer_Midi_Channel : Evergreen.V39.MidiViewer.Midi.Channel -> Evergreen.V40.MidiViewer.Midi.Channel
migrate_MidiViewer_Midi_Channel old =
    old


migrate_MidiViewer_Midi_Note : Evergreen.V39.MidiViewer.Midi.Note -> Evergreen.V40.MidiViewer.Midi.Note
migrate_MidiViewer_Midi_Note old =
    old


migrate_MidiViewer_Midi_Velocity : Evergreen.V39.MidiViewer.Midi.Velocity -> Evergreen.V40.MidiViewer.Midi.Velocity
migrate_MidiViewer_Midi_Velocity old =
    old
