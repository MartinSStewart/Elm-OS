module Evergreen.Migrate.V56 exposing (migrate_WebViewer_Picture, model)

{-| How a Model saved by version 55 becomes one of version 56 (changed: AsciiCollab.Types.UiId, Code.Model, Code.Types.UiId, Email.Job, Email.Model, Email.Page, Email.Types.UiId, HackerNews.CommentsState, HackerNews.HackerNewsState, HackerNews.Model, HackerNews.Types.Post, HackerNews.Types.UiId, History.Types.UiId, Main.Model, MidiViewer.Model, MidiViewer.Types.UiId, ModelViewer.Types.UiId, Network.Types.UiId, Network.WifiState, Paint.Model, Paint.Types.UiId, Sprite.UvSpace, Sprites.Name, UiId.App, UiId.UiId, WebViewer.Mode, WebViewer.Model, WebViewer.Page, WebViewer.Types.UiId, Workers.Job; new: Audio.Source, Audio.SourceContents, Audio.SourceData, AudioFile.AudioFile, AudioFile.Format, Blogs.Blog, Blogs.BlogState, Blogs.BodyState, Blogs.CommentsState, Blogs.Content, Blogs.ListState, Blogs.Model, Blogs.Page, Blogs.PostState, Blogs.Types.Comment, Blogs.Types.Post, Blogs.Types.Source, Blogs.Types.UiId, Bluesky.Api.Author, Bluesky.Api.Card, Bluesky.Api.Entry, Bluesky.Api.Picture, Bluesky.Api.Post, Bluesky.Api.Profile, Bluesky.Api.Quote, Bluesky.Api.Screen, Bluesky.Api.Span, Bluesky.Model, Bluesky.PictureEntry, Bluesky.PictureState, Bluesky.Types.UiId, Bluesky.Visit, Bluesky.Waiting, Elmboy.APU, Elmboy.CPU, Elmboy.Cartridge, Elmboy.DutyCycle, Elmboy.GameBoy, Elmboy.GameBoyScreen, Elmboy.Joypad, Elmboy.MBC1BankingMode, Elmboy.MemoryBankController, Elmboy.Mode, Elmboy.NoiseChannel, Elmboy.PPU, Elmboy.PPUInterrupt, Elmboy.PulseChannel, Elmboy.RAM, Elmboy.Sprite, Elmboy.Timer, Elmboy.WaveChannel, Elmboy.WidthMode, Email.Message, Emoji.Part, GameBoy.Catalogue, GameBoy.CatalogueGame, GameBoy.Download, GameBoy.Game, GameBoy.Machine, GameBoy.Model, GameBoy.Playing, GameBoy.SoundChunk, GameBoy.Types.UiId, HackerNews.MorePosts, HackerNews.MorePostsState, HackerNews.PostPage, Lichess.Api.Account, Lichess.Api.Challenge, Lichess.Api.GameFull, Lichess.Api.GameState, Lichess.Api.GameSummary, Lichess.Api.Player, Lichess.Board.Drag, Lichess.Bot.Job, Lichess.Bot.Level, Lichess.Chess.Castling, Lichess.Chess.Move, Lichess.Chess.Piece, Lichess.Chess.PieceKind, Lichess.Chess.Position, Lichess.Chess.Side, Lichess.Computer.Clock, Lichess.Computer.Game, Lichess.Computer.Model, Lichess.Computer.Outcome, Lichess.Connection, Lichess.Game, Lichess.Model, Lichess.Sounds.Model, Lichess.Sounds.Seen, Lichess.Sounds.Sound, Lichess.Stream.Stream, Lichess.Types.ComputerId, Lichess.Types.UiId, Lichess.Waiting, Main.ScreenCapture, Map.Api.Place, Map.Marker, Map.Model, Map.Search, Map.Tile, Map.TileId, Map.TileState, Map.Types.UiId, MediaViewer.Item, MediaViewer.Model, MediaViewer.Types.UiId, Mp3.Info, Music.Archive.Album, Music.Archive.Track, Music.Download, Music.Model, Music.Playback, Music.Screen, Music.Song, Music.Types.UiId, PictureInfo.Format, PictureInfo.Info, PictureInfo.Location, PictureZoom.Model, PictureZoom.State, PictureZoom.Zoom, Reddit.Api.Comment, Reddit.Api.CommentRow, Reddit.Api.Listing, Reddit.Api.Picture, Reddit.Api.Post, Reddit.Api.Screen, Reddit.Api.Sort, Reddit.Model, Reddit.PictureEntry, Reddit.PictureState, Reddit.Types.UiId, Reddit.Visit, Reddit.Waiting, SavedPictures.Model, SavedPictures.Save, SavedPictures.SavedPicture, SavedPictures.State, Spreadsheet.Model, Spreadsheet.Types.UiId, StartupSound.Model, Syncthing.Address, Syncthing.Connection, Syncthing.Device, Syncthing.Download, Syncthing.Entry, Syncthing.FileState, Syncthing.Folder, Syncthing.Identity, Syncthing.Link, Syncthing.Model, Syncthing.Nearby, Syncthing.Opening, Syncthing.Protobuf.Long, Syncthing.Protocol.Block, Syncthing.Protocol.Incoming, Syncthing.Protocol.Version, Syncthing.Types.UiId, WebViewer.Sound, WebViewer.Types.Block, WebViewer.Types.Kind, WebViewer.Types.Span, WebViewer.Types.Style, WebViewer.Visit, Wikipedia.Address, Wikipedia.Api.SearchResult, Wikipedia.Model, Wikipedia.Page, Wikipedia.PageState, Wikipedia.Types.UiId; gone: Email.MessageState, Main.ScreenshotPreview, ScreenshotViewer.Model, ScreenshotViewer.Types.UiId, WebViewer.Block).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V56.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 56 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V29.About.Types, Evergreen.V36.BootInfo, Evergreen.V34.Brightness, Evergreen.V54.Button, Evergreen.V54.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V34.Code.Annotate, Evergreen.V37.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V29.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Id, Evergreen.V29.Compiler.Core.Index, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V29.Compiler.Core.TypeIds, Evergreen.V29.Compiler.Elm.ModuleName, Evergreen.V29.Compiler.Elm.Package, Evergreen.V54.Compiler.IR.Canonical, Evergreen.V54.Compiler.IR.Canonical.Interface, Evergreen.V54.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Binop, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V54.Compiler.Parse.Declaration, Evergreen.V29.Coord, Evergreen.V29.Data.Map, Evergreen.V51.DebugInfo.Types, Evergreen.V54.Display, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V29.ElmSyntax, Evergreen.V29.Email.Imap, Evergreen.V46.HostMessage, Evergreen.V29.Image, Evergreen.V29.ImageCache, Evergreen.V54.Install, Evergreen.V51.Install.Types, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V51.ModelViewer, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Wpa2Password, Evergreen.V52.NonemptyArray, Evergreen.V41.SoundVolume, Evergreen.V29.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V54.TypeCheck, Evergreen.V39.TypeCheck.Run, Evergreen.V54.Units, Evergreen.V54.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V55.VectorEditor.Types, Evergreen.V51.Weather.Types, Evergreen.V46.WebViewer.Picture.
A function of version 56 can still be called as `Evergreen.V56.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V29.Coord
import Evergreen.V29.Effect
import Evergreen.V29.News.Types
import Evergreen.V29.Sprites
import Evergreen.V46.Workers
import Evergreen.V51.AsciiCollab.Types
import Evergreen.V51.Email.Types
import Evergreen.V51.HackerNews.Types
import Evergreen.V51.History.Types
import Evergreen.V51.MidiViewer.Types
import Evergreen.V51.ModelViewer.Types
import Evergreen.V51.Network.Types
import Evergreen.V51.WebViewer
import Evergreen.V51.WebViewer.Types
import Evergreen.V53.Code.Types
import Evergreen.V54.AsciiCollab
import Evergreen.V54.AsciiCollab.LocalGrid
import Evergreen.V54.Code
import Evergreen.V54.CodeEditor.Declarations
import Evergreen.V54.CodeEditor.Document
import Evergreen.V54.Email
import Evergreen.V54.HackerNews
import Evergreen.V54.MidiViewer
import Evergreen.V54.Network
import Evergreen.V54.TextInput
import Evergreen.V54.TextInputMultiline
import Evergreen.V54.Weather
import Evergreen.V55.CodeEditor
import Evergreen.V55.Main
import Evergreen.V55.Paint
import Evergreen.V55.Paint.Types
import Evergreen.V55.Ui
import Evergreen.V55.UiId
import Evergreen.V56.AsciiCollab
import Evergreen.V56.AsciiCollab.LocalGrid
import Evergreen.V56.AsciiCollab.Types
import Evergreen.V56.Blogs
import Evergreen.V56.Bluesky
import Evergreen.V56.Code
import Evergreen.V56.Code.Types
import Evergreen.V56.CodeEditor
import Evergreen.V56.CodeEditor.Declarations
import Evergreen.V56.CodeEditor.Document
import Evergreen.V56.Effect
import Evergreen.V56.Email
import Evergreen.V56.Email.Types
import Evergreen.V56.GameBoy
import Evergreen.V56.HackerNews
import Evergreen.V56.HackerNews.Types
import Evergreen.V56.History.Types
import Evergreen.V56.Lichess
import Evergreen.V56.Main
import Evergreen.V56.Map
import Evergreen.V56.MediaViewer
import Evergreen.V56.MidiViewer
import Evergreen.V56.MidiViewer.Types
import Evergreen.V56.ModelViewer.Types
import Evergreen.V56.Music
import Evergreen.V56.Network
import Evergreen.V56.Network.Types
import Evergreen.V56.News.Types
import Evergreen.V56.Paint
import Evergreen.V56.Paint.Types
import Evergreen.V56.PictureZoom
import Evergreen.V56.Reddit
import Evergreen.V56.SavedPictures
import Evergreen.V56.Spreadsheet
import Evergreen.V56.Sprites
import Evergreen.V56.StartupSound
import Evergreen.V56.Syncthing
import Evergreen.V56.TextInput
import Evergreen.V56.TextInputMultiline
import Evergreen.V56.Ui
import Evergreen.V56.UiId
import Evergreen.V56.Weather
import Evergreen.V56.WebViewer
import Evergreen.V56.WebViewer.Types
import Evergreen.V56.Wikipedia
import Evergreen.V56.Workers
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V55.Main.Model -> Evergreen.V56.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V55.Main.Model -> Evergreen.V56.Main.Model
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
    , typeCheck = old.typeCheck
    , typeCheckSaved = old.typeCheckSaved
    , shift = old.shift
    , ctrl = old.ctrl
    , alt = old.alt
    , capsLock = old.capsLock
    , lastPressedKeys = old.lastPressedKeys
    , clipboard = old.clipboard
    , selectingText = old.selectingText
    , network = migrate_Network_Network old.network
    , weather = migrate_Weather_WeatherState old.weather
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
    , news = migrate_News_Types_NewsState old.news
    , hackerNews = migrate_HackerNews_Model old.hackerNews
    , email = migrate_Email_Model old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources })
            old.uiSourceMap
    , mediaViewer = Evergreen.V56.MediaViewer.init

    {- mediaViewer is new in version 56 -}
    , install = old.install
    , history = migrate_History_Types_Model old.history
    , modelViewer = old.modelViewer
    , midiViewer = migrate_MidiViewer_Model old.midiViewer
    , screenCapture = Nothing

    {- screenCapture is new in version 56 -}
    , media = []

    {- media is new in version 56 -}
    , savedPictures = Evergreen.V56.SavedPictures.init

    {- savedPictures is new in version 56 -}
    , pictureZoom = Evergreen.V56.PictureZoom.init

    {- pictureZoom is new in version 56 -}
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , startupSound = Evergreen.V56.StartupSound.init

    {- startupSound is new in version 56 -}
    , asyncJobs = SeqDict.map (\_ -> migrate_Workers_Job) old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    , lichess = Evergreen.V56.Lichess.init

    {- lichess is new in version 56 -}
    , bluesky = Evergreen.V56.Bluesky.init

    {- bluesky is new in version 56 -}
    , blogs = Evergreen.V56.Blogs.init

    {- blogs is new in version 56 -}
    , reddit = Evergreen.V56.Reddit.init

    {- reddit is new in version 56 -}
    , gameBoy = Evergreen.V56.GameBoy.init

    {- gameBoy is new in version 56 -}
    , map = Evergreen.V56.Map.init

    {- map is new in version 56 -}
    , wikipedia = Evergreen.V56.Wikipedia.init

    {- wikipedia is new in version 56 -}
    , music = Evergreen.V56.Music.init

    {- music is new in version 56 -}
    , spreadsheet = Evergreen.V56.Spreadsheet.init

    {- spreadsheet is new in version 56 -}
    , syncthing = Evergreen.V56.Syncthing.init

    {- syncthing is new in version 56 -}
    }


migrate_AsciiCollab_Model : Evergreen.V54.AsciiCollab.Model -> Evergreen.V56.AsciiCollab.Model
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


migrate_Code_Model : Evergreen.V54.Code.Model -> Evergreen.V56.Code.Model
migrate_Code_Model old =
    { local = old.local
    , module_ = old.module_
    , saved = old.saved
    , build = Maybe.map migrate_Code_Types_BuildStatus old.build
    , showErrors = old.showErrors
    , committing = old.committing
    , git = migrate_Code_Types_Git old.git
    , newApp = Nothing

    {- newApp is new in version 56 -}
    , finding = old.finding
    , back = List.map migrate_Code_Types_Place old.back
    , forward = List.map migrate_Code_Types_Place old.forward
    , lastPlace = Maybe.map migrate_Code_Types_Place old.lastPlace
    , moduleSearch = old.moduleSearch
    , lastShift = old.lastShift
    , lastKey = old.lastKey
    , usages = Maybe.map migrate_Code_Types_UsageList old.usages
    , actions = Maybe.map migrate_Code_Types_Actions old.actions
    , suggestion = old.suggestion
    , checkedOut = old.checkedOut
    , removed = old.removed
    }


migrate_Email_Model : Evergreen.V54.Email.Model -> Evergreen.V56.Email.Model
migrate_Email_Model old =
    { account = Maybe.map migrate_Email_Account old.account
    , inbox = List.map migrate_Email_Summary old.inbox
    , total = 0

    {- total is new in version 56 -}
    , read = Dict.empty

    {- read is new in version 56 -}
    , page = migrate_Email_Page old.page
    , session = Maybe.map migrate_Email_Session old.session
    , sessionCount = old.sessionCount
    , listDue = False

    {- listDue is new in version 56 -}
    , error = old.error
    }


migrate_HackerNews_Model : Evergreen.V54.HackerNews.Model -> Evergreen.V56.HackerNews.Model
migrate_HackerNews_Model old =
    { data = migrate_HackerNews_HackerNewsState old.data
    , morePosts = Evergreen.V56.HackerNews.firstPage

    {- morePosts is new in version 56 -}
    , page = migrate_HackerNews_Page old.page
    , comments =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_HackerNews_Types_PostId w3_p1_k
                    , (\w3_r2 -> { opened = w3_r2.opened, state = migrate_HackerNews_CommentsState w3_r2.state })
                        w3_p1_v
                    )
                )
                (SeqDict.toList old.comments)
            )
    , openCount = old.openCount
    }


migrate_History_Types_Model : Evergreen.V51.History.Types.Model -> Evergreen.V56.History.Types.Model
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


migrate_Main_PowerAction : Evergreen.V55.Main.PowerAction -> Evergreen.V56.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V55.Main.PowerOff ->
            Evergreen.V56.Main.PowerOff

        Evergreen.V55.Main.Restart ->
            Evergreen.V56.Main.Restart


migrate_MidiViewer_Model : Evergreen.V54.MidiViewer.Model -> Evergreen.V56.MidiViewer.Model
migrate_MidiViewer_Model old =
    { devices = List.map migrate_MidiViewer_Types_Device old.devices
    , parsers = old.parsers
    , held = List.map migrate_MidiViewer_HeldNote old.held
    , played = List.map migrate_MidiViewer_PlayedNote old.played
    , lastEvent = old.lastEvent
    , lastBytes = old.lastBytes
    , song = Maybe.map migrate_MidiViewer_Song old.song
    , muted = old.muted
    , tempoPercent = old.tempoPercent
    , delayMs = old.delayMs
    , seeking = False

    {- seeking is new in version 56 -}
    , browser = Maybe.map migrate_MidiViewer_Browser old.browser
    }


migrate_Network_Network : Evergreen.V54.Network.Network -> Evergreen.V56.Network.Network
migrate_Network_Network old =
    { wifiDevice = migrate_Network_WifiDevice old.wifiDevice
    , networks = List.map migrate_Network_WifiNetwork old.networks
    , scanning = old.scanning
    , wifiStatus = migrate_Network_WifiStatus old.wifiStatus
    , wired = List.map migrate_Network_WiredLink old.wired
    , selected = Maybe.map migrate_Network_WifiNetwork old.selected
    , savedWifiPasswords =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_Network_Types_Ssid w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.savedWifiPasswords)
            )
    , showPassword = old.showPassword
    }


migrate_News_Types_NewsState : Evergreen.V29.News.Types.NewsState -> Evergreen.V56.News.Types.NewsState
migrate_News_Types_NewsState old =
    case old of
        Evergreen.V29.News.Types.NewsNotRequested ->
            Evergreen.V56.News.Types.NewsNotRequested

        Evergreen.V29.News.Types.LoadingNews w3_x0 ->
            Evergreen.V56.News.Types.LoadingNews (Maybe.map (List.map migrate_News_Types_Day) w3_x0)

        Evergreen.V29.News.Types.LoadedNews w3_x0 ->
            Evergreen.V56.News.Types.LoadedNews (List.map migrate_News_Types_Day w3_x0)

        Evergreen.V29.News.Types.NewsFailed w3_x0 ->
            Evergreen.V56.News.Types.NewsFailed (migrate_Effect_HttpError w3_x0)


migrate_Paint_Model : Evergreen.V55.Paint.Model -> Evergreen.V56.Paint.Model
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
    , deleting = Nothing

    {- deleting is new in version 56 -}
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_Ui_LazyCache : Evergreen.V55.Ui.LazyCache old_id -> Evergreen.V56.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V56.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V55.Ui.Model old_id -> Evergreen.V56.Ui.Model new_id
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


migrate_Ui_Source : Evergreen.V55.Ui.Source -> Evergreen.V56.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V55.UiId.App -> Evergreen.V56.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V55.UiId.AboutApp ->
            Evergreen.V56.UiId.AboutApp

        Evergreen.V55.UiId.NewsApp ->
            Evergreen.V56.UiId.NewsApp

        Evergreen.V55.UiId.HackerNewsApp ->
            Evergreen.V56.UiId.HackerNewsApp

        Evergreen.V55.UiId.EmailApp ->
            Evergreen.V56.UiId.EmailApp

        Evergreen.V55.UiId.WebViewerApp ->
            Evergreen.V56.UiId.WebViewerApp

        Evergreen.V55.UiId.AsciiCollabApp ->
            Evergreen.V56.UiId.AsciiCollabApp

        Evergreen.V55.UiId.CalculatorApp ->
            Evergreen.V56.UiId.CalculatorApp

        Evergreen.V55.UiId.TicTacToeApp ->
            Evergreen.V56.UiId.TicTacToeApp

        Evergreen.V55.UiId.PaintApp ->
            Evergreen.V56.UiId.PaintApp

        Evergreen.V55.UiId.VectorEditorApp ->
            Evergreen.V56.UiId.VectorEditorApp

        Evergreen.V55.UiId.EditorApp ->
            Evergreen.V56.UiId.EditorApp

        Evergreen.V55.UiId.CodeApp ->
            Evergreen.V56.UiId.CodeApp

        Evergreen.V55.UiId.ScreenshotViewerApp ->
            Evergreen.V56.UiId.MediaViewerApp

        {- ScreenshotViewerApp is gone in version 56 -}
        Evergreen.V55.UiId.InstallApp ->
            Evergreen.V56.UiId.InstallApp

        Evergreen.V55.UiId.HistoryApp ->
            Evergreen.V56.UiId.HistoryApp

        Evergreen.V55.UiId.ModelViewerApp ->
            Evergreen.V56.UiId.ModelViewerApp

        Evergreen.V55.UiId.MidiViewerApp ->
            Evergreen.V56.UiId.MidiViewerApp

        Evergreen.V55.UiId.DebugApp ->
            Evergreen.V56.UiId.DebugApp

        Evergreen.V55.UiId.NetworkApp ->
            Evergreen.V56.UiId.NetworkApp

        Evergreen.V55.UiId.WeatherApp ->
            Evergreen.V56.UiId.WeatherApp


migrate_UiId_UiId : Evergreen.V55.UiId.UiId -> Evergreen.V56.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V55.UiId.DebugInfo w3_x0 ->
            Evergreen.V56.UiId.DebugInfo w3_x0

        Evergreen.V55.UiId.Editor w3_x0 ->
            Evergreen.V56.UiId.Editor w3_x0

        Evergreen.V55.UiId.Weather w3_x0 ->
            Evergreen.V56.UiId.Weather w3_x0

        Evergreen.V55.UiId.PowerOffButton ->
            Evergreen.V56.UiId.PowerOffButton

        Evergreen.V55.UiId.RestartButton ->
            Evergreen.V56.UiId.RestartButton

        Evergreen.V55.UiId.ConfirmPowerButton ->
            Evergreen.V56.UiId.ConfirmPowerButton

        Evergreen.V55.UiId.CancelPowerButton ->
            Evergreen.V56.UiId.CancelPowerButton

        Evergreen.V55.UiId.RetryJobButton w3_x0 ->
            Evergreen.V56.UiId.RetryJobButton w3_x0

        Evergreen.V55.UiId.StopJobButton w3_x0 ->
            Evergreen.V56.UiId.StopJobButton w3_x0

        Evergreen.V55.UiId.BrightnessDownButton ->
            Evergreen.V56.UiId.BrightnessDownButton

        Evergreen.V55.UiId.BrightnessUpButton ->
            Evergreen.V56.UiId.BrightnessUpButton

        Evergreen.V55.UiId.VolumeDownButton ->
            Evergreen.V56.UiId.VolumeDownButton

        Evergreen.V55.UiId.VolumeUpButton ->
            Evergreen.V56.UiId.VolumeUpButton

        Evergreen.V55.UiId.MuteButton ->
            Evergreen.V56.UiId.MuteButton

        Evergreen.V55.UiId.TestSoundButton ->
            Evergreen.V56.UiId.TestSoundButton

        Evergreen.V55.UiId.Network w3_x0 ->
            Evergreen.V56.UiId.Network (migrate_Network_Types_UiId w3_x0)

        Evergreen.V55.UiId.Calculator w3_x0 ->
            Evergreen.V56.UiId.Calculator w3_x0

        Evergreen.V55.UiId.TicTacToe w3_x0 ->
            Evergreen.V56.UiId.TicTacToe w3_x0

        Evergreen.V55.UiId.Paint w3_x0 ->
            Evergreen.V56.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V55.UiId.Code w3_x0 ->
            Evergreen.V56.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V55.UiId.News w3_x0 ->
            Evergreen.V56.UiId.News (migrate_News_Types_UiId w3_x0)

        Evergreen.V55.UiId.HackerNews w3_x0 ->
            Evergreen.V56.UiId.HackerNews (migrate_HackerNews_Types_UiId w3_x0)

        Evergreen.V55.UiId.AsciiCollab w3_x0 ->
            Evergreen.V56.UiId.AsciiCollab (migrate_AsciiCollab_Types_UiId w3_x0)

        Evergreen.V55.UiId.Email w3_x0 ->
            Evergreen.V56.UiId.Email (migrate_Email_Types_UiId w3_x0)

        Evergreen.V55.UiId.WebViewer w3_x0 ->
            Evergreen.V56.UiId.WebViewer (migrate_WebViewer_Types_UiId w3_x0)

        Evergreen.V55.UiId.ScreenshotViewer w3_x0 ->
            Evergreen.V56.UiId.DummyId

        {- ScreenshotViewer is gone in version 56 -}
        Evergreen.V55.UiId.Install w3_x0 ->
            Evergreen.V56.UiId.Install w3_x0

        Evergreen.V55.UiId.History w3_x0 ->
            Evergreen.V56.UiId.History (migrate_History_Types_UiId w3_x0)

        Evergreen.V55.UiId.ModelViewer w3_x0 ->
            Evergreen.V56.UiId.ModelViewer (migrate_ModelViewer_Types_UiId w3_x0)

        Evergreen.V55.UiId.MidiViewer w3_x0 ->
            Evergreen.V56.UiId.MidiViewer (migrate_MidiViewer_Types_UiId w3_x0)

        Evergreen.V55.UiId.VectorEditor w3_x0 ->
            Evergreen.V56.UiId.VectorEditor w3_x0

        Evergreen.V55.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V56.UiId.UiSourceMapLine w3_x0

        Evergreen.V55.UiId.Lazy w3_x0 ->
            Evergreen.V56.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V55.UiId.AppListOverlay ->
            Evergreen.V56.UiId.AppListOverlay

        Evergreen.V55.UiId.AppListStart w3_x0 ->
            Evergreen.V56.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V55.UiId.DummyId ->
            Evergreen.V56.UiId.DummyId

        Evergreen.V55.UiId.CloseApp w3_x0 ->
            Evergreen.V56.UiId.CloseApp (migrate_UiId_App w3_x0)


migrate_Weather_WeatherState : Evergreen.V54.Weather.WeatherState -> Evergreen.V56.Weather.WeatherState
migrate_Weather_WeatherState old =
    case old of
        Evergreen.V54.Weather.NoWeather ->
            Evergreen.V56.Weather.NoWeather

        Evergreen.V54.Weather.FindingPlace ->
            Evergreen.V56.Weather.FindingPlace

        Evergreen.V54.Weather.LoadingForecast w3_x0 ->
            Evergreen.V56.Weather.LoadingForecast (migrate_Weather_Place w3_x0)

        Evergreen.V54.Weather.GotWeather w3_x0 w3_x1 ->
            Evergreen.V56.Weather.GotWeather (migrate_Weather_Place w3_x0) (migrate_Weather_Forecast w3_x1)

        Evergreen.V54.Weather.WeatherFailed w3_x0 ->
            Evergreen.V56.Weather.WeatherFailed (migrate_Effect_HttpError w3_x0)


migrate_WebViewer_Model : Evergreen.V51.WebViewer.Model -> Evergreen.V56.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = 0

    {- number is new in version 56 -}
    , back = []

    {- back is new in version 56 -}
    , forward = []

    {- forward is new in version 56 -}
    , requestCount = old.requestCount
    }


migrate_Workers_Job : Evergreen.V46.Workers.Job -> Evergreen.V56.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V46.Workers.SelfTest w3_x0 ->
            Evergreen.V56.Workers.SelfTest w3_x0

        Evergreen.V46.Workers.TypeCheck w3_x0 ->
            Evergreen.V56.Workers.TypeCheck w3_x0

        Evergreen.V46.Workers.DecodePicture w3_x0 ->
            Evergreen.V56.Workers.DecodePicture 0 w3_x0



{- DecodePicture's arguments changed in version 56 -}


migrate_AsciiCollab_Connection : Evergreen.V54.AsciiCollab.Connection -> Evergreen.V56.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V54.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V56.AsciiCollab.Disconnected w3_x0

        Evergreen.V54.AsciiCollab.WaitingForId ->
            Evergreen.V56.AsciiCollab.WaitingForId

        Evergreen.V54.AsciiCollab.Connecting ->
            Evergreen.V56.AsciiCollab.Connecting

        Evergreen.V54.AsciiCollab.Connected ->
            Evergreen.V56.AsciiCollab.Connected


migrate_AsciiCollab_State : Evergreen.V54.AsciiCollab.State -> Evergreen.V56.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V54.AsciiCollab.NotLoaded ->
            Evergreen.V56.AsciiCollab.NotLoaded

        Evergreen.V54.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V56.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_AsciiCollab_Types_LocalChange :
    Evergreen.V51.AsciiCollab.Types.LocalChange
    -> Evergreen.V56.AsciiCollab.Types.LocalChange
migrate_AsciiCollab_Types_LocalChange old =
    case old of
        Evergreen.V51.AsciiCollab.Types.LocalGridChange w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.LocalGridChange (migrate_AsciiCollab_Types_LocalGridChangeData w3_x0)

        Evergreen.V51.AsciiCollab.Types.LocalUndo ->
            Evergreen.V56.AsciiCollab.Types.LocalUndo

        Evergreen.V51.AsciiCollab.Types.LocalRedo ->
            Evergreen.V56.AsciiCollab.Types.LocalRedo

        Evergreen.V51.AsciiCollab.Types.LocalAddUndo ->
            Evergreen.V56.AsciiCollab.Types.LocalAddUndo

        Evergreen.V51.AsciiCollab.Types.LocalHideUser w3_x0 w3_x1 ->
            Evergreen.V56.AsciiCollab.Types.LocalHideUser
                (migrate_AsciiCollab_Types_UserId w3_x0)
                (migrate_Coord_Coord w3_x1)

        Evergreen.V51.AsciiCollab.Types.LocalUnhideUser w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.LocalUnhideUser (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V51.AsciiCollab.Types.LocalToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.LocalToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Coord_Coord : Evergreen.V29.Coord.Coord old_units -> Evergreen.V29.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_Code_Types_Actions : Evergreen.V53.Code.Types.Actions -> Evergreen.V56.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V53.Code.Types.BuildStatus -> Evergreen.V56.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V53.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V56.Code.Types.BuildRunning w3_x0

        Evergreen.V53.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V56.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V53.Code.Types.Built w3_x0 ->
            Evergreen.V56.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V53.Code.Types.Git -> Evergreen.V56.Code.Types.Git
migrate_Code_Types_Git old =
    { base = old.base
    , branch = old.branch
    , from = old.from
    , pushed = old.pushed
    , status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Place : Evergreen.V53.Code.Types.Place -> Evergreen.V56.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_UsageList : Evergreen.V53.Code.Types.UsageList -> Evergreen.V56.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Email_Account : Evergreen.V54.Email.Account -> Evergreen.V56.Email.Account
migrate_Email_Account old =
    { server = old.server
    , address = old.address
    , password = old.password
    }


migrate_Email_Page : Evergreen.V54.Email.Page -> Evergreen.V56.Email.Page
migrate_Email_Page old =
    case old of
        Evergreen.V54.Email.InboxPage ->
            Evergreen.V56.Email.InboxPage

        Evergreen.V54.Email.MessagePage w3_x0 ->
            Evergreen.V56.Email.MessagePage
                ((\w3_r1 ->
                    { uid = w3_r1.uid
                    , failed = Nothing

                    {- failed is new in version 56 -}
                    }
                 )
                    w3_x0
                )


migrate_Email_Session : Evergreen.V54.Email.Session -> Evergreen.V56.Email.Session
migrate_Email_Session old =
    { id = old.id
    , job = migrate_Email_Job old.job
    , stage = migrate_Email_Stage old.stage
    , buffer = old.buffer
    , exists = old.exists
    , results = old.results
    , startedAt = old.startedAt
    }


migrate_Email_Summary : Evergreen.V54.Email.Summary -> Evergreen.V56.Email.Summary
migrate_Email_Summary old =
    { uid = old.uid
    , from = old.from
    , subject = old.subject
    , date = old.date
    , seen = old.seen
    }


migrate_HackerNews_CommentsState : Evergreen.V54.HackerNews.CommentsState -> Evergreen.V56.HackerNews.CommentsState
migrate_HackerNews_CommentsState old =
    case old of
        Evergreen.V54.HackerNews.CommentsLoading ->
            Evergreen.V56.HackerNews.CommentsLoading

        Evergreen.V54.HackerNews.CommentsLoaded w3_x0 ->
            Evergreen.V56.HackerNews.CommentsLoaded
                { post = Nothing
                , text = []
                , comments = []
                }

        Evergreen.V54.HackerNews.CommentsLoadFailed w3_x0 ->
            Evergreen.V56.HackerNews.CommentsLoadFailed (migrate_Effect_HttpError w3_x0)


migrate_HackerNews_HackerNewsState :
    Evergreen.V54.HackerNews.HackerNewsState
    -> Evergreen.V56.HackerNews.HackerNewsState
migrate_HackerNews_HackerNewsState old =
    case old of
        Evergreen.V54.HackerNews.NotLoading ->
            Evergreen.V56.HackerNews.NotLoading

        Evergreen.V54.HackerNews.Loading w3_x0 ->
            Evergreen.V56.HackerNews.Loading Nothing

        Evergreen.V54.HackerNews.Loaded w3_x0 ->
            Evergreen.V56.HackerNews.Loaded []

        Evergreen.V54.HackerNews.LoadFailed w3_x0 ->
            Evergreen.V56.HackerNews.NotLoading



{- LoadFailed's arguments changed in version 56 -}


migrate_HackerNews_Page : Evergreen.V54.HackerNews.Page -> Evergreen.V56.HackerNews.Page
migrate_HackerNews_Page old =
    case old of
        Evergreen.V54.HackerNews.PostsPage ->
            Evergreen.V56.HackerNews.PostsPage

        Evergreen.V54.HackerNews.CommentsPage w3_x0 w3_x1 ->
            Evergreen.V56.HackerNews.CommentsPage (migrate_HackerNews_Types_PostId w3_x0) w3_x1


migrate_HackerNews_Types_PostId : Evergreen.V51.HackerNews.Types.PostId -> Evergreen.V56.HackerNews.Types.PostId
migrate_HackerNews_Types_PostId old =
    case old of
        Evergreen.V51.HackerNews.Types.PostId w3_x0 ->
            Evergreen.V56.HackerNews.Types.PostId w3_x0


migrate_History_Types_Checkout : Evergreen.V51.History.Types.Checkout -> Evergreen.V56.History.Types.Checkout
migrate_History_Types_Checkout old =
    { sha = old.sha
    , generation = old.generation
    , todo = old.todo
    , waiting = old.waiting
    , files = old.files
    , error = old.error
    }


migrate_History_Types_Commit : Evergreen.V51.History.Types.Commit -> Evergreen.V56.History.Types.Commit
migrate_History_Types_Commit old =
    { sha = old.sha
    , parents = old.parents
    , subject = old.subject
    , description = old.description
    , author = old.author
    , time = old.time
    }


migrate_History_Types_Detail : Evergreen.V51.History.Types.Detail -> Evergreen.V56.History.Types.Detail
migrate_History_Types_Detail old =
    case old of
        Evergreen.V51.History.Types.DetailLoading ->
            Evergreen.V56.History.Types.DetailLoading

        Evergreen.V51.History.Types.DetailFailed w3_x0 ->
            Evergreen.V56.History.Types.DetailFailed w3_x0

        Evergreen.V51.History.Types.DetailFiles w3_x0 ->
            Evergreen.V56.History.Types.DetailFiles (List.map migrate_History_Types_FileChange w3_x0)


migrate_History_Types_Head : Evergreen.V51.History.Types.Head -> Evergreen.V56.History.Types.Head
migrate_History_Types_Head old =
    { name = old.name
    , sha = old.sha
    }


migrate_MidiViewer_Browser : Evergreen.V54.MidiViewer.Browser -> Evergreen.V56.MidiViewer.Browser
migrate_MidiViewer_Browser old =
    { path = old.path
    , entries = old.entries
    , problem = old.problem
    }


migrate_MidiViewer_HeldNote : Evergreen.V54.MidiViewer.HeldNote -> Evergreen.V56.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V54.MidiViewer.PlayedNote -> Evergreen.V56.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V54.MidiViewer.Song -> Evergreen.V56.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = old.song
    , position = old.position
    , playingSince = old.playingSince
    , tempoPercent = old.tempoPercent
    , startPoint = old.startPoint
    }


migrate_MidiViewer_Types_Device : Evergreen.V51.MidiViewer.Types.Device -> Evergreen.V56.MidiViewer.Types.Device
migrate_MidiViewer_Types_Device old =
    { id = old.id
    , name = old.name
    }


migrate_Network_WifiDevice : Evergreen.V54.Network.WifiDevice -> Evergreen.V56.Network.WifiDevice
migrate_Network_WifiDevice old =
    case old of
        Evergreen.V54.Network.Unknown ->
            Evergreen.V56.Network.Unknown

        Evergreen.V54.Network.NoCard ->
            Evergreen.V56.Network.NoCard

        Evergreen.V54.Network.Card w3_x0 ->
            Evergreen.V56.Network.Card w3_x0


migrate_Network_WifiNetwork : Evergreen.V54.Network.WifiNetwork -> Evergreen.V56.Network.WifiNetwork
migrate_Network_WifiNetwork old =
    { ssid = migrate_Network_Types_Ssid old.ssid
    , signal = old.signal
    , security = migrate_Network_WifiSecurity old.security
    }


migrate_Network_WifiStatus : Evergreen.V54.Network.WifiStatus -> Evergreen.V56.Network.WifiStatus
migrate_Network_WifiStatus old =
    { state = migrate_Network_WifiState old.state
    , ssid = migrate_Network_Types_Ssid old.ssid
    , ip = old.ip
    , error = old.error
    }


migrate_Network_WiredLink : Evergreen.V54.Network.WiredLink -> Evergreen.V56.Network.WiredLink
migrate_Network_WiredLink old =
    { name = old.name
    , state = migrate_Network_WiredState old.state
    , ip = old.ip
    }


migrate_Network_Types_Ssid : Evergreen.V51.Network.Types.Ssid -> Evergreen.V56.Network.Types.Ssid
migrate_Network_Types_Ssid old =
    case old of
        Evergreen.V51.Network.Types.Ssid w3_x0 ->
            Evergreen.V56.Network.Types.Ssid w3_x0


migrate_Effect_HttpError : Evergreen.V29.Effect.HttpError -> Evergreen.V56.Effect.HttpError
migrate_Effect_HttpError old =
    case old of
        Evergreen.V29.Effect.BadUrl w3_x0 ->
            Evergreen.V56.Effect.BadUrl w3_x0

        Evergreen.V29.Effect.Timeout ->
            Evergreen.V56.Effect.Timeout

        Evergreen.V29.Effect.NetworkError w3_x0 ->
            Evergreen.V56.Effect.NetworkError w3_x0

        Evergreen.V29.Effect.Interrupted ->
            Evergreen.V56.Effect.Interrupted

        Evergreen.V29.Effect.BadBody w3_x0 ->
            Evergreen.V56.Effect.BadBody w3_x0

        Evergreen.V29.Effect.FailedToDecodeBody w3_x0 ->
            Evergreen.V56.Effect.FailedToDecodeBody w3_x0


migrate_News_Types_Day : Evergreen.V29.News.Types.Day -> Evergreen.V56.News.Types.Day
migrate_News_Types_Day old =
    { date = old.date
    , topics = List.map migrate_News_Types_Topic old.topics
    }


migrate_Paint_Canvas : Evergreen.V55.Paint.Canvas -> Evergreen.V56.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V55.Paint.Saved -> Evergreen.V56.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V55.Paint.Stroke -> Evergreen.V56.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V55.Paint.Types.Space -> Evergreen.V56.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V55.Paint.Types.Rgb ->
            Evergreen.V56.Paint.Types.Rgb

        Evergreen.V55.Paint.Types.Hsl ->
            Evergreen.V56.Paint.Types.Hsl

        Evergreen.V55.Paint.Types.Hsv ->
            Evergreen.V56.Paint.Types.Hsv

        Evergreen.V55.Paint.Types.Lab ->
            Evergreen.V56.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V55.Paint.Types.Tool -> Evergreen.V56.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V55.Paint.Types.Pen ->
            Evergreen.V56.Paint.Types.Pen

        Evergreen.V55.Paint.Types.Fill ->
            Evergreen.V56.Paint.Types.Fill


migrate_Ui_ElementState : Evergreen.V55.Ui.ElementState -> Evergreen.V56.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V55.Ui.TextInputState w3_x0 ->
            Evergreen.V56.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V55.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V56.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V55.Ui.CodeEditorState w3_x0 ->
            Evergreen.V56.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V55.Ui.ViewportState w3_x0 ->
            Evergreen.V56.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V55.Ui.ButtonState w3_x0 ->
            Evergreen.V56.Ui.ButtonState w3_x0


migrate_AsciiCollab_Types_UiId : Evergreen.V51.AsciiCollab.Types.UiId -> Evergreen.V56.AsciiCollab.Types.UiId
migrate_AsciiCollab_Types_UiId old =
    case old of
        Evergreen.V51.AsciiCollab.Types.GridArea ->
            Evergreen.V56.AsciiCollab.Types.GridArea


migrate_Code_Types_UiId : Evergreen.V53.Code.Types.UiId -> Evergreen.V56.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V53.Code.Types.Window ->
            Evergreen.V56.Code.Types.Window

        Evergreen.V53.Code.Types.Input ->
            Evergreen.V56.Code.Types.Input

        Evergreen.V53.Code.Types.ModulesViewport ->
            Evergreen.V56.Code.Types.ModulesViewport

        Evergreen.V53.Code.Types.ModuleSearchInput ->
            Evergreen.V56.Code.Types.ModuleSearchInput

        Evergreen.V53.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V56.Code.Types.ModuleButton w3_x0

        Evergreen.V53.Code.Types.SaveButton ->
            Evergreen.V56.Code.Types.SaveButton

        Evergreen.V53.Code.Types.RevertButton ->
            Evergreen.V56.Code.Types.RevertButton

        Evergreen.V53.Code.Types.BuildButton ->
            Evergreen.V56.Code.Types.BuildButton

        Evergreen.V53.Code.Types.DeployedButton ->
            Evergreen.V56.Code.Types.DeployedButton

        Evergreen.V53.Code.Types.ErrorsCloseButton ->
            Evergreen.V56.Code.Types.ErrorsCloseButton

        Evergreen.V53.Code.Types.ErrorsViewport ->
            Evergreen.V56.Code.Types.ErrorsViewport

        Evergreen.V53.Code.Types.CommitButton ->
            Evergreen.V56.Code.Types.CommitButton

        Evergreen.V53.Code.Types.CommitCloseButton ->
            Evergreen.V56.Code.Types.CommitCloseButton

        Evergreen.V53.Code.Types.CommitViewport ->
            Evergreen.V56.Code.Types.CommitViewport

        Evergreen.V53.Code.Types.TokenInput ->
            Evergreen.V56.Code.Types.TokenInput

        Evergreen.V53.Code.Types.MessageInput ->
            Evergreen.V56.Code.Types.MessageInput

        Evergreen.V53.Code.Types.PushButton ->
            Evergreen.V56.Code.Types.PushButton

        Evergreen.V53.Code.Types.FindInput ->
            Evergreen.V56.Code.Types.FindInput

        Evergreen.V53.Code.Types.ReplaceInput ->
            Evergreen.V56.Code.Types.ReplaceInput

        Evergreen.V53.Code.Types.FindPreviousButton ->
            Evergreen.V56.Code.Types.FindPreviousButton

        Evergreen.V53.Code.Types.FindNextButton ->
            Evergreen.V56.Code.Types.FindNextButton

        Evergreen.V53.Code.Types.ReplaceButton ->
            Evergreen.V56.Code.Types.ReplaceButton

        Evergreen.V53.Code.Types.ReplaceAllButton ->
            Evergreen.V56.Code.Types.ReplaceAllButton

        Evergreen.V53.Code.Types.FindCloseButton ->
            Evergreen.V56.Code.Types.FindCloseButton

        Evergreen.V53.Code.Types.UsagesViewport ->
            Evergreen.V56.Code.Types.UsagesViewport

        Evergreen.V53.Code.Types.UsageButton w3_x0 ->
            Evergreen.V56.Code.Types.UsageButton w3_x0

        Evergreen.V53.Code.Types.UsagesCloseButton ->
            Evergreen.V56.Code.Types.UsagesCloseButton

        Evergreen.V53.Code.Types.ProblemsViewport ->
            Evergreen.V56.Code.Types.ProblemsViewport

        Evergreen.V53.Code.Types.ActionButton w3_x0 ->
            Evergreen.V56.Code.Types.ActionButton w3_x0

        Evergreen.V53.Code.Types.MoveTargetInput ->
            Evergreen.V56.Code.Types.MoveTargetInput

        Evergreen.V53.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V56.Code.Types.MoveTargetButton w3_x0

        Evergreen.V53.Code.Types.RenameInput ->
            Evergreen.V56.Code.Types.RenameInput


migrate_Email_Types_UiId : Evergreen.V51.Email.Types.UiId -> Evergreen.V56.Email.Types.UiId
migrate_Email_Types_UiId old =
    case old of
        Evergreen.V51.Email.Types.InputField w3_x0 ->
            Evergreen.V56.Email.Types.InputField (migrate_Email_Types_Field w3_x0)

        Evergreen.V51.Email.Types.LinkButton ->
            Evergreen.V56.Email.Types.LinkButton

        Evergreen.V51.Email.Types.RefreshButton ->
            Evergreen.V56.Email.Types.RefreshButton

        Evergreen.V51.Email.Types.SignOutButton ->
            Evergreen.V56.Email.Types.SignOutButton

        Evergreen.V51.Email.Types.BackButton ->
            Evergreen.V56.Email.Types.BackButton

        Evergreen.V51.Email.Types.MessageButton w3_x0 ->
            Evergreen.V56.Email.Types.MessageButton w3_x0

        Evergreen.V51.Email.Types.ListViewport ->
            Evergreen.V56.Email.Types.ListViewport

        Evergreen.V51.Email.Types.MessageViewport ->
            Evergreen.V56.Email.Types.ListViewport



{- MessageViewport's arguments changed in version 56 -}


migrate_HackerNews_Types_UiId : Evergreen.V51.HackerNews.Types.UiId -> Evergreen.V56.HackerNews.Types.UiId
migrate_HackerNews_Types_UiId old =
    case old of
        Evergreen.V51.HackerNews.Types.PostButton w3_x0 ->
            Evergreen.V56.HackerNews.Types.PostButton (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V51.HackerNews.Types.PostsViewport ->
            Evergreen.V56.HackerNews.Types.PostsViewport

        Evergreen.V51.HackerNews.Types.CommentsViewport w3_x0 ->
            Evergreen.V56.HackerNews.Types.CommentsViewport (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V51.HackerNews.Types.BackButton ->
            Evergreen.V56.HackerNews.Types.BackButton

        Evergreen.V51.HackerNews.Types.CommentToggle w3_x0 ->
            Evergreen.V56.HackerNews.Types.CommentToggle w3_x0

        Evergreen.V51.HackerNews.Types.CommentLink ->
            Evergreen.V56.HackerNews.Types.CommentLink


migrate_History_Types_UiId : Evergreen.V51.History.Types.UiId -> Evergreen.V56.History.Types.UiId
migrate_History_Types_UiId old =
    case old of
        Evergreen.V51.History.Types.RefreshButton ->
            Evergreen.V56.History.Types.RefreshButton

        Evergreen.V51.History.Types.PullButton ->
            Evergreen.V56.History.Types.PullButton

        Evergreen.V51.History.Types.ListViewport ->
            Evergreen.V56.History.Types.ListViewport

        Evergreen.V51.History.Types.RowButton w3_x0 ->
            Evergreen.V56.History.Types.RowButton w3_x0

        Evergreen.V51.History.Types.CheckoutButton w3_x0 ->
            Evergreen.V56.History.Types.CheckoutButton w3_x0

        Evergreen.V51.History.Types.DetailViewport ->
            Evergreen.V56.History.Types.DetailViewport


migrate_MidiViewer_Types_UiId : Evergreen.V51.MidiViewer.Types.UiId -> Evergreen.V56.MidiViewer.Types.UiId
migrate_MidiViewer_Types_UiId old =
    case old of
        Evergreen.V51.MidiViewer.Types.ClearButton ->
            Evergreen.V56.MidiViewer.Types.ClearButton

        Evergreen.V51.MidiViewer.Types.PlayButton ->
            Evergreen.V56.MidiViewer.Types.PlayButton

        Evergreen.V51.MidiViewer.Types.ToStartButton ->
            Evergreen.V56.MidiViewer.Types.ToStartButton

        Evergreen.V51.MidiViewer.Types.SetStartButton ->
            Evergreen.V56.MidiViewer.Types.SetStartButton

        Evergreen.V51.MidiViewer.Types.BackButton ->
            Evergreen.V56.MidiViewer.Types.BackButton

        Evergreen.V51.MidiViewer.Types.ForwardButton ->
            Evergreen.V56.MidiViewer.Types.ForwardButton

        Evergreen.V51.MidiViewer.Types.MuteButton ->
            Evergreen.V56.MidiViewer.Types.MuteButton

        Evergreen.V51.MidiViewer.Types.OpenFileButton ->
            Evergreen.V56.MidiViewer.Types.OpenFileButton

        Evergreen.V51.MidiViewer.Types.UpButton ->
            Evergreen.V56.MidiViewer.Types.UpButton

        Evergreen.V51.MidiViewer.Types.CancelButton ->
            Evergreen.V56.MidiViewer.Types.CancelButton

        Evergreen.V51.MidiViewer.Types.FileEntry w3_x0 ->
            Evergreen.V56.MidiViewer.Types.FileEntry w3_x0

        Evergreen.V51.MidiViewer.Types.BuiltInSong w3_x0 ->
            Evergreen.V56.MidiViewer.Types.BuiltInSong w3_x0

        Evergreen.V51.MidiViewer.Types.FilesViewport ->
            Evergreen.V56.MidiViewer.Types.FilesViewport

        Evergreen.V51.MidiViewer.Types.RollArea ->
            Evergreen.V56.MidiViewer.Types.RollArea

        Evergreen.V51.MidiViewer.Types.TempoInput ->
            Evergreen.V56.MidiViewer.Types.TempoInput

        Evergreen.V51.MidiViewer.Types.DelayInput ->
            Evergreen.V56.MidiViewer.Types.DelayInput


migrate_ModelViewer_Types_UiId : Evergreen.V51.ModelViewer.Types.UiId -> Evergreen.V56.ModelViewer.Types.UiId
migrate_ModelViewer_Types_UiId old =
    case old of
        Evergreen.V51.ModelViewer.Types.ListViewport ->
            Evergreen.V56.ModelViewer.Types.ListViewport

        Evergreen.V51.ModelViewer.Types.Row w3_x0 ->
            Evergreen.V56.ModelViewer.Types.Row w3_x0

        Evergreen.V51.ModelViewer.Types.Choice w3_x0 w3_x1 ->
            Evergreen.V56.ModelViewer.Types.Choice w3_x0 w3_x1

        Evergreen.V51.ModelViewer.Types.EditInput ->
            Evergreen.V56.ModelViewer.Types.EditInput

        Evergreen.V51.ModelViewer.Types.SaveButton ->
            Evergreen.V56.ModelViewer.Types.SaveButton

        Evergreen.V51.ModelViewer.Types.CancelButton ->
            Evergreen.V56.ModelViewer.Types.CancelButton


migrate_Network_Types_UiId : Evergreen.V51.Network.Types.UiId -> Evergreen.V56.Network.Types.UiId
migrate_Network_Types_UiId old =
    case old of
        Evergreen.V51.Network.Types.RefreshButton ->
            Evergreen.V56.Network.Types.RefreshButton

        Evergreen.V51.Network.Types.NetworkButton w3_x0 ->
            Evergreen.V56.Network.Types.NetworkButton (migrate_Network_Types_Ssid w3_x0)

        Evergreen.V51.Network.Types.PasswordInput ->
            Evergreen.V56.Network.Types.PasswordInput

        Evergreen.V51.Network.Types.ShowPasswordButton ->
            Evergreen.V56.Network.Types.ShowPasswordButton

        Evergreen.V51.Network.Types.ConnectButton ->
            Evergreen.V56.Network.Types.ConnectButton

        Evergreen.V51.Network.Types.DisconnectButton ->
            Evergreen.V56.Network.Types.DisconnectButton

        Evergreen.V51.Network.Types.NetworkListViewport ->
            Evergreen.V56.Network.Types.NetworkListViewport


migrate_News_Types_UiId : Evergreen.V29.News.Types.UiId -> Evergreen.V56.News.Types.UiId
migrate_News_Types_UiId old =
    case old of
        Evergreen.V29.News.Types.Viewport ->
            Evergreen.V56.News.Types.Viewport


migrate_Paint_Types_UiId : Evergreen.V55.Paint.Types.UiId -> Evergreen.V56.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V55.Paint.Types.ClearButton ->
            Evergreen.V56.Paint.Types.ClearButton

        Evergreen.V55.Paint.Types.UndoButton ->
            Evergreen.V56.Paint.Types.UndoButton

        Evergreen.V55.Paint.Types.RedoButton ->
            Evergreen.V56.Paint.Types.RedoButton

        Evergreen.V55.Paint.Types.Canvas ->
            Evergreen.V56.Paint.Types.Canvas

        Evergreen.V55.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V56.Paint.Types.ColorButton w3_x0

        Evergreen.V55.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V56.Paint.Types.BrushButton w3_x0

        Evergreen.V55.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V56.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V55.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V56.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V55.Paint.Types.SaveButton ->
            Evergreen.V56.Paint.Types.SaveButton

        Evergreen.V55.Paint.Types.NameInput ->
            Evergreen.V56.Paint.Types.NameInput

        Evergreen.V55.Paint.Types.LoadButton ->
            Evergreen.V56.Paint.Types.LoadButton

        Evergreen.V55.Paint.Types.PicturesViewport ->
            Evergreen.V56.Paint.Types.PicturesViewport

        Evergreen.V55.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V56.Paint.Types.SavedButton w3_x0

        Evergreen.V55.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V56.Paint.Types.DeleteButton w3_x0

        Evergreen.V55.Paint.Types.UsagesViewport ->
            Evergreen.V56.Paint.Types.UsagesViewport

        Evergreen.V55.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V56.Paint.Types.UsageButton w3_x0

        Evergreen.V55.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V56.Paint.Types.SpriteButton (migrate_Sprites_Name w3_x0) w3_x1

        Evergreen.V55.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V56.Paint.Types.ColorSlider w3_x0

        Evergreen.V55.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V56.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V55.Paint.Types.PickButton ->
            Evergreen.V56.Paint.Types.PickButton


migrate_UiId_LazyKey : Evergreen.V55.UiId.LazyKey -> Evergreen.V56.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V55.UiId.Restored ->
            Evergreen.V56.UiId.Restored


migrate_WebViewer_Types_UiId : Evergreen.V51.WebViewer.Types.UiId -> Evergreen.V56.WebViewer.Types.UiId
migrate_WebViewer_Types_UiId old =
    case old of
        Evergreen.V51.WebViewer.Types.UrlInput ->
            Evergreen.V56.WebViewer.Types.UrlInput

        Evergreen.V51.WebViewer.Types.GoButton ->
            Evergreen.V56.WebViewer.Types.GoButton

        Evergreen.V51.WebViewer.Types.TextModeButton ->
            Evergreen.V56.WebViewer.Types.TextModeButton

        Evergreen.V51.WebViewer.Types.HtmlModeButton ->
            Evergreen.V56.WebViewer.Types.HtmlModeButton

        Evergreen.V51.WebViewer.Types.TextViewport ->
            Evergreen.V56.WebViewer.Types.GoButton

        {- TextViewport's arguments changed in version 56 -}
        Evergreen.V51.WebViewer.Types.HtmlViewport ->
            Evergreen.V56.WebViewer.Types.GoButton



{- HtmlViewport's arguments changed in version 56 -}


migrate_Weather_Forecast : Evergreen.V54.Weather.Forecast -> Evergreen.V56.Weather.Forecast
migrate_Weather_Forecast old =
    { temperature = old.temperature
    , humidity = old.humidity
    , wind = old.wind
    , code = old.code
    , time = old.time
    , days = List.map migrate_Weather_Day old.days
    , utcOffsetSeconds = old.utcOffsetSeconds
    }


migrate_Weather_Place : Evergreen.V54.Weather.Place -> Evergreen.V56.Weather.Place
migrate_Weather_Place old =
    { latitude = old.latitude
    , longitude = old.longitude
    , name = old.name
    }


migrate_WebViewer_Mode : Evergreen.V51.WebViewer.Mode -> Evergreen.V56.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V51.WebViewer.TextMode ->
            Evergreen.V56.WebViewer.TextMode

        Evergreen.V51.WebViewer.HtmlMode ->
            Evergreen.V56.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V51.WebViewer.Page -> Evergreen.V56.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V51.WebViewer.NoPage ->
            Evergreen.V56.WebViewer.NoPage

        Evergreen.V51.WebViewer.Loading w3_x0 ->
            Evergreen.V56.WebViewer.Loading w3_x0

        Evergreen.V51.WebViewer.Loaded w3_x0 ->
            Evergreen.V56.WebViewer.Loaded
                ((\w3_r1 ->
                    { url = w3_r1.url
                    , status = w3_r1.status
                    , html = w3_r1.html
                    , blocks = []
                    , article = Nothing

                    {- article is new in version 56 -}
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V51.WebViewer.Failed w3_x0 ->
            Evergreen.V56.WebViewer.Failed w3_x0


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V54.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V56.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = List.map migrate_AsciiCollab_Types_Change old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_AsciiCollab_Types_LocalGridChangeData :
    Evergreen.V51.AsciiCollab.Types.LocalGridChangeData
    -> Evergreen.V56.AsciiCollab.Types.LocalGridChangeData
migrate_AsciiCollab_Types_LocalGridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    }


migrate_AsciiCollab_Types_UserId : Evergreen.V51.AsciiCollab.Types.UserId -> Evergreen.V56.AsciiCollab.Types.UserId
migrate_AsciiCollab_Types_UserId old =
    case old of
        Evergreen.V51.AsciiCollab.Types.UserId w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.UserId w3_x0


migrate_Code_Types_ActionsStep : Evergreen.V53.Code.Types.ActionsStep -> Evergreen.V56.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V53.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V56.Code.Types.ChoosingAction w3_x0

        Evergreen.V53.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V56.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V53.Code.Types.Renaming ->
            Evergreen.V56.Code.Types.Renaming

        Evergreen.V53.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V56.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V53.Code.Types.GitStatus -> Evergreen.V56.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V53.Code.Types.GitIdle ->
            Evergreen.V56.Code.Types.GitIdle

        Evergreen.V53.Code.Types.GitWorking w3_x0 ->
            Evergreen.V56.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V53.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V56.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V53.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V56.Code.Types.GitFailed w3_x0 w3_x1


migrate_Email_Job : Evergreen.V54.Email.Job -> Evergreen.V56.Email.Job
migrate_Email_Job old =
    case old of
        Evergreen.V54.Email.ListInbox ->
            Evergreen.V56.Email.ListInbox

        Evergreen.V54.Email.ReadMessage w3_x0 ->
            Evergreen.V56.Email.ReadMessage w3_x0


migrate_Email_Stage : Evergreen.V54.Email.Stage -> Evergreen.V56.Email.Stage
migrate_Email_Stage old =
    case old of
        Evergreen.V54.Email.Connecting ->
            Evergreen.V56.Email.Connecting

        Evergreen.V54.Email.WaitingForGreeting ->
            Evergreen.V56.Email.WaitingForGreeting

        Evergreen.V54.Email.LoggingIn ->
            Evergreen.V56.Email.LoggingIn

        Evergreen.V54.Email.Selecting ->
            Evergreen.V56.Email.Selecting

        Evergreen.V54.Email.Fetching ->
            Evergreen.V56.Email.Fetching


migrate_History_Types_FileChange : Evergreen.V51.History.Types.FileChange -> Evergreen.V56.History.Types.FileChange
migrate_History_Types_FileChange old =
    { filename = old.filename
    , status = old.status
    , patch = old.patch
    }


migrate_Network_WifiSecurity : Evergreen.V54.Network.WifiSecurity -> Evergreen.V56.Network.WifiSecurity
migrate_Network_WifiSecurity old =
    case old of
        Evergreen.V54.Network.Open ->
            Evergreen.V56.Network.Open

        Evergreen.V54.Network.Wpa ->
            Evergreen.V56.Network.Wpa

        Evergreen.V54.Network.Enterprise ->
            Evergreen.V56.Network.Enterprise

        Evergreen.V54.Network.Wep ->
            Evergreen.V56.Network.Wep

        Evergreen.V54.Network.Wpa3 ->
            Evergreen.V56.Network.Wpa3


migrate_Network_WifiState : Evergreen.V54.Network.WifiState -> Evergreen.V56.Network.WifiState
migrate_Network_WifiState old =
    case old of
        Evergreen.V54.Network.Idle ->
            Evergreen.V56.Network.Idle

        Evergreen.V54.Network.Connecting ->
            Evergreen.V56.Network.Connecting

        Evergreen.V54.Network.Dhcp ->
            Evergreen.V56.Network.Dhcp

        Evergreen.V54.Network.Connected ->
            Evergreen.V56.Network.Connected

        Evergreen.V54.Network.Failed ->
            Evergreen.V56.Network.Failed


migrate_Network_WiredState : Evergreen.V54.Network.WiredState -> Evergreen.V56.Network.WiredState
migrate_Network_WiredState old =
    case old of
        Evergreen.V54.Network.WiredNoCable ->
            Evergreen.V56.Network.WiredNoCable

        Evergreen.V54.Network.WiredDhcp ->
            Evergreen.V56.Network.WiredDhcp

        Evergreen.V54.Network.WiredConnected ->
            Evergreen.V56.Network.WiredConnected

        Evergreen.V54.Network.WiredFailed ->
            Evergreen.V56.Network.WiredFailed


migrate_News_Types_Topic : Evergreen.V29.News.Types.Topic -> Evergreen.V56.News.Types.Topic
migrate_News_Types_Topic old =
    { heading = old.heading
    , items = List.map migrate_News_Types_Item old.items
    }


migrate_CodeEditor_Model : Evergreen.V55.CodeEditor.Model -> Evergreen.V56.CodeEditor.Model
migrate_CodeEditor_Model old =
    { document = migrate_CodeEditor_Document_Document old.document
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


migrate_TextInput_Model : Evergreen.V54.TextInput.Model -> Evergreen.V56.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInputMultiline_Model : Evergreen.V54.TextInputMultiline.Model -> Evergreen.V56.TextInputMultiline.Model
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


migrate_Ui_ViewportModel : Evergreen.V55.Ui.ViewportModel -> Evergreen.V56.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_Email_Types_Field : Evergreen.V51.Email.Types.Field -> Evergreen.V56.Email.Types.Field
migrate_Email_Types_Field old =
    case old of
        Evergreen.V51.Email.Types.AddressField ->
            Evergreen.V56.Email.Types.AddressField

        Evergreen.V51.Email.Types.PasswordField ->
            Evergreen.V56.Email.Types.PasswordField

        Evergreen.V51.Email.Types.ServerField ->
            Evergreen.V56.Email.Types.ServerField


migrate_Sprites_Name : Evergreen.V29.Sprites.Name -> Evergreen.V56.Sprites.Name
migrate_Sprites_Name old =
    case old of
        Evergreen.V29.Sprites.CursorArrow ->
            Evergreen.V56.Sprites.CursorArrow

        Evergreen.V29.Sprites.CursorCrosshair ->
            Evergreen.V56.Sprites.CursorCrosshair

        Evergreen.V29.Sprites.CursorMove ->
            Evergreen.V56.Sprites.CursorMove

        Evergreen.V29.Sprites.CursorNotAllowed ->
            Evergreen.V56.Sprites.CursorNotAllowed

        Evergreen.V29.Sprites.CursorPointer ->
            Evergreen.V56.Sprites.CursorPointer

        Evergreen.V29.Sprites.CursorResizeEastWest ->
            Evergreen.V56.Sprites.CursorResizeEastWest

        Evergreen.V29.Sprites.CursorResizeNorthSouth ->
            Evergreen.V56.Sprites.CursorResizeNorthSouth

        Evergreen.V29.Sprites.CursorResizeNortheastSouthwest ->
            Evergreen.V56.Sprites.CursorResizeNortheastSouthwest

        Evergreen.V29.Sprites.CursorResizeNorthwestSoutheast ->
            Evergreen.V56.Sprites.CursorResizeNorthwestSoutheast

        Evergreen.V29.Sprites.CursorText ->
            Evergreen.V56.Sprites.CursorText

        Evergreen.V29.Sprites.CursorWait ->
            Evergreen.V56.Sprites.CursorWait

        Evergreen.V29.Sprites.DotGrid ->
            Evergreen.V56.Sprites.DotGrid

        Evergreen.V29.Sprites.Solid ->
            Evergreen.V56.Sprites.Solid


migrate_Weather_Day : Evergreen.V54.Weather.Day -> Evergreen.V56.Weather.Day
migrate_Weather_Day old =
    { date = old.date
    , code = old.code
    , high = old.high
    , low = old.low
    }


migrate_WebViewer_PageImage : Evergreen.V51.WebViewer.PageImage -> Evergreen.V56.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V54.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V56.AsciiCollab.LocalGrid.LocalGrid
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


migrate_AsciiCollab_Types_Change : Evergreen.V51.AsciiCollab.Types.Change -> Evergreen.V56.AsciiCollab.Types.Change
migrate_AsciiCollab_Types_Change old =
    case old of
        Evergreen.V51.AsciiCollab.Types.LocalChange w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.LocalChange (migrate_AsciiCollab_Types_LocalChange w3_x0)

        Evergreen.V51.AsciiCollab.Types.ServerChange w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.ServerChange (migrate_AsciiCollab_Types_ServerChange w3_x0)

        Evergreen.V51.AsciiCollab.Types.ClientChange w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.ClientChange (migrate_AsciiCollab_Types_ClientChange w3_x0)


migrate_AsciiCollab_Types_Ascii : Evergreen.V51.AsciiCollab.Types.Ascii -> Evergreen.V56.AsciiCollab.Types.Ascii
migrate_AsciiCollab_Types_Ascii old =
    case old of
        Evergreen.V51.AsciiCollab.Types.Ascii w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.Ascii w3_x0


migrate_AsciiCollab_Types_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V51.AsciiCollab.Types.Nonempty old_a
    -> Evergreen.V56.AsciiCollab.Types.Nonempty new_a
migrate_AsciiCollab_Types_Nonempty migrate_a old =
    case old of
        Evergreen.V51.AsciiCollab.Types.Nonempty w3_x0 w3_x1 ->
            Evergreen.V56.AsciiCollab.Types.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_Code_Types_GitWork : Evergreen.V53.Code.Types.GitWork -> Evergreen.V56.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    , files = old.files
    , blobs = old.blobs
    }


migrate_News_Types_Item : Evergreen.V29.News.Types.Item -> Evergreen.V56.News.Types.Item
migrate_News_Types_Item old =
    case old of
        Evergreen.V29.News.Types.Item w3_x0 ->
            Evergreen.V56.News.Types.Item
                ((\w3_r1 ->
                    { content = List.map migrate_News_Types_Inline w3_r1.content
                    , children = List.map migrate_News_Types_Item w3_r1.children
                    }
                 )
                    w3_x0
                )


migrate_CodeEditor_Changes : Evergreen.V55.CodeEditor.Changes -> Evergreen.V56.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_CodeEditor_Step : Evergreen.V55.CodeEditor.Step -> Evergreen.V56.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    }


migrate_CodeEditor_Document_Document :
    Evergreen.V54.CodeEditor.Document.Document
    -> Evergreen.V56.CodeEditor.Document.Document
migrate_CodeEditor_Document_Document old =
    { chunks = Array.map migrate_CodeEditor_Document_Chunk old.chunks
    , length = old.length
    , lineCount = old.lineCount
    , needle = old.needle
    , columns = old.columns
    , declarations = migrate_CodeEditor_Declarations_Declarations old.declarations
    }


migrate_TextInput_Click : Evergreen.V54.TextInput.Click -> Evergreen.V56.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_TextInput_State : Evergreen.V54.TextInput.State -> Evergreen.V56.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_WebViewer_ImageState : Evergreen.V51.WebViewer.ImageState -> Evergreen.V56.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V51.WebViewer.ImageLoading ->
            Evergreen.V56.WebViewer.ImageLoading

        Evergreen.V51.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V56.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V51.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V56.WebViewer.ImageFailed w3_x0


migrate_AsciiCollab_Types_Bounds :
    Evergreen.V51.AsciiCollab.Types.Bounds old_unit
    -> Evergreen.V56.AsciiCollab.Types.Bounds new_unit
migrate_AsciiCollab_Types_Bounds old =
    case old of
        Evergreen.V51.AsciiCollab.Types.Bounds w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.Bounds
                ((\w3_r1 -> { min = migrate_Coord_Coord w3_r1.min, max = migrate_Coord_Coord w3_r1.max }) w3_x0)


migrate_AsciiCollab_Types_Grid : Evergreen.V51.AsciiCollab.Types.Grid -> Evergreen.V56.AsciiCollab.Types.Grid
migrate_AsciiCollab_Types_Grid old =
    case old of
        Evergreen.V51.AsciiCollab.Types.Grid w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.Grid (Dict.map (\_ -> migrate_AsciiCollab_Types_Cell) w3_x0)


migrate_AsciiCollab_Types_ClientChange :
    Evergreen.V51.AsciiCollab.Types.ClientChange
    -> Evergreen.V56.AsciiCollab.Types.ClientChange
migrate_AsciiCollab_Types_ClientChange old =
    case old of
        Evergreen.V51.AsciiCollab.Types.ViewBoundsChange w3_x0 w3_x1 ->
            Evergreen.V56.AsciiCollab.Types.ViewBoundsChange
                (migrate_AsciiCollab_Types_Bounds w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_AsciiCollab_Types_Cell w3_t2_1 ))
                    w3_x1
                )


migrate_AsciiCollab_Types_ServerChange :
    Evergreen.V51.AsciiCollab.Types.ServerChange
    -> Evergreen.V56.AsciiCollab.Types.ServerChange
migrate_AsciiCollab_Types_ServerChange old =
    case old of
        Evergreen.V51.AsciiCollab.Types.ServerGridChange w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.ServerGridChange (migrate_AsciiCollab_Types_GridChangeData w3_x0)

        Evergreen.V51.AsciiCollab.Types.ServerUndoPoint w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.ServerUndoPoint
                ((\w3_r1 -> { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, undoPoints = w3_r1.undoPoints })
                    w3_x0
                )

        Evergreen.V51.AsciiCollab.Types.ServerToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.ServerToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_Code_Types_GitStep : Evergreen.V53.Code.Types.GitStep -> Evergreen.V56.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V53.Code.Types.GettingBase ->
            Evergreen.V56.Code.Types.GettingBase

        Evergreen.V53.Code.Types.SendingFile w3_x0 ->
            Evergreen.V56.Code.Types.SendingFile w3_x0

        Evergreen.V53.Code.Types.MakingTree ->
            Evergreen.V56.Code.Types.MakingTree

        Evergreen.V53.Code.Types.MakingCommit ->
            Evergreen.V56.Code.Types.MakingCommit

        Evergreen.V53.Code.Types.Pushing w3_x0 ->
            Evergreen.V56.Code.Types.Pushing w3_x0

        Evergreen.V53.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V56.Code.Types.MakingBranch w3_x0 w3_x1


migrate_News_Types_Inline : Evergreen.V29.News.Types.Inline -> Evergreen.V56.News.Types.Inline
migrate_News_Types_Inline old =
    case old of
        Evergreen.V29.News.Types.Text w3_x0 ->
            Evergreen.V56.News.Types.Text w3_x0

        Evergreen.V29.News.Types.WikiLink w3_x0 ->
            Evergreen.V56.News.Types.WikiLink w3_x0

        Evergreen.V29.News.Types.ExternalLink w3_x0 ->
            Evergreen.V56.News.Types.ExternalLink w3_x0

        Evergreen.V29.News.Types.Toggle w3_x0 ->
            Evergreen.V56.News.Types.Toggle (migrate_News_Types_Emphasis w3_x0)


migrate_CodeEditor_Change : Evergreen.V55.CodeEditor.Change -> Evergreen.V56.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V55.CodeEditor.Selection -> Evergreen.V56.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_CodeEditor_Declarations_Declarations :
    Evergreen.V54.CodeEditor.Declarations.Declarations
    -> Evergreen.V56.CodeEditor.Declarations.Declarations
migrate_CodeEditor_Declarations_Declarations old =
    Evergreen.V56.CodeEditor.Declarations.empty


migrate_CodeEditor_Document_Chunk : Evergreen.V54.CodeEditor.Document.Chunk -> Evergreen.V56.CodeEditor.Document.Chunk
migrate_CodeEditor_Document_Chunk old =
    { lines = Array.map migrate_CodeEditor_Document_Line old.lines
    , chars = old.chars
    , rows = old.rows
    , rowsColumns = old.rowsColumns
    , matches = old.matches
    }


migrate_WebViewer_Picture : Evergreen.V51.WebViewer.Picture -> Evergreen.V56.WebViewer.Picture
migrate_WebViewer_Picture old =
    old


migrate_AsciiCollab_Types_Cell : Evergreen.V51.AsciiCollab.Types.Cell -> Evergreen.V56.AsciiCollab.Types.Cell
migrate_AsciiCollab_Types_Cell old =
    case old of
        Evergreen.V51.AsciiCollab.Types.Cell w3_x0 ->
            Evergreen.V56.AsciiCollab.Types.Cell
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
    Evergreen.V51.AsciiCollab.Types.GridChangeData
    -> Evergreen.V56.AsciiCollab.Types.GridChangeData
migrate_AsciiCollab_Types_GridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    , userId = migrate_AsciiCollab_Types_UserId old.userId
    }


migrate_News_Types_Emphasis : Evergreen.V29.News.Types.Emphasis -> Evergreen.V56.News.Types.Emphasis
migrate_News_Types_Emphasis old =
    case old of
        Evergreen.V29.News.Types.ToggleItalic ->
            Evergreen.V56.News.Types.ToggleItalic

        Evergreen.V29.News.Types.ToggleBold ->
            Evergreen.V56.News.Types.ToggleBold

        Evergreen.V29.News.Types.ToggleBoldItalic ->
            Evergreen.V56.News.Types.ToggleBoldItalic


migrate_CodeEditor_Document_Line : Evergreen.V54.CodeEditor.Document.Line -> Evergreen.V56.CodeEditor.Document.Line
migrate_CodeEditor_Document_Line old =
    { text = old.text
    , length = old.length
    , start = old.start
    , matches = old.matches
    }
