module Evergreen.Migrate.V52 exposing (migrate_Ui_Screenshot, model)

{-| How a Model saved by version 51 becomes one of version 52 (changed: Main.ScreenshotPreview, Ui.Screenshot; new: NonemptyArray.NonemptyArray, Ui.ElementCompact, Ui.Frame, Ui.NodeId, Ui.ScreenRecording; gone: Bounds.Bounds, Ui.ButtonData, Ui.ElementFull, Ui.ViewportData).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 52 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V51.AsciiCollab, Evergreen.V51.AsciiCollab.LocalGrid, Evergreen.V51.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V51.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V51.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V51.Code.Types, Evergreen.V45.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V51.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V51.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V51.Email, Evergreen.V29.Email.Imap, Evergreen.V51.Email.Types, Evergreen.V51.HackerNews, Evergreen.V51.HackerNews.Types, Evergreen.V51.History.Types, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V51.Install, Evergreen.V51.Install.Types, Evergreen.V51.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V51.MidiViewer.Types, Evergreen.V51.ModelViewer, Evergreen.V51.ModelViewer.Types, Evergreen.V51.Network, Evergreen.V29.Network.Ipv4, Evergreen.V51.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V51.Paint, Evergreen.V51.Paint.Types, Evergreen.V51.ScreenshotViewer, Evergreen.V51.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V45.TextInput, Evergreen.V45.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V51.UiId, Evergreen.V29.Units, Evergreen.V51.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V51.VectorEditor.Types, Evergreen.V29.Weather, Evergreen.V51.Weather.Types, Evergreen.V51.WebViewer, Evergreen.V46.WebViewer.Picture, Evergreen.V51.WebViewer.Types, Evergreen.V46.Workers.
A function of version 52 can still be called as `Evergreen.V52.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V46.Ui
import Evergreen.V51.Main
import Evergreen.V52.Main
import Evergreen.V52.Ui
import Interned
import LargeData
import Quantity
import SeqDict
import Time


model : Evergreen.V51.Main.Model -> Evergreen.V52.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V51.Main.Model -> Evergreen.V52.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays = old.appDisplays
    , mouse = old.mouse
    , colorIndex = old.colorIndex
    , pressed = old.pressed
    , renderer = old.renderer
    , stats = old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = old.frameTimings
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , typeCheck = old.typeCheck
    , typeCheckSaved = old.typeCheckSaved
    , shift = old.shift
    , ctrl = old.ctrl
    , alt = old.alt
    , capsLock = old.capsLock
    , lastPressedKeys = old.lastPressedKeys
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
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = old.paint
    , vectorEditor = old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model identity old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources })
            old.uiSourceMap
    , screenshotViewer = old.screenshotViewer
    , install = old.install
    , history = old.history
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , takingScreenshot = Nothing
    , screenshots = List.map LargeData.migrate old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    }


migrate_Main_PowerAction : Evergreen.V51.Main.PowerAction -> Evergreen.V52.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V51.Main.PowerOff ->
            Evergreen.V52.Main.PowerOff

        Evergreen.V51.Main.Restart ->
            Evergreen.V52.Main.Restart


migrate_Ui_LazyCache : Evergreen.V46.Ui.LazyCache old_id -> Evergreen.V52.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V52.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V46.Ui.Model old_id -> Evergreen.V52.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                (SeqDict.toList old.uiState)
            )
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Screenshot : Evergreen.V46.Ui.Screenshot -> Evergreen.V52.Ui.Screenshot
migrate_Ui_Screenshot old =
    { nodes = Interned.empty

    {- nodes is new in version 52 -}
    , frame = { time = Time.millisToPosix 0, uiScale = Quantity.unsafe 1, root = 0 }

    {- frame is new in version 52 -}
    }


migrate_Ui_Source : Evergreen.V46.Ui.Source -> Evergreen.V52.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_Ui_ElementState : Evergreen.V46.Ui.ElementState -> Evergreen.V52.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V46.Ui.TextInputState w3_x0 ->
            Evergreen.V52.Ui.TextInputState w3_x0

        Evergreen.V46.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V52.Ui.TextInputMultilineState w3_x0

        Evergreen.V46.Ui.CodeEditorState w3_x0 ->
            Evergreen.V52.Ui.CodeEditorState w3_x0

        Evergreen.V46.Ui.ViewportState w3_x0 ->
            Evergreen.V52.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V46.Ui.ButtonState w3_x0 ->
            Evergreen.V52.Ui.ButtonState w3_x0


migrate_Ui_ViewportModel : Evergreen.V46.Ui.ViewportModel -> Evergreen.V52.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }
