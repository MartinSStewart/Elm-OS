module Evergreen.Migrate.V58 exposing (migrate_Ui_ScreenRecording, model)

{-| How a Model saved by version 57 becomes one of version 58 (changed: AsciiCollab.Model, AsciiCollab.Types.UiId, Bluesky.Model, Bluesky.Types.UiId, Code.Model, Code.Types.Git, Code.Types.GitWork, Code.Types.UiId, GameBoy.Model, History.Types.Checkout, History.Types.UiId, Main.Model, MediaViewer.Model, MidiViewer.Model, Paint.Model, Sprites.Name, UiId.UiId; new: AsciiCollab.Cursor.Cursor, AsciiCollab.Hovered, AsciiCollab.NotifyMe, AsciiCollab.Press, AsciiCollab.SubmitStatus, AsciiCollab.Types.Frequency, AsciiCollab.Types.Tool, Code.Types.Head, Code.Types.Stash, Notifications.Model, Notifications.Notification).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V58.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 58 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V56.Audio, Evergreen.V56.AudioFile, Evergreen.V57.Blogs, Evergreen.V57.Blogs.Types, Evergreen.V56.Bluesky.Api, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V57.Button, Evergreen.V57.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V56.Code.GitHub, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V56.CodeEditor.Declarations, Evergreen.V56.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V54.Compiler.IR.Canonical, Evergreen.V54.Compiler.IR.Canonical.Interface, Evergreen.V54.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V54.Compiler.Parse.Declaration, Evergreen.V57.Coord, Evergreen.V29.Data.Map, Evergreen.V57.DebugInfo.Types, Evergreen.V57.Display, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V56.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V56.Email, Evergreen.V29.Email.Imap, Evergreen.V56.Email.Types, Evergreen.V56.Emoji, Evergreen.V57.GameBoy.Catalogue, Evergreen.V57.GameBoy.Types, Evergreen.V56.HackerNews, Evergreen.V56.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V57.Image, Evergreen.V57.ImageCache, Evergreen.V57.Install, Evergreen.V51.Install.Types, Evergreen.V57.Layout, Evergreen.V57.Lichess, Evergreen.V56.Lichess.Api, Evergreen.V57.Lichess.Board, Evergreen.V56.Lichess.Bot, Evergreen.V56.Lichess.Chess, Evergreen.V57.Lichess.Computer, Evergreen.V57.Lichess.History, Evergreen.V56.Lichess.Sounds, Evergreen.V56.Lichess.Stream, Evergreen.V57.Lichess.Types, Evergreen.V57.Map, Evergreen.V56.Map.Api, Evergreen.V56.Map.Types, Evergreen.V56.MediaViewer.Types, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V56.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V56.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V56.Music, Evergreen.V56.Music.Archive, Evergreen.V56.Music.Types, Evergreen.V56.Network, Evergreen.V29.Network.Ipv4, Evergreen.V56.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V56.News.Types, Evergreen.V52.NonemptyArray, Evergreen.V57.Paint.ColorSpace, Evergreen.V56.PictureInfo, Evergreen.V57.Reddit, Evergreen.V56.Reddit.Api, Evergreen.V56.Reddit.Types, Evergreen.V57.SavedPictures, Evergreen.V56.Scroll, Evergreen.V57.SoundVolume, Evergreen.V56.Spreadsheet, Evergreen.V56.Spreadsheet.Types, Evergreen.V56.StartupSound, Evergreen.V56.Syncthing, Evergreen.V56.Syncthing.Protobuf, Evergreen.V56.Syncthing.Protocol, Evergreen.V56.Syncthing.Types, Evergreen.V57.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V54.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V54.Units, Evergreen.V57.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V55.VectorEditor.Types, Evergreen.V56.Weather, Evergreen.V51.Weather.Types, Evergreen.V57.WebViewer, Evergreen.V57.WebViewer.Picture, Evergreen.V56.WebViewer.Types, Evergreen.V57.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V56.Wikipedia.Types, Evergreen.V56.Workers.
A function of version 58 can still be called as `Evergreen.V58.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V52.NonemptyArray
import Evergreen.V56.Bluesky.Types
import Evergreen.V56.Code
import Evergreen.V56.Code.Types
import Evergreen.V56.History.Types
import Evergreen.V56.MidiViewer
import Evergreen.V57.AsciiCollab
import Evergreen.V57.AsciiCollab.LocalGrid
import Evergreen.V57.AsciiCollab.Types
import Evergreen.V57.Bluesky
import Evergreen.V57.CodeEditor
import Evergreen.V57.Coord
import Evergreen.V57.GameBoy
import Evergreen.V57.Main
import Evergreen.V57.MediaViewer
import Evergreen.V57.Paint
import Evergreen.V57.Paint.Types
import Evergreen.V57.PictureZoom
import Evergreen.V57.Sprite
import Evergreen.V57.Sprites
import Evergreen.V57.TextInput
import Evergreen.V57.TextInputMultiline
import Evergreen.V57.Ui
import Evergreen.V57.UiId
import Evergreen.V58.AsciiCollab
import Evergreen.V58.AsciiCollab.LocalGrid
import Evergreen.V58.AsciiCollab.Types
import Evergreen.V58.Bluesky
import Evergreen.V58.Bluesky.Types
import Evergreen.V58.Code
import Evergreen.V58.Code.Types
import Evergreen.V58.CodeEditor
import Evergreen.V58.GameBoy
import Evergreen.V58.History.Types
import Evergreen.V58.Lichess
import Evergreen.V58.Main
import Evergreen.V58.MediaViewer
import Evergreen.V58.MidiViewer
import Evergreen.V58.Paint
import Evergreen.V58.Paint.Types
import Evergreen.V58.PictureZoom
import Evergreen.V58.Sprite
import Evergreen.V58.Sprites
import Evergreen.V58.TextInput
import Evergreen.V58.TextInputMultiline
import Evergreen.V58.Ui
import Evergreen.V58.UiId
import Interned
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V57.Main.Model -> Evergreen.V58.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V57.Main.Model -> Evergreen.V58.Main.Model
migrate_Main_Model old =
    { displays = old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , windowSlots =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.windowSlots))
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
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , notifications = []

    {- notifications is new in version 58 -}
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources })
            old.uiSourceMap
    , mediaViewer = migrate_MediaViewer_Model old.mediaViewer
    , install = old.install
    , history = migrate_History_Types_Model old.history
    , modelViewer = old.modelViewer
    , midiViewer = migrate_MidiViewer_Model old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
    , media = List.map migrate_MediaViewer_Item old.media
    , savedPictures = old.savedPictures
    , pictureZoom = migrate_PictureZoom_Model old.pictureZoom
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , startupSound = old.startupSound
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    , lichess = Evergreen.V58.Lichess.init
    , bluesky = migrate_Bluesky_Model old.bluesky
    , blogs = old.blogs
    , reddit = old.reddit
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , map = old.map
    , wikipedia = old.wikipedia
    , music = old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    }


migrate_AsciiCollab_Model : Evergreen.V57.AsciiCollab.Model -> Evergreen.V58.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    Evergreen.V58.AsciiCollab.init


migrate_Bluesky_Model : Evergreen.V57.Bluesky.Model -> Evergreen.V58.Bluesky.Model
migrate_Bluesky_Model old =
    { visit = migrate_Bluesky_Visit old.visit
    , back = List.map migrate_Bluesky_Visit old.back
    , forward = []

    {- forward is new in version 58 -}
    , pictures = SeqDict.map (\_ -> migrate_Bluesky_PictureEntry) old.pictures
    , counter = old.counter
    , adultAllowed = old.adultAllowed
    , signedOutShown = old.signedOutShown
    , showOptions = old.showOptions
    , hideReposts = True

    {- hideReposts is new in version 58 -}
    }


migrate_Code_Model : Evergreen.V56.Code.Model -> Evergreen.V58.Code.Model
migrate_Code_Model old =
    Evergreen.V58.Code.init


migrate_GameBoy_Model : Evergreen.V57.GameBoy.Model -> Evergreen.V58.GameBoy.Model
migrate_GameBoy_Model old =
    { address = old.address
    , games = List.map migrate_GameBoy_Game old.games
    , playing = Maybe.map migrate_GameBoy_Playing old.playing
    , volume = old.volume
    , brightness = old.brightness
    , contrast = old.contrast
    , catalogue = migrate_GameBoy_Catalogue old.catalogue
    , search = migrate_GameBoy_Search old.search
    , shownCount = old.shownCount
    , pictures = SeqDict.map (\_ -> migrate_GameBoy_PictureEntry) old.pictures
    , download = Maybe.map migrate_GameBoy_Download old.download
    , requestCount = old.requestCount
    , notice = migrate_GameBoy_Notice old.notice
    , removing = old.removing
    }


migrate_History_Types_Model : Evergreen.V56.History.Types.Model -> Evergreen.V58.History.Types.Model
migrate_History_Types_Model old =
    { generation = old.generation
    , waiting = old.waiting
    , heads = List.map migrate_History_Types_Head old.heads
    , commits = SeqDict.map (\_ -> migrate_History_Types_Commit) old.commits
    , error = old.error
    , selected = old.selected
    , details = SeqDict.map (\_ -> migrate_History_Types_Detail) old.details
    , baseCommit = old.baseCommit
    , bases = old.bases
    , baseGeneration = old.baseGeneration
    , baseWaiting = old.baseWaiting
    , asked = old.asked
    , checkout = Maybe.map migrate_History_Types_Checkout old.checkout
    }


migrate_Main_PowerAction : Evergreen.V57.Main.PowerAction -> Evergreen.V58.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V57.Main.PowerOff ->
            Evergreen.V58.Main.PowerOff

        Evergreen.V57.Main.Restart ->
            Evergreen.V58.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V57.Main.ScreenCapture -> Evergreen.V58.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V57.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V58.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V57.Main.Recording w3_x0 ->
            Evergreen.V58.Main.Recording
                ((\w3_r1 -> { display = w3_r1.display, recording = migrate_Ui_ScreenRecording w3_r1.recording }) w3_x0)


migrate_MediaViewer_Item : Evergreen.V57.MediaViewer.Item -> Evergreen.V58.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V57.MediaViewer.Recording w3_x0 ->
            Evergreen.V58.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V57.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V58.MediaViewer.SavedPicture w3_x0


migrate_MediaViewer_Model : Evergreen.V57.MediaViewer.Model -> Evergreen.V58.MediaViewer.Model
migrate_MediaViewer_Model old =
    { selected = old.selected
    , zoom = old.zoom
    , offset = old.offset
    , dragging = old.dragging
    , deleting = old.deleting
    , position = old.position
    , playingSince = old.playingSince
    }


migrate_MidiViewer_Model : Evergreen.V56.MidiViewer.Model -> Evergreen.V58.MidiViewer.Model
migrate_MidiViewer_Model old =
    { devices = old.devices
    , parsers = old.parsers
    , held = List.map migrate_MidiViewer_HeldNote old.held
    , played = List.map migrate_MidiViewer_PlayedNote old.played
    , lastEvent = old.lastEvent
    , lastBytes = old.lastBytes
    , song = Maybe.map migrate_MidiViewer_Song old.song
    , muted = old.muted
    , tempoPercent = old.tempoPercent
    , delayMs = old.delayMs
    , browser = Maybe.map migrate_MidiViewer_Browser old.browser
    }


migrate_Paint_Model : Evergreen.V57.Paint.Model -> Evergreen.V58.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = migrate_Paint_Types_Space old.space
    , channels = old.channels
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = migrate_Paint_Types_Tool old.tool
    , undoable = List.map migrate_Paint_Canvas old.undoable
    , redoable = List.map migrate_Paint_Canvas old.redoable
    , saved = List.map migrate_Paint_Saved old.saved
    , picking = old.picking
    , deleting = old.deleting
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_PictureZoom_Model : Evergreen.V57.PictureZoom.Model -> Evergreen.V58.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Ui_LazyCache : Evergreen.V57.Ui.LazyCache old_id -> Evergreen.V58.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V58.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V57.Ui.Model old_id -> Evergreen.V58.Ui.Model new_id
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


migrate_Ui_Source : Evergreen.V57.Ui.Source -> Evergreen.V58.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V57.UiId.App -> Evergreen.V58.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V57.UiId.AboutApp ->
            Evergreen.V58.UiId.AboutApp

        Evergreen.V57.UiId.NewsApp ->
            Evergreen.V58.UiId.NewsApp

        Evergreen.V57.UiId.HackerNewsApp ->
            Evergreen.V58.UiId.HackerNewsApp

        Evergreen.V57.UiId.EmailApp ->
            Evergreen.V58.UiId.EmailApp

        Evergreen.V57.UiId.WebViewerApp ->
            Evergreen.V58.UiId.WebViewerApp

        Evergreen.V57.UiId.AsciiCollabApp ->
            Evergreen.V58.UiId.AsciiCollabApp

        Evergreen.V57.UiId.CalculatorApp ->
            Evergreen.V58.UiId.CalculatorApp

        Evergreen.V57.UiId.TicTacToeApp ->
            Evergreen.V58.UiId.TicTacToeApp

        Evergreen.V57.UiId.PaintApp ->
            Evergreen.V58.UiId.PaintApp

        Evergreen.V57.UiId.VectorEditorApp ->
            Evergreen.V58.UiId.VectorEditorApp

        Evergreen.V57.UiId.EditorApp ->
            Evergreen.V58.UiId.EditorApp

        Evergreen.V57.UiId.CodeApp ->
            Evergreen.V58.UiId.CodeApp

        Evergreen.V57.UiId.MediaViewerApp ->
            Evergreen.V58.UiId.MediaViewerApp

        Evergreen.V57.UiId.InstallApp ->
            Evergreen.V58.UiId.InstallApp

        Evergreen.V57.UiId.HistoryApp ->
            Evergreen.V58.UiId.HistoryApp

        Evergreen.V57.UiId.ModelViewerApp ->
            Evergreen.V58.UiId.ModelViewerApp

        Evergreen.V57.UiId.MidiViewerApp ->
            Evergreen.V58.UiId.MidiViewerApp

        Evergreen.V57.UiId.DebugApp ->
            Evergreen.V58.UiId.DebugApp

        Evergreen.V57.UiId.NetworkApp ->
            Evergreen.V58.UiId.NetworkApp

        Evergreen.V57.UiId.WeatherApp ->
            Evergreen.V58.UiId.WeatherApp

        Evergreen.V57.UiId.LichessApp ->
            Evergreen.V58.UiId.LichessApp

        Evergreen.V57.UiId.BlueskyApp ->
            Evergreen.V58.UiId.BlueskyApp

        Evergreen.V57.UiId.BlogsApp ->
            Evergreen.V58.UiId.BlogsApp

        Evergreen.V57.UiId.RedditApp ->
            Evergreen.V58.UiId.RedditApp

        Evergreen.V57.UiId.GameBoyApp ->
            Evergreen.V58.UiId.GameBoyApp

        Evergreen.V57.UiId.MapApp ->
            Evergreen.V58.UiId.MapApp

        Evergreen.V57.UiId.WikipediaApp ->
            Evergreen.V58.UiId.WikipediaApp

        Evergreen.V57.UiId.MusicApp ->
            Evergreen.V58.UiId.MusicApp

        Evergreen.V57.UiId.SpreadsheetApp ->
            Evergreen.V58.UiId.SpreadsheetApp

        Evergreen.V57.UiId.SyncthingApp ->
            Evergreen.V58.UiId.SyncthingApp


migrate_UiId_UiId : Evergreen.V57.UiId.UiId -> Evergreen.V58.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V57.UiId.DebugInfo w3_x0 ->
            Evergreen.V58.UiId.DebugInfo w3_x0

        Evergreen.V57.UiId.Editor w3_x0 ->
            Evergreen.V58.UiId.Editor w3_x0

        Evergreen.V57.UiId.Weather w3_x0 ->
            Evergreen.V58.UiId.Weather w3_x0

        Evergreen.V57.UiId.PowerOffButton ->
            Evergreen.V58.UiId.PowerOffButton

        Evergreen.V57.UiId.RestartButton ->
            Evergreen.V58.UiId.RestartButton

        Evergreen.V57.UiId.ConfirmPowerButton ->
            Evergreen.V58.UiId.ConfirmPowerButton

        Evergreen.V57.UiId.CancelPowerButton ->
            Evergreen.V58.UiId.CancelPowerButton

        Evergreen.V57.UiId.RetryJobButton w3_x0 ->
            Evergreen.V58.UiId.RetryJobButton w3_x0

        Evergreen.V57.UiId.StopJobButton w3_x0 ->
            Evergreen.V58.UiId.StopJobButton w3_x0

        Evergreen.V57.UiId.BrightnessDownButton ->
            Evergreen.V58.UiId.BrightnessDownButton

        Evergreen.V57.UiId.BrightnessUpButton ->
            Evergreen.V58.UiId.BrightnessUpButton

        Evergreen.V57.UiId.VolumeDownButton ->
            Evergreen.V58.UiId.VolumeDownButton

        Evergreen.V57.UiId.VolumeUpButton ->
            Evergreen.V58.UiId.VolumeUpButton

        Evergreen.V57.UiId.MuteButton ->
            Evergreen.V58.UiId.MuteButton

        Evergreen.V57.UiId.TestSoundButton ->
            Evergreen.V58.UiId.TestSoundButton

        Evergreen.V57.UiId.Network w3_x0 ->
            Evergreen.V58.UiId.Network w3_x0

        Evergreen.V57.UiId.Calculator w3_x0 ->
            Evergreen.V58.UiId.Calculator w3_x0

        Evergreen.V57.UiId.TicTacToe w3_x0 ->
            Evergreen.V58.UiId.TicTacToe w3_x0

        Evergreen.V57.UiId.Paint w3_x0 ->
            Evergreen.V58.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V57.UiId.Code w3_x0 ->
            Evergreen.V58.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V57.UiId.News w3_x0 ->
            Evergreen.V58.UiId.News w3_x0

        Evergreen.V57.UiId.HackerNews w3_x0 ->
            Evergreen.V58.UiId.HackerNews w3_x0

        Evergreen.V57.UiId.AsciiCollab w3_x0 ->
            Evergreen.V58.UiId.AsciiCollab (migrate_AsciiCollab_Types_UiId w3_x0)

        Evergreen.V57.UiId.Email w3_x0 ->
            Evergreen.V58.UiId.Email w3_x0

        Evergreen.V57.UiId.WebViewer w3_x0 ->
            Evergreen.V58.UiId.WebViewer w3_x0

        Evergreen.V57.UiId.MediaViewer w3_x0 ->
            Evergreen.V58.UiId.MediaViewer w3_x0

        Evergreen.V57.UiId.Install w3_x0 ->
            Evergreen.V58.UiId.Install w3_x0

        Evergreen.V57.UiId.History w3_x0 ->
            Evergreen.V58.UiId.History (migrate_History_Types_UiId w3_x0)

        Evergreen.V57.UiId.ModelViewer w3_x0 ->
            Evergreen.V58.UiId.ModelViewer w3_x0

        Evergreen.V57.UiId.MidiViewer w3_x0 ->
            Evergreen.V58.UiId.MidiViewer w3_x0

        Evergreen.V57.UiId.VectorEditor w3_x0 ->
            Evergreen.V58.UiId.VectorEditor w3_x0

        Evergreen.V57.UiId.Lichess w3_x0 ->
            Evergreen.V58.UiId.AppListText

        Evergreen.V57.UiId.Bluesky w3_x0 ->
            Evergreen.V58.UiId.Bluesky (migrate_Bluesky_Types_UiId w3_x0)

        Evergreen.V57.UiId.Blogs w3_x0 ->
            Evergreen.V58.UiId.Blogs w3_x0

        Evergreen.V57.UiId.Reddit w3_x0 ->
            Evergreen.V58.UiId.Reddit w3_x0

        Evergreen.V57.UiId.GameBoy w3_x0 ->
            Evergreen.V58.UiId.GameBoy w3_x0

        Evergreen.V57.UiId.Map w3_x0 ->
            Evergreen.V58.UiId.Map w3_x0

        Evergreen.V57.UiId.Wikipedia w3_x0 ->
            Evergreen.V58.UiId.Wikipedia w3_x0

        Evergreen.V57.UiId.Music w3_x0 ->
            Evergreen.V58.UiId.Music w3_x0

        Evergreen.V57.UiId.Spreadsheet w3_x0 ->
            Evergreen.V58.UiId.Spreadsheet w3_x0

        Evergreen.V57.UiId.Syncthing w3_x0 ->
            Evergreen.V58.UiId.Syncthing w3_x0

        Evergreen.V57.UiId.SaveablePicture w3_x0 ->
            Evergreen.V58.UiId.AppListText

        Evergreen.V57.UiId.SavePictureButton w3_x0 ->
            Evergreen.V58.UiId.SavePictureButton w3_x0

        Evergreen.V57.UiId.ZoomPictureButton w3_x0 ->
            Evergreen.V58.UiId.AppListText

        {- ZoomPictureButton is gone in version 58 -}
        Evergreen.V57.UiId.PictureZoomOverlay ->
            Evergreen.V58.UiId.PictureZoomOverlay

        Evergreen.V57.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V58.UiId.UiSourceMapLine w3_x0

        Evergreen.V57.UiId.Lazy w3_x0 ->
            Evergreen.V58.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V57.UiId.AppListOverlay ->
            Evergreen.V58.UiId.AppListOverlay

        Evergreen.V57.UiId.AppListStart w3_x0 ->
            Evergreen.V58.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V57.UiId.AppListText ->
            Evergreen.V58.UiId.AppListText


migrate_AsciiCollab_Connection : Evergreen.V57.AsciiCollab.Connection -> Evergreen.V58.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V57.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V58.AsciiCollab.Disconnected w3_x0

        Evergreen.V57.AsciiCollab.WaitingForId ->
            Evergreen.V58.AsciiCollab.WaitingForId

        Evergreen.V57.AsciiCollab.Connecting ->
            Evergreen.V58.AsciiCollab.Connecting

        Evergreen.V57.AsciiCollab.Connected ->
            Evergreen.V58.AsciiCollab.Connected


migrate_AsciiCollab_State : Evergreen.V57.AsciiCollab.State -> Evergreen.V58.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V57.AsciiCollab.NotLoaded ->
            Evergreen.V58.AsciiCollab.NotLoaded

        Evergreen.V57.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V58.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_AsciiCollab_Types_LocalChange :
    Evergreen.V57.AsciiCollab.Types.LocalChange
    -> Evergreen.V58.AsciiCollab.Types.LocalChange
migrate_AsciiCollab_Types_LocalChange old =
    case old of
        Evergreen.V57.AsciiCollab.Types.LocalGridChange w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.LocalGridChange (migrate_AsciiCollab_Types_LocalGridChangeData w3_x0)

        Evergreen.V57.AsciiCollab.Types.LocalUndo ->
            Evergreen.V58.AsciiCollab.Types.LocalUndo

        Evergreen.V57.AsciiCollab.Types.LocalRedo ->
            Evergreen.V58.AsciiCollab.Types.LocalRedo

        Evergreen.V57.AsciiCollab.Types.LocalAddUndo ->
            Evergreen.V58.AsciiCollab.Types.LocalAddUndo

        Evergreen.V57.AsciiCollab.Types.LocalHideUser w3_x0 w3_x1 ->
            Evergreen.V58.AsciiCollab.Types.LocalHideUser
                (migrate_AsciiCollab_Types_UserId w3_x0)
                (migrate_Coord_Coord w3_x1)

        Evergreen.V57.AsciiCollab.Types.LocalUnhideUser w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.LocalUnhideUser (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V57.AsciiCollab.Types.LocalToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.LocalToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Bluesky_PictureEntry : Evergreen.V57.Bluesky.PictureEntry -> Evergreen.V58.Bluesky.PictureEntry
migrate_Bluesky_PictureEntry old =
    { number = old.number
    , state = migrate_Bluesky_PictureState old.state
    }


migrate_Bluesky_Visit : Evergreen.V57.Bluesky.Visit -> Evergreen.V58.Bluesky.Visit
migrate_Bluesky_Visit old =
    { number = old.number
    , screen = old.screen
    , profile = old.profile
    , entries = old.entries
    , cursor = old.cursor
    , waiting = migrate_Bluesky_Waiting old.waiting
    , profileWaiting = old.profileWaiting
    , error = old.error
    }


migrate_Code_Types_Actions : Evergreen.V56.Code.Types.Actions -> Evergreen.V58.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V56.Code.Types.BuildStatus -> Evergreen.V58.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V56.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V58.Code.Types.BuildRunning w3_x0

        Evergreen.V56.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V58.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V56.Code.Types.Built w3_x0 ->
            Evergreen.V58.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V56.Code.Types.Git -> Evergreen.V58.Code.Types.Git
migrate_Code_Types_Git old =
    { status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V56.Code.Types.Place -> Evergreen.V58.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V56.Code.Types.UsageList -> Evergreen.V58.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_GameBoy_Catalogue : Evergreen.V57.GameBoy.Catalogue -> Evergreen.V58.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V57.GameBoy.NotLoaded ->
            Evergreen.V58.GameBoy.NotLoaded

        Evergreen.V57.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V58.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V57.GameBoy.Loaded w3_x0 ->
            Evergreen.V58.GameBoy.Loaded w3_x0

        Evergreen.V57.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V58.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V57.GameBoy.Download -> Evergreen.V58.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V57.GameBoy.Game -> Evergreen.V58.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    }


migrate_GameBoy_Notice : Evergreen.V57.GameBoy.Notice -> Evergreen.V58.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V57.GameBoy.NoNotice ->
            Evergreen.V58.GameBoy.NoNotice

        Evergreen.V57.GameBoy.Problem w3_x0 ->
            Evergreen.V58.GameBoy.Problem w3_x0

        Evergreen.V57.GameBoy.Downloaded w3_x0 ->
            Evergreen.V58.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V57.GameBoy.PictureEntry -> Evergreen.V58.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V57.GameBoy.Playing -> Evergreen.V58.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen = Maybe.map migrate_GameBoy_Picture old.screen
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    }


migrate_GameBoy_Search : Evergreen.V57.GameBoy.Search -> Evergreen.V58.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_History_Types_Checkout : Evergreen.V56.History.Types.Checkout -> Evergreen.V58.History.Types.Checkout
migrate_History_Types_Checkout old =
    { sha = old.sha
    , generation = old.generation
    , todo = old.todo
    , waiting = old.waiting
    , files = old.files
    , error = old.error
    , forStash = Nothing

    {- forStash is new in version 58 -}
    }


migrate_History_Types_Commit : Evergreen.V56.History.Types.Commit -> Evergreen.V58.History.Types.Commit
migrate_History_Types_Commit old =
    { sha = old.sha
    , parents = old.parents
    , subject = old.subject
    , description = old.description
    , author = old.author
    , time = old.time
    }


migrate_History_Types_Detail : Evergreen.V56.History.Types.Detail -> Evergreen.V58.History.Types.Detail
migrate_History_Types_Detail old =
    case old of
        Evergreen.V56.History.Types.DetailLoading ->
            Evergreen.V58.History.Types.DetailLoading

        Evergreen.V56.History.Types.DetailFailed w3_x0 ->
            Evergreen.V58.History.Types.DetailFailed w3_x0

        Evergreen.V56.History.Types.DetailFiles w3_x0 ->
            Evergreen.V58.History.Types.DetailFiles (List.map migrate_History_Types_FileChange w3_x0)


migrate_History_Types_Head : Evergreen.V56.History.Types.Head -> Evergreen.V58.History.Types.Head
migrate_History_Types_Head old =
    { name = old.name
    , sha = old.sha
    }


migrate_Ui_ScreenRecording : Evergreen.V57.Ui.ScreenRecording -> Evergreen.V58.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V57.Ui.Screenshot -> Evergreen.V58.Ui.Screenshot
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


migrate_MidiViewer_Browser : Evergreen.V56.MidiViewer.Browser -> Evergreen.V58.MidiViewer.Browser
migrate_MidiViewer_Browser old =
    { path = old.path
    , entries = old.entries
    , problem = old.problem
    }


migrate_MidiViewer_HeldNote : Evergreen.V56.MidiViewer.HeldNote -> Evergreen.V58.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V56.MidiViewer.PlayedNote -> Evergreen.V58.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V56.MidiViewer.Song -> Evergreen.V58.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = old.song
    , position = old.position
    , playingSince = old.playingSince
    , tempoPercent = old.tempoPercent
    , startPoint = old.startPoint
    }


migrate_Paint_Canvas : Evergreen.V57.Paint.Canvas -> Evergreen.V58.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V57.Paint.Saved -> Evergreen.V58.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V57.Paint.Stroke -> Evergreen.V58.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V57.Paint.Types.Space -> Evergreen.V58.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V57.Paint.Types.Rgb ->
            Evergreen.V58.Paint.Types.Rgb

        Evergreen.V57.Paint.Types.Hsl ->
            Evergreen.V58.Paint.Types.Hsl

        Evergreen.V57.Paint.Types.Hsv ->
            Evergreen.V58.Paint.Types.Hsv

        Evergreen.V57.Paint.Types.Lab ->
            Evergreen.V58.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V57.Paint.Types.Tool -> Evergreen.V58.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V57.Paint.Types.Pen ->
            Evergreen.V58.Paint.Types.Pen

        Evergreen.V57.Paint.Types.Fill ->
            Evergreen.V58.Paint.Types.Fill


migrate_PictureZoom_Zoom : Evergreen.V57.PictureZoom.Zoom -> Evergreen.V58.PictureZoom.Zoom
migrate_PictureZoom_Zoom old =
    { app = migrate_UiId_App old.app
    , number = old.number
    , address = old.address
    , description = old.description
    , state = migrate_PictureZoom_State old.state
    , placement = Maybe.map migrate_PictureZoom_Placement old.placement
    , dragging = old.dragging
    , leaving = Maybe.map migrate_PictureZoom_Leaving old.leaving
    }


migrate_Ui_ElementState : Evergreen.V57.Ui.ElementState -> Evergreen.V58.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V57.Ui.TextInputState w3_x0 ->
            Evergreen.V58.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V57.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V58.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V57.Ui.CodeEditorState w3_x0 ->
            Evergreen.V58.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V57.Ui.ViewportState w3_x0 ->
            Evergreen.V58.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V57.Ui.ButtonState w3_x0 ->
            Evergreen.V58.Ui.ButtonState w3_x0


migrate_AsciiCollab_Types_UiId : Evergreen.V57.AsciiCollab.Types.UiId -> Evergreen.V58.AsciiCollab.Types.UiId
migrate_AsciiCollab_Types_UiId old =
    case old of
        Evergreen.V57.AsciiCollab.Types.GridArea ->
            Evergreen.V58.AsciiCollab.Types.GridArea

        Evergreen.V57.AsciiCollab.Types.StartButton ->
            Evergreen.V58.AsciiCollab.Types.GridArea



{- StartButton is gone in version 58 -}


migrate_Bluesky_Types_UiId : Evergreen.V56.Bluesky.Types.UiId -> Evergreen.V58.Bluesky.Types.UiId
migrate_Bluesky_Types_UiId old =
    case old of
        Evergreen.V56.Bluesky.Types.HandleInput ->
            Evergreen.V58.Bluesky.Types.HandleInput

        Evergreen.V56.Bluesky.Types.GoButton ->
            Evergreen.V58.Bluesky.Types.GoButton

        Evergreen.V56.Bluesky.Types.BackButton ->
            Evergreen.V58.Bluesky.Types.BackButton

        Evergreen.V56.Bluesky.Types.PopularButton ->
            Evergreen.V58.Bluesky.Types.PopularButton

        Evergreen.V56.Bluesky.Types.RefreshButton ->
            Evergreen.V58.Bluesky.Types.RefreshButton

        Evergreen.V56.Bluesky.Types.MoreButton ->
            Evergreen.V58.Bluesky.Types.MoreButton

        Evergreen.V56.Bluesky.Types.PostsViewport w3_x0 ->
            Evergreen.V58.Bluesky.Types.PostsViewport w3_x0

        Evergreen.V56.Bluesky.Types.AuthorButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.AuthorButton w3_x0

        Evergreen.V56.Bluesky.Types.ThreadButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.ThreadButton w3_x0

        Evergreen.V56.Bluesky.Types.QuoteButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.QuoteButton w3_x0

        Evergreen.V56.Bluesky.Types.OptionsButton ->
            Evergreen.V58.Bluesky.Types.OptionsButton

        Evergreen.V56.Bluesky.Types.OptionsViewport ->
            Evergreen.V58.Bluesky.Types.OptionsViewport

        Evergreen.V56.Bluesky.Types.AllowAdultButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.AllowAdultButton w3_x0

        Evergreen.V56.Bluesky.Types.ShowAccountButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.ShowAccountButton w3_x0

        Evergreen.V56.Bluesky.Types.ShowQuotedButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.ShowQuotedButton w3_x0

        Evergreen.V56.Bluesky.Types.ProfileAllowAdultButton ->
            Evergreen.V58.Bluesky.Types.ProfileAllowAdultButton

        Evergreen.V56.Bluesky.Types.ProfileShowButton ->
            Evergreen.V58.Bluesky.Types.ProfileShowButton

        Evergreen.V56.Bluesky.Types.RemoveAdultButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.RemoveAdultButton w3_x0

        Evergreen.V56.Bluesky.Types.RemoveShownButton w3_x0 ->
            Evergreen.V58.Bluesky.Types.RemoveShownButton w3_x0

        Evergreen.V56.Bluesky.Types.PostLink ->
            Evergreen.V58.Bluesky.Types.PostLink


migrate_Code_Types_UiId : Evergreen.V56.Code.Types.UiId -> Evergreen.V58.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V56.Code.Types.Window ->
            Evergreen.V58.Code.Types.Window

        Evergreen.V56.Code.Types.Input ->
            Evergreen.V58.Code.Types.Input

        Evergreen.V56.Code.Types.ModulesViewport ->
            Evergreen.V58.Code.Types.ModulesViewport

        Evergreen.V56.Code.Types.ModuleSearchInput ->
            Evergreen.V58.Code.Types.ModuleSearchInput

        Evergreen.V56.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V58.Code.Types.ModuleButton w3_x0

        Evergreen.V56.Code.Types.SaveButton ->
            Evergreen.V58.Code.Types.SaveButton

        Evergreen.V56.Code.Types.RevertButton ->
            Evergreen.V58.Code.Types.RevertButton

        Evergreen.V56.Code.Types.BuildButton ->
            Evergreen.V58.Code.Types.BuildButton

        Evergreen.V56.Code.Types.DeployedButton ->
            Evergreen.V58.Code.Types.DeployedButton

        Evergreen.V56.Code.Types.ErrorsCloseButton ->
            Evergreen.V58.Code.Types.ErrorsCloseButton

        Evergreen.V56.Code.Types.ErrorsViewport ->
            Evergreen.V58.Code.Types.ErrorsViewport

        Evergreen.V56.Code.Types.CommitButton ->
            Evergreen.V58.Code.Types.CommitButton

        Evergreen.V56.Code.Types.CommitCloseButton ->
            Evergreen.V58.Code.Types.CommitCloseButton

        Evergreen.V56.Code.Types.CommitViewport ->
            Evergreen.V58.Code.Types.CommitViewport

        Evergreen.V56.Code.Types.TokenInput ->
            Evergreen.V58.Code.Types.TokenInput

        Evergreen.V56.Code.Types.MessageInput ->
            Evergreen.V58.Code.Types.MessageInput

        Evergreen.V56.Code.Types.PushButton ->
            Evergreen.V58.Code.Types.PushButton

        Evergreen.V56.Code.Types.FindInput ->
            Evergreen.V58.Code.Types.FindInput

        Evergreen.V56.Code.Types.ReplaceInput ->
            Evergreen.V58.Code.Types.ReplaceInput

        Evergreen.V56.Code.Types.FindPreviousButton ->
            Evergreen.V58.Code.Types.FindPreviousButton

        Evergreen.V56.Code.Types.FindNextButton ->
            Evergreen.V58.Code.Types.FindNextButton

        Evergreen.V56.Code.Types.ReplaceButton ->
            Evergreen.V58.Code.Types.ReplaceButton

        Evergreen.V56.Code.Types.ReplaceAllButton ->
            Evergreen.V58.Code.Types.ReplaceAllButton

        Evergreen.V56.Code.Types.FindCloseButton ->
            Evergreen.V58.Code.Types.FindCloseButton

        Evergreen.V56.Code.Types.UsagesViewport ->
            Evergreen.V58.Code.Types.UsagesViewport

        Evergreen.V56.Code.Types.UsageButton w3_x0 ->
            Evergreen.V58.Code.Types.UsageButton w3_x0

        Evergreen.V56.Code.Types.UsagesCloseButton ->
            Evergreen.V58.Code.Types.UsagesCloseButton

        Evergreen.V56.Code.Types.ProblemsViewport ->
            Evergreen.V58.Code.Types.ProblemsViewport

        Evergreen.V56.Code.Types.NextProblem ->
            Evergreen.V58.Code.Types.NextProblem

        Evergreen.V56.Code.Types.ActionButton w3_x0 ->
            Evergreen.V58.Code.Types.ActionButton w3_x0

        Evergreen.V56.Code.Types.MoveTargetInput ->
            Evergreen.V58.Code.Types.MoveTargetInput

        Evergreen.V56.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V58.Code.Types.MoveTargetButton w3_x0

        Evergreen.V56.Code.Types.RenameInput ->
            Evergreen.V58.Code.Types.RenameInput

        Evergreen.V56.Code.Types.NewAppButton ->
            Evergreen.V58.Code.Types.NewAppButton

        Evergreen.V56.Code.Types.NewAppViewport ->
            Evergreen.V58.Code.Types.NewAppViewport

        Evergreen.V56.Code.Types.NewAppInput ->
            Evergreen.V58.Code.Types.NewAppInput

        Evergreen.V56.Code.Types.NewAppCreateButton ->
            Evergreen.V58.Code.Types.NewAppCreateButton

        Evergreen.V56.Code.Types.NewAppCloseButton ->
            Evergreen.V58.Code.Types.NewAppCloseButton


migrate_History_Types_UiId : Evergreen.V56.History.Types.UiId -> Evergreen.V58.History.Types.UiId
migrate_History_Types_UiId old =
    case old of
        Evergreen.V56.History.Types.RefreshButton ->
            Evergreen.V58.History.Types.RefreshButton

        Evergreen.V56.History.Types.PullButton ->
            Evergreen.V58.History.Types.PullButton

        Evergreen.V56.History.Types.ListViewport ->
            Evergreen.V58.History.Types.ListViewport

        Evergreen.V56.History.Types.RowButton w3_x0 ->
            Evergreen.V58.History.Types.RowButton w3_x0

        Evergreen.V56.History.Types.CheckoutButton w3_x0 ->
            Evergreen.V58.History.Types.CheckoutButton w3_x0

        Evergreen.V56.History.Types.DetailViewport ->
            Evergreen.V58.History.Types.DetailViewport

        Evergreen.V56.History.Types.OlderButton ->
            Evergreen.V58.History.Types.OlderButton


migrate_Paint_Types_UiId : Evergreen.V57.Paint.Types.UiId -> Evergreen.V58.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V57.Paint.Types.ClearButton ->
            Evergreen.V58.Paint.Types.ClearButton

        Evergreen.V57.Paint.Types.UndoButton ->
            Evergreen.V58.Paint.Types.UndoButton

        Evergreen.V57.Paint.Types.RedoButton ->
            Evergreen.V58.Paint.Types.RedoButton

        Evergreen.V57.Paint.Types.Canvas ->
            Evergreen.V58.Paint.Types.Canvas

        Evergreen.V57.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V58.Paint.Types.ColorButton w3_x0

        Evergreen.V57.Paint.Types.TransparentButton ->
            Evergreen.V58.Paint.Types.TransparentButton

        Evergreen.V57.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V58.Paint.Types.BrushButton w3_x0

        Evergreen.V57.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V58.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V57.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V58.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V57.Paint.Types.SaveButton ->
            Evergreen.V58.Paint.Types.SaveButton

        Evergreen.V57.Paint.Types.NameInput ->
            Evergreen.V58.Paint.Types.NameInput

        Evergreen.V57.Paint.Types.LoadButton ->
            Evergreen.V58.Paint.Types.LoadButton

        Evergreen.V57.Paint.Types.PicturesViewport ->
            Evergreen.V58.Paint.Types.PicturesViewport

        Evergreen.V57.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V58.Paint.Types.SavedButton w3_x0

        Evergreen.V57.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V58.Paint.Types.DeleteButton w3_x0

        Evergreen.V57.Paint.Types.UsagesViewport ->
            Evergreen.V58.Paint.Types.UsagesViewport

        Evergreen.V57.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V58.Paint.Types.UsageButton w3_x0

        Evergreen.V57.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V58.Paint.Types.SpriteButton (migrate_Sprites_Name w3_x0) w3_x1

        Evergreen.V57.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V58.Paint.Types.ColorSlider w3_x0

        Evergreen.V57.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V58.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V57.Paint.Types.PickButton ->
            Evergreen.V58.Paint.Types.PickButton

        Evergreen.V57.Paint.Types.ZoomOutButton ->
            Evergreen.V58.Paint.Types.ZoomOutButton

        Evergreen.V57.Paint.Types.ZoomInButton ->
            Evergreen.V58.Paint.Types.ZoomInButton

        Evergreen.V57.Paint.Types.ActualSizeButton ->
            Evergreen.V58.Paint.Types.ActualSizeButton

        Evergreen.V57.Paint.Types.FitButton ->
            Evergreen.V58.Paint.Types.FitButton


migrate_UiId_LazyKey : Evergreen.V57.UiId.LazyKey -> Evergreen.V58.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V57.UiId.Restored ->
            Evergreen.V58.UiId.Restored


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V57.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V58.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = List.map migrate_AsciiCollab_Types_Change old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_AsciiCollab_Types_LocalGridChangeData :
    Evergreen.V57.AsciiCollab.Types.LocalGridChangeData
    -> Evergreen.V58.AsciiCollab.Types.LocalGridChangeData
migrate_AsciiCollab_Types_LocalGridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    }


migrate_AsciiCollab_Types_UserId : Evergreen.V57.AsciiCollab.Types.UserId -> Evergreen.V58.AsciiCollab.Types.UserId
migrate_AsciiCollab_Types_UserId old =
    case old of
        Evergreen.V57.AsciiCollab.Types.UserId w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.UserId w3_x0


migrate_Coord_Coord : Evergreen.V57.Coord.Coord old_units -> Evergreen.V57.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_Bluesky_PictureState : Evergreen.V57.Bluesky.PictureState -> Evergreen.V58.Bluesky.PictureState
migrate_Bluesky_PictureState old =
    case old of
        Evergreen.V57.Bluesky.PictureLoading ->
            Evergreen.V58.Bluesky.PictureLoading

        Evergreen.V57.Bluesky.PictureLoaded w3_x0 ->
            Evergreen.V58.Bluesky.PictureLoaded w3_x0

        Evergreen.V57.Bluesky.PictureFailed ->
            Evergreen.V58.Bluesky.PictureFailed


migrate_Bluesky_Waiting : Evergreen.V57.Bluesky.Waiting -> Evergreen.V58.Bluesky.Waiting
migrate_Bluesky_Waiting old =
    case old of
        Evergreen.V57.Bluesky.NotWaiting ->
            Evergreen.V58.Bluesky.NotWaiting

        Evergreen.V57.Bluesky.WaitingForPosts w3_x0 ->
            Evergreen.V58.Bluesky.WaitingForPosts w3_x0

        Evergreen.V57.Bluesky.WaitingForMore w3_x0 ->
            Evergreen.V58.Bluesky.WaitingForMore w3_x0


migrate_Code_Types_ActionsStep : Evergreen.V56.Code.Types.ActionsStep -> Evergreen.V58.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V56.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V58.Code.Types.ChoosingAction w3_x0

        Evergreen.V56.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V58.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V56.Code.Types.Renaming ->
            Evergreen.V58.Code.Types.Renaming

        Evergreen.V56.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V58.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V56.Code.Types.GitStatus -> Evergreen.V58.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V56.Code.Types.GitIdle ->
            Evergreen.V58.Code.Types.GitIdle

        Evergreen.V56.Code.Types.GitWorking w3_x0 ->
            Evergreen.V58.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V56.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V58.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V56.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V58.Code.Types.GitFailed w3_x0 w3_x1


migrate_GameBoy_Machine : Evergreen.V57.GameBoy.Machine -> Evergreen.V58.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_PictureState : Evergreen.V57.GameBoy.PictureState -> Evergreen.V58.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V57.GameBoy.PictureLoading ->
            Evergreen.V58.GameBoy.PictureLoading

        Evergreen.V57.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V58.GameBoy.PictureLoaded w3_x0

        Evergreen.V57.GameBoy.PictureFailed ->
            Evergreen.V58.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V57.GameBoy.Picture -> Evergreen.V58.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V57.GameBoy.SoundChunk -> Evergreen.V58.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = old.source
    }


migrate_History_Types_FileChange : Evergreen.V56.History.Types.FileChange -> Evergreen.V58.History.Types.FileChange
migrate_History_Types_FileChange old =
    { filename = old.filename
    , status = old.status
    , patch = old.patch
    }


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V57.Ui.ElementCompact -> Evergreen.V58.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V57.Ui.CompactTextInput w3_x0 ->
            Evergreen.V58.Ui.CompactTextInput
                ((\w3_r1 ->
                    { state = migrate_TextInput_Model w3_r1.state
                    , style = migrate_TextInput_Style w3_r1.style
                    , isValid = w3_r1.isValid
                    }
                 )
                    w3_x0
                )

        Evergreen.V57.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V58.Ui.CompactTextInputMultiline
                ((\w3_r1 ->
                    { state = migrate_TextInputMultiline_Model w3_r1.state
                    , style = migrate_TextInputMultiline_Style w3_r1.style
                    }
                 )
                    w3_x0
                )

        Evergreen.V57.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V58.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V57.Ui.CompactText w3_x0 ->
            Evergreen.V58.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = migrate_Sprite_FontSize w3_r1.fontSize
                    , segments = List.map migrate_Sprite_Segment w3_r1.segments
                    , cachedSize = w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V57.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V58.Ui.CompactButton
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

        Evergreen.V57.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V58.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V57.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V58.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V57.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V58.Ui.CompactSingle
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

        Evergreen.V57.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V58.Ui.CompactInFront
                w3_x0
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V57.Ui.CompactQuads w3_x0 ->
            Evergreen.V58.Ui.CompactQuads
                ((\w3_r1 -> { size = w3_r1.size, triangles = List.map migrate_Sprite_Triangle w3_r1.triangles }) w3_x0)

        Evergreen.V57.Ui.CompactPicture w3_x0 ->
            Evergreen.V58.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = w3_r1.size
                    , scale = w3_r1.scale
                    , image = w3_r1.image
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V57.Ui.CompactEmpty ->
            Evergreen.V58.Ui.CompactEmpty

        Evergreen.V57.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V58.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V57.Ui.Frame -> Evergreen.V58.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_PictureZoom_Leaving : Evergreen.V57.PictureZoom.Leaving -> Evergreen.V58.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V57.PictureZoom.Placement -> Evergreen.V58.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V57.PictureZoom.State -> Evergreen.V58.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V57.PictureZoom.Fetching w3_x0 ->
            Evergreen.V58.PictureZoom.Fetching w3_x0

        Evergreen.V57.PictureZoom.Decoding w3_x0 ->
            Evergreen.V58.PictureZoom.Decoding w3_x0

        Evergreen.V57.PictureZoom.Shown w3_x0 ->
            Evergreen.V58.PictureZoom.Shown w3_x0

        Evergreen.V57.PictureZoom.Failed ->
            Evergreen.V58.PictureZoom.Failed


migrate_CodeEditor_Model : Evergreen.V57.CodeEditor.Model -> Evergreen.V58.CodeEditor.Model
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


migrate_TextInput_Model : Evergreen.V57.TextInput.Model -> Evergreen.V58.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInputMultiline_Model : Evergreen.V57.TextInputMultiline.Model -> Evergreen.V58.TextInputMultiline.Model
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


migrate_Ui_ViewportModel : Evergreen.V57.Ui.ViewportModel -> Evergreen.V58.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Sprites_Name : Evergreen.V57.Sprites.Name -> Evergreen.V58.Sprites.Name
migrate_Sprites_Name old =
    case old of
        Evergreen.V57.Sprites.CursorArrow ->
            Evergreen.V58.Sprites.CursorArrow

        Evergreen.V57.Sprites.CursorCrosshair ->
            Evergreen.V58.Sprites.CursorCrosshair

        Evergreen.V57.Sprites.CursorMove ->
            Evergreen.V58.Sprites.CursorMove

        Evergreen.V57.Sprites.CursorNotAllowed ->
            Evergreen.V58.Sprites.CursorNotAllowed

        Evergreen.V57.Sprites.CursorPointer ->
            Evergreen.V58.Sprites.CursorPointer

        Evergreen.V57.Sprites.CursorResizeEastWest ->
            Evergreen.V58.Sprites.CursorResizeEastWest

        Evergreen.V57.Sprites.CursorResizeNorthSouth ->
            Evergreen.V58.Sprites.CursorResizeNorthSouth

        Evergreen.V57.Sprites.CursorResizeNortheastSouthwest ->
            Evergreen.V58.Sprites.CursorResizeNortheastSouthwest

        Evergreen.V57.Sprites.CursorResizeNorthwestSoutheast ->
            Evergreen.V58.Sprites.CursorResizeNorthwestSoutheast

        Evergreen.V57.Sprites.CursorText ->
            Evergreen.V58.Sprites.CursorText

        Evergreen.V57.Sprites.CursorWait ->
            Evergreen.V58.Sprites.CursorWait

        Evergreen.V57.Sprites.DotGrid ->
            Evergreen.V58.Sprites.DotGrid

        Evergreen.V57.Sprites.Solid ->
            Evergreen.V58.Sprites.Solid


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V57.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V58.AsciiCollab.LocalGrid.LocalGrid
migrate_AsciiCollab_LocalGrid_LocalGrid old =
    { grid = migrate_AsciiCollab_Types_Grid old.grid
    , undoHistory = old.undoHistory
    , redoHistory = old.redoHistory
    , user = migrate_AsciiCollab_Types_UserId old.user
    , hiddenUsers = SeqSet.fromList (List.map migrate_AsciiCollab_Types_UserId (SeqSet.toList old.hiddenUsers))
    , adminHiddenUsers =
        SeqSet.fromList
            (List.map migrate_AsciiCollab_Types_UserId (SeqSet.toList old.adminHiddenUsers))
    , viewBounds = migrate_AsciiCollab_Types_Bounds old.viewBounds
    , undoCurrent = old.undoCurrent
    }


migrate_AsciiCollab_Types_Change : Evergreen.V57.AsciiCollab.Types.Change -> Evergreen.V58.AsciiCollab.Types.Change
migrate_AsciiCollab_Types_Change old =
    case old of
        Evergreen.V57.AsciiCollab.Types.LocalChange w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.LocalChange (migrate_AsciiCollab_Types_LocalChange w3_x0)

        Evergreen.V57.AsciiCollab.Types.ServerChange w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.ServerChange (migrate_AsciiCollab_Types_ServerChange w3_x0)

        Evergreen.V57.AsciiCollab.Types.ClientChange w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.ClientChange (migrate_AsciiCollab_Types_ClientChange w3_x0)


migrate_AsciiCollab_Types_Ascii : Evergreen.V57.AsciiCollab.Types.Ascii -> Evergreen.V58.AsciiCollab.Types.Ascii
migrate_AsciiCollab_Types_Ascii old =
    case old of
        Evergreen.V57.AsciiCollab.Types.Ascii w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.Ascii w3_x0


migrate_AsciiCollab_Types_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V57.AsciiCollab.Types.Nonempty old_a
    -> Evergreen.V58.AsciiCollab.Types.Nonempty new_a
migrate_AsciiCollab_Types_Nonempty migrate_a old =
    case old of
        Evergreen.V57.AsciiCollab.Types.Nonempty w3_x0 w3_x1 ->
            Evergreen.V58.AsciiCollab.Types.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_Code_Types_GitWork : Evergreen.V56.Code.Types.GitWork -> Evergreen.V58.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    , removed = []

    {- removed is new in version 58 -}
    , files = old.files
    , blobs = old.blobs
    }


migrate_CodeEditor_Style : Evergreen.V57.CodeEditor.Style -> Evergreen.V58.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V57.CodeEditor.Underlines -> Evergreen.V58.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Sprite_FontSize : Evergreen.V57.Sprite.FontSize -> Evergreen.V58.Sprite.FontSize
migrate_Sprite_FontSize old =
    case old of
        Evergreen.V57.Sprite.Small ->
            Evergreen.V58.Sprite.Small

        Evergreen.V57.Sprite.Big ->
            Evergreen.V58.Sprite.Big


migrate_Sprite_Sampling : Evergreen.V57.Sprite.Sampling -> Evergreen.V58.Sprite.Sampling
migrate_Sprite_Sampling old =
    case old of
        Evergreen.V57.Sprite.Nearest ->
            Evergreen.V58.Sprite.Nearest

        Evergreen.V57.Sprite.Linear ->
            Evergreen.V58.Sprite.Linear


migrate_Sprite_Segment : Evergreen.V57.Sprite.Segment -> Evergreen.V58.Sprite.Segment
migrate_Sprite_Segment old =
    { text = old.text
    , color = old.color
    , font = migrate_Sprite_Font old.font
    , decorations = List.map migrate_Sprite_Decoration old.decorations
    , link = old.link
    }


migrate_Sprite_Triangle : Evergreen.V57.Sprite.Triangle old_units -> Evergreen.V58.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V57.Sprite.Triangle w3_x0 ->
            Evergreen.V58.Sprite.Triangle
                ((\w3_r1 ->
                    { a = migrate_Sprite_Vertex w3_r1.a
                    , b = migrate_Sprite_Vertex w3_r1.b
                    , c = migrate_Sprite_Vertex w3_r1.c
                    , color = w3_r1.color
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    , tile = Maybe.map migrate_Sprite_Tile w3_r1.tile
                    , uvSpace = migrate_Sprite_UvSpace w3_r1.uvSpace
                    }
                 )
                    w3_x0
                )


migrate_TextInput_Style : Evergreen.V57.TextInput.Style -> Evergreen.V58.TextInput.Style
migrate_TextInput_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , masked = old.masked
    }


migrate_TextInputMultiline_Style : Evergreen.V57.TextInputMultiline.Style -> Evergreen.V58.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_NodeId : Evergreen.V57.Ui.NodeId -> Evergreen.V58.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V57.Ui.Padding -> Evergreen.V58.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V57.Ui.RowColumn -> Evergreen.V58.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V57.Ui.Style -> Evergreen.V58.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V57.Ui.NoBorderOrFill ->
            Evergreen.V58.Ui.NoBorderOrFill

        Evergreen.V57.Ui.BorderOnly w3_x0 ->
            Evergreen.V58.Ui.BorderOnly w3_x0

        Evergreen.V57.Ui.FillOnly w3_x0 ->
            Evergreen.V58.Ui.FillOnly w3_x0

        Evergreen.V57.Ui.BorderAndFill w3_x0 ->
            Evergreen.V58.Ui.BorderAndFill w3_x0

        Evergreen.V57.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V58.Ui.BorderFillAndDots w3_x0


migrate_CodeEditor_Changes : Evergreen.V57.CodeEditor.Changes -> Evergreen.V58.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V57.CodeEditor.Step -> Evergreen.V58.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    }


migrate_TextInput_Click : Evergreen.V57.TextInput.Click -> Evergreen.V58.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_TextInput_State : Evergreen.V57.TextInput.State -> Evergreen.V58.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_AsciiCollab_Types_Bounds :
    Evergreen.V57.AsciiCollab.Types.Bounds old_unit
    -> Evergreen.V58.AsciiCollab.Types.Bounds new_unit
migrate_AsciiCollab_Types_Bounds old =
    case old of
        Evergreen.V57.AsciiCollab.Types.Bounds w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.Bounds
                ((\w3_r1 -> { min = migrate_Coord_Coord w3_r1.min, max = migrate_Coord_Coord w3_r1.max }) w3_x0)


migrate_AsciiCollab_Types_Grid : Evergreen.V57.AsciiCollab.Types.Grid -> Evergreen.V58.AsciiCollab.Types.Grid
migrate_AsciiCollab_Types_Grid old =
    case old of
        Evergreen.V57.AsciiCollab.Types.Grid w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.Grid (Dict.map (\_ -> migrate_AsciiCollab_Types_Cell) w3_x0)


migrate_AsciiCollab_Types_ClientChange :
    Evergreen.V57.AsciiCollab.Types.ClientChange
    -> Evergreen.V58.AsciiCollab.Types.ClientChange
migrate_AsciiCollab_Types_ClientChange old =
    case old of
        Evergreen.V57.AsciiCollab.Types.ViewBoundsChange w3_x0 w3_x1 ->
            Evergreen.V58.AsciiCollab.Types.ViewBoundsChange
                (migrate_AsciiCollab_Types_Bounds w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_AsciiCollab_Types_Cell w3_t2_1 ))
                    w3_x1
                )


migrate_AsciiCollab_Types_ServerChange :
    Evergreen.V57.AsciiCollab.Types.ServerChange
    -> Evergreen.V58.AsciiCollab.Types.ServerChange
migrate_AsciiCollab_Types_ServerChange old =
    case old of
        Evergreen.V57.AsciiCollab.Types.ServerGridChange w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.ServerGridChange (migrate_AsciiCollab_Types_GridChangeData w3_x0)

        Evergreen.V57.AsciiCollab.Types.ServerUndoPoint w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.ServerUndoPoint
                ((\w3_r1 -> { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, undoPoints = w3_r1.undoPoints })
                    w3_x0
                )

        Evergreen.V57.AsciiCollab.Types.ServerToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.ServerToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Code_Types_GitStep : Evergreen.V56.Code.Types.GitStep -> Evergreen.V58.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V56.Code.Types.GettingBase ->
            Evergreen.V58.Code.Types.GettingBase

        Evergreen.V56.Code.Types.SendingFile w3_x0 ->
            Evergreen.V58.Code.Types.SendingFile w3_x0

        Evergreen.V56.Code.Types.MakingTree ->
            Evergreen.V58.Code.Types.MakingTree

        Evergreen.V56.Code.Types.MakingCommit ->
            Evergreen.V58.Code.Types.MakingCommit

        Evergreen.V56.Code.Types.Pushing w3_x0 ->
            Evergreen.V58.Code.Types.Pushing w3_x0

        Evergreen.V56.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V58.Code.Types.MakingBranch w3_x0 w3_x1


migrate_Sprite_Decoration : Evergreen.V57.Sprite.Decoration -> Evergreen.V58.Sprite.Decoration
migrate_Sprite_Decoration old =
    case old of
        Evergreen.V57.Sprite.Underline ->
            Evergreen.V58.Sprite.Underline

        Evergreen.V57.Sprite.Strikethrough ->
            Evergreen.V58.Sprite.Strikethrough


migrate_Sprite_Font : Evergreen.V57.Sprite.Font -> Evergreen.V58.Sprite.Font
migrate_Sprite_Font old =
    case old of
        Evergreen.V57.Sprite.Sans w3_x0 ->
            Evergreen.V58.Sprite.Sans (migrate_Sprite_Style w3_x0)

        Evergreen.V57.Sprite.Mono ->
            Evergreen.V58.Sprite.Mono


migrate_Sprite_Tile : Evergreen.V57.Sprite.Tile -> Evergreen.V58.Sprite.Tile
migrate_Sprite_Tile old =
    { left = old.left
    , top = old.top
    , width = old.width
    , height = old.height
    }


migrate_Sprite_UvSpace : Evergreen.V57.Sprite.UvSpace -> Evergreen.V58.Sprite.UvSpace
migrate_Sprite_UvSpace old =
    case old of
        Evergreen.V57.Sprite.AtlasPixels ->
            Evergreen.V58.Sprite.AtlasPixels

        Evergreen.V57.Sprite.InSprite w3_x0 ->
            Evergreen.V58.Sprite.InSprite (migrate_Sprites_Name w3_x0)

        Evergreen.V57.Sprite.InImage ->
            Evergreen.V58.Sprite.InImage

        Evergreen.V57.Sprite.InChunk w3_x0 ->
            Evergreen.V58.Sprite.InChunk w3_x0

        Evergreen.V57.Sprite.InEmoji w3_x0 ->
            Evergreen.V58.Sprite.InEmoji w3_x0


migrate_Sprite_Vertex : Evergreen.V57.Sprite.Vertex -> Evergreen.V58.Sprite.Vertex
migrate_Sprite_Vertex old =
    { x = old.x
    , y = old.y
    , u = old.u
    , v = old.v
    }


migrate_CodeEditor_Change : Evergreen.V57.CodeEditor.Change -> Evergreen.V58.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V57.CodeEditor.Selection -> Evergreen.V58.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_AsciiCollab_Types_Cell : Evergreen.V57.AsciiCollab.Types.Cell -> Evergreen.V58.AsciiCollab.Types.Cell
migrate_AsciiCollab_Types_Cell old =
    case old of
        Evergreen.V57.AsciiCollab.Types.Cell w3_x0 ->
            Evergreen.V58.AsciiCollab.Types.Cell
                ((\w3_r1 ->
                    { history =
                        List.map
                            (\w3_r3 ->
                                { userId = migrate_AsciiCollab_Types_UserId w3_r3.userId
                                , position = w3_r3.position
                                , line = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii w3_r3.line
                                }
                            )
                            w3_r1.history
                    , undoPoint = w3_r1.undoPoint
                    }
                 )
                    w3_x0
                )


migrate_AsciiCollab_Types_GridChangeData :
    Evergreen.V57.AsciiCollab.Types.GridChangeData
    -> Evergreen.V58.AsciiCollab.Types.GridChangeData
migrate_AsciiCollab_Types_GridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    , userId = migrate_AsciiCollab_Types_UserId old.userId
    }


migrate_Sprite_Style : Evergreen.V57.Sprite.Style -> Evergreen.V58.Sprite.Style
migrate_Sprite_Style old =
    case old of
        Evergreen.V57.Sprite.Regular ->
            Evergreen.V58.Sprite.Regular

        Evergreen.V57.Sprite.Bold ->
            Evergreen.V58.Sprite.Bold

        Evergreen.V57.Sprite.Italic ->
            Evergreen.V58.Sprite.Italic

        Evergreen.V57.Sprite.BoldItalic ->
            Evergreen.V58.Sprite.BoldItalic
