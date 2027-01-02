module Evergreen.Migrate.V57 exposing (migrate_Ui_ScreenRecording, migrate_WebViewer_Picture, migrate_WebViewer_Picture_Picture, model)

{-| How a Model saved by version 56 becomes one of version 57 (changed: Blogs.BlogState, Blogs.Model, Blogs.Page, Blogs.Types.UiId, GameBoy.Catalogue, GameBoy.Model, GameBoy.Playing, GameBoy.Types.UiId, Lichess.Board.Drag, Lichess.Computer.Game, Lichess.Game, Lichess.Model, Lichess.Types.UiId, Main.Model, PictureZoom.Zoom, Sprites.Name, UiId.UiId; new: Blogs.SearchPart, Blogs.SearchState, Blogs.Types.Found, Blogs.Types.Site, GameBoy.Catalogue.Game, GameBoy.Notice, GameBoy.Picture, GameBoy.PictureEntry, GameBoy.PictureState, GameBoy.Search, GameBoy.Types.Slider, Layout.Row, Layout.Side, Layout.Slot, Lichess.Board.Layout, Lichess.Computer.Thinking, Lichess.History.Browsing, Lichess.History.Play, PictureZoom.Leaving, PictureZoom.Placement; gone: GameBoy.CatalogueGame).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V57.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 57 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V56.Audio, Evergreen.V56.AudioFile, Evergreen.V56.Bluesky.Api, Evergreen.V56.Bluesky.Types, Evergreen.V51.Calculator.Types, Evergreen.V56.Code, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V56.Code.GitHub, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V56.Code.Types, Evergreen.V56.CodeEditor.Declarations, Evergreen.V56.CodeEditor.Document, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V54.Compiler.IR.Canonical, Evergreen.V54.Compiler.IR.Canonical.Interface, Evergreen.V54.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V54.Compiler.Parse.Declaration, Evergreen.V29.Data.Map, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V56.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V56.Email, Evergreen.V29.Email.Imap, Evergreen.V56.Email.Types, Evergreen.V56.Emoji, Evergreen.V56.HackerNews, Evergreen.V56.HackerNews.Types, Evergreen.V56.History.Types, Evergreen.V46.HostMessage, Evergreen.V51.Install.Types, Evergreen.V56.Lichess.Api, Evergreen.V56.Lichess.Bot, Evergreen.V56.Lichess.Chess, Evergreen.V56.Lichess.Sounds, Evergreen.V56.Lichess.Stream, Evergreen.V56.Map.Api, Evergreen.V56.Map.Types, Evergreen.V56.MediaViewer.Types, Evergreen.V56.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V56.MidiViewer.Types, Evergreen.V56.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V56.Music, Evergreen.V56.Music.Archive, Evergreen.V56.Music.Types, Evergreen.V56.Network, Evergreen.V29.Network.Ipv4, Evergreen.V56.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V56.News.Types, Evergreen.V52.NonemptyArray, Evergreen.V56.Paint.ColorSpace, Evergreen.V56.PictureInfo, Evergreen.V56.Reddit.Api, Evergreen.V56.Reddit.Types, Evergreen.V56.Scroll, Evergreen.V56.Spreadsheet, Evergreen.V56.Spreadsheet.Types, Evergreen.V56.StartupSound, Evergreen.V56.Syncthing, Evergreen.V56.Syncthing.Protobuf, Evergreen.V56.Syncthing.Protocol, Evergreen.V56.Syncthing.Types, Evergreen.V51.TicTacToe.Types, Evergreen.V54.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V54.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V55.VectorEditor.Types, Evergreen.V56.Weather, Evergreen.V51.Weather.Types, Evergreen.V56.WebViewer.Types, Evergreen.V56.Wikipedia.Api, Evergreen.V56.Wikipedia.Types, Evergreen.V56.Workers.
A function of version 57 can still be called as `Evergreen.V57.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V29.Color
import Evergreen.V29.Coord
import Evergreen.V29.Image
import Evergreen.V29.ImageCache
import Evergreen.V29.TicTacToe
import Evergreen.V34.Brightness
import Evergreen.V36.BootInfo
import Evergreen.V41.SoundVolume
import Evergreen.V46.WebViewer.Picture
import Evergreen.V51.DebugInfo.Types
import Evergreen.V51.ModelViewer
import Evergreen.V52.NonemptyArray
import Evergreen.V54.Button
import Evergreen.V54.Calculator
import Evergreen.V54.Display
import Evergreen.V54.Install
import Evergreen.V54.VectorEditor
import Evergreen.V56.AsciiCollab
import Evergreen.V56.AsciiCollab.LocalGrid
import Evergreen.V56.AsciiCollab.Types
import Evergreen.V56.Blogs
import Evergreen.V56.Blogs.Types
import Evergreen.V56.Bluesky
import Evergreen.V56.CodeEditor
import Evergreen.V56.GameBoy
import Evergreen.V56.GameBoy.Types
import Evergreen.V56.Lichess
import Evergreen.V56.Lichess.Board
import Evergreen.V56.Lichess.Computer
import Evergreen.V56.Lichess.Types
import Evergreen.V56.Main
import Evergreen.V56.Map
import Evergreen.V56.MediaViewer
import Evergreen.V56.Paint
import Evergreen.V56.Paint.Types
import Evergreen.V56.PictureZoom
import Evergreen.V56.Reddit
import Evergreen.V56.SavedPictures
import Evergreen.V56.Sprite
import Evergreen.V56.Sprites
import Evergreen.V56.TextInput
import Evergreen.V56.TextInputMultiline
import Evergreen.V56.Ui
import Evergreen.V56.UiId
import Evergreen.V56.WebViewer
import Evergreen.V56.Wikipedia
import Evergreen.V57.AsciiCollab
import Evergreen.V57.AsciiCollab.LocalGrid
import Evergreen.V57.AsciiCollab.Types
import Evergreen.V57.Blogs
import Evergreen.V57.Blogs.Types
import Evergreen.V57.Bluesky
import Evergreen.V57.BootInfo
import Evergreen.V57.Brightness
import Evergreen.V57.Button
import Evergreen.V57.Calculator
import Evergreen.V57.CodeEditor
import Evergreen.V57.Color
import Evergreen.V57.Coord
import Evergreen.V57.DebugInfo.Types
import Evergreen.V57.Display
import Evergreen.V57.GameBoy
import Evergreen.V57.GameBoy.Types
import Evergreen.V57.Image
import Evergreen.V57.ImageCache
import Evergreen.V57.Install
import Evergreen.V57.Lichess
import Evergreen.V57.Lichess.Board
import Evergreen.V57.Lichess.Computer
import Evergreen.V57.Lichess.Types
import Evergreen.V57.Main
import Evergreen.V57.Map
import Evergreen.V57.MediaViewer
import Evergreen.V57.ModelViewer
import Evergreen.V57.Paint
import Evergreen.V57.Paint.Types
import Evergreen.V57.PictureZoom
import Evergreen.V57.Reddit
import Evergreen.V57.SavedPictures
import Evergreen.V57.SoundVolume
import Evergreen.V57.Sprite
import Evergreen.V57.Sprites
import Evergreen.V57.TextInput
import Evergreen.V57.TextInputMultiline
import Evergreen.V57.TicTacToe
import Evergreen.V57.Ui
import Evergreen.V57.UiId
import Evergreen.V57.VectorEditor
import Evergreen.V57.WebViewer
import Evergreen.V57.WebViewer.Picture
import Evergreen.V57.Wikipedia
import Interned
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V56.Main.Model -> Evergreen.V57.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V56.Main.Model -> Evergreen.V57.Main.Model
migrate_Main_Model old =
    { displays = List.map migrate_Display_Display old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , windowSlots = SeqDict.empty

    {- windowSlots is new in version 57 -}
    , mouse = migrate_Coord_Coord old.mouse
    , colorIndex = old.colorIndex
    , pressed = old.pressed
    , renderer = Maybe.map migrate_DebugInfo_Types_RendererInfo old.renderer
    , stats = Maybe.map migrate_DebugInfo_Types_SystemStats old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = List.map migrate_DebugInfo_Types_FrameTiming old.frameTimings
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = migrate_ImageCache_ImageCache old.imageCache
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
    , sleeps = migrate_DebugInfo_Types_Sleeps old.sleeps
    , bootInfo = migrate_BootInfo_Model old.bootInfo
    , brightness = migrate_Brightness_Model old.brightness
    , volume = migrate_SoundVolume_Model old.volume
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = migrate_Calculator_Model old.calculator
    , ticTacToe = migrate_TicTacToe_Model old.ticTacToe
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
    , mediaViewer = migrate_MediaViewer_Model old.mediaViewer
    , install = migrate_Install_Model old.install
    , history = old.history
    , modelViewer = migrate_ModelViewer_Model old.modelViewer
    , midiViewer = old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
    , media = List.map migrate_MediaViewer_Item old.media
    , savedPictures = migrate_SavedPictures_Model old.savedPictures
    , pictureZoom = migrate_PictureZoom_Model old.pictureZoom
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , startupSound = old.startupSound
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    , lichess = migrate_Lichess_Model old.lichess
    , bluesky = migrate_Bluesky_Model old.bluesky
    , blogs = migrate_Blogs_Model old.blogs
    , reddit = migrate_Reddit_Model old.reddit
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , map = migrate_Map_Model old.map
    , wikipedia = migrate_Wikipedia_Model old.wikipedia
    , music = old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    }


migrate_AsciiCollab_Model : Evergreen.V56.AsciiCollab.Model -> Evergreen.V57.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    { connection = migrate_AsciiCollab_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , appVersion = old.appVersion
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , state = migrate_AsciiCollab_State old.state
    , cursor = migrate_Coord_Coord old.cursor
    , lineStart = old.lineStart
    , viewPoint = migrate_Coord_Coord old.viewPoint
    , scrollRemainder = old.scrollRemainder
    , pendingChanges = List.map migrate_AsciiCollab_Types_LocalChange old.pendingChanges
    , now = old.now
    , lastUndoPoint = old.lastUndoPoint
    , lastSent = old.lastSent
    }


migrate_Blogs_Model : Evergreen.V56.Blogs.Model -> Evergreen.V57.Blogs.Model
migrate_Blogs_Model old =
    { saved = List.map migrate_Blogs_Blog old.saved
    , favorites = []

    {- favorites is new in version 57 -}
    , search = Nothing

    {- search is new in version 57 -}
    , page = migrate_Blogs_Page old.page
    , blog = Maybe.map migrate_Blogs_BlogState old.blog
    , post = Maybe.map migrate_Blogs_PostState old.post
    , requestCount = old.requestCount
    , message = old.message
    }


migrate_Bluesky_Model : Evergreen.V56.Bluesky.Model -> Evergreen.V57.Bluesky.Model
migrate_Bluesky_Model old =
    { visit = migrate_Bluesky_Visit old.visit
    , back = List.map migrate_Bluesky_Visit old.back
    , pictures = SeqDict.map (\_ -> migrate_Bluesky_PictureEntry) old.pictures
    , counter = old.counter
    , adultAllowed = old.adultAllowed
    , signedOutShown = old.signedOutShown
    , showOptions = old.showOptions
    }


migrate_BootInfo_Model : Evergreen.V36.BootInfo.Model -> Evergreen.V57.BootInfo.Model
migrate_BootInfo_Model old =
    { image = migrate_BootInfo_Image old.image
    , seconds = old.seconds
    , gptDisks = old.gptDisks
    , battery = Maybe.map migrate_BootInfo_Battery old.battery
    , cpufreqPolicies = old.cpufreqPolicies
    , clock = Maybe.map migrate_BootInfo_Clock old.clock
    , boot = Maybe.map migrate_BootInfo_BootTimes old.boot
    , firmwareMs = old.firmwareMs
    }


migrate_Brightness_Model : Evergreen.V34.Brightness.Model -> Evergreen.V57.Brightness.Model
migrate_Brightness_Model old =
    { backlight = Maybe.map migrate_Brightness_Backlight old.backlight
    , level = old.level
    , lastAdjusted = old.lastAdjusted
    }


migrate_Calculator_Model : Evergreen.V54.Calculator.Model -> Evergreen.V57.Calculator.Model
migrate_Calculator_Model old =
    { entry = migrate_Calculator_Entry old.entry
    , pending = old.pending
    , repeat = old.repeat
    }


migrate_Coord_Coord : Evergreen.V29.Coord.Coord old_units -> Evergreen.V57.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_DebugInfo_Types_FrameTiming :
    Evergreen.V51.DebugInfo.Types.FrameTiming
    -> Evergreen.V57.DebugInfo.Types.FrameTiming
migrate_DebugInfo_Types_FrameTiming old =
    { interval = old.interval
    , elm = old.elm
    , submit = old.submit
    , received = old.received
    , queued = old.queued
    , gpu = old.gpu
    , shown = old.shown
    }


migrate_DebugInfo_Types_RendererInfo :
    Evergreen.V51.DebugInfo.Types.RendererInfo
    -> Evergreen.V57.DebugInfo.Types.RendererInfo
migrate_DebugInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_DebugInfo_Types_Sleeps : Evergreen.V51.DebugInfo.Types.Sleeps -> Evergreen.V57.DebugInfo.Types.Sleeps
migrate_DebugInfo_Types_Sleeps old =
    { reports = List.map migrate_DebugInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_DebugInfo_Types_SystemStats :
    Evergreen.V51.DebugInfo.Types.SystemStats
    -> Evergreen.V57.DebugInfo.Types.SystemStats
migrate_DebugInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    }


migrate_Display_Display : Evergreen.V54.Display.Display -> Evergreen.V57.Display.Display
migrate_Display_Display old =
    { id = old.id
    , name = old.name
    , position = migrate_Coord_Coord old.position
    , size = migrate_Coord_Coord old.size
    , sizeMm = old.sizeMm
    }


migrate_GameBoy_Model : Evergreen.V56.GameBoy.Model -> Evergreen.V57.GameBoy.Model
migrate_GameBoy_Model old =
    { address = old.address
    , games = List.map migrate_GameBoy_Game old.games
    , playing = Maybe.map migrate_GameBoy_Playing old.playing
    , volume = Evergreen.V57.SoundVolume.init

    {- volume is new in version 57 -}
    , brightness = 0.5

    {- brightness is new in version 57 -}
    , contrast = 0.5

    {- contrast is new in version 57 -}
    , drag = Nothing

    {- drag is new in version 57 -}
    , catalogue = migrate_GameBoy_Catalogue old.catalogue
    , search = Evergreen.V57.GameBoy.noSearch

    {- search is new in version 57 -}
    , shownCount = 0

    {- shownCount is new in version 57 -}
    , pictures = SeqDict.empty

    {- pictures is new in version 57 -}
    , download = Maybe.map migrate_GameBoy_Download old.download
    , requestCount = old.requestCount
    , notice = Evergreen.V57.GameBoy.NoNotice

    {- notice is new in version 57 -}
    , removing = old.removing
    }


migrate_ImageCache_ImageCache : Evergreen.V29.ImageCache.ImageCache -> Evergreen.V57.ImageCache.ImageCache
migrate_ImageCache_ImageCache old =
    Evergreen.V57.ImageCache.empty


migrate_Install_Model : Evergreen.V54.Install.Model -> Evergreen.V57.Install.Model
migrate_Install_Model old =
    { disks = old.disks
    , chosen = Maybe.map migrate_Install_Choice old.chosen
    , keepData = old.keepData
    , confirming = old.confirming
    , status = old.status
    }


migrate_Lichess_Model : Evergreen.V56.Lichess.Model -> Evergreen.V57.Lichess.Model
migrate_Lichess_Model old =
    { token = old.token
    , tokenTyped = old.tokenTyped
    , account = old.account
    , loggingIn = old.loggingIn
    , challengeName = old.challengeName
    , timeControl = old.timeControl
    , rated = old.rated
    , games = old.games
    , challenges = old.challenges
    , events = Maybe.map migrate_Lichess_Connection old.events
    , waiting = Maybe.map migrate_Lichess_Waiting old.waiting
    , expecting = old.expecting
    , game = Maybe.map migrate_Lichess_Game old.game
    , computer = migrate_Lichess_Computer_Model old.computer
    , sounds = old.sounds
    , drag = Maybe.map migrate_Lichess_Board_Drag old.drag
    , browsing = Nothing

    {- browsing is new in version 57 -}
    , error = old.error
    , connectionCount = old.connectionCount
    , retryAt = old.retryAt
    }


migrate_Main_PowerAction : Evergreen.V56.Main.PowerAction -> Evergreen.V57.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V56.Main.PowerOff ->
            Evergreen.V57.Main.PowerOff

        Evergreen.V56.Main.Restart ->
            Evergreen.V57.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V56.Main.ScreenCapture -> Evergreen.V57.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V56.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V57.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = migrate_Display_Display w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Main.Recording w3_x0 ->
            Evergreen.V57.Main.Recording
                ((\w3_r1 ->
                    { display = migrate_Display_Display w3_r1.display
                    , recording = migrate_Ui_ScreenRecording w3_r1.recording
                    }
                 )
                    w3_x0
                )


migrate_Map_Model : Evergreen.V56.Map.Model -> Evergreen.V57.Map.Model
migrate_Map_Model old =
    { x = old.x
    , y = old.y
    , zoom = old.zoom
    , zoomScrolled = old.zoomScrolled
    , dragging = old.dragging
    , tiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_Map_TileId w3_p1_k, migrate_Map_Tile w3_p1_v ))
                (SeqDict.toList old.tiles)
            )
    , refused = old.refused
    , typed = old.typed
    , search = migrate_Map_Search old.search
    , searches = old.searches
    , marker = Maybe.map migrate_Map_Marker old.marker
    }


migrate_MediaViewer_Item : Evergreen.V56.MediaViewer.Item -> Evergreen.V57.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V56.MediaViewer.Recording w3_x0 ->
            Evergreen.V57.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V56.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V57.MediaViewer.SavedPicture (migrate_SavedPictures_SavedPicture w3_x0)


migrate_MediaViewer_Model : Evergreen.V56.MediaViewer.Model -> Evergreen.V57.MediaViewer.Model
migrate_MediaViewer_Model old =
    { selected = old.selected
    , zoom = old.zoom
    , offset = old.offset
    , dragging = old.dragging
    , deleting = old.deleting
    , position = old.position
    , playingSince = old.playingSince
    , seeking = old.seeking
    }


migrate_ModelViewer_Model : Evergreen.V51.ModelViewer.Model -> Evergreen.V57.ModelViewer.Model
migrate_ModelViewer_Model old =
    { expanded = old.expanded
    , editing = old.editing
    }


migrate_Paint_Model : Evergreen.V56.Paint.Model -> Evergreen.V57.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = migrate_Color_Color old.color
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
    , deleting = old.deleting
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_PictureZoom_Model : Evergreen.V56.PictureZoom.Model -> Evergreen.V57.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Reddit_Model : Evergreen.V56.Reddit.Model -> Evergreen.V57.Reddit.Model
migrate_Reddit_Model old =
    { cookie = old.cookie
    , name = old.name
    , visit = migrate_Reddit_Visit old.visit
    , back = List.map migrate_Reddit_Visit old.back
    , pictures = SeqDict.map (\_ -> migrate_Reddit_PictureEntry) old.pictures
    , counter = old.counter
    , revealed = old.revealed
    , readingUsb = old.readingUsb
    , loginProblem = old.loginProblem
    }


migrate_SavedPictures_Model : Evergreen.V56.SavedPictures.Model -> Evergreen.V57.SavedPictures.Model
migrate_SavedPictures_Model old =
    { saves = SeqDict.map (\_ -> migrate_SavedPictures_Save) old.saves
    , count = old.count
    }


migrate_SoundVolume_Model : Evergreen.V41.SoundVolume.Model -> Evergreen.V57.SoundVolume.Model
migrate_SoundVolume_Model old =
    { level = old.level
    , muted = old.muted
    , lastAdjusted = old.lastAdjusted
    , gainBefore = old.gainBefore
    }


migrate_TicTacToe_Model : Evergreen.V29.TicTacToe.Model -> Evergreen.V57.TicTacToe.Model
migrate_TicTacToe_Model old =
    { squares = List.map (Maybe.map migrate_TicTacToe_Mark) old.squares
    , next = migrate_TicTacToe_Mark old.next
    }


migrate_Ui_LazyCache : Evergreen.V56.Ui.LazyCache old_id -> Evergreen.V57.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V57.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V56.Ui.Model old_id -> Evergreen.V57.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                (SeqDict.toList old.uiState)
            )
    , mouseStill =
        (\w3_r1 -> { at = migrate_Coord_Coord w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Source : Evergreen.V56.Ui.Source -> Evergreen.V57.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V56.UiId.App -> Evergreen.V57.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V56.UiId.AboutApp ->
            Evergreen.V57.UiId.AboutApp

        Evergreen.V56.UiId.NewsApp ->
            Evergreen.V57.UiId.NewsApp

        Evergreen.V56.UiId.HackerNewsApp ->
            Evergreen.V57.UiId.HackerNewsApp

        Evergreen.V56.UiId.EmailApp ->
            Evergreen.V57.UiId.EmailApp

        Evergreen.V56.UiId.WebViewerApp ->
            Evergreen.V57.UiId.WebViewerApp

        Evergreen.V56.UiId.AsciiCollabApp ->
            Evergreen.V57.UiId.AsciiCollabApp

        Evergreen.V56.UiId.CalculatorApp ->
            Evergreen.V57.UiId.CalculatorApp

        Evergreen.V56.UiId.TicTacToeApp ->
            Evergreen.V57.UiId.TicTacToeApp

        Evergreen.V56.UiId.PaintApp ->
            Evergreen.V57.UiId.PaintApp

        Evergreen.V56.UiId.VectorEditorApp ->
            Evergreen.V57.UiId.VectorEditorApp

        Evergreen.V56.UiId.EditorApp ->
            Evergreen.V57.UiId.EditorApp

        Evergreen.V56.UiId.CodeApp ->
            Evergreen.V57.UiId.CodeApp

        Evergreen.V56.UiId.MediaViewerApp ->
            Evergreen.V57.UiId.MediaViewerApp

        Evergreen.V56.UiId.InstallApp ->
            Evergreen.V57.UiId.InstallApp

        Evergreen.V56.UiId.HistoryApp ->
            Evergreen.V57.UiId.HistoryApp

        Evergreen.V56.UiId.ModelViewerApp ->
            Evergreen.V57.UiId.ModelViewerApp

        Evergreen.V56.UiId.MidiViewerApp ->
            Evergreen.V57.UiId.MidiViewerApp

        Evergreen.V56.UiId.DebugApp ->
            Evergreen.V57.UiId.DebugApp

        Evergreen.V56.UiId.NetworkApp ->
            Evergreen.V57.UiId.NetworkApp

        Evergreen.V56.UiId.WeatherApp ->
            Evergreen.V57.UiId.WeatherApp

        Evergreen.V56.UiId.LichessApp ->
            Evergreen.V57.UiId.LichessApp

        Evergreen.V56.UiId.BlueskyApp ->
            Evergreen.V57.UiId.BlueskyApp

        Evergreen.V56.UiId.BlogsApp ->
            Evergreen.V57.UiId.BlogsApp

        Evergreen.V56.UiId.RedditApp ->
            Evergreen.V57.UiId.RedditApp

        Evergreen.V56.UiId.GameBoyApp ->
            Evergreen.V57.UiId.GameBoyApp

        Evergreen.V56.UiId.MapApp ->
            Evergreen.V57.UiId.MapApp

        Evergreen.V56.UiId.WikipediaApp ->
            Evergreen.V57.UiId.WikipediaApp

        Evergreen.V56.UiId.MusicApp ->
            Evergreen.V57.UiId.MusicApp

        Evergreen.V56.UiId.SpreadsheetApp ->
            Evergreen.V57.UiId.SpreadsheetApp

        Evergreen.V56.UiId.SyncthingApp ->
            Evergreen.V57.UiId.SyncthingApp


migrate_UiId_UiId : Evergreen.V56.UiId.UiId -> Evergreen.V57.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V56.UiId.DebugInfo w3_x0 ->
            Evergreen.V57.UiId.DebugInfo (migrate_DebugInfo_Types_UiId w3_x0)

        Evergreen.V56.UiId.Editor w3_x0 ->
            Evergreen.V57.UiId.Editor w3_x0

        Evergreen.V56.UiId.Weather w3_x0 ->
            Evergreen.V57.UiId.Weather w3_x0

        Evergreen.V56.UiId.PowerOffButton ->
            Evergreen.V57.UiId.PowerOffButton

        Evergreen.V56.UiId.RestartButton ->
            Evergreen.V57.UiId.RestartButton

        Evergreen.V56.UiId.ConfirmPowerButton ->
            Evergreen.V57.UiId.ConfirmPowerButton

        Evergreen.V56.UiId.CancelPowerButton ->
            Evergreen.V57.UiId.CancelPowerButton

        Evergreen.V56.UiId.RetryJobButton w3_x0 ->
            Evergreen.V57.UiId.RetryJobButton w3_x0

        Evergreen.V56.UiId.StopJobButton w3_x0 ->
            Evergreen.V57.UiId.StopJobButton w3_x0

        Evergreen.V56.UiId.BrightnessDownButton ->
            Evergreen.V57.UiId.BrightnessDownButton

        Evergreen.V56.UiId.BrightnessUpButton ->
            Evergreen.V57.UiId.BrightnessUpButton

        Evergreen.V56.UiId.VolumeDownButton ->
            Evergreen.V57.UiId.VolumeDownButton

        Evergreen.V56.UiId.VolumeUpButton ->
            Evergreen.V57.UiId.VolumeUpButton

        Evergreen.V56.UiId.MuteButton ->
            Evergreen.V57.UiId.MuteButton

        Evergreen.V56.UiId.TestSoundButton ->
            Evergreen.V57.UiId.TestSoundButton

        Evergreen.V56.UiId.Network w3_x0 ->
            Evergreen.V57.UiId.Network w3_x0

        Evergreen.V56.UiId.Calculator w3_x0 ->
            Evergreen.V57.UiId.Calculator w3_x0

        Evergreen.V56.UiId.TicTacToe w3_x0 ->
            Evergreen.V57.UiId.TicTacToe w3_x0

        Evergreen.V56.UiId.Paint w3_x0 ->
            Evergreen.V57.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V56.UiId.Code w3_x0 ->
            Evergreen.V57.UiId.Code w3_x0

        Evergreen.V56.UiId.News w3_x0 ->
            Evergreen.V57.UiId.News w3_x0

        Evergreen.V56.UiId.HackerNews w3_x0 ->
            Evergreen.V57.UiId.HackerNews w3_x0

        Evergreen.V56.UiId.AsciiCollab w3_x0 ->
            Evergreen.V57.UiId.AsciiCollab (migrate_AsciiCollab_Types_UiId w3_x0)

        Evergreen.V56.UiId.Email w3_x0 ->
            Evergreen.V57.UiId.Email w3_x0

        Evergreen.V56.UiId.WebViewer w3_x0 ->
            Evergreen.V57.UiId.WebViewer w3_x0

        Evergreen.V56.UiId.MediaViewer w3_x0 ->
            Evergreen.V57.UiId.MediaViewer w3_x0

        Evergreen.V56.UiId.Install w3_x0 ->
            Evergreen.V57.UiId.Install w3_x0

        Evergreen.V56.UiId.History w3_x0 ->
            Evergreen.V57.UiId.History w3_x0

        Evergreen.V56.UiId.ModelViewer w3_x0 ->
            Evergreen.V57.UiId.ModelViewer w3_x0

        Evergreen.V56.UiId.MidiViewer w3_x0 ->
            Evergreen.V57.UiId.MidiViewer w3_x0

        Evergreen.V56.UiId.VectorEditor w3_x0 ->
            Evergreen.V57.UiId.VectorEditor w3_x0

        Evergreen.V56.UiId.Lichess w3_x0 ->
            Evergreen.V57.UiId.Lichess (migrate_Lichess_Types_UiId w3_x0)

        Evergreen.V56.UiId.Bluesky w3_x0 ->
            Evergreen.V57.UiId.Bluesky w3_x0

        Evergreen.V56.UiId.Blogs w3_x0 ->
            Evergreen.V57.UiId.Blogs (migrate_Blogs_Types_UiId w3_x0)

        Evergreen.V56.UiId.Reddit w3_x0 ->
            Evergreen.V57.UiId.Reddit w3_x0

        Evergreen.V56.UiId.GameBoy w3_x0 ->
            Evergreen.V57.UiId.GameBoy (migrate_GameBoy_Types_UiId w3_x0)

        Evergreen.V56.UiId.Map w3_x0 ->
            Evergreen.V57.UiId.Map w3_x0

        Evergreen.V56.UiId.Wikipedia w3_x0 ->
            Evergreen.V57.UiId.Wikipedia w3_x0

        Evergreen.V56.UiId.Music w3_x0 ->
            Evergreen.V57.UiId.Music w3_x0

        Evergreen.V56.UiId.Spreadsheet w3_x0 ->
            Evergreen.V57.UiId.Spreadsheet w3_x0

        Evergreen.V56.UiId.Syncthing w3_x0 ->
            Evergreen.V57.UiId.Syncthing w3_x0

        Evergreen.V56.UiId.SaveablePicture w3_x0 ->
            Evergreen.V57.UiId.SaveablePicture w3_x0

        Evergreen.V56.UiId.SavePictureButton w3_x0 ->
            Evergreen.V57.UiId.SavePictureButton w3_x0

        Evergreen.V56.UiId.ZoomPictureButton w3_x0 ->
            Evergreen.V57.UiId.ZoomPictureButton w3_x0

        Evergreen.V56.UiId.ClosePictureZoom ->
            Evergreen.V57.UiId.VolumeDownButton

        {- ClosePictureZoom is gone in version 57 -}
        Evergreen.V56.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V57.UiId.UiSourceMapLine w3_x0

        Evergreen.V56.UiId.Lazy w3_x0 ->
            Evergreen.V57.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V56.UiId.AppListOverlay ->
            Evergreen.V57.UiId.AppListOverlay

        Evergreen.V56.UiId.AppListStart w3_x0 ->
            Evergreen.V57.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V56.UiId.AppListText ->
            Evergreen.V57.UiId.AppListText

        Evergreen.V56.UiId.DummyId ->
            Evergreen.V57.UiId.VolumeDownButton

        {- DummyId is gone in version 57 -}
        Evergreen.V56.UiId.CloseApp w3_x0 ->
            Evergreen.V57.UiId.VolumeDownButton



{- CloseApp is gone in version 57 -}


migrate_VectorEditor_Model : Evergreen.V54.VectorEditor.Model -> Evergreen.V57.VectorEditor.Model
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
    , saved = old.saved
    }


migrate_WebViewer_Model : Evergreen.V56.WebViewer.Model -> Evergreen.V57.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V56.Wikipedia.Model -> Evergreen.V57.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_AsciiCollab_Connection : Evergreen.V56.AsciiCollab.Connection -> Evergreen.V57.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V56.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V57.AsciiCollab.Disconnected w3_x0

        Evergreen.V56.AsciiCollab.WaitingForId ->
            Evergreen.V57.AsciiCollab.WaitingForId

        Evergreen.V56.AsciiCollab.Connecting ->
            Evergreen.V57.AsciiCollab.Connecting

        Evergreen.V56.AsciiCollab.Connected ->
            Evergreen.V57.AsciiCollab.Connected


migrate_AsciiCollab_State : Evergreen.V56.AsciiCollab.State -> Evergreen.V57.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V56.AsciiCollab.NotLoaded ->
            Evergreen.V57.AsciiCollab.NotLoaded

        Evergreen.V56.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V57.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_AsciiCollab_Types_LocalChange :
    Evergreen.V56.AsciiCollab.Types.LocalChange
    -> Evergreen.V57.AsciiCollab.Types.LocalChange
migrate_AsciiCollab_Types_LocalChange old =
    case old of
        Evergreen.V56.AsciiCollab.Types.LocalGridChange w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.LocalGridChange (migrate_AsciiCollab_Types_LocalGridChangeData w3_x0)

        Evergreen.V56.AsciiCollab.Types.LocalUndo ->
            Evergreen.V57.AsciiCollab.Types.LocalUndo

        Evergreen.V56.AsciiCollab.Types.LocalRedo ->
            Evergreen.V57.AsciiCollab.Types.LocalRedo

        Evergreen.V56.AsciiCollab.Types.LocalAddUndo ->
            Evergreen.V57.AsciiCollab.Types.LocalAddUndo

        Evergreen.V56.AsciiCollab.Types.LocalHideUser w3_x0 w3_x1 ->
            Evergreen.V57.AsciiCollab.Types.LocalHideUser
                (migrate_AsciiCollab_Types_UserId w3_x0)
                (migrate_Coord_Coord w3_x1)

        Evergreen.V56.AsciiCollab.Types.LocalUnhideUser w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.LocalUnhideUser (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V56.AsciiCollab.Types.LocalToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.LocalToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Blogs_Blog : Evergreen.V56.Blogs.Blog -> Evergreen.V57.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = migrate_Blogs_Types_Source old.source
    }


migrate_Blogs_BlogState : Evergreen.V56.Blogs.BlogState -> Evergreen.V57.Blogs.BlogState
migrate_Blogs_BlogState old =
    { number = old.number
    , opened = old.opened
    , source = migrate_Blogs_Types_Source old.source
    , title = old.title
    , posts = List.map migrate_Blogs_Types_Post old.posts
    , nextCursor = old.nextCursor
    , state = migrate_Blogs_ListState old.state
    , wanted = old.wanted
    , fromSearch = False

    {- fromSearch is new in version 57 -}
    }


migrate_Blogs_Page : Evergreen.V56.Blogs.Page -> Evergreen.V57.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V56.Blogs.BlogsPage ->
            Evergreen.V57.Blogs.BlogsPage

        Evergreen.V56.Blogs.PostsPage ->
            Evergreen.V57.Blogs.PostsPage

        Evergreen.V56.Blogs.PostPage ->
            Evergreen.V57.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V56.Blogs.PostState -> Evergreen.V57.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = migrate_Blogs_Types_Source old.source
    , key = old.key
    , post = Maybe.map migrate_Blogs_Types_Post old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Bluesky_PictureEntry : Evergreen.V56.Bluesky.PictureEntry -> Evergreen.V57.Bluesky.PictureEntry
migrate_Bluesky_PictureEntry old =
    { number = old.number
    , state = migrate_Bluesky_PictureState old.state
    }


migrate_Bluesky_Visit : Evergreen.V56.Bluesky.Visit -> Evergreen.V57.Bluesky.Visit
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


migrate_BootInfo_Battery : Evergreen.V36.BootInfo.Battery -> Evergreen.V57.BootInfo.Battery
migrate_BootInfo_Battery old =
    { batteries = old.batteries
    , percent = old.percent
    , status = migrate_BootInfo_BatteryStatus old.status
    }


migrate_BootInfo_BootTimes : Evergreen.V36.BootInfo.BootTimes -> Evergreen.V57.BootInfo.BootTimes
migrate_BootInfo_BootTimes old =
    { initMs = old.initMs
    , elmMs = old.elmMs
    , frameMs = old.frameMs
    }


migrate_BootInfo_Clock : Evergreen.V36.BootInfo.Clock -> Evergreen.V57.BootInfo.Clock
migrate_BootInfo_Clock old =
    { minMhz = old.minMhz
    , maxMhz = old.maxMhz
    , limitMhz = old.limitMhz
    , governor = old.governor
    , hint = old.hint
    }


migrate_BootInfo_Image : Evergreen.V36.BootInfo.Image -> Evergreen.V57.BootInfo.Image
migrate_BootInfo_Image old =
    case old of
        Evergreen.V36.BootInfo.Hashing w3_x0 ->
            Evergreen.V57.BootInfo.Hashing w3_x0

        Evergreen.V36.BootInfo.LookingForStick ->
            Evergreen.V57.BootInfo.LookingForStick

        Evergreen.V36.BootInfo.Hashed w3_x0 w3_x1 ->
            Evergreen.V57.BootInfo.Hashed w3_x0 w3_x1

        Evergreen.V36.BootInfo.NoImage ->
            Evergreen.V57.BootInfo.NoImage


migrate_Brightness_Backlight : Evergreen.V34.Brightness.Backlight -> Evergreen.V57.Brightness.Backlight
migrate_Brightness_Backlight old =
    { path = old.path
    , max = old.max
    }


migrate_Calculator_Entry : Evergreen.V54.Calculator.Entry -> Evergreen.V57.Calculator.Entry
migrate_Calculator_Entry old =
    case old of
        Evergreen.V54.Calculator.Typed w3_x0 ->
            Evergreen.V57.Calculator.Typed w3_x0

        Evergreen.V54.Calculator.Shown w3_x0 ->
            Evergreen.V57.Calculator.Shown w3_x0

        Evergreen.V54.Calculator.Error ->
            Evergreen.V57.Calculator.Error


migrate_DebugInfo_Types_SleepReport :
    Evergreen.V51.DebugInfo.Types.SleepReport
    -> Evergreen.V57.DebugInfo.Types.SleepReport
migrate_DebugInfo_Types_SleepReport old =
    { at = old.at
    , asleepS = old.asleepS
    , kind = old.kind
    , lowPowerS = old.lowPowerS
    , wokeBy = old.wokeBy
    , error = old.error
    }


migrate_GameBoy_Catalogue : Evergreen.V56.GameBoy.Catalogue -> Evergreen.V57.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V56.GameBoy.NotLoaded ->
            Evergreen.V57.GameBoy.NotLoaded

        Evergreen.V56.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V57.GameBoy.LoadingPage w3_x0
                []

        Evergreen.V56.GameBoy.Loaded w3_x0 ->
            Evergreen.V57.GameBoy.Loaded
                []

        Evergreen.V56.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V57.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V56.GameBoy.Download -> Evergreen.V57.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V56.GameBoy.Game -> Evergreen.V57.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    }


migrate_GameBoy_Playing : Evergreen.V56.GameBoy.Playing -> Evergreen.V57.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen =
        Nothing
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    }


migrate_Install_Choice : Evergreen.V54.Install.Choice -> Evergreen.V57.Install.Choice
migrate_Install_Choice old =
    case old of
        Evergreen.V54.Install.InstallOn w3_x0 w3_x1 ->
            Evergreen.V57.Install.InstallOn w3_x0 w3_x1

        Evergreen.V54.Install.UpdateOn w3_x0 ->
            Evergreen.V57.Install.UpdateOn w3_x0


migrate_Lichess_Connection : Evergreen.V56.Lichess.Connection -> Evergreen.V57.Lichess.Connection
migrate_Lichess_Connection old =
    { id = old.id
    , request = old.request
    , response = old.response
    , heardAt = old.heardAt
    }


migrate_Lichess_Game : Evergreen.V56.Lichess.Game -> Evergreen.V57.Lichess.Game
migrate_Lichess_Game old =
    { id = old.id
    , connection = Maybe.map migrate_Lichess_Connection old.connection
    , full = old.full
    , state = old.state
    , stateAt = old.stateAt
    , position = old.position
    , plays = []

    {- plays is new in version 57 -}
    , selected = old.selected
    , promoting = old.promoting
    , pending = old.pending
    , premove = old.premove
    , gone = old.gone
    , confirmResign = old.confirmResign
    }


migrate_Lichess_Waiting : Evergreen.V56.Lichess.Waiting -> Evergreen.V57.Lichess.Waiting
migrate_Lichess_Waiting old =
    { description = old.description
    , connection = migrate_Lichess_Connection old.connection
    }


migrate_Lichess_Board_Drag : Evergreen.V56.Lichess.Board.Drag -> Evergreen.V57.Lichess.Board.Drag
migrate_Lichess_Board_Drag old =
    { from = old.from
    , again = old.again
    , start = migrate_Coord_Coord old.start
    , at = migrate_Coord_Coord old.at
    , moved = old.moved
    , layout =
        { squareSize = 8
        , -- On a board whose sides wrap round, how many files of the copies on its left and
          -- right are shown. 0 without copies.
          copies = 0
        }

    {- layout is new in version 57 -}
    }


migrate_Lichess_Computer_Model : Evergreen.V56.Lichess.Computer.Model -> Evergreen.V57.Lichess.Computer.Model
migrate_Lichess_Computer_Model old =
    { level = old.level
    , side = old.side
    , minutesTyped = old.minutesTyped
    , incrementTyped = old.incrementTyped
    , wraps = old.wraps
    , settingUp = old.settingUp
    , game = Maybe.map migrate_Lichess_Computer_Game old.game
    , jobCount = old.jobCount
    }


migrate_Ui_ScreenRecording : Evergreen.V56.Ui.ScreenRecording -> Evergreen.V57.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V56.Ui.Screenshot -> Evergreen.V57.Ui.Screenshot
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


migrate_Map_Marker : Evergreen.V56.Map.Marker -> Evergreen.V57.Map.Marker
migrate_Map_Marker old =
    { place = old.place
    , picture = Maybe.map LargeData.migrate old.picture
    }


migrate_Map_Search : Evergreen.V56.Map.Search -> Evergreen.V57.Map.Search
migrate_Map_Search old =
    case old of
        Evergreen.V56.Map.NoSearch ->
            Evergreen.V57.Map.NoSearch

        Evergreen.V56.Map.Searching w3_x0 w3_x1 ->
            Evergreen.V57.Map.Searching w3_x0 w3_x1

        Evergreen.V56.Map.Found w3_x0 w3_x1 ->
            Evergreen.V57.Map.Found w3_x0 w3_x1

        Evergreen.V56.Map.SearchFailed w3_x0 ->
            Evergreen.V57.Map.SearchFailed w3_x0


migrate_Map_Tile : Evergreen.V56.Map.Tile -> Evergreen.V57.Map.Tile
migrate_Map_Tile old =
    { picture = Maybe.map LargeData.migrate old.picture
    , asked = old.asked
    , state = migrate_Map_TileState old.state
    }


migrate_Map_TileId : Evergreen.V56.Map.TileId -> Evergreen.V57.Map.TileId
migrate_Map_TileId old =
    { zoom = old.zoom
    , x = old.x
    , y = old.y
    }


migrate_SavedPictures_SavedPicture :
    Evergreen.V56.SavedPictures.SavedPicture
    -> Evergreen.V57.SavedPictures.SavedPicture
migrate_SavedPictures_SavedPicture old =
    { shownAt = old.shownAt
    , address = old.address
    , name = old.name
    , description = old.description
    , savedAt = old.savedAt
    , file = old.file
    , fileSize = old.fileSize
    , picture = LargeData.migrate old.picture
    , preview = LargeData.migrate old.preview
    , info = old.info
    }


migrate_Color_Color : Evergreen.V29.Color.Color -> Evergreen.V57.Color.Color
migrate_Color_Color old =
    case old of
        Evergreen.V29.Color.Color w3_x0 ->
            Evergreen.V57.Color.Color w3_x0


migrate_Paint_Canvas : Evergreen.V56.Paint.Canvas -> Evergreen.V57.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V56.Paint.Saved -> Evergreen.V57.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V56.Paint.Stroke -> Evergreen.V57.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V56.Paint.Types.Space -> Evergreen.V57.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V56.Paint.Types.Rgb ->
            Evergreen.V57.Paint.Types.Rgb

        Evergreen.V56.Paint.Types.Hsl ->
            Evergreen.V57.Paint.Types.Hsl

        Evergreen.V56.Paint.Types.Hsv ->
            Evergreen.V57.Paint.Types.Hsv

        Evergreen.V56.Paint.Types.Lab ->
            Evergreen.V57.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V56.Paint.Types.Tool -> Evergreen.V57.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V56.Paint.Types.Pen ->
            Evergreen.V57.Paint.Types.Pen

        Evergreen.V56.Paint.Types.Fill ->
            Evergreen.V57.Paint.Types.Fill


migrate_PictureZoom_Zoom : Evergreen.V56.PictureZoom.Zoom -> Evergreen.V57.PictureZoom.Zoom
migrate_PictureZoom_Zoom old =
    { app = migrate_UiId_App old.app
    , number = old.number
    , address = old.address
    , description = old.description
    , state = migrate_PictureZoom_State old.state
    , placement = Nothing

    {- placement is new in version 57 -}
    , dragging = False

    {- dragging is new in version 57 -}
    , leaving = Nothing

    {- leaving is new in version 57 -}
    }


migrate_Reddit_PictureEntry : Evergreen.V56.Reddit.PictureEntry -> Evergreen.V57.Reddit.PictureEntry
migrate_Reddit_PictureEntry old =
    { number = old.number
    , state = migrate_Reddit_PictureState old.state
    }


migrate_Reddit_Visit : Evergreen.V56.Reddit.Visit -> Evergreen.V57.Reddit.Visit
migrate_Reddit_Visit old =
    { number = old.number
    , screen = old.screen
    , posts = old.posts
    , comments = old.comments
    , folded = old.folded
    , after = old.after
    , waiting = migrate_Reddit_Waiting old.waiting
    , error = old.error
    }


migrate_SavedPictures_Save : Evergreen.V56.SavedPictures.Save -> Evergreen.V57.SavedPictures.Save
migrate_SavedPictures_Save old =
    { number = old.number
    , description = old.description
    , state = migrate_SavedPictures_State old.state
    }


migrate_TicTacToe_Mark : Evergreen.V29.TicTacToe.Mark -> Evergreen.V57.TicTacToe.Mark
migrate_TicTacToe_Mark old =
    case old of
        Evergreen.V29.TicTacToe.X ->
            Evergreen.V57.TicTacToe.X

        Evergreen.V29.TicTacToe.O ->
            Evergreen.V57.TicTacToe.O


migrate_Ui_ElementState : Evergreen.V56.Ui.ElementState -> Evergreen.V57.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V56.Ui.TextInputState w3_x0 ->
            Evergreen.V57.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V56.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V57.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V56.Ui.CodeEditorState w3_x0 ->
            Evergreen.V57.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V56.Ui.ViewportState w3_x0 ->
            Evergreen.V57.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V56.Ui.ButtonState w3_x0 ->
            Evergreen.V57.Ui.ButtonState (migrate_Button_Model w3_x0)


migrate_AsciiCollab_Types_UiId : Evergreen.V56.AsciiCollab.Types.UiId -> Evergreen.V57.AsciiCollab.Types.UiId
migrate_AsciiCollab_Types_UiId old =
    case old of
        Evergreen.V56.AsciiCollab.Types.GridArea ->
            Evergreen.V57.AsciiCollab.Types.GridArea

        Evergreen.V56.AsciiCollab.Types.StartButton ->
            Evergreen.V57.AsciiCollab.Types.StartButton


migrate_Blogs_Types_UiId : Evergreen.V56.Blogs.Types.UiId -> Evergreen.V57.Blogs.Types.UiId
migrate_Blogs_Types_UiId old =
    case old of
        Evergreen.V56.Blogs.Types.AddressInput ->
            Evergreen.V57.Blogs.Types.AddressInput

        Evergreen.V56.Blogs.Types.GoButton ->
            Evergreen.V57.Blogs.Types.GoButton

        Evergreen.V56.Blogs.Types.BlogsButton ->
            Evergreen.V57.Blogs.Types.BlogsButton

        Evergreen.V56.Blogs.Types.PostsButton ->
            Evergreen.V57.Blogs.Types.PostsButton

        Evergreen.V56.Blogs.Types.RefreshButton ->
            Evergreen.V57.Blogs.Types.RefreshButton

        Evergreen.V56.Blogs.Types.MorePostsButton ->
            Evergreen.V57.Blogs.Types.MorePostsButton

        Evergreen.V56.Blogs.Types.SavedBlogButton w3_x0 ->
            Evergreen.V57.Blogs.Types.SavedBlogButton w3_x0

        Evergreen.V56.Blogs.Types.RemoveBlogButton w3_x0 ->
            Evergreen.V57.Blogs.Types.RemoveBlogButton w3_x0

        Evergreen.V56.Blogs.Types.PostButton w3_x0 ->
            Evergreen.V57.Blogs.Types.PostButton w3_x0

        Evergreen.V56.Blogs.Types.CommentToggle w3_x0 ->
            Evergreen.V57.Blogs.Types.CommentToggle w3_x0

        Evergreen.V56.Blogs.Types.Link ->
            Evergreen.V57.Blogs.Types.Link

        Evergreen.V56.Blogs.Types.BlogsViewport ->
            Evergreen.V57.Blogs.Types.BlogsViewport

        Evergreen.V56.Blogs.Types.PostsViewport w3_x0 ->
            Evergreen.V57.Blogs.Types.PostsViewport w3_x0

        Evergreen.V56.Blogs.Types.PostViewport w3_x0 ->
            Evergreen.V57.Blogs.Types.PostViewport w3_x0


migrate_DebugInfo_Types_UiId : Evergreen.V51.DebugInfo.Types.UiId -> Evergreen.V57.DebugInfo.Types.UiId
migrate_DebugInfo_Types_UiId old =
    case old of
        Evergreen.V51.DebugInfo.Types.RowsViewport ->
            Evergreen.V57.DebugInfo.Types.RowsViewport


migrate_GameBoy_Types_UiId : Evergreen.V56.GameBoy.Types.UiId -> Evergreen.V57.GameBoy.Types.UiId
migrate_GameBoy_Types_UiId old =
    case old of
        Evergreen.V56.GameBoy.Types.AddressInput ->
            Evergreen.V57.GameBoy.Types.AddressInput

        Evergreen.V56.GameBoy.Types.DownloadAddressButton ->
            Evergreen.V57.GameBoy.Types.DownloadAddressButton

        Evergreen.V56.GameBoy.Types.PlayButton w3_x0 ->
            Evergreen.V57.GameBoy.Types.PlayButton w3_x0

        Evergreen.V56.GameBoy.Types.RemoveButton w3_x0 ->
            Evergreen.V57.GameBoy.Types.RemoveButton w3_x0

        Evergreen.V56.GameBoy.Types.DownloadButton w3_x0 ->
            Evergreen.V57.GameBoy.Types.DownloadButton w3_x0

        Evergreen.V56.GameBoy.Types.ReloadListButton ->
            Evergreen.V57.GameBoy.Types.ReloadListButton

        Evergreen.V56.GameBoy.Types.GamesViewport ->
            Evergreen.V57.GameBoy.Types.GamesViewport

        Evergreen.V56.GameBoy.Types.Panel ->
            Evergreen.V57.GameBoy.Types.Panel

        Evergreen.V56.GameBoy.Types.GamesButton ->
            Evergreen.V57.GameBoy.Types.GamesButton

        Evergreen.V56.GameBoy.Types.PauseButton ->
            Evergreen.V57.GameBoy.Types.PauseButton

        Evergreen.V56.GameBoy.Types.StartOverButton ->
            Evergreen.V57.GameBoy.Types.StartOverButton

        Evergreen.V56.GameBoy.Types.SoundButton ->
            Evergreen.V57.GameBoy.Types.SoundButton

        Evergreen.V56.GameBoy.Types.Link ->
            Evergreen.V57.GameBoy.Types.Link


migrate_Lichess_Types_UiId : Evergreen.V56.Lichess.Types.UiId -> Evergreen.V57.Lichess.Types.UiId
migrate_Lichess_Types_UiId old =
    case old of
        Evergreen.V56.Lichess.Types.Panel ->
            Evergreen.V57.Lichess.Types.Panel

        Evergreen.V56.Lichess.Types.TokenBox ->
            Evergreen.V57.Lichess.Types.TokenBox

        Evergreen.V56.Lichess.Types.LogIn ->
            Evergreen.V57.Lichess.Types.LogIn

        Evergreen.V56.Lichess.Types.LogOut ->
            Evergreen.V57.Lichess.Types.LogOut

        Evergreen.V56.Lichess.Types.ChooseTime w3_x0 ->
            Evergreen.V57.Lichess.Types.ChooseTime w3_x0

        Evergreen.V56.Lichess.Types.ToggleRated ->
            Evergreen.V57.Lichess.Types.ToggleRated

        Evergreen.V56.Lichess.Types.FindOpponent ->
            Evergreen.V57.Lichess.Types.FindOpponent

        Evergreen.V56.Lichess.Types.ChallengeBox ->
            Evergreen.V57.Lichess.Types.ChallengeBox

        Evergreen.V56.Lichess.Types.SendChallenge ->
            Evergreen.V57.Lichess.Types.SendChallenge

        Evergreen.V56.Lichess.Types.CancelWaiting ->
            Evergreen.V57.Lichess.Types.CancelWaiting

        Evergreen.V56.Lichess.Types.AcceptChallenge w3_x0 ->
            Evergreen.V57.Lichess.Types.AcceptChallenge w3_x0

        Evergreen.V56.Lichess.Types.DeclineChallenge w3_x0 ->
            Evergreen.V57.Lichess.Types.DeclineChallenge w3_x0

        Evergreen.V56.Lichess.Types.OpenGame w3_x0 ->
            Evergreen.V57.Lichess.Types.OpenGame w3_x0

        Evergreen.V56.Lichess.Types.Square w3_x0 ->
            Evergreen.V57.Lichess.Types.Square w3_x0

        Evergreen.V56.Lichess.Types.Promote w3_x0 ->
            Evergreen.V57.Lichess.Types.Promote w3_x0

        Evergreen.V56.Lichess.Types.CancelPromotion ->
            Evergreen.V57.Lichess.Types.CancelPromotion

        Evergreen.V56.Lichess.Types.Resign ->
            Evergreen.V57.Lichess.Types.Resign

        Evergreen.V56.Lichess.Types.CancelResign ->
            Evergreen.V57.Lichess.Types.CancelResign

        Evergreen.V56.Lichess.Types.Abort ->
            Evergreen.V57.Lichess.Types.Abort

        Evergreen.V56.Lichess.Types.OfferDraw ->
            Evergreen.V57.Lichess.Types.OfferDraw

        Evergreen.V56.Lichess.Types.DeclineDraw ->
            Evergreen.V57.Lichess.Types.DeclineDraw

        Evergreen.V56.Lichess.Types.AcceptTakeback ->
            Evergreen.V57.Lichess.Types.AcceptTakeback

        Evergreen.V56.Lichess.Types.DeclineTakeback ->
            Evergreen.V57.Lichess.Types.DeclineTakeback

        Evergreen.V56.Lichess.Types.ClaimWin ->
            Evergreen.V57.Lichess.Types.ClaimWin

        Evergreen.V56.Lichess.Types.BackToLobby ->
            Evergreen.V57.Lichess.Types.BackToLobby

        Evergreen.V56.Lichess.Types.Computer w3_x0 ->
            Evergreen.V57.Lichess.Types.Computer (migrate_Lichess_Types_ComputerId w3_x0)


migrate_Paint_Types_UiId : Evergreen.V56.Paint.Types.UiId -> Evergreen.V57.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V56.Paint.Types.ClearButton ->
            Evergreen.V57.Paint.Types.ClearButton

        Evergreen.V56.Paint.Types.UndoButton ->
            Evergreen.V57.Paint.Types.UndoButton

        Evergreen.V56.Paint.Types.RedoButton ->
            Evergreen.V57.Paint.Types.RedoButton

        Evergreen.V56.Paint.Types.Canvas ->
            Evergreen.V57.Paint.Types.Canvas

        Evergreen.V56.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V57.Paint.Types.ColorButton w3_x0

        Evergreen.V56.Paint.Types.TransparentButton ->
            Evergreen.V57.Paint.Types.TransparentButton

        Evergreen.V56.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V57.Paint.Types.BrushButton w3_x0

        Evergreen.V56.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V57.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V56.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V57.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V56.Paint.Types.SaveButton ->
            Evergreen.V57.Paint.Types.SaveButton

        Evergreen.V56.Paint.Types.NameInput ->
            Evergreen.V57.Paint.Types.NameInput

        Evergreen.V56.Paint.Types.LoadButton ->
            Evergreen.V57.Paint.Types.LoadButton

        Evergreen.V56.Paint.Types.PicturesViewport ->
            Evergreen.V57.Paint.Types.PicturesViewport

        Evergreen.V56.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V57.Paint.Types.SavedButton w3_x0

        Evergreen.V56.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V57.Paint.Types.DeleteButton w3_x0

        Evergreen.V56.Paint.Types.UsagesViewport ->
            Evergreen.V57.Paint.Types.UsagesViewport

        Evergreen.V56.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V57.Paint.Types.UsageButton w3_x0

        Evergreen.V56.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V57.Paint.Types.SpriteButton (migrate_Sprites_Name w3_x0) w3_x1

        Evergreen.V56.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V57.Paint.Types.ColorSlider w3_x0

        Evergreen.V56.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V57.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V56.Paint.Types.PickButton ->
            Evergreen.V57.Paint.Types.PickButton

        Evergreen.V56.Paint.Types.ZoomOutButton ->
            Evergreen.V57.Paint.Types.ZoomOutButton

        Evergreen.V56.Paint.Types.ZoomInButton ->
            Evergreen.V57.Paint.Types.ZoomInButton

        Evergreen.V56.Paint.Types.ActualSizeButton ->
            Evergreen.V57.Paint.Types.ActualSizeButton

        Evergreen.V56.Paint.Types.FitButton ->
            Evergreen.V57.Paint.Types.FitButton


migrate_UiId_LazyKey : Evergreen.V56.UiId.LazyKey -> Evergreen.V57.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V56.UiId.Restored ->
            Evergreen.V57.UiId.Restored


migrate_VectorEditor_EditorState : Evergreen.V54.VectorEditor.EditorState -> Evergreen.V57.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V54.VectorEditor.NodeId -> Evergreen.V57.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_WebViewer_Mode : Evergreen.V56.WebViewer.Mode -> Evergreen.V57.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V56.WebViewer.ArticleMode ->
            Evergreen.V57.WebViewer.ArticleMode

        Evergreen.V56.WebViewer.TextMode ->
            Evergreen.V57.WebViewer.TextMode

        Evergreen.V56.WebViewer.HtmlMode ->
            Evergreen.V57.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V56.WebViewer.Page -> Evergreen.V57.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V56.WebViewer.NoPage ->
            Evergreen.V57.WebViewer.NoPage

        Evergreen.V56.WebViewer.Loading w3_x0 ->
            Evergreen.V57.WebViewer.Loading w3_x0

        Evergreen.V56.WebViewer.Loaded w3_x0 ->
            Evergreen.V57.WebViewer.Loaded
                ((\w3_r1 ->
                    { url = w3_r1.url
                    , status = w3_r1.status
                    , html = w3_r1.html
                    , blocks = w3_r1.blocks
                    , article = w3_r1.article
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.WebViewer.SoundPage w3_x0 ->
            Evergreen.V57.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V56.WebViewer.Failed w3_x0 ->
            Evergreen.V57.WebViewer.Failed w3_x0

        Evergreen.V56.WebViewer.Forgotten w3_x0 ->
            Evergreen.V57.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V56.WebViewer.Visit -> Evergreen.V57.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V56.Wikipedia.Page -> Evergreen.V57.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V56.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V57.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = List.map migrate_AsciiCollab_Types_Change old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_AsciiCollab_Types_LocalGridChangeData :
    Evergreen.V56.AsciiCollab.Types.LocalGridChangeData
    -> Evergreen.V57.AsciiCollab.Types.LocalGridChangeData
migrate_AsciiCollab_Types_LocalGridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    }


migrate_AsciiCollab_Types_UserId : Evergreen.V56.AsciiCollab.Types.UserId -> Evergreen.V57.AsciiCollab.Types.UserId
migrate_AsciiCollab_Types_UserId old =
    case old of
        Evergreen.V56.AsciiCollab.Types.UserId w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.UserId w3_x0


migrate_Blogs_Types_Source : Evergreen.V56.Blogs.Types.Source -> Evergreen.V57.Blogs.Types.Source
migrate_Blogs_Types_Source old =
    case old of
        Evergreen.V56.Blogs.Types.Substack w3_x0 ->
            Evergreen.V57.Blogs.Types.Substack w3_x0

        Evergreen.V56.Blogs.Types.Feed w3_x0 ->
            Evergreen.V57.Blogs.Types.Feed w3_x0


migrate_Blogs_ListState : Evergreen.V56.Blogs.ListState -> Evergreen.V57.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V56.Blogs.ListLoading ->
            Evergreen.V57.Blogs.ListLoading

        Evergreen.V56.Blogs.ListLoaded ->
            Evergreen.V57.Blogs.ListLoaded

        Evergreen.V56.Blogs.ListFailed w3_x0 ->
            Evergreen.V57.Blogs.ListFailed w3_x0


migrate_Blogs_Types_Post : Evergreen.V56.Blogs.Types.Post -> Evergreen.V57.Blogs.Types.Post
migrate_Blogs_Types_Post old =
    { id = old.id
    , slug = old.slug
    , url = old.url
    , title = old.title
    , subtitle = old.subtitle
    , author = old.author
    , date = old.date
    , isPaid = old.isPaid
    , likes = old.likes
    , comments = old.comments
    , html = old.html
    }


migrate_Blogs_BodyState : Evergreen.V56.Blogs.BodyState -> Evergreen.V57.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V56.Blogs.BodyLoading ->
            Evergreen.V57.Blogs.BodyLoading

        Evergreen.V56.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V57.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V56.Blogs.BodyFailed w3_x0 ->
            Evergreen.V57.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V56.Blogs.CommentsState -> Evergreen.V57.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V56.Blogs.CommentsLoading ->
            Evergreen.V57.Blogs.CommentsLoading

        Evergreen.V56.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V57.Blogs.CommentsLoaded (List.map migrate_Blogs_Types_Comment w3_x0)

        Evergreen.V56.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V57.Blogs.CommentsUnavailable w3_x0


migrate_Bluesky_PictureState : Evergreen.V56.Bluesky.PictureState -> Evergreen.V57.Bluesky.PictureState
migrate_Bluesky_PictureState old =
    case old of
        Evergreen.V56.Bluesky.PictureLoading ->
            Evergreen.V57.Bluesky.PictureLoading

        Evergreen.V56.Bluesky.PictureLoaded w3_x0 ->
            Evergreen.V57.Bluesky.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V56.Bluesky.PictureFailed ->
            Evergreen.V57.Bluesky.PictureFailed


migrate_Bluesky_Waiting : Evergreen.V56.Bluesky.Waiting -> Evergreen.V57.Bluesky.Waiting
migrate_Bluesky_Waiting old =
    case old of
        Evergreen.V56.Bluesky.NotWaiting ->
            Evergreen.V57.Bluesky.NotWaiting

        Evergreen.V56.Bluesky.WaitingForPosts w3_x0 ->
            Evergreen.V57.Bluesky.WaitingForPosts w3_x0

        Evergreen.V56.Bluesky.WaitingForMore w3_x0 ->
            Evergreen.V57.Bluesky.WaitingForMore w3_x0


migrate_BootInfo_BatteryStatus : Evergreen.V36.BootInfo.BatteryStatus -> Evergreen.V57.BootInfo.BatteryStatus
migrate_BootInfo_BatteryStatus old =
    case old of
        Evergreen.V36.BootInfo.Charging w3_x0 ->
            Evergreen.V57.BootInfo.Charging (Maybe.map (\w3_e1 -> Quantity.unsafe (Quantity.unwrap w3_e1)) w3_x0)

        Evergreen.V36.BootInfo.FullyCharged ->
            Evergreen.V57.BootInfo.FullyCharged

        Evergreen.V36.BootInfo.Discharging w3_x0 ->
            Evergreen.V57.BootInfo.Discharging (Maybe.map (\w3_e1 -> Quantity.unsafe (Quantity.unwrap w3_e1)) w3_x0)

        Evergreen.V36.BootInfo.BatteryStatusUnknown ->
            Evergreen.V57.BootInfo.BatteryStatusUnknown


migrate_GameBoy_Machine : Evergreen.V56.GameBoy.Machine -> Evergreen.V57.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_SoundChunk : Evergreen.V56.GameBoy.SoundChunk -> Evergreen.V57.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = old.source
    }


migrate_Lichess_Computer_Game : Evergreen.V56.Lichess.Computer.Game -> Evergreen.V57.Lichess.Computer.Game
migrate_Lichess_Computer_Game old =
    { level = old.level
    , side = old.side
    , seed = old.seed
    , moves = old.moves
    , moveNames = []

    {- moveNames is new in version 57 -}
    , position = old.position
    , earlier = old.earlier
    , clock = Maybe.map migrate_Lichess_Computer_Clock old.clock
    , thinking = Nothing
    , selected = old.selected
    , promoting = old.promoting
    , premove = old.premove
    , result = Maybe.map migrate_Lichess_Computer_Outcome old.result
    , confirmResign = old.confirmResign
    }


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V56.Ui.ElementCompact -> Evergreen.V57.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V56.Ui.CompactTextInput w3_x0 ->
            Evergreen.V57.Ui.CompactTextInput
                ((\w3_r1 ->
                    { state = migrate_TextInput_Model w3_r1.state
                    , style = migrate_TextInput_Style w3_r1.style
                    , isValid = w3_r1.isValid
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V57.Ui.CompactTextInputMultiline
                ((\w3_r1 ->
                    { state = migrate_TextInputMultiline_Model w3_r1.state
                    , style = migrate_TextInputMultiline_Style w3_r1.style
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V57.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Ui.CompactText w3_x0 ->
            Evergreen.V57.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = migrate_Sprite_FontSize w3_r1.fontSize
                    , segments = List.map migrate_Sprite_Segment w3_r1.segments
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V57.Ui.CompactButton
                ((\w3_r1 ->
                    { state = migrate_Button_Model w3_r1.state
                    , pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , borderAndFillFocus = migrate_Ui_Style w3_r1.borderAndFillFocus
                    , borderAndFillHover = migrate_Ui_Style w3_r1.borderAndFillHover
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    , inFront = List.map migrate_Ui_NodeId w3_r1.inFront
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V56.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V57.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V56.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V57.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V56.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V57.Ui.CompactSingle
                ((\w3_r1 ->
                    { pad = migrate_Ui_Padding w3_r1.pad
                    , style = migrate_Ui_Style w3_r1.style
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    , hasId = w3_r1.hasId
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)

        Evergreen.V56.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V57.Ui.CompactInFront
                ((\w3_r1 -> { cachedSize = migrate_Coord_Coord w3_r1.cachedSize }) w3_x0)
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V56.Ui.CompactQuads w3_x0 ->
            Evergreen.V57.Ui.CompactQuads
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , triangles = List.map migrate_Sprite_Triangle w3_r1.triangles
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Ui.CompactPicture w3_x0 ->
            Evergreen.V57.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , scale = w3_r1.scale
                    , image = migrate_Image_Image w3_r1.image
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Ui.CompactEmpty ->
            Evergreen.V57.Ui.CompactEmpty

        Evergreen.V56.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V57.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V56.Ui.Frame -> Evergreen.V57.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_WebViewer_Picture_Picture : Evergreen.V46.WebViewer.Picture.Picture -> Evergreen.V57.WebViewer.Picture.Picture
migrate_WebViewer_Picture_Picture old =
    { width = old.width
    , height = old.height
    , image = migrate_Image_Image old.image
    }


migrate_Map_TileState : Evergreen.V56.Map.TileState -> Evergreen.V57.Map.TileState
migrate_Map_TileState old =
    case old of
        Evergreen.V56.Map.Pending ->
            Evergreen.V57.Map.Pending

        Evergreen.V56.Map.Done ->
            Evergreen.V57.Map.Done

        Evergreen.V56.Map.Failed ->
            Evergreen.V57.Map.Failed


migrate_PictureZoom_State : Evergreen.V56.PictureZoom.State -> Evergreen.V57.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V56.PictureZoom.Fetching w3_x0 ->
            Evergreen.V57.PictureZoom.Fetching w3_x0

        Evergreen.V56.PictureZoom.Decoding w3_x0 ->
            Evergreen.V57.PictureZoom.Decoding w3_x0

        Evergreen.V56.PictureZoom.Shown w3_x0 ->
            Evergreen.V57.PictureZoom.Shown (LargeData.migrate w3_x0)

        Evergreen.V56.PictureZoom.Failed ->
            Evergreen.V57.PictureZoom.Failed


migrate_Reddit_PictureState : Evergreen.V56.Reddit.PictureState -> Evergreen.V57.Reddit.PictureState
migrate_Reddit_PictureState old =
    case old of
        Evergreen.V56.Reddit.PictureLoading ->
            Evergreen.V57.Reddit.PictureLoading

        Evergreen.V56.Reddit.PictureLoaded w3_x0 ->
            Evergreen.V57.Reddit.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V56.Reddit.PictureFailed ->
            Evergreen.V57.Reddit.PictureFailed


migrate_Reddit_Waiting : Evergreen.V56.Reddit.Waiting -> Evergreen.V57.Reddit.Waiting
migrate_Reddit_Waiting old =
    case old of
        Evergreen.V56.Reddit.NotWaiting ->
            Evergreen.V57.Reddit.NotWaiting

        Evergreen.V56.Reddit.WaitingForPosts w3_x0 ->
            Evergreen.V57.Reddit.WaitingForPosts w3_x0

        Evergreen.V56.Reddit.WaitingForMore w3_x0 ->
            Evergreen.V57.Reddit.WaitingForMore w3_x0


migrate_SavedPictures_State : Evergreen.V56.SavedPictures.State -> Evergreen.V57.SavedPictures.State
migrate_SavedPictures_State old =
    case old of
        Evergreen.V56.SavedPictures.Fetching w3_x0 ->
            Evergreen.V57.SavedPictures.Fetching w3_x0

        Evergreen.V56.SavedPictures.Studying w3_x0 w3_x1 ->
            Evergreen.V57.SavedPictures.Studying w3_x0 w3_x1

        Evergreen.V56.SavedPictures.Saved ->
            Evergreen.V57.SavedPictures.Saved

        Evergreen.V56.SavedPictures.Failed ->
            Evergreen.V57.SavedPictures.Failed


migrate_Button_Model : Evergreen.V54.Button.Model -> Evergreen.V57.Button.Model
migrate_Button_Model old =
    { buttonDown = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Coord_Coord w3_t2_1 )) old.buttonDown
    }


migrate_CodeEditor_Model : Evergreen.V56.CodeEditor.Model -> Evergreen.V57.CodeEditor.Model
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


migrate_TextInput_Model : Evergreen.V56.TextInput.Model -> Evergreen.V57.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInputMultiline_Model : Evergreen.V56.TextInputMultiline.Model -> Evergreen.V57.TextInputMultiline.Model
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


migrate_Ui_ViewportModel : Evergreen.V56.Ui.ViewportModel -> Evergreen.V57.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Lichess_Types_ComputerId : Evergreen.V56.Lichess.Types.ComputerId -> Evergreen.V57.Lichess.Types.ComputerId
migrate_Lichess_Types_ComputerId old =
    case old of
        Evergreen.V56.Lichess.Types.SetUp ->
            Evergreen.V57.Lichess.Types.SetUp

        Evergreen.V56.Lichess.Types.ChooseLevel w3_x0 ->
            Evergreen.V57.Lichess.Types.ChooseLevel w3_x0

        Evergreen.V56.Lichess.Types.ChooseSide w3_x0 ->
            Evergreen.V57.Lichess.Types.ChooseSide w3_x0

        Evergreen.V56.Lichess.Types.MinutesBox ->
            Evergreen.V57.Lichess.Types.MinutesBox

        Evergreen.V56.Lichess.Types.IncrementBox ->
            Evergreen.V57.Lichess.Types.IncrementBox

        Evergreen.V56.Lichess.Types.ToggleWraps ->
            Evergreen.V57.Lichess.Types.ToggleWraps

        Evergreen.V56.Lichess.Types.StartGame ->
            Evergreen.V57.Lichess.Types.StartGame

        Evergreen.V56.Lichess.Types.ResignGame ->
            Evergreen.V57.Lichess.Types.ResignGame

        Evergreen.V56.Lichess.Types.CancelResignGame ->
            Evergreen.V57.Lichess.Types.CancelResignGame

        Evergreen.V56.Lichess.Types.TakeBack ->
            Evergreen.V57.Lichess.Types.TakeBack

        Evergreen.V56.Lichess.Types.NewGame ->
            Evergreen.V57.Lichess.Types.NewGame

        Evergreen.V56.Lichess.Types.LeaveGame ->
            Evergreen.V57.Lichess.Types.LeaveGame


migrate_Sprites_Name : Evergreen.V56.Sprites.Name -> Evergreen.V57.Sprites.Name
migrate_Sprites_Name old =
    case old of
        Evergreen.V56.Sprites.CursorArrow ->
            Evergreen.V57.Sprites.CursorArrow

        Evergreen.V56.Sprites.CursorCrosshair ->
            Evergreen.V57.Sprites.CursorCrosshair

        Evergreen.V56.Sprites.CursorMove ->
            Evergreen.V57.Sprites.CursorMove

        Evergreen.V56.Sprites.CursorNotAllowed ->
            Evergreen.V57.Sprites.CursorNotAllowed

        Evergreen.V56.Sprites.CursorPointer ->
            Evergreen.V57.Sprites.CursorPointer

        Evergreen.V56.Sprites.CursorResizeEastWest ->
            Evergreen.V57.Sprites.CursorResizeEastWest

        Evergreen.V56.Sprites.CursorResizeNorthSouth ->
            Evergreen.V57.Sprites.CursorResizeNorthSouth

        Evergreen.V56.Sprites.CursorResizeNortheastSouthwest ->
            Evergreen.V57.Sprites.CursorResizeNortheastSouthwest

        Evergreen.V56.Sprites.CursorResizeNorthwestSoutheast ->
            Evergreen.V57.Sprites.CursorResizeNorthwestSoutheast

        Evergreen.V56.Sprites.CursorText ->
            Evergreen.V57.Sprites.CursorText

        Evergreen.V56.Sprites.CursorWait ->
            Evergreen.V57.Sprites.CursorWait

        Evergreen.V56.Sprites.DotGrid ->
            Evergreen.V57.Sprites.DotGrid

        Evergreen.V56.Sprites.Solid ->
            Evergreen.V57.Sprites.Solid

        Evergreen.V56.Sprites.ChessPawnFill ->
            Evergreen.V57.Sprites.Solid

        {- ChessPawnFill is gone in version 57 -}
        Evergreen.V56.Sprites.ChessPawnLine ->
            Evergreen.V57.Sprites.Solid

        {- ChessPawnLine is gone in version 57 -}
        Evergreen.V56.Sprites.ChessKnightFill ->
            Evergreen.V57.Sprites.Solid

        {- ChessKnightFill is gone in version 57 -}
        Evergreen.V56.Sprites.ChessKnightLine ->
            Evergreen.V57.Sprites.Solid

        {- ChessKnightLine is gone in version 57 -}
        Evergreen.V56.Sprites.ChessBishopFill ->
            Evergreen.V57.Sprites.Solid

        {- ChessBishopFill is gone in version 57 -}
        Evergreen.V56.Sprites.ChessBishopLine ->
            Evergreen.V57.Sprites.Solid

        {- ChessBishopLine is gone in version 57 -}
        Evergreen.V56.Sprites.ChessRookFill ->
            Evergreen.V57.Sprites.Solid

        {- ChessRookFill is gone in version 57 -}
        Evergreen.V56.Sprites.ChessRookLine ->
            Evergreen.V57.Sprites.Solid

        {- ChessRookLine is gone in version 57 -}
        Evergreen.V56.Sprites.ChessQueenFill ->
            Evergreen.V57.Sprites.Solid

        {- ChessQueenFill is gone in version 57 -}
        Evergreen.V56.Sprites.ChessQueenLine ->
            Evergreen.V57.Sprites.Solid

        {- ChessQueenLine is gone in version 57 -}
        Evergreen.V56.Sprites.ChessKingFill ->
            Evergreen.V57.Sprites.Solid

        {- ChessKingFill is gone in version 57 -}
        Evergreen.V56.Sprites.ChessKingLine ->
            Evergreen.V57.Sprites.Solid



{- ChessKingLine is gone in version 57 -}


migrate_VectorEditor_Layer : Evergreen.V54.VectorEditor.Layer -> Evergreen.V57.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = migrate_Color_Color old.color
    }


migrate_WebViewer_PageImage : Evergreen.V56.WebViewer.PageImage -> Evergreen.V57.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V56.WebViewer.Sound -> Evergreen.V57.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V56.Wikipedia.Address -> Evergreen.V57.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V56.Wikipedia.Home ->
            Evergreen.V57.Wikipedia.Home

        Evergreen.V56.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V57.Wikipedia.SearchFor w3_x0

        Evergreen.V56.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V57.Wikipedia.ArticleAt w3_x0

        Evergreen.V56.Wikipedia.RandomArticle ->
            Evergreen.V57.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V56.Wikipedia.PageState -> Evergreen.V57.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V56.Wikipedia.Loading ->
            Evergreen.V57.Wikipedia.Loading

        Evergreen.V56.Wikipedia.Results w3_x0 ->
            Evergreen.V57.Wikipedia.Results w3_x0

        Evergreen.V56.Wikipedia.Article w3_x0 ->
            Evergreen.V57.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Wikipedia.Failed w3_x0 ->
            Evergreen.V57.Wikipedia.Failed w3_x0

        Evergreen.V56.Wikipedia.Forgotten ->
            Evergreen.V57.Wikipedia.Forgotten


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V56.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V57.AsciiCollab.LocalGrid.LocalGrid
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


migrate_AsciiCollab_Types_Change : Evergreen.V56.AsciiCollab.Types.Change -> Evergreen.V57.AsciiCollab.Types.Change
migrate_AsciiCollab_Types_Change old =
    case old of
        Evergreen.V56.AsciiCollab.Types.LocalChange w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.LocalChange (migrate_AsciiCollab_Types_LocalChange w3_x0)

        Evergreen.V56.AsciiCollab.Types.ServerChange w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.ServerChange (migrate_AsciiCollab_Types_ServerChange w3_x0)

        Evergreen.V56.AsciiCollab.Types.ClientChange w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.ClientChange (migrate_AsciiCollab_Types_ClientChange w3_x0)


migrate_AsciiCollab_Types_Ascii : Evergreen.V56.AsciiCollab.Types.Ascii -> Evergreen.V57.AsciiCollab.Types.Ascii
migrate_AsciiCollab_Types_Ascii old =
    case old of
        Evergreen.V56.AsciiCollab.Types.Ascii w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.Ascii w3_x0


migrate_AsciiCollab_Types_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V56.AsciiCollab.Types.Nonempty old_a
    -> Evergreen.V57.AsciiCollab.Types.Nonempty new_a
migrate_AsciiCollab_Types_Nonempty migrate_a old =
    case old of
        Evergreen.V56.AsciiCollab.Types.Nonempty w3_x0 w3_x1 ->
            Evergreen.V57.AsciiCollab.Types.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_Blogs_Content : Evergreen.V56.Blogs.Content -> Evergreen.V57.Blogs.Content
migrate_Blogs_Content old =
    { blocks = old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Blogs_Types_Comment : Evergreen.V56.Blogs.Types.Comment -> Evergreen.V57.Blogs.Types.Comment
migrate_Blogs_Types_Comment old =
    case old of
        Evergreen.V56.Blogs.Types.Comment w3_x0 ->
            Evergreen.V57.Blogs.Types.Comment
                ((\w3_r1 ->
                    { index = w3_r1.index
                    , author = w3_r1.author
                    , date = w3_r1.date
                    , likes = w3_r1.likes
                    , content = w3_r1.content
                    , children = List.map migrate_Blogs_Types_Comment w3_r1.children
                    , descendants = w3_r1.descendants
                    , isExpanded = w3_r1.isExpanded
                    , indentsReplies = w3_r1.indentsReplies
                    }
                 )
                    w3_x0
                )


migrate_Lichess_Computer_Clock : Evergreen.V56.Lichess.Computer.Clock -> Evergreen.V57.Lichess.Computer.Clock
migrate_Lichess_Computer_Clock old =
    { white = old.white
    , black = old.black
    , increment = old.increment
    , at = old.at
    }


migrate_Lichess_Computer_Outcome : Evergreen.V56.Lichess.Computer.Outcome -> Evergreen.V57.Lichess.Computer.Outcome
migrate_Lichess_Computer_Outcome old =
    { winner = old.winner
    , why = old.why
    }


migrate_CodeEditor_Style : Evergreen.V56.CodeEditor.Style -> Evergreen.V57.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V56.CodeEditor.Underlines -> Evergreen.V57.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Image_Image : Evergreen.V29.Image.Image -> Evergreen.V57.Image.Image
migrate_Image_Image old =
    { across = old.across
    , chunks = Array.map migrate_Image_Chunk old.chunks
    }


migrate_Sprite_FontSize : Evergreen.V56.Sprite.FontSize -> Evergreen.V57.Sprite.FontSize
migrate_Sprite_FontSize old =
    case old of
        Evergreen.V56.Sprite.Small ->
            Evergreen.V57.Sprite.Small

        Evergreen.V56.Sprite.Big ->
            Evergreen.V57.Sprite.Big


migrate_Sprite_Sampling : Evergreen.V56.Sprite.Sampling -> Evergreen.V57.Sprite.Sampling
migrate_Sprite_Sampling old =
    case old of
        Evergreen.V56.Sprite.Nearest ->
            Evergreen.V57.Sprite.Nearest

        Evergreen.V56.Sprite.Linear ->
            Evergreen.V57.Sprite.Linear


migrate_Sprite_Segment : Evergreen.V56.Sprite.Segment -> Evergreen.V57.Sprite.Segment
migrate_Sprite_Segment old =
    { text = old.text
    , color = migrate_Color_Color old.color
    , font = migrate_Sprite_Font old.font
    , decorations = List.map migrate_Sprite_Decoration old.decorations
    , link = old.link
    }


migrate_Sprite_Triangle : Evergreen.V56.Sprite.Triangle old_units -> Evergreen.V57.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V56.Sprite.Triangle w3_x0 ->
            Evergreen.V57.Sprite.Triangle
                ((\w3_r1 ->
                    { a = migrate_Sprite_Vertex w3_r1.a
                    , b = migrate_Sprite_Vertex w3_r1.b
                    , c = migrate_Sprite_Vertex w3_r1.c
                    , color = migrate_Color_Color w3_r1.color
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    , tile = Maybe.map migrate_Sprite_Tile w3_r1.tile
                    , uvSpace = migrate_Sprite_UvSpace w3_r1.uvSpace
                    }
                 )
                    w3_x0
                )


migrate_TextInput_Style : Evergreen.V56.TextInput.Style -> Evergreen.V57.TextInput.Style
migrate_TextInput_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , masked = old.masked
    }


migrate_TextInputMultiline_Style : Evergreen.V56.TextInputMultiline.Style -> Evergreen.V57.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_NodeId : Evergreen.V56.Ui.NodeId -> Evergreen.V57.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V56.Ui.Padding -> Evergreen.V57.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V56.Ui.RowColumn -> Evergreen.V57.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = migrate_Coord_Coord old.cachedSize
    }


migrate_Ui_Style : Evergreen.V56.Ui.Style -> Evergreen.V57.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V56.Ui.NoBorderOrFill ->
            Evergreen.V57.Ui.NoBorderOrFill

        Evergreen.V56.Ui.BorderOnly w3_x0 ->
            Evergreen.V57.Ui.BorderOnly
                ((\w3_r1 -> { borderWidth = w3_r1.borderWidth, borderColor = migrate_Color_Color w3_r1.borderColor })
                    w3_x0
                )

        Evergreen.V56.Ui.FillOnly w3_x0 ->
            Evergreen.V57.Ui.FillOnly (migrate_Color_Color w3_x0)

        Evergreen.V56.Ui.BorderAndFill w3_x0 ->
            Evergreen.V57.Ui.BorderAndFill
                ((\w3_r1 ->
                    { borderWidth = w3_r1.borderWidth
                    , borderColor = migrate_Color_Color w3_r1.borderColor
                    , fillColor = migrate_Color_Color w3_r1.fillColor
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V57.Ui.BorderFillAndDots
                ((\w3_r1 ->
                    { borderWidth = w3_r1.borderWidth
                    , borderColor = migrate_Color_Color w3_r1.borderColor
                    , fillColor = migrate_Color_Color w3_r1.fillColor
                    , dotColor = migrate_Color_Color w3_r1.dotColor
                    }
                 )
                    w3_x0
                )


migrate_CodeEditor_Changes : Evergreen.V56.CodeEditor.Changes -> Evergreen.V57.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V56.CodeEditor.Step -> Evergreen.V57.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    }


migrate_TextInput_Click : Evergreen.V56.TextInput.Click -> Evergreen.V57.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_TextInput_State : Evergreen.V56.TextInput.State -> Evergreen.V57.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_VectorEditor_Node : Evergreen.V54.VectorEditor.Node -> Evergreen.V57.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_WebViewer_ImageState : Evergreen.V56.WebViewer.ImageState -> Evergreen.V57.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V56.WebViewer.ImageLoading ->
            Evergreen.V57.WebViewer.ImageLoading

        Evergreen.V56.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V57.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V56.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V57.WebViewer.ImageFailed w3_x0


migrate_AsciiCollab_Types_Bounds :
    Evergreen.V56.AsciiCollab.Types.Bounds old_unit
    -> Evergreen.V57.AsciiCollab.Types.Bounds new_unit
migrate_AsciiCollab_Types_Bounds old =
    case old of
        Evergreen.V56.AsciiCollab.Types.Bounds w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.Bounds
                ((\w3_r1 -> { min = migrate_Coord_Coord w3_r1.min, max = migrate_Coord_Coord w3_r1.max }) w3_x0)


migrate_AsciiCollab_Types_Grid : Evergreen.V56.AsciiCollab.Types.Grid -> Evergreen.V57.AsciiCollab.Types.Grid
migrate_AsciiCollab_Types_Grid old =
    case old of
        Evergreen.V56.AsciiCollab.Types.Grid w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.Grid (Dict.map (\_ -> migrate_AsciiCollab_Types_Cell) w3_x0)


migrate_AsciiCollab_Types_ClientChange :
    Evergreen.V56.AsciiCollab.Types.ClientChange
    -> Evergreen.V57.AsciiCollab.Types.ClientChange
migrate_AsciiCollab_Types_ClientChange old =
    case old of
        Evergreen.V56.AsciiCollab.Types.ViewBoundsChange w3_x0 w3_x1 ->
            Evergreen.V57.AsciiCollab.Types.ViewBoundsChange
                (migrate_AsciiCollab_Types_Bounds w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_AsciiCollab_Types_Cell w3_t2_1 ))
                    w3_x1
                )


migrate_AsciiCollab_Types_ServerChange :
    Evergreen.V56.AsciiCollab.Types.ServerChange
    -> Evergreen.V57.AsciiCollab.Types.ServerChange
migrate_AsciiCollab_Types_ServerChange old =
    case old of
        Evergreen.V56.AsciiCollab.Types.ServerGridChange w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.ServerGridChange (migrate_AsciiCollab_Types_GridChangeData w3_x0)

        Evergreen.V56.AsciiCollab.Types.ServerUndoPoint w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.ServerUndoPoint
                ((\w3_r1 -> { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, undoPoints = w3_r1.undoPoints })
                    w3_x0
                )

        Evergreen.V56.AsciiCollab.Types.ServerToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.ServerToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Image_Chunk : Evergreen.V29.Image.Chunk -> Evergreen.V57.Image.Chunk
migrate_Image_Chunk old =
    { hash = old.hash
    , pixels = old.pixels
    }


migrate_Sprite_Decoration : Evergreen.V56.Sprite.Decoration -> Evergreen.V57.Sprite.Decoration
migrate_Sprite_Decoration old =
    case old of
        Evergreen.V56.Sprite.Underline ->
            Evergreen.V57.Sprite.Underline

        Evergreen.V56.Sprite.Strikethrough ->
            Evergreen.V57.Sprite.Strikethrough


migrate_Sprite_Font : Evergreen.V56.Sprite.Font -> Evergreen.V57.Sprite.Font
migrate_Sprite_Font old =
    case old of
        Evergreen.V56.Sprite.Sans w3_x0 ->
            Evergreen.V57.Sprite.Sans (migrate_Sprite_Style w3_x0)

        Evergreen.V56.Sprite.Mono ->
            Evergreen.V57.Sprite.Mono


migrate_Sprite_Tile : Evergreen.V56.Sprite.Tile -> Evergreen.V57.Sprite.Tile
migrate_Sprite_Tile old =
    { left = old.left
    , top = old.top
    , width = old.width
    , height = old.height
    }


migrate_Sprite_UvSpace : Evergreen.V56.Sprite.UvSpace -> Evergreen.V57.Sprite.UvSpace
migrate_Sprite_UvSpace old =
    case old of
        Evergreen.V56.Sprite.AtlasPixels ->
            Evergreen.V57.Sprite.AtlasPixels

        Evergreen.V56.Sprite.InSprite w3_x0 ->
            Evergreen.V57.Sprite.InSprite (migrate_Sprites_Name w3_x0)

        Evergreen.V56.Sprite.InImage ->
            Evergreen.V57.Sprite.InImage

        Evergreen.V56.Sprite.InChunk w3_x0 ->
            Evergreen.V57.Sprite.InChunk (migrate_Image_Chunk w3_x0)

        Evergreen.V56.Sprite.InEmoji w3_x0 ->
            Evergreen.V57.Sprite.InEmoji w3_x0


migrate_Sprite_Vertex : Evergreen.V56.Sprite.Vertex -> Evergreen.V57.Sprite.Vertex
migrate_Sprite_Vertex old =
    { x = old.x
    , y = old.y
    , u = old.u
    , v = old.v
    }


migrate_CodeEditor_Change : Evergreen.V56.CodeEditor.Change -> Evergreen.V57.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V56.CodeEditor.Selection -> Evergreen.V57.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_WebViewer_Picture : Evergreen.V56.WebViewer.Picture -> Evergreen.V57.WebViewer.Picture
migrate_WebViewer_Picture old =
    migrate_WebViewer_Picture_Picture old


migrate_AsciiCollab_Types_Cell : Evergreen.V56.AsciiCollab.Types.Cell -> Evergreen.V57.AsciiCollab.Types.Cell
migrate_AsciiCollab_Types_Cell old =
    case old of
        Evergreen.V56.AsciiCollab.Types.Cell w3_x0 ->
            Evergreen.V57.AsciiCollab.Types.Cell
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
    Evergreen.V56.AsciiCollab.Types.GridChangeData
    -> Evergreen.V57.AsciiCollab.Types.GridChangeData
migrate_AsciiCollab_Types_GridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    , userId = migrate_AsciiCollab_Types_UserId old.userId
    }


migrate_Sprite_Style : Evergreen.V56.Sprite.Style -> Evergreen.V57.Sprite.Style
migrate_Sprite_Style old =
    case old of
        Evergreen.V56.Sprite.Regular ->
            Evergreen.V57.Sprite.Regular

        Evergreen.V56.Sprite.Bold ->
            Evergreen.V57.Sprite.Bold

        Evergreen.V56.Sprite.Italic ->
            Evergreen.V57.Sprite.Italic

        Evergreen.V56.Sprite.BoldItalic ->
            Evergreen.V57.Sprite.BoldItalic
