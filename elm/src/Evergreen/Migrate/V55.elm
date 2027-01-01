module Evergreen.Migrate.V55 exposing (migrate_Ui_Screenshot, model)

{-| How a Model saved by version 54 becomes one of version 55 (changed: CodeEditor.Step, Main.Model, Paint.Types.UiId, VectorEditor.Types.UiId; new: Drawing.Kind).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 55 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V54.AsciiCollab, Evergreen.V54.AsciiCollab.LocalGrid, Evergreen.V51.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V34.Brightness, Evergreen.V54.Button, Evergreen.V54.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V54.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V53.Code.Types, Evergreen.V54.CodeEditor.Declarations, Evergreen.V54.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V54.Compiler.IR.Canonical, Evergreen.V54.Compiler.IR.Canonical.Interface, Evergreen.V54.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V54.Compiler.Parse.Declaration, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V51.DebugInfo.Types, Evergreen.V54.Display, Evergreen.V51.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V54.Email, Evergreen.V29.Email.Imap, Evergreen.V51.Email.Types, Evergreen.V54.HackerNews, Evergreen.V51.HackerNews.Types, Evergreen.V51.History.Types, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V54.Install, Evergreen.V51.Install.Types, Evergreen.V54.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V51.MidiViewer.Types, Evergreen.V51.ModelViewer, Evergreen.V51.ModelViewer.Types, Evergreen.V54.Network, Evergreen.V29.Network.Ipv4, Evergreen.V51.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V52.NonemptyArray, Evergreen.V51.ScreenshotViewer, Evergreen.V51.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V54.TextInput, Evergreen.V54.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V54.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V54.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V54.Weather, Evergreen.V51.Weather.Types, Evergreen.V51.WebViewer, Evergreen.V46.WebViewer.Picture, Evergreen.V51.WebViewer.Types, Evergreen.V46.Workers.
A function of version 55 can still be called as `Evergreen.V55.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V52.NonemptyArray
import Evergreen.V53.Drawing
import Evergreen.V53.Paint.Types
import Evergreen.V53.UiId
import Evergreen.V53.VectorEditor.Types
import Evergreen.V54.CodeEditor
import Evergreen.V54.Main
import Evergreen.V54.Paint
import Evergreen.V54.Ui
import Evergreen.V54.VectorEditor
import Evergreen.V55.CodeEditor
import Evergreen.V55.Main
import Evergreen.V55.Paint
import Evergreen.V55.Paint.Types
import Evergreen.V55.Ui
import Evergreen.V55.UiId
import Evergreen.V55.VectorEditor.Types
import Interned
import LargeData
import Quantity
import SeqDict


model : Evergreen.V54.Main.Model -> Evergreen.V55.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V54.Main.Model -> Evergreen.V55.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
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

    {- drawingUsages is new in version 55 -}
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
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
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
    , screenshots = List.map LargeData.migrate old.screenshots
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    }


migrate_Main_PowerAction : Evergreen.V54.Main.PowerAction -> Evergreen.V55.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V54.Main.PowerOff ->
            Evergreen.V55.Main.PowerOff

        Evergreen.V54.Main.Restart ->
            Evergreen.V55.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V54.Main.ScreenshotPreview -> Evergreen.V55.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { display = old.display
    , recording = migrate_Ui_ScreenRecording old.recording
    }


migrate_Paint_Model : Evergreen.V54.Paint.Model -> Evergreen.V55.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = migrate_Paint_Types_Space old.space
    , channels = old.channels
    , slider = old.slider
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = migrate_Paint_Types_Tool old.tool
    , undoable = List.map migrate_Paint_Canvas old.undoable
    , redoable = List.map migrate_Paint_Canvas old.redoable
    , saved = List.map migrate_Paint_Saved old.saved
    , picking = old.picking
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_Ui_LazyCache : Evergreen.V54.Ui.LazyCache old_id -> Evergreen.V55.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V55.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V54.Ui.Model old_id -> Evergreen.V55.Ui.Model new_id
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


migrate_Ui_Screenshot : Evergreen.V54.Ui.Screenshot -> Evergreen.V55.Ui.Screenshot
migrate_Ui_Screenshot old =
    { nodes =
        List.foldl
            (\w3_p1_v w3_p1_acc ->
                Tuple.second (Interned.intern (migrate_Ui_ElementCompact (Interned.value w3_p1_v)) w3_p1_acc)
            )
            Interned.empty
            (List.filterMap (\w3_p1_i -> Interned.byId w3_p1_i old.nodes) (List.range 0 (Interned.size old.nodes - 1)))
    , frame = migrate_Ui_Frame old.frame
    }


migrate_Ui_Source : Evergreen.V54.Ui.Source -> Evergreen.V55.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V53.UiId.App -> Evergreen.V55.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V53.UiId.AboutApp ->
            Evergreen.V55.UiId.AboutApp

        Evergreen.V53.UiId.NewsApp ->
            Evergreen.V55.UiId.NewsApp

        Evergreen.V53.UiId.HackerNewsApp ->
            Evergreen.V55.UiId.HackerNewsApp

        Evergreen.V53.UiId.EmailApp ->
            Evergreen.V55.UiId.EmailApp

        Evergreen.V53.UiId.WebViewerApp ->
            Evergreen.V55.UiId.WebViewerApp

        Evergreen.V53.UiId.AsciiCollabApp ->
            Evergreen.V55.UiId.AsciiCollabApp

        Evergreen.V53.UiId.CalculatorApp ->
            Evergreen.V55.UiId.CalculatorApp

        Evergreen.V53.UiId.TicTacToeApp ->
            Evergreen.V55.UiId.TicTacToeApp

        Evergreen.V53.UiId.PaintApp ->
            Evergreen.V55.UiId.PaintApp

        Evergreen.V53.UiId.VectorEditorApp ->
            Evergreen.V55.UiId.VectorEditorApp

        Evergreen.V53.UiId.EditorApp ->
            Evergreen.V55.UiId.EditorApp

        Evergreen.V53.UiId.CodeApp ->
            Evergreen.V55.UiId.CodeApp

        Evergreen.V53.UiId.ScreenshotViewerApp ->
            Evergreen.V55.UiId.ScreenshotViewerApp

        Evergreen.V53.UiId.InstallApp ->
            Evergreen.V55.UiId.InstallApp

        Evergreen.V53.UiId.HistoryApp ->
            Evergreen.V55.UiId.HistoryApp

        Evergreen.V53.UiId.ModelViewerApp ->
            Evergreen.V55.UiId.ModelViewerApp

        Evergreen.V53.UiId.MidiViewerApp ->
            Evergreen.V55.UiId.MidiViewerApp

        Evergreen.V53.UiId.DebugApp ->
            Evergreen.V55.UiId.DebugApp

        Evergreen.V53.UiId.NetworkApp ->
            Evergreen.V55.UiId.NetworkApp

        Evergreen.V53.UiId.WeatherApp ->
            Evergreen.V55.UiId.WeatherApp


migrate_UiId_UiId : Evergreen.V53.UiId.UiId -> Evergreen.V55.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V53.UiId.DebugInfo w3_x0 ->
            Evergreen.V55.UiId.DebugInfo w3_x0

        Evergreen.V53.UiId.Editor w3_x0 ->
            Evergreen.V55.UiId.Editor w3_x0

        Evergreen.V53.UiId.Weather w3_x0 ->
            Evergreen.V55.UiId.Weather w3_x0

        Evergreen.V53.UiId.PowerOffButton ->
            Evergreen.V55.UiId.PowerOffButton

        Evergreen.V53.UiId.RestartButton ->
            Evergreen.V55.UiId.RestartButton

        Evergreen.V53.UiId.ConfirmPowerButton ->
            Evergreen.V55.UiId.ConfirmPowerButton

        Evergreen.V53.UiId.CancelPowerButton ->
            Evergreen.V55.UiId.CancelPowerButton

        Evergreen.V53.UiId.RetryJobButton w3_x0 ->
            Evergreen.V55.UiId.RetryJobButton w3_x0

        Evergreen.V53.UiId.StopJobButton w3_x0 ->
            Evergreen.V55.UiId.StopJobButton w3_x0

        Evergreen.V53.UiId.BrightnessDownButton ->
            Evergreen.V55.UiId.BrightnessDownButton

        Evergreen.V53.UiId.BrightnessUpButton ->
            Evergreen.V55.UiId.BrightnessUpButton

        Evergreen.V53.UiId.VolumeDownButton ->
            Evergreen.V55.UiId.VolumeDownButton

        Evergreen.V53.UiId.VolumeUpButton ->
            Evergreen.V55.UiId.VolumeUpButton

        Evergreen.V53.UiId.MuteButton ->
            Evergreen.V55.UiId.MuteButton

        Evergreen.V53.UiId.TestSoundButton ->
            Evergreen.V55.UiId.TestSoundButton

        Evergreen.V53.UiId.Network w3_x0 ->
            Evergreen.V55.UiId.Network w3_x0

        Evergreen.V53.UiId.Calculator w3_x0 ->
            Evergreen.V55.UiId.Calculator w3_x0

        Evergreen.V53.UiId.TicTacToe w3_x0 ->
            Evergreen.V55.UiId.TicTacToe w3_x0

        Evergreen.V53.UiId.Paint w3_x0 ->
            Evergreen.V55.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V53.UiId.Code w3_x0 ->
            Evergreen.V55.UiId.Code w3_x0

        Evergreen.V53.UiId.News w3_x0 ->
            Evergreen.V55.UiId.News w3_x0

        Evergreen.V53.UiId.HackerNews w3_x0 ->
            Evergreen.V55.UiId.HackerNews w3_x0

        Evergreen.V53.UiId.AsciiCollab w3_x0 ->
            Evergreen.V55.UiId.AsciiCollab w3_x0

        Evergreen.V53.UiId.Email w3_x0 ->
            Evergreen.V55.UiId.Email w3_x0

        Evergreen.V53.UiId.WebViewer w3_x0 ->
            Evergreen.V55.UiId.WebViewer w3_x0

        Evergreen.V53.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V55.UiId.ScreenshotViewer w3_x0

        Evergreen.V53.UiId.Install w3_x0 ->
            Evergreen.V55.UiId.Install w3_x0

        Evergreen.V53.UiId.History w3_x0 ->
            Evergreen.V55.UiId.History w3_x0

        Evergreen.V53.UiId.ModelViewer w3_x0 ->
            Evergreen.V55.UiId.ModelViewer w3_x0

        Evergreen.V53.UiId.MidiViewer w3_x0 ->
            Evergreen.V55.UiId.MidiViewer w3_x0

        Evergreen.V53.UiId.VectorEditor w3_x0 ->
            Evergreen.V55.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V53.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V55.UiId.UiSourceMapLine w3_x0

        Evergreen.V53.UiId.Lazy w3_x0 ->
            Evergreen.V55.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V53.UiId.AppListOverlay ->
            Evergreen.V55.UiId.AppListOverlay

        Evergreen.V53.UiId.AppListStart w3_x0 ->
            Evergreen.V55.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V53.UiId.DummyId ->
            Evergreen.V55.UiId.DummyId

        Evergreen.V53.UiId.CloseApp w3_x0 ->
            Evergreen.V55.UiId.CloseApp (migrate_UiId_App w3_x0)


migrate_VectorEditor_Model : Evergreen.V54.VectorEditor.Model -> Evergreen.V54.VectorEditor.Model
migrate_VectorEditor_Model old =
    { camera = old.camera
    , zoom = old.zoom
    , state = migrate_VectorEditor_EditorState old.state
    , undoable = List.map migrate_VectorEditor_EditorState old.undoable
    , redoable = List.map migrate_VectorEditor_EditorState old.redoable
    , mouse = old.mouse
    , mouseDownAt = old.mouseDownAt
    , panning = old.panning
    , placing =
        Maybe.map
            (\w3_r2 -> { index = migrate_VectorEditor_NodeId w3_r2.index, position = w3_r2.position })
            old.placing
    , ctrl = old.ctrl
    , iconSize = old.iconSize
    , saved = List.map migrate_Drawing_Saved old.saved
    }


migrate_Ui_ScreenRecording : Evergreen.V54.Ui.ScreenRecording -> Evergreen.V55.Ui.ScreenRecording
migrate_Ui_ScreenRecording old =
    { nodes =
        List.foldl
            (\w3_p1_v w3_p1_acc ->
                Tuple.second (Interned.intern (migrate_Ui_ElementCompact (Interned.value w3_p1_v)) w3_p1_acc)
            )
            Interned.empty
            (List.filterMap (\w3_p1_i -> Interned.byId w3_p1_i old.nodes) (List.range 0 (Interned.size old.nodes - 1)))
    , frames = migrate_NonemptyArray_NonemptyArray migrate_Ui_Frame old.frames
    }


migrate_Paint_Canvas : Evergreen.V54.Paint.Canvas -> Evergreen.V55.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V54.Paint.Saved -> Evergreen.V55.Paint.Saved
migrate_Paint_Saved old =
    migrate_Drawing_Saved old


migrate_Paint_Stroke : Evergreen.V54.Paint.Stroke -> Evergreen.V55.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V53.Paint.Types.Space -> Evergreen.V55.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V53.Paint.Types.Rgb ->
            Evergreen.V55.Paint.Types.Rgb

        Evergreen.V53.Paint.Types.Hsl ->
            Evergreen.V55.Paint.Types.Hsl

        Evergreen.V53.Paint.Types.Hsv ->
            Evergreen.V55.Paint.Types.Hsv

        Evergreen.V53.Paint.Types.Lab ->
            Evergreen.V55.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V53.Paint.Types.Tool -> Evergreen.V55.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V53.Paint.Types.Pen ->
            Evergreen.V55.Paint.Types.Pen

        Evergreen.V53.Paint.Types.Fill ->
            Evergreen.V55.Paint.Types.Fill


migrate_Ui_ElementState : Evergreen.V54.Ui.ElementState -> Evergreen.V55.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V54.Ui.TextInputState w3_x0 ->
            Evergreen.V55.Ui.TextInputState w3_x0

        Evergreen.V54.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V55.Ui.TextInputMultilineState w3_x0

        Evergreen.V54.Ui.CodeEditorState w3_x0 ->
            Evergreen.V55.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V54.Ui.ViewportState w3_x0 ->
            Evergreen.V55.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V54.Ui.ButtonState w3_x0 ->
            Evergreen.V55.Ui.ButtonState w3_x0


migrate_Ui_ElementCompact : Evergreen.V54.Ui.ElementCompact -> Evergreen.V55.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V54.Ui.CompactTextInput w3_x0 ->
            Evergreen.V55.Ui.CompactTextInput w3_x0

        Evergreen.V54.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V55.Ui.CompactTextInputMultiline w3_x0

        Evergreen.V54.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V55.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V54.Ui.CompactText w3_x0 ->
            Evergreen.V55.Ui.CompactText w3_x0

        Evergreen.V54.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V55.Ui.CompactButton
                ((\w3_r1 ->
                    { state = w3_r1.state
                    , pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , borderAndFillFocus = migrate_Ui_Style w3_r1.borderAndFillFocus
                    , borderAndFillHover = migrate_Ui_Style w3_r1.borderAndFillHover
                    , cachedSize = w3_r1.cachedSize
                    , inFront = List.map migrate_Ui_NodeId w3_r1.inFront
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V54.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V55.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V54.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V55.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V54.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V55.Ui.CompactSingle
                ((\w3_r1 ->
                    { pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , cachedSize = w3_r1.cachedSize
                    , hasId = w3_r1.hasId
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V54.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V55.Ui.CompactInFront
                w3_x0
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V54.Ui.CompactQuads w3_x0 ->
            Evergreen.V55.Ui.CompactQuads w3_x0

        Evergreen.V54.Ui.CompactPicture w3_x0 ->
            Evergreen.V55.Ui.CompactPicture w3_x0

        Evergreen.V54.Ui.CompactEmpty ->
            Evergreen.V55.Ui.CompactEmpty

        Evergreen.V54.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V55.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V54.Ui.Frame -> Evergreen.V55.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_Paint_Types_UiId : Evergreen.V53.Paint.Types.UiId -> Evergreen.V55.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V53.Paint.Types.ClearButton ->
            Evergreen.V55.Paint.Types.ClearButton

        Evergreen.V53.Paint.Types.UndoButton ->
            Evergreen.V55.Paint.Types.UndoButton

        Evergreen.V53.Paint.Types.RedoButton ->
            Evergreen.V55.Paint.Types.RedoButton

        Evergreen.V53.Paint.Types.Canvas ->
            Evergreen.V55.Paint.Types.Canvas

        Evergreen.V53.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V55.Paint.Types.ColorButton w3_x0

        Evergreen.V53.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V55.Paint.Types.BrushButton w3_x0

        Evergreen.V53.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V55.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V53.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V55.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V53.Paint.Types.SaveButton ->
            Evergreen.V55.Paint.Types.SaveButton

        Evergreen.V53.Paint.Types.NameInput ->
            Evergreen.V55.Paint.Types.NameInput

        Evergreen.V53.Paint.Types.LoadButton ->
            Evergreen.V55.Paint.Types.LoadButton

        Evergreen.V53.Paint.Types.PicturesViewport ->
            Evergreen.V55.Paint.Types.PicturesViewport

        Evergreen.V53.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V55.Paint.Types.SavedButton w3_x0

        Evergreen.V53.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V55.Paint.Types.DeleteButton w3_x0

        Evergreen.V53.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V55.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V53.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V55.Paint.Types.ColorSlider w3_x0

        Evergreen.V53.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V55.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V53.Paint.Types.PickButton ->
            Evergreen.V55.Paint.Types.PickButton


migrate_UiId_LazyKey : Evergreen.V53.UiId.LazyKey -> Evergreen.V55.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V53.UiId.Restored ->
            Evergreen.V55.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V53.VectorEditor.Types.UiId -> Evergreen.V55.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V53.VectorEditor.Types.Canvas ->
            Evergreen.V55.VectorEditor.Types.Canvas

        Evergreen.V53.VectorEditor.Types.UndoButton ->
            Evergreen.V55.VectorEditor.Types.UndoButton

        Evergreen.V53.VectorEditor.Types.RedoButton ->
            Evergreen.V55.VectorEditor.Types.RedoButton

        Evergreen.V53.VectorEditor.Types.AddLayerButton ->
            Evergreen.V55.VectorEditor.Types.AddLayerButton

        Evergreen.V53.VectorEditor.Types.DuplicateButton ->
            Evergreen.V55.VectorEditor.Types.DuplicateButton

        Evergreen.V53.VectorEditor.Types.MirrorButton ->
            Evergreen.V55.VectorEditor.Types.MirrorButton

        Evergreen.V53.VectorEditor.Types.LayersViewport ->
            Evergreen.V55.VectorEditor.Types.LayersViewport

        Evergreen.V53.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V53.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V53.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V53.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V53.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V53.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.ColorButton w3_x0

        Evergreen.V53.VectorEditor.Types.SaveButton ->
            Evergreen.V55.VectorEditor.Types.SaveButton

        Evergreen.V53.VectorEditor.Types.NameInput ->
            Evergreen.V55.VectorEditor.Types.NameInput

        Evergreen.V53.VectorEditor.Types.SavedViewport ->
            Evergreen.V55.VectorEditor.Types.SavedViewport

        Evergreen.V53.VectorEditor.Types.SavedButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.SavedButton w3_x0

        Evergreen.V53.VectorEditor.Types.DeleteSavedButton w3_x0 ->
            Evergreen.V55.VectorEditor.Types.DeleteSavedButton w3_x0


migrate_Drawing_Saved : Evergreen.V53.Drawing.Saved -> Evergreen.V53.Drawing.Saved
migrate_Drawing_Saved old =
    { name = old.name
    , file = old.file
    , key = old.key
    , width = old.width
    , height = old.height
    }


migrate_VectorEditor_EditorState : Evergreen.V54.VectorEditor.EditorState -> Evergreen.V54.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V54.VectorEditor.NodeId -> Evergreen.V54.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_CodeEditor_Model : Evergreen.V54.CodeEditor.Model -> Evergreen.V55.CodeEditor.Model
migrate_CodeEditor_Model old =
    { document = old.document
    , cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , lastClick = old.lastClick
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


migrate_Ui_ViewportModel : Evergreen.V54.Ui.ViewportModel -> Evergreen.V55.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_CodeEditor_Style : Evergreen.V54.CodeEditor.Style -> Evergreen.V55.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V54.CodeEditor.Underlines -> Evergreen.V55.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Ui_NodeId : Evergreen.V54.Ui.NodeId -> Evergreen.V55.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V54.Ui.Padding -> Evergreen.V55.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V54.Ui.RowColumn -> Evergreen.V55.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V54.Ui.Style -> Evergreen.V55.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V54.Ui.NoBorderOrFill ->
            Evergreen.V55.Ui.NoBorderOrFill

        Evergreen.V54.Ui.BorderOnly w3_x0 ->
            Evergreen.V55.Ui.BorderOnly w3_x0

        Evergreen.V54.Ui.FillOnly w3_x0 ->
            Evergreen.V55.Ui.FillOnly w3_x0

        Evergreen.V54.Ui.BorderAndFill w3_x0 ->
            Evergreen.V55.Ui.BorderAndFill w3_x0

        Evergreen.V54.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V55.Ui.BorderFillAndDots w3_x0


migrate_VectorEditor_Layer : Evergreen.V54.VectorEditor.Layer -> Evergreen.V54.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = old.color
    }


migrate_CodeEditor_Changes : Evergreen.V54.CodeEditor.Changes -> Evergreen.V55.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V54.CodeEditor.Step -> Evergreen.V55.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = 0

    {- time is new in version 55 -}
    }


migrate_VectorEditor_Node : Evergreen.V54.VectorEditor.Node -> Evergreen.V54.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_CodeEditor_Change : Evergreen.V54.CodeEditor.Change -> Evergreen.V55.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V54.CodeEditor.Selection -> Evergreen.V55.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }
