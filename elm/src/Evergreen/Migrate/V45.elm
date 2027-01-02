module Evergreen.Migrate.V45 exposing (model)

{-| How a Model saved by version 44 becomes one of version 45 (changed: Main.Model, Paint.Saved, WebViewer.Page; new: Image.Image, Paint.Picture, WebViewer.Block, WebViewer.ImageState, WebViewer.PageImage, WebViewer.Picture).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 45 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V41.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V41.Code.Types, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V38.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V43.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V43.MidiViewer.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V29.Sprites, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V44.UiId, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer.Types, Evergreen.V39.Workers.
A function of version 45 can still be called as `Evergreen.V45.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V29.TextInput
import Evergreen.V29.TextInputMultiline
import Evergreen.V29.WebViewer
import Evergreen.V32.CodeEditor
import Evergreen.V32.Ui
import Evergreen.V38.Paint
import Evergreen.V44.Main
import Evergreen.V45.CodeEditor
import Evergreen.V45.Main
import Evergreen.V45.Paint
import Evergreen.V45.TextInput
import Evergreen.V45.TextInputMultiline
import Evergreen.V45.Ui
import Evergreen.V45.WebViewer
import LargeData
import Quantity
import SeqDict


model : Evergreen.V44.Main.Model -> Evergreen.V45.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V44.Main.Model -> Evergreen.V45.Main.Model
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
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , calculatorOpen = old.calculatorOpen
    , ticTacToe = old.ticTacToe
    , ticTacToeOpen = old.ticTacToeOpen
    , paint = migrate_Paint_Model old.paint
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , editorOpen = old.editorOpen
    , code = old.code
    , debugOpen = old.debugOpen
    , networkOpen = old.networkOpen
    , weatherOpen = old.weatherOpen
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
    , takingScreenshot = Maybe.map migrate_Main_ScreenshotPreview old.takingScreenshot
    , screenshots = []
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    }


migrate_Main_App : Evergreen.V44.Main.App -> Evergreen.V45.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V44.Main.AboutApp ->
            Evergreen.V45.Main.AboutApp

        Evergreen.V44.Main.NewsApp ->
            Evergreen.V45.Main.NewsApp

        Evergreen.V44.Main.HackerNewsApp ->
            Evergreen.V45.Main.HackerNewsApp

        Evergreen.V44.Main.EmailApp ->
            Evergreen.V45.Main.EmailApp

        Evergreen.V44.Main.WebViewerApp ->
            Evergreen.V45.Main.WebViewerApp

        Evergreen.V44.Main.AsciiCollabApp ->
            Evergreen.V45.Main.AsciiCollabApp

        Evergreen.V44.Main.CalculatorApp ->
            Evergreen.V45.Main.CalculatorApp

        Evergreen.V44.Main.TicTacToeApp ->
            Evergreen.V45.Main.TicTacToeApp

        Evergreen.V44.Main.PaintApp ->
            Evergreen.V45.Main.PaintApp

        Evergreen.V44.Main.EditorApp ->
            Evergreen.V45.Main.EditorApp

        Evergreen.V44.Main.CodeApp ->
            Evergreen.V45.Main.CodeApp

        Evergreen.V44.Main.ScreenshotViewerApp ->
            Evergreen.V45.Main.ScreenshotViewerApp

        Evergreen.V44.Main.InstallApp ->
            Evergreen.V45.Main.InstallApp

        Evergreen.V44.Main.HistoryApp ->
            Evergreen.V45.Main.HistoryApp

        Evergreen.V44.Main.ModelViewerApp ->
            Evergreen.V45.Main.ModelViewerApp

        Evergreen.V44.Main.MidiViewerApp ->
            Evergreen.V45.Main.MidiViewerApp

        Evergreen.V44.Main.DebugApp ->
            Evergreen.V45.Main.DebugApp

        Evergreen.V44.Main.NetworkApp ->
            Evergreen.V45.Main.NetworkApp

        Evergreen.V44.Main.WeatherApp ->
            Evergreen.V45.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V44.Main.PowerAction -> Evergreen.V45.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V44.Main.PowerOff ->
            Evergreen.V45.Main.PowerOff

        Evergreen.V44.Main.Restart ->
            Evergreen.V45.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V44.Main.ScreenshotPreview -> Evergreen.V45.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Paint_Model : Evergreen.V38.Paint.Model -> Evergreen.V45.Paint.Model
migrate_Paint_Model old =
    { isOpen = old.isOpen
    , canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = old.space
    , channels = old.channels
    , slider = old.slider
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = old.tool
    , undoable = List.map migrate_Paint_Canvas old.undoable
    , redoable = List.map migrate_Paint_Canvas old.redoable
    , saved = []
    , picking = old.picking
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_Ui_LazyCache : Evergreen.V32.Ui.LazyCache old_id -> Evergreen.V45.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V45.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V32.Ui.Model old_id -> Evergreen.V45.Ui.Model new_id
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


migrate_Ui_Source : Evergreen.V32.Ui.Source -> Evergreen.V45.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_WebViewer_Model : Evergreen.V29.WebViewer.Model -> Evergreen.V45.WebViewer.Model
migrate_WebViewer_Model old =
    { isOpen = old.isOpen
    , mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , requestCount = old.requestCount
    }


migrate_Paint_Canvas : Evergreen.V38.Paint.Canvas -> Evergreen.V45.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Stroke : Evergreen.V38.Paint.Stroke -> Evergreen.V45.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Ui_ElementState : Evergreen.V32.Ui.ElementState -> Evergreen.V45.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V32.Ui.TextInputState w3_x0 ->
            Evergreen.V45.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V32.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V45.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V32.Ui.CodeEditorState w3_x0 ->
            Evergreen.V45.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V32.Ui.ViewportState w3_x0 ->
            Evergreen.V45.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V32.Ui.ButtonState w3_x0 ->
            Evergreen.V45.Ui.ButtonState w3_x0


migrate_WebViewer_Mode : Evergreen.V29.WebViewer.Mode -> Evergreen.V45.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V29.WebViewer.TextMode ->
            Evergreen.V45.WebViewer.TextMode

        Evergreen.V29.WebViewer.HtmlMode ->
            Evergreen.V45.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V29.WebViewer.Page -> Evergreen.V45.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V29.WebViewer.NoPage ->
            Evergreen.V45.WebViewer.NoPage

        Evergreen.V29.WebViewer.Loading w3_x0 ->
            Evergreen.V45.WebViewer.Loading w3_x0

        Evergreen.V29.WebViewer.Loaded w3_x0 ->
            Evergreen.V45.WebViewer.NoPage

        Evergreen.V29.WebViewer.Failed w3_x0 ->
            Evergreen.V45.WebViewer.Failed w3_x0


migrate_CodeEditor_Model : Evergreen.V32.CodeEditor.Model -> Evergreen.V45.CodeEditor.Model
migrate_CodeEditor_Model old =
    { document = old.document
    , cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    , revision = old.revision
    , nextRevision = old.nextRevision
    , savedRevision = old.savedRevision
    , offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , goalX = old.goalX
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    , changes = migrate_CodeEditor_Changes old.changes
    }


migrate_TextInput_Model : Evergreen.V29.TextInput.Model -> Evergreen.V45.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInputMultiline_Model : Evergreen.V29.TextInputMultiline.Model -> Evergreen.V45.TextInputMultiline.Model
migrate_TextInputMultiline_Model old =
    { input = migrate_TextInput_Model old.input
    , offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , goalX = old.goalX
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Ui_ViewportModel : Evergreen.V32.Ui.ViewportModel -> Evergreen.V45.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_CodeEditor_Changes : Evergreen.V32.CodeEditor.Changes -> Evergreen.V45.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V32.CodeEditor.Step -> Evergreen.V45.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    }


migrate_TextInput_Click : Evergreen.V29.TextInput.Click -> Evergreen.V45.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_TextInput_State : Evergreen.V29.TextInput.State -> Evergreen.V45.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_CodeEditor_Change : Evergreen.V32.CodeEditor.Change -> Evergreen.V45.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V32.CodeEditor.Selection -> Evergreen.V45.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }
