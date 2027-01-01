module Evergreen.Migrate.V46 exposing (migrate_Ui_Screenshot, migrate_WebViewer_Picture, model)

{-| How a Model saved by version 45 becomes one of version 46 (changed: Main.Model, Ui.ElementFull, UiId.UiId, WebViewer.Picture, Workers.Job; new: HostMessage.StorageState, WebViewer.Picture.Picture).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once.

Version 46 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V29.AsciiCollab, Evergreen.V29.AsciiCollab.LocalGrid, Evergreen.V29.AsciiCollab.Types, Evergreen.V36.BootInfo, Evergreen.V29.Bounds, Evergreen.V34.Brightness, Evergreen.V29.Button, Evergreen.V29.Calculator, Evergreen.V29.Calculator.Types, Evergreen.V41.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V41.Code.Types, Evergreen.V45.CodeEditor, Evergreen.V29.CodeEditor.Document, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V29.Compiler.IR.Canonical, Evergreen.V29.Compiler.IR.Canonical.Interface, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V38.DebugInfo.Types, Evergreen.V29.Display, Evergreen.V29.Editor.Types, Evergreen.V29.Effect, Evergreen.V29.ElmSyntax, Evergreen.V29.Email, Evergreen.V29.Email.Imap, Evergreen.V29.Email.Types, Evergreen.V29.HackerNews, Evergreen.V29.HackerNews.Types, Evergreen.V33.History.Types, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V29.Install, Evergreen.V29.Install.Types, Evergreen.V43.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V40.MidiViewer.MidiFile, Evergreen.V43.MidiViewer.Types, Evergreen.V29.ModelViewer, Evergreen.V29.ModelViewer.Types, Evergreen.V29.Network, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V29.News.Types, Evergreen.V45.Paint, Evergreen.V38.Paint.Types, Evergreen.V29.ScreenshotViewer, Evergreen.V29.ScreenshotViewer.Types, Evergreen.V41.SoundVolume, Evergreen.V45.Sprite, Evergreen.V29.Sprites, Evergreen.V45.TextInput, Evergreen.V45.TextInputMultiline, Evergreen.V29.TicTacToe, Evergreen.V29.TicTacToe.Types, Evergreen.V39.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V29.Units, Evergreen.V29.Weather, Evergreen.V29.Weather.Types, Evergreen.V29.WebViewer.Types.
A function of version 46 can still be called as `Evergreen.V46.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V39.Workers
import Evergreen.V44.UiId
import Evergreen.V45.Main
import Evergreen.V45.Ui
import Evergreen.V45.WebViewer
import Evergreen.V46.Main
import Evergreen.V46.Ui
import Evergreen.V46.UiId
import Evergreen.V46.WebViewer
import Evergreen.V46.Workers
import LargeData
import Quantity
import SeqDict


model : Evergreen.V45.Main.Model -> Evergreen.V46.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V45.Main.Model -> Evergreen.V46.Main.Model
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
    , asyncJobs = SeqDict.map (\_ -> migrate_Workers_Job) old.asyncJobs
    , outOfMemory = []

    {- outOfMemory is new in version 46 -}
    , memoryLow = False

    {- memoryLow is new in version 46 -}
    , storage = { low = False, freeMiB = 9999, notSaving = Nothing }

    {- storage is new in version 46 -}
    }


migrate_Main_App : Evergreen.V45.Main.App -> Evergreen.V46.Main.App
migrate_Main_App old =
    case old of
        Evergreen.V45.Main.AboutApp ->
            Evergreen.V46.Main.AboutApp

        Evergreen.V45.Main.NewsApp ->
            Evergreen.V46.Main.NewsApp

        Evergreen.V45.Main.HackerNewsApp ->
            Evergreen.V46.Main.HackerNewsApp

        Evergreen.V45.Main.EmailApp ->
            Evergreen.V46.Main.EmailApp

        Evergreen.V45.Main.WebViewerApp ->
            Evergreen.V46.Main.WebViewerApp

        Evergreen.V45.Main.AsciiCollabApp ->
            Evergreen.V46.Main.AsciiCollabApp

        Evergreen.V45.Main.CalculatorApp ->
            Evergreen.V46.Main.CalculatorApp

        Evergreen.V45.Main.TicTacToeApp ->
            Evergreen.V46.Main.TicTacToeApp

        Evergreen.V45.Main.PaintApp ->
            Evergreen.V46.Main.PaintApp

        Evergreen.V45.Main.EditorApp ->
            Evergreen.V46.Main.EditorApp

        Evergreen.V45.Main.CodeApp ->
            Evergreen.V46.Main.CodeApp

        Evergreen.V45.Main.ScreenshotViewerApp ->
            Evergreen.V46.Main.ScreenshotViewerApp

        Evergreen.V45.Main.InstallApp ->
            Evergreen.V46.Main.InstallApp

        Evergreen.V45.Main.HistoryApp ->
            Evergreen.V46.Main.HistoryApp

        Evergreen.V45.Main.ModelViewerApp ->
            Evergreen.V46.Main.ModelViewerApp

        Evergreen.V45.Main.MidiViewerApp ->
            Evergreen.V46.Main.MidiViewerApp

        Evergreen.V45.Main.DebugApp ->
            Evergreen.V46.Main.DebugApp

        Evergreen.V45.Main.NetworkApp ->
            Evergreen.V46.Main.NetworkApp

        Evergreen.V45.Main.WeatherApp ->
            Evergreen.V46.Main.WeatherApp


migrate_Main_PowerAction : Evergreen.V45.Main.PowerAction -> Evergreen.V46.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V45.Main.PowerOff ->
            Evergreen.V46.Main.PowerOff

        Evergreen.V45.Main.Restart ->
            Evergreen.V46.Main.Restart


migrate_Main_ScreenshotPreview : Evergreen.V45.Main.ScreenshotPreview -> Evergreen.V46.Main.ScreenshotPreview
migrate_Main_ScreenshotPreview old =
    { mouse = old.mouse
    , bounds = old.bounds
    , depth = old.depth
    }


migrate_Ui_LazyCache : Evergreen.V45.Ui.LazyCache old_id -> Evergreen.V46.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V46.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V45.Ui.Model old_id -> Evergreen.V46.Ui.Model new_id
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


migrate_Ui_Screenshot : Evergreen.V45.Ui.Screenshot -> Evergreen.V46.Ui.Screenshot
migrate_Ui_Screenshot old =
    { time = old.time
    , uiState = migrate_Ui_Model identity old.uiState
    , uiScale = old.uiScale
    , screenshot = migrate_Ui_ElementFull identity identity old.screenshot
    }


migrate_Ui_Source : Evergreen.V45.Ui.Source -> Evergreen.V46.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_UiId : Evergreen.V44.UiId.UiId -> Evergreen.V46.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V44.UiId.About w3_x0 ->
            Evergreen.V46.UiId.About w3_x0

        Evergreen.V44.UiId.DebugInfo w3_x0 ->
            Evergreen.V46.UiId.DebugInfo w3_x0

        Evergreen.V44.UiId.Editor w3_x0 ->
            Evergreen.V46.UiId.Editor w3_x0

        Evergreen.V44.UiId.Weather w3_x0 ->
            Evergreen.V46.UiId.Weather w3_x0

        Evergreen.V44.UiId.NewsButton ->
            Evergreen.V46.UiId.NewsButton

        Evergreen.V44.UiId.CalculatorButton ->
            Evergreen.V46.UiId.CalculatorButton

        Evergreen.V44.UiId.TicTacToeButton ->
            Evergreen.V46.UiId.TicTacToeButton

        Evergreen.V44.UiId.PowerOffButton ->
            Evergreen.V46.UiId.PowerOffButton

        Evergreen.V44.UiId.RestartButton ->
            Evergreen.V46.UiId.RestartButton

        Evergreen.V44.UiId.ConfirmPowerButton ->
            Evergreen.V46.UiId.ConfirmPowerButton

        Evergreen.V44.UiId.CancelPowerButton ->
            Evergreen.V46.UiId.CancelPowerButton

        Evergreen.V44.UiId.BrightnessDownButton ->
            Evergreen.V46.UiId.BrightnessDownButton

        Evergreen.V44.UiId.BrightnessUpButton ->
            Evergreen.V46.UiId.BrightnessUpButton

        Evergreen.V44.UiId.VolumeDownButton ->
            Evergreen.V46.UiId.VolumeDownButton

        Evergreen.V44.UiId.VolumeUpButton ->
            Evergreen.V46.UiId.VolumeUpButton

        Evergreen.V44.UiId.MuteButton ->
            Evergreen.V46.UiId.MuteButton

        Evergreen.V44.UiId.TestSoundButton ->
            Evergreen.V46.UiId.TestSoundButton

        Evergreen.V44.UiId.Network w3_x0 ->
            Evergreen.V46.UiId.Network w3_x0

        Evergreen.V44.UiId.Calculator w3_x0 ->
            Evergreen.V46.UiId.Calculator w3_x0

        Evergreen.V44.UiId.TicTacToe w3_x0 ->
            Evergreen.V46.UiId.TicTacToe w3_x0

        Evergreen.V44.UiId.Paint w3_x0 ->
            Evergreen.V46.UiId.Paint w3_x0

        Evergreen.V44.UiId.Code w3_x0 ->
            Evergreen.V46.UiId.Code w3_x0

        Evergreen.V44.UiId.News w3_x0 ->
            Evergreen.V46.UiId.News w3_x0

        Evergreen.V44.UiId.HackerNews w3_x0 ->
            Evergreen.V46.UiId.HackerNews w3_x0

        Evergreen.V44.UiId.AsciiCollab w3_x0 ->
            Evergreen.V46.UiId.AsciiCollab w3_x0

        Evergreen.V44.UiId.Email w3_x0 ->
            Evergreen.V46.UiId.Email w3_x0

        Evergreen.V44.UiId.WebViewer w3_x0 ->
            Evergreen.V46.UiId.WebViewer w3_x0

        Evergreen.V44.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V46.UiId.ScreenshotViewer w3_x0

        Evergreen.V44.UiId.Install w3_x0 ->
            Evergreen.V46.UiId.Install w3_x0

        Evergreen.V44.UiId.History w3_x0 ->
            Evergreen.V46.UiId.History w3_x0

        Evergreen.V44.UiId.ModelViewer w3_x0 ->
            Evergreen.V46.UiId.ModelViewer w3_x0

        Evergreen.V44.UiId.MidiViewer w3_x0 ->
            Evergreen.V46.UiId.MidiViewer w3_x0

        Evergreen.V44.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V46.UiId.UiSourceMapLine w3_x0

        Evergreen.V44.UiId.Lazy w3_x0 ->
            Evergreen.V46.UiId.Lazy (migrate_UiId_LazyKey w3_x0)


migrate_WebViewer_Model : Evergreen.V45.WebViewer.Model -> Evergreen.V46.WebViewer.Model
migrate_WebViewer_Model old =
    { isOpen = old.isOpen
    , mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , requestCount = old.requestCount
    }


migrate_Workers_Job : Evergreen.V39.Workers.Job -> Evergreen.V46.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V39.Workers.SelfTest w3_x0 ->
            Evergreen.V46.Workers.SelfTest w3_x0

        Evergreen.V39.Workers.TypeCheck w3_x0 ->
            Evergreen.V46.Workers.TypeCheck w3_x0


migrate_Ui_ElementState : Evergreen.V45.Ui.ElementState -> Evergreen.V46.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V45.Ui.TextInputState w3_x0 ->
            Evergreen.V46.Ui.TextInputState w3_x0

        Evergreen.V45.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V46.Ui.TextInputMultilineState w3_x0

        Evergreen.V45.Ui.CodeEditorState w3_x0 ->
            Evergreen.V46.Ui.CodeEditorState w3_x0

        Evergreen.V45.Ui.ViewportState w3_x0 ->
            Evergreen.V46.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V45.Ui.ButtonState w3_x0 ->
            Evergreen.V46.Ui.ButtonState w3_x0


migrate_Ui_ElementFull :
    (old_id -> new_id)
    -> (old_lazy -> new_lazy)
    -> Evergreen.V45.Ui.ElementFull old_id old_lazy
    -> Evergreen.V46.Ui.ElementFull new_id new_lazy
migrate_Ui_ElementFull migrate_id migrate_lazy old =
    case old of
        Evergreen.V45.Ui.TextInput w3_x0 ->
            Evergreen.V46.Ui.TextInput
                ((\w3_r1 -> { id = migrate_id w3_r1.id, style = w3_r1.style, isValid = w3_r1.isValid }) w3_x0)

        Evergreen.V45.Ui.TextInputMultiline w3_x0 ->
            Evergreen.V46.Ui.TextInputMultiline ((\w3_r1 -> { id = migrate_id w3_r1.id, style = w3_r1.style }) w3_x0)

        Evergreen.V45.Ui.CodeEditor w3_x0 ->
            Evergreen.V46.Ui.CodeEditor
                ((\w3_r1 -> { id = migrate_id w3_r1.id, style = w3_r1.style, underlines = w3_r1.underlines }) w3_x0)

        Evergreen.V45.Ui.Text w3_x0 ->
            Evergreen.V46.Ui.Text
                ((\w3_r1 ->
                    { fontSize = w3_r1.fontSize
                    , segments = w3_r1.segments
                    , cachedSize = w3_r1.cachedSize
                    , linkId = Maybe.map migrate_id w3_r1.linkId
                    }
                 )
                    w3_x0
                )

        Evergreen.V45.Ui.Button w3_x0 w3_x1 ->
            Evergreen.V46.Ui.Button
                (migrate_Ui_ButtonData migrate_id migrate_lazy w3_x0)
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V45.Ui.Row w3_x0 w3_x1 ->
            Evergreen.V46.Ui.Row
                (migrate_Ui_RowColumn w3_x0)
                (List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) w3_x1)

        Evergreen.V45.Ui.Column w3_x0 w3_x1 ->
            Evergreen.V46.Ui.Column
                (migrate_Ui_RowColumn w3_x0)
                (List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) w3_x1)

        Evergreen.V45.Ui.Single w3_x0 w3_x1 ->
            Evergreen.V46.Ui.Single
                ((\w3_r1 ->
                    { pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , cachedSize = w3_r1.cachedSize
                    , id = Maybe.map migrate_id w3_r1.id
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V45.Ui.InFront w3_x0 w3_x1 ->
            Evergreen.V46.Ui.InFront
                w3_x0
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_ElementFull migrate_id migrate_lazy w3_t2_1 ))
                    w3_x1
                )

        Evergreen.V45.Ui.Quads w3_x0 ->
            Evergreen.V46.Ui.Quads w3_x0

        Evergreen.V45.Ui.Empty ->
            Evergreen.V46.Ui.Empty

        Evergreen.V45.Ui.Viewport w3_x0 w3_x1 ->
            Evergreen.V46.Ui.Viewport
                (migrate_Ui_ViewportData migrate_id w3_x0)
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)

        Evergreen.V45.Ui.Lazy w3_x0 w3_x1 w3_x2 ->
            Evergreen.V46.Ui.Lazy
                (migrate_id w3_x0)
                (migrate_lazy w3_x1)
                (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x2)

        Evergreen.V45.Ui.Sourced w3_x0 w3_x1 ->
            Evergreen.V46.Ui.Sourced (migrate_Ui_Source w3_x0) (migrate_Ui_ElementFull migrate_id migrate_lazy w3_x1)


migrate_UiId_LazyKey : Evergreen.V44.UiId.LazyKey -> Evergreen.V46.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V44.UiId.Restored ->
            Evergreen.V46.UiId.Restored


migrate_WebViewer_Mode : Evergreen.V45.WebViewer.Mode -> Evergreen.V46.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V45.WebViewer.TextMode ->
            Evergreen.V46.WebViewer.TextMode

        Evergreen.V45.WebViewer.HtmlMode ->
            Evergreen.V46.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V45.WebViewer.Page -> Evergreen.V46.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V45.WebViewer.NoPage ->
            Evergreen.V46.WebViewer.NoPage

        Evergreen.V45.WebViewer.Loading w3_x0 ->
            Evergreen.V46.WebViewer.Loading w3_x0

        Evergreen.V45.WebViewer.Loaded w3_x0 ->
            Evergreen.V46.WebViewer.Loaded
                ((\w3_r1 ->
                    { url = w3_r1.url
                    , status = w3_r1.status
                    , html = w3_r1.html
                    , blocks = List.map migrate_WebViewer_Block w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V45.WebViewer.Failed w3_x0 ->
            Evergreen.V46.WebViewer.Failed w3_x0


migrate_Ui_ViewportModel : Evergreen.V45.Ui.ViewportModel -> Evergreen.V46.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Ui_ButtonData :
    (old_id -> new_id)
    -> (old_lazy -> new_lazy)
    -> Evergreen.V45.Ui.ButtonData old_id old_lazy
    -> Evergreen.V46.Ui.ButtonData new_id new_lazy
migrate_Ui_ButtonData migrate_id migrate_lazy old =
    { id = migrate_id old.id
    , pad = migrate_Ui_Padding old.pad
    , style = migrate_Ui_Style old.style
    , borderAndFillFocus = migrate_Ui_Style old.borderAndFillFocus
    , borderAndFillHover = migrate_Ui_Style old.borderAndFillHover
    , cachedSize = old.cachedSize
    , inFront = List.map (migrate_Ui_ElementFull migrate_id migrate_lazy) old.inFront
    }


migrate_Ui_Padding : Evergreen.V45.Ui.Padding -> Evergreen.V46.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V45.Ui.RowColumn -> Evergreen.V46.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V45.Ui.Style -> Evergreen.V46.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V45.Ui.NoBorderOrFill ->
            Evergreen.V46.Ui.NoBorderOrFill

        Evergreen.V45.Ui.BorderOnly w3_x0 ->
            Evergreen.V46.Ui.BorderOnly w3_x0

        Evergreen.V45.Ui.FillOnly w3_x0 ->
            Evergreen.V46.Ui.FillOnly w3_x0

        Evergreen.V45.Ui.BorderAndFill w3_x0 ->
            Evergreen.V46.Ui.BorderAndFill w3_x0

        Evergreen.V45.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V46.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportData :
    (old_id -> new_id)
    -> Evergreen.V45.Ui.ViewportData old_id
    -> Evergreen.V46.Ui.ViewportData new_id
migrate_Ui_ViewportData migrate_id old =
    { id = migrate_id old.id
    , viewportHeight = Quantity.unsafe (Quantity.unwrap old.viewportHeight)
    }


migrate_WebViewer_Block : Evergreen.V45.WebViewer.Block -> Evergreen.V46.WebViewer.Block
migrate_WebViewer_Block old =
    case old of
        Evergreen.V45.WebViewer.TextBlock w3_x0 ->
            Evergreen.V46.WebViewer.TextBlock w3_x0

        Evergreen.V45.WebViewer.ImageBlock w3_x0 ->
            Evergreen.V46.WebViewer.ImageBlock w3_x0


migrate_WebViewer_PageImage : Evergreen.V45.WebViewer.PageImage -> Evergreen.V46.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_ImageState : Evergreen.V45.WebViewer.ImageState -> Evergreen.V46.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V45.WebViewer.ImageLoading ->
            Evergreen.V46.WebViewer.ImageLoading

        Evergreen.V45.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V46.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V45.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V46.WebViewer.ImageFailed w3_x0


migrate_WebViewer_Picture : Evergreen.V45.WebViewer.Picture -> Evergreen.V46.WebViewer.Picture
migrate_WebViewer_Picture old =
    old
