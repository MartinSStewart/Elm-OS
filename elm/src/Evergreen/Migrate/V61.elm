module Evergreen.Migrate.V61 exposing (migrate_WebViewer_Picture, model)

{-| How a Model saved by version 60 becomes one of version 61 (changed: AtChat.LoggedInData, AtChat.Model, AtChat.Types.UiId, AudioFile.Format, DebugInfo.Types.SleepReport, Main.Model, Replay.Model, Replay.Types.Place, Replay.Types.UiId, UiId.App, UiId.UiId, VideoFile.VideoFile, Weather.Forecast, Workers.Job; new: AtChat.Attachment, AtChat.UploadState, AudioFile.AacPiece, AudioFile.AacPieces, Calendar.ICal.Calendar, Calendar.ICal.Event, Calendar.ICal.Frequency, Calendar.ICal.Repeat, Calendar.Link, Calendar.Model, Calendar.Types.UiId, Calendar.Zone.Change, Calendar.Zone.Zone, FilePicker.Model, FilePicker.Types.Tab, FilePicker.Types.UiId, Mp4.Picture, Mp4.Piece, Mp4.Pieces, Mp4.Sample, Replay.Types.Start, Streamed.Streamed, Streamed.Track, VideoFile.Piece, Vorbis.Info, Vorbis.Point, Xm.Info, YouTube.Api.Age, YouTube.Api.Channel, YouTube.Api.Format, YouTube.Api.Info, YouTube.Api.Item, YouTube.Api.Video, YouTube.Model, YouTube.Page, YouTube.PictureEntry, YouTube.PictureState, YouTube.Player.Player, YouTube.Player.Stage, YouTube.Player.Wanted, YouTube.Types.UiId, YouTube.Visit, YouTube.Waiting, YouTube.Watched).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V61.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 61 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V29.About.Types, Evergreen.V60.AppList, Evergreen.V59.AsciiCollab, Evergreen.V59.AsciiCollab.Cursor, Evergreen.V59.AsciiCollab.LocalGrid, Evergreen.V59.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V59.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V59.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V59.AtChat.DmChannel, Evergreen.V59.AtChat.DmChannelId, Evergreen.V59.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V59.AtChat.Embed, Evergreen.V59.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V59.AtChat.FileStatus, Evergreen.V59.AtChat.Game, Evergreen.V59.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V59.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V59.AtChat.LocalState, Evergreen.V59.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V59.AtChat.Message, Evergreen.V59.AtChat.MessageArray, Evergreen.V59.AtChat.MuteSettings, Evergreen.V59.AtChat.Pages.Admin, Evergreen.V59.AtChat.Pagination, Evergreen.V59.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V59.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V59.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V59.AtChat.SetViewing, Evergreen.V59.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V59.AtChat.Sticker, Evergreen.V59.AtChat.TextEditor, Evergreen.V59.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V59.AtChat.ToBackendLog, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V59.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V59.AtChat.UserSession, Evergreen.V59.AtChat.VisibleMessages, Evergreen.V59.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V57.Blogs.Types, Evergreen.V58.Bluesky, Evergreen.V56.Bluesky.Api, Evergreen.V58.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V59.Button, Evergreen.V57.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V59.Chess, Evergreen.V59.Chess.Api, Evergreen.V59.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V59.Chess.Computer, Evergreen.V59.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V59.Chess.Types, Evergreen.V60.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V60.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V60.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V60.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V59.Coord, Evergreen.V29.Data.Map, Evergreen.V59.Display, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V56.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V56.Email, Evergreen.V29.Email.Imap, Evergreen.V56.Email.Types, Evergreen.V56.Emoji, Evergreen.V57.GameBoy.Catalogue, Evergreen.V57.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V59.Git.Types, Evergreen.V56.HackerNews, Evergreen.V56.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V57.Image, Evergreen.V57.ImageCache, Evergreen.V60.Inspect, Evergreen.V57.Install, Evergreen.V51.Install.Types, Evergreen.V60.Interpreter.Machine, Evergreen.V60.Interpreter.Program, Evergreen.V60.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V60.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V59.MediaViewer.Types, Evergreen.V58.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V56.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V56.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V56.Music.Archive, Evergreen.V56.Music.Types, Evergreen.V56.Network, Evergreen.V29.Network.Ipv4, Evergreen.V56.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V56.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V60.Paint, Evergreen.V60.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V57.Reddit, Evergreen.V56.Reddit.Api, Evergreen.V56.Reddit.Types, Evergreen.V60.Rules.Ast, Evergreen.V60.Rules.Config, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V60.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V60.Rules.Run, Evergreen.V57.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V56.Spreadsheet.Types, Evergreen.V59.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V56.Syncthing, Evergreen.V56.Syncthing.Protobuf, Evergreen.V56.Syncthing.Protocol, Evergreen.V56.Syncthing.Types, Evergreen.V59.TextInput, Evergreen.V59.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V60.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V60.TypeCheck.Run, Evergreen.V60.TypeCheck.Saved, Evergreen.V60.Ui, Evergreen.V54.Units, Evergreen.V60.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V60.VectorEditor.Types, Evergreen.V59.VideoStream, Evergreen.V51.Weather.Types, Evergreen.V57.WebViewer.Picture, Evergreen.V56.WebViewer.Types, Evergreen.V56.Wikipedia.Api, Evergreen.V56.Wikipedia.Types, Evergreen.V59.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V59.WorldMap.Types.
A function of version 61 can still be called as `Evergreen.V61.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V56.Weather
import Evergreen.V57.DebugInfo.Types
import Evergreen.V59.AtChat
import Evergreen.V59.AtChat.Types
import Evergreen.V59.Audio
import Evergreen.V59.AudioFile
import Evergreen.V59.Blogs
import Evergreen.V59.GameBoy
import Evergreen.V59.MediaViewer.Videos
import Evergreen.V59.Mp4
import Evergreen.V59.Music
import Evergreen.V59.VideoFile
import Evergreen.V59.WebViewer
import Evergreen.V59.Wikipedia
import Evergreen.V60.Main
import Evergreen.V60.MediaViewer
import Evergreen.V60.MsgHistory
import Evergreen.V60.PictureZoom
import Evergreen.V60.Replay
import Evergreen.V60.Replay.Stepper
import Evergreen.V60.Replay.Types
import Evergreen.V60.Ui
import Evergreen.V60.UiId
import Evergreen.V60.Workers
import Evergreen.V61.AtChat
import Evergreen.V61.AtChat.Types
import Evergreen.V61.Audio
import Evergreen.V61.AudioFile
import Evergreen.V61.Blogs
import Evergreen.V61.Calendar
import Evergreen.V61.DebugInfo.Types
import Evergreen.V61.FilePicker
import Evergreen.V61.GameBoy
import Evergreen.V61.Main
import Evergreen.V61.MediaViewer
import Evergreen.V61.MediaViewer.Videos
import Evergreen.V61.Mp4
import Evergreen.V61.MsgHistory
import Evergreen.V61.Music
import Evergreen.V61.PictureZoom
import Evergreen.V61.Replay
import Evergreen.V61.Replay.Stepper
import Evergreen.V61.Replay.Types
import Evergreen.V61.UiId
import Evergreen.V61.VideoFile
import Evergreen.V61.Weather
import Evergreen.V61.WebViewer
import Evergreen.V61.Wikipedia
import Evergreen.V61.Workers
import Evergreen.V61.YouTube
import LargeData
import Quantity
import SeqDict


model : Evergreen.V60.Main.Model -> Evergreen.V61.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V60.Main.Model -> Evergreen.V61.Main.Model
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
    , renderer = Maybe.map migrate_DebugInfo_Types_RendererInfo old.renderer
    , stats = Maybe.map migrate_DebugInfo_Types_SystemStats old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = List.map migrate_DebugInfo_Types_FrameTiming old.frameTimings
    , lazyCache = migrate_Ui_LazyCache old.lazyCache
    , imageCache = old.imageCache
    , videoStreams = old.videoStreams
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
    , weather = migrate_Weather_WeatherState old.weather
    , lastSnapshot = old.lastSnapshot
    , time = old.time
    , utcOffsetMinutes = old.utcOffsetMinutes
    , timeZone = Nothing

    {- timeZone is new in version 61 -}
    , geoUrl = old.geoUrl
    , weatherUrl = old.weatherUrl
    , system = old.system
    , sleeps = migrate_DebugInfo_Types_Sleeps old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = old.paint
    , vectorEditor = old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , notifications = old.notifications
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap = old.uiSourceMap
    , mediaViewer = migrate_MediaViewer_Model old.mediaViewer
    , install = old.install
    , git = old.git
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
    , media = List.map migrate_MediaViewer_Item old.media
    , savedPictures = old.savedPictures
    , pictureZoom = migrate_PictureZoom_Model old.pictureZoom
    , filePicker = Evergreen.V61.FilePicker.init

    {- filePicker is new in version 61 -}
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , startupSound = old.startupSound
    , lidClosed = False

    {- lidClosed is new in version 61 -}
    , notificationSoundAt = Nothing

    {- notificationSoundAt is new in version 61 -}
    , asyncJobs = SeqDict.map (\_ -> migrate_Workers_Job) old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    , appListShortcut = old.appListShortcut
    , chess = old.chess
    , bluesky = old.bluesky
    , blogs = migrate_Blogs_Model old.blogs
    , reddit = old.reddit
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , worldMap = old.worldMap
    , wikipedia = migrate_Wikipedia_Model old.wikipedia
    , music = migrate_Music_Model old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = migrate_MsgHistory_MsgHistory old.msgHistory
    , calendar = Evergreen.V61.Calendar.init

    {- calendar is new in version 61 -}
    , youTube = Evergreen.V61.YouTube.init

    {- youTube is new in version 61 -}
    }


migrate_AtChat_Model : Evergreen.V59.AtChat.Model -> Evergreen.V61.AtChat.Model
migrate_AtChat_Model old =
    { connection = migrate_AtChat_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , lastSent = old.lastSent
    , now = old.now
    , state = migrate_AtChat_State old.state
    , email = old.email
    , code = old.code
    , name = old.name
    , draft = old.draft
    , showingSidebar = old.showingSidebar
    , lastTypingSent = old.lastTypingSent
    , search = old.search
    , privateKeyDraft = old.privateKeyDraft
    , privateKey = old.privateKey
    , privateKeyError = old.privateKeyError
    , dmKeys = old.dmKeys
    , decrypted = SeqDict.map (\_ -> Maybe.map migrate_AtChat_Content) old.decrypted
    , ivCounter = old.ivCounter
    , pictures =
        SeqDict.map
            (\_ ->
                \w3_r2 -> { number = w3_r2.number, state = migrate_AtChat_PictureState w3_r2.state, key = w3_r2.key }
            )
            old.pictures
    , pictureCounter = old.pictureCounter
    , uploadCounter = 0

    {- uploadCounter is new in version 61 -}
    }


migrate_Blogs_Model : Evergreen.V59.Blogs.Model -> Evergreen.V61.Blogs.Model
migrate_Blogs_Model old =
    { saved = List.map migrate_Blogs_Blog old.saved
    , favorites = List.map migrate_Blogs_Blog old.favorites
    , search = Maybe.map migrate_Blogs_SearchState old.search
    , page = migrate_Blogs_Page old.page
    , blog = Maybe.map migrate_Blogs_BlogState old.blog
    , post = Maybe.map migrate_Blogs_PostState old.post
    , requestCount = old.requestCount
    , message = old.message
    }


migrate_DebugInfo_Types_FrameTiming :
    Evergreen.V57.DebugInfo.Types.FrameTiming
    -> Evergreen.V61.DebugInfo.Types.FrameTiming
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
    Evergreen.V57.DebugInfo.Types.RendererInfo
    -> Evergreen.V61.DebugInfo.Types.RendererInfo
migrate_DebugInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_DebugInfo_Types_Sleeps : Evergreen.V57.DebugInfo.Types.Sleeps -> Evergreen.V61.DebugInfo.Types.Sleeps
migrate_DebugInfo_Types_Sleeps old =
    { reports = List.map migrate_DebugInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_DebugInfo_Types_SystemStats :
    Evergreen.V57.DebugInfo.Types.SystemStats
    -> Evergreen.V61.DebugInfo.Types.SystemStats
migrate_DebugInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    }


migrate_GameBoy_Model : Evergreen.V59.GameBoy.Model -> Evergreen.V61.GameBoy.Model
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


migrate_Main_PowerAction : Evergreen.V60.Main.PowerAction -> Evergreen.V61.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V60.Main.PowerOff ->
            Evergreen.V61.Main.PowerOff

        Evergreen.V60.Main.Restart ->
            Evergreen.V61.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V60.Main.ScreenCapture -> Evergreen.V61.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V60.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V61.Main.PrintScreenHeld w3_x0

        Evergreen.V60.Main.Recording w3_x0 ->
            Evergreen.V61.Main.Recording w3_x0


migrate_MediaViewer_Item : Evergreen.V60.MediaViewer.Item -> Evergreen.V61.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V60.MediaViewer.Recording w3_x0 ->
            Evergreen.V61.MediaViewer.Recording w3_x0

        Evergreen.V60.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V61.MediaViewer.SavedPicture w3_x0

        Evergreen.V60.MediaViewer.Video w3_x0 ->
            Evergreen.V61.MediaViewer.Video (migrate_MediaViewer_Videos_Video w3_x0)


migrate_MediaViewer_Model : Evergreen.V60.MediaViewer.Model -> Evergreen.V61.MediaViewer.Model
migrate_MediaViewer_Model old =
    { selected = old.selected
    , zoom = old.zoom
    , offset = old.offset
    , isFit = old.isFit
    , dragging = old.dragging
    , deleting = old.deleting
    , position = old.position
    , playingSince = old.playingSince
    , leftOff = old.leftOff
    , videos = migrate_MediaViewer_Videos_Model old.videos
    }


migrate_MsgHistory_MsgHistory : Evergreen.V60.MsgHistory.MsgHistory -> Evergreen.V61.MsgHistory.MsgHistory
migrate_MsgHistory_MsgHistory old =
    Evergreen.V61.MsgHistory.empty


migrate_Music_Model : Evergreen.V59.Music.Model -> Evergreen.V61.Music.Model
migrate_Music_Model old =
    { songs = List.map migrate_Music_Song old.songs
    , playback = Maybe.map migrate_Music_Playback old.playback
    , screen = migrate_Music_Screen old.screen
    , address = old.address
    , search = old.search
    , albums = old.albums
    , album = old.album
    , downloads = List.map migrate_Music_Download old.downloads
    , requests = old.requests
    , loading = old.loading
    , error = old.error
    , removing = old.removing
    }


migrate_PictureZoom_Model : Evergreen.V60.PictureZoom.Model -> Evergreen.V61.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Replay_Model : Evergreen.V60.Replay.Model -> Evergreen.V61.Replay.Model
migrate_Replay_Model old =
    Evergreen.V61.Replay.init


migrate_Ui_LazyCache : Evergreen.V60.Ui.LazyCache old_id -> Evergreen.V60.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V60.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V60.Ui.Model old_id -> Evergreen.V60.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_App : Evergreen.V60.UiId.App -> Evergreen.V61.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V60.UiId.AboutApp ->
            Evergreen.V61.UiId.AboutApp

        Evergreen.V60.UiId.NewsApp ->
            Evergreen.V61.UiId.NewsApp

        Evergreen.V60.UiId.HackerNewsApp ->
            Evergreen.V61.UiId.HackerNewsApp

        Evergreen.V60.UiId.EmailApp ->
            Evergreen.V61.UiId.EmailApp

        Evergreen.V60.UiId.WebViewerApp ->
            Evergreen.V61.UiId.WebViewerApp

        Evergreen.V60.UiId.AsciiCollabApp ->
            Evergreen.V61.UiId.AsciiCollabApp

        Evergreen.V60.UiId.CalculatorApp ->
            Evergreen.V61.UiId.CalculatorApp

        Evergreen.V60.UiId.TicTacToeApp ->
            Evergreen.V61.UiId.TicTacToeApp

        Evergreen.V60.UiId.PaintApp ->
            Evergreen.V61.UiId.PaintApp

        Evergreen.V60.UiId.VectorEditorApp ->
            Evergreen.V61.UiId.VectorEditorApp

        Evergreen.V60.UiId.EditorApp ->
            Evergreen.V61.UiId.EditorApp

        Evergreen.V60.UiId.CodeApp ->
            Evergreen.V61.UiId.CodeApp

        Evergreen.V60.UiId.MediaViewerApp ->
            Evergreen.V61.UiId.MediaViewerApp

        Evergreen.V60.UiId.InstallApp ->
            Evergreen.V61.UiId.InstallApp

        Evergreen.V60.UiId.GitApp ->
            Evergreen.V61.UiId.GitApp

        Evergreen.V60.UiId.ModelViewerApp ->
            Evergreen.V61.UiId.ModelViewerApp

        Evergreen.V60.UiId.MidiViewerApp ->
            Evergreen.V61.UiId.MidiViewerApp

        Evergreen.V60.UiId.DebugApp ->
            Evergreen.V61.UiId.DebugApp

        Evergreen.V60.UiId.NetworkApp ->
            Evergreen.V61.UiId.NetworkApp

        Evergreen.V60.UiId.WeatherApp ->
            Evergreen.V61.UiId.WeatherApp

        Evergreen.V60.UiId.ChessApp ->
            Evergreen.V61.UiId.ChessApp

        Evergreen.V60.UiId.BlueskyApp ->
            Evergreen.V61.UiId.BlueskyApp

        Evergreen.V60.UiId.BlogsApp ->
            Evergreen.V61.UiId.BlogsApp

        Evergreen.V60.UiId.RedditApp ->
            Evergreen.V61.UiId.RedditApp

        Evergreen.V60.UiId.GameBoyApp ->
            Evergreen.V61.UiId.GameBoyApp

        Evergreen.V60.UiId.WorldMapApp ->
            Evergreen.V61.UiId.WorldMapApp

        Evergreen.V60.UiId.WikipediaApp ->
            Evergreen.V61.UiId.WikipediaApp

        Evergreen.V60.UiId.MusicApp ->
            Evergreen.V61.UiId.MusicApp

        Evergreen.V60.UiId.SpreadsheetApp ->
            Evergreen.V61.UiId.SpreadsheetApp

        Evergreen.V60.UiId.SyncthingApp ->
            Evergreen.V61.UiId.SyncthingApp

        Evergreen.V60.UiId.AtChatApp ->
            Evergreen.V61.UiId.AtChatApp

        Evergreen.V60.UiId.ReplayApp ->
            Evergreen.V61.UiId.AtChatApp



{- ReplayApp is gone in version 61 -}


migrate_UiId_UiId : Evergreen.V60.UiId.UiId -> Evergreen.V61.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V60.UiId.DebugInfo w3_x0 ->
            Evergreen.V61.UiId.DebugInfo (migrate_DebugInfo_Types_UiId w3_x0)

        Evergreen.V60.UiId.Editor w3_x0 ->
            Evergreen.V61.UiId.Editor w3_x0

        Evergreen.V60.UiId.Weather w3_x0 ->
            Evergreen.V61.UiId.Weather w3_x0

        Evergreen.V60.UiId.PowerOffButton ->
            Evergreen.V61.UiId.PowerOffButton

        Evergreen.V60.UiId.RestartButton ->
            Evergreen.V61.UiId.RestartButton

        Evergreen.V60.UiId.ConfirmPowerButton ->
            Evergreen.V61.UiId.ConfirmPowerButton

        Evergreen.V60.UiId.CancelPowerButton ->
            Evergreen.V61.UiId.CancelPowerButton

        Evergreen.V60.UiId.RetryJobButton w3_x0 ->
            Evergreen.V61.UiId.RetryJobButton w3_x0

        Evergreen.V60.UiId.StopJobButton w3_x0 ->
            Evergreen.V61.UiId.StopJobButton w3_x0

        Evergreen.V60.UiId.NotificationButton w3_x0 ->
            Evergreen.V61.UiId.NotificationButton w3_x0

        Evergreen.V60.UiId.BrightnessDownButton ->
            Evergreen.V61.UiId.BrightnessDownButton

        Evergreen.V60.UiId.BrightnessUpButton ->
            Evergreen.V61.UiId.BrightnessUpButton

        Evergreen.V60.UiId.VolumeDownButton ->
            Evergreen.V61.UiId.VolumeDownButton

        Evergreen.V60.UiId.VolumeUpButton ->
            Evergreen.V61.UiId.VolumeUpButton

        Evergreen.V60.UiId.MuteButton ->
            Evergreen.V61.UiId.MuteButton

        Evergreen.V60.UiId.TestSoundButton ->
            Evergreen.V61.UiId.TestSoundButton

        Evergreen.V60.UiId.Network w3_x0 ->
            Evergreen.V61.UiId.Network w3_x0

        Evergreen.V60.UiId.Calculator w3_x0 ->
            Evergreen.V61.UiId.Calculator w3_x0

        Evergreen.V60.UiId.TicTacToe w3_x0 ->
            Evergreen.V61.UiId.TicTacToe w3_x0

        Evergreen.V60.UiId.Paint w3_x0 ->
            Evergreen.V61.UiId.Paint w3_x0

        Evergreen.V60.UiId.Code w3_x0 ->
            Evergreen.V61.UiId.Code w3_x0

        Evergreen.V60.UiId.News w3_x0 ->
            Evergreen.V61.UiId.News w3_x0

        Evergreen.V60.UiId.HackerNews w3_x0 ->
            Evergreen.V61.UiId.HackerNews w3_x0

        Evergreen.V60.UiId.AsciiCollab w3_x0 ->
            Evergreen.V61.UiId.AsciiCollab w3_x0

        Evergreen.V60.UiId.Email w3_x0 ->
            Evergreen.V61.UiId.Email w3_x0

        Evergreen.V60.UiId.WebViewer w3_x0 ->
            Evergreen.V61.UiId.WebViewer w3_x0

        Evergreen.V60.UiId.MediaViewer w3_x0 ->
            Evergreen.V61.UiId.MediaViewer w3_x0

        Evergreen.V60.UiId.Install w3_x0 ->
            Evergreen.V61.UiId.Install w3_x0

        Evergreen.V60.UiId.Git w3_x0 ->
            Evergreen.V61.UiId.Git w3_x0

        Evergreen.V60.UiId.ModelViewer w3_x0 ->
            Evergreen.V61.UiId.ModelViewer w3_x0

        Evergreen.V60.UiId.MidiViewer w3_x0 ->
            Evergreen.V61.UiId.MidiViewer w3_x0

        Evergreen.V60.UiId.VectorEditor w3_x0 ->
            Evergreen.V61.UiId.VectorEditor w3_x0

        Evergreen.V60.UiId.Chess w3_x0 ->
            Evergreen.V61.UiId.Chess w3_x0

        Evergreen.V60.UiId.Bluesky w3_x0 ->
            Evergreen.V61.UiId.Bluesky w3_x0

        Evergreen.V60.UiId.Blogs w3_x0 ->
            Evergreen.V61.UiId.Blogs w3_x0

        Evergreen.V60.UiId.Reddit w3_x0 ->
            Evergreen.V61.UiId.Reddit w3_x0

        Evergreen.V60.UiId.GameBoy w3_x0 ->
            Evergreen.V61.UiId.GameBoy w3_x0

        Evergreen.V60.UiId.WorldMap w3_x0 ->
            Evergreen.V61.UiId.WorldMap w3_x0

        Evergreen.V60.UiId.Wikipedia w3_x0 ->
            Evergreen.V61.UiId.Wikipedia w3_x0

        Evergreen.V60.UiId.Music w3_x0 ->
            Evergreen.V61.UiId.Music w3_x0

        Evergreen.V60.UiId.Spreadsheet w3_x0 ->
            Evergreen.V61.UiId.Spreadsheet w3_x0

        Evergreen.V60.UiId.Syncthing w3_x0 ->
            Evergreen.V61.UiId.Syncthing w3_x0

        Evergreen.V60.UiId.AtChat w3_x0 ->
            Evergreen.V61.UiId.AtChat (migrate_AtChat_Types_UiId w3_x0)

        Evergreen.V60.UiId.Replay w3_x0 ->
            Evergreen.V61.UiId.Replay (migrate_Replay_Types_UiId w3_x0)

        Evergreen.V60.UiId.SaveablePicture w3_x0 ->
            Evergreen.V61.UiId.SaveablePicture w3_x0

        Evergreen.V60.UiId.SavePictureButton w3_x0 ->
            Evergreen.V61.UiId.SavePictureButton w3_x0

        Evergreen.V60.UiId.PictureZoomOverlay ->
            Evergreen.V61.UiId.PictureZoomOverlay

        Evergreen.V60.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V61.UiId.UiSourceMapLine w3_x0

        Evergreen.V60.UiId.Lazy w3_x0 ->
            Evergreen.V61.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V60.UiId.AppListOverlay ->
            Evergreen.V61.UiId.AppListOverlay

        Evergreen.V60.UiId.AppListStart w3_x0 ->
            Evergreen.V61.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V60.UiId.AppListChooseKey ->
            Evergreen.V61.UiId.AppListChooseKey

        Evergreen.V60.UiId.AppListText ->
            Evergreen.V61.UiId.AppListText


migrate_Weather_WeatherState : Evergreen.V56.Weather.WeatherState -> Evergreen.V61.Weather.WeatherState
migrate_Weather_WeatherState old =
    case old of
        Evergreen.V56.Weather.NoWeather ->
            Evergreen.V61.Weather.NoWeather

        Evergreen.V56.Weather.FindingPlace ->
            Evergreen.V61.Weather.FindingPlace

        Evergreen.V56.Weather.LoadingForecast w3_x0 ->
            Evergreen.V61.Weather.LoadingForecast (migrate_Weather_Place w3_x0)

        Evergreen.V56.Weather.GotWeather w3_x0 w3_x1 ->
            Evergreen.V61.Weather.GotWeather (migrate_Weather_Place w3_x0) (migrate_Weather_Forecast w3_x1)

        Evergreen.V56.Weather.WeatherFailed w3_x0 ->
            Evergreen.V61.Weather.WeatherFailed w3_x0


migrate_WebViewer_Model : Evergreen.V59.WebViewer.Model -> Evergreen.V61.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V59.Wikipedia.Model -> Evergreen.V61.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_Workers_Job : Evergreen.V60.Workers.Job -> Evergreen.V61.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V60.Workers.SelfTest w3_x0 ->
            Evergreen.V61.Workers.SelfTest w3_x0

        Evergreen.V60.Workers.TypeCheck w3_x0 ->
            Evergreen.V61.Workers.TypeCheck w3_x0

        Evergreen.V60.Workers.TypeCheckDeclarations w3_x0 ->
            Evergreen.V61.Workers.TypeCheckDeclarations w3_x0

        Evergreen.V60.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V61.Workers.TypeCheckRules w3_x0

        Evergreen.V60.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V61.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V60.Workers.StudyPicture w3_x0 ->
            Evergreen.V61.Workers.StudyPicture w3_x0

        Evergreen.V60.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V61.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V60.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V61.Workers.WorkOutChessMove w3_x0


migrate_AtChat_Connection : Evergreen.V59.AtChat.Connection -> Evergreen.V61.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V59.AtChat.Disconnected w3_x0 ->
            Evergreen.V61.AtChat.Disconnected w3_x0

        Evergreen.V59.AtChat.WaitingForId ->
            Evergreen.V61.AtChat.WaitingForId

        Evergreen.V59.AtChat.Connecting ->
            Evergreen.V61.AtChat.Connecting

        Evergreen.V59.AtChat.Connected ->
            Evergreen.V61.AtChat.Connected

        Evergreen.V59.AtChat.Outdated w3_x0 ->
            Evergreen.V61.AtChat.Outdated w3_x0


migrate_AtChat_Content : Evergreen.V59.AtChat.Content -> Evergreen.V61.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_PictureState : Evergreen.V59.AtChat.PictureState -> Evergreen.V61.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V59.AtChat.PictureLoading ->
            Evergreen.V61.AtChat.PictureLoading

        Evergreen.V59.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V61.AtChat.PictureLoaded w3_x0

        Evergreen.V59.AtChat.PictureFailed ->
            Evergreen.V61.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V59.AtChat.State -> Evergreen.V61.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V59.AtChat.CheckingLogin ->
            Evergreen.V61.AtChat.CheckingLogin

        Evergreen.V59.AtChat.LoginForm w3_x0 ->
            Evergreen.V61.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V59.AtChat.LoggedIn w3_x0 ->
            Evergreen.V61.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_Blogs_Blog : Evergreen.V59.Blogs.Blog -> Evergreen.V61.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = old.source
    }


migrate_Blogs_BlogState : Evergreen.V59.Blogs.BlogState -> Evergreen.V61.Blogs.BlogState
migrate_Blogs_BlogState old =
    { number = old.number
    , opened = old.opened
    , source = old.source
    , title = old.title
    , posts = old.posts
    , nextCursor = old.nextCursor
    , state = migrate_Blogs_ListState old.state
    , wanted = old.wanted
    , fromSearch = old.fromSearch
    }


migrate_Blogs_Page : Evergreen.V59.Blogs.Page -> Evergreen.V61.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V59.Blogs.BlogsPage ->
            Evergreen.V61.Blogs.BlogsPage

        Evergreen.V59.Blogs.SearchPage ->
            Evergreen.V61.Blogs.SearchPage

        Evergreen.V59.Blogs.PostsPage ->
            Evergreen.V61.Blogs.PostsPage

        Evergreen.V59.Blogs.PostPage ->
            Evergreen.V61.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V59.Blogs.PostState -> Evergreen.V61.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = old.source
    , key = old.key
    , post = old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Blogs_SearchState : Evergreen.V59.Blogs.SearchState -> Evergreen.V61.Blogs.SearchState
migrate_Blogs_SearchState old =
    { number = old.number
    , query = old.query
    , substack = migrate_Blogs_SearchPart old.substack
    , medium = migrate_Blogs_SearchPart old.medium
    }


migrate_DebugInfo_Types_SleepReport :
    Evergreen.V57.DebugInfo.Types.SleepReport
    -> Evergreen.V61.DebugInfo.Types.SleepReport
migrate_DebugInfo_Types_SleepReport old =
    { at = old.at
    , asleepS = old.asleepS
    , kind = old.kind
    , lowPowerS = old.lowPowerS
    , wokeBy = old.wokeBy
    , alarmS = Nothing

    {- alarmS is new in version 61 -}
    , alarmError = ""

    {- alarmError is new in version 61 -}
    , error = old.error
    }


migrate_GameBoy_Catalogue : Evergreen.V59.GameBoy.Catalogue -> Evergreen.V61.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V59.GameBoy.NotLoaded ->
            Evergreen.V61.GameBoy.NotLoaded

        Evergreen.V59.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V61.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V59.GameBoy.Loaded w3_x0 ->
            Evergreen.V61.GameBoy.Loaded w3_x0

        Evergreen.V59.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V61.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V59.GameBoy.Download -> Evergreen.V61.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V59.GameBoy.Game -> Evergreen.V61.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    }


migrate_GameBoy_Notice : Evergreen.V59.GameBoy.Notice -> Evergreen.V61.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V59.GameBoy.NoNotice ->
            Evergreen.V61.GameBoy.NoNotice

        Evergreen.V59.GameBoy.Problem w3_x0 ->
            Evergreen.V61.GameBoy.Problem w3_x0

        Evergreen.V59.GameBoy.Downloaded w3_x0 ->
            Evergreen.V61.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V59.GameBoy.PictureEntry -> Evergreen.V61.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V59.GameBoy.Playing -> Evergreen.V61.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen = Maybe.map migrate_GameBoy_Picture old.screen
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    }


migrate_GameBoy_Search : Evergreen.V59.GameBoy.Search -> Evergreen.V61.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_MediaViewer_Videos_Video : Evergreen.V59.MediaViewer.Videos.Video -> Evergreen.V61.MediaViewer.Videos.Video
migrate_MediaViewer_Videos_Video old =
    { title = old.title
    , url = old.url
    , file = migrate_VideoFile_VideoFile old.file
    }


migrate_MediaViewer_Videos_Model : Evergreen.V59.MediaViewer.Videos.Model -> Evergreen.V61.MediaViewer.Videos.Model
migrate_MediaViewer_Videos_Model old =
    { isOpen = old.isOpen
    , address = old.address
    , downloads = List.map migrate_MediaViewer_Videos_Download old.downloads
    , requests = old.requests
    , error = old.error
    }


migrate_Music_Download : Evergreen.V59.Music.Download -> Evergreen.V61.Music.Download
migrate_Music_Download old =
    { number = old.number
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    }


migrate_Music_Playback : Evergreen.V59.Music.Playback -> Evergreen.V61.Music.Playback
migrate_Music_Playback old =
    { from = old.from
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , since = old.since
    }


migrate_Music_Screen : Evergreen.V59.Music.Screen -> Evergreen.V61.Music.Screen
migrate_Music_Screen old =
    case old of
        Evergreen.V59.Music.LibraryScreen ->
            Evergreen.V61.Music.LibraryScreen

        Evergreen.V59.Music.FindScreen ->
            Evergreen.V61.Music.FindScreen


migrate_Music_Song : Evergreen.V59.Music.Song -> Evergreen.V61.Music.Song
migrate_Music_Song old =
    { id = old.id
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    }


migrate_PictureZoom_Zoom : Evergreen.V60.PictureZoom.Zoom -> Evergreen.V61.PictureZoom.Zoom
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


migrate_Replay_Stepper_Stepper : Evergreen.V60.Replay.Stepper.Stepper -> Evergreen.V61.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V61.Replay.Stepper.empty



{- FoundCall is gone in version 61 -}


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V60.Ui.UiState old_id -> Evergreen.V60.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V60.Ui.UiState w3_x0 ->
            Evergreen.V60.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_AtChat_Types_UiId : Evergreen.V59.AtChat.Types.UiId -> Evergreen.V61.AtChat.Types.UiId
migrate_AtChat_Types_UiId old =
    case old of
        Evergreen.V59.AtChat.Types.EmailInput ->
            Evergreen.V61.AtChat.Types.EmailInput

        Evergreen.V59.AtChat.Types.CodeInput ->
            Evergreen.V61.AtChat.Types.CodeInput

        Evergreen.V59.AtChat.Types.NameInput ->
            Evergreen.V61.AtChat.Types.NameInput

        Evergreen.V59.AtChat.Types.SubmitButton ->
            Evergreen.V61.AtChat.Types.SubmitButton

        Evergreen.V59.AtChat.Types.StartOverButton ->
            Evergreen.V61.AtChat.Types.StartOverButton

        Evergreen.V59.AtChat.Types.ChannelButton w3_x0 w3_x1 ->
            Evergreen.V61.AtChat.Types.ChannelButton w3_x0 w3_x1

        Evergreen.V59.AtChat.Types.DmButton w3_x0 ->
            Evergreen.V61.AtChat.Types.DmButton w3_x0

        Evergreen.V59.AtChat.Types.BackButton ->
            Evergreen.V61.AtChat.Types.BackButton

        Evergreen.V59.AtChat.Types.OlderMessagesButton ->
            Evergreen.V61.AtChat.Types.OlderMessagesButton

        Evergreen.V59.AtChat.Types.MessageInput ->
            Evergreen.V61.AtChat.Types.MessageInput

        Evergreen.V59.AtChat.Types.SendButton ->
            Evergreen.V61.AtChat.Types.SendButton

        Evergreen.V59.AtChat.Types.CancelButton ->
            Evergreen.V61.AtChat.Types.CancelButton

        Evergreen.V59.AtChat.Types.SidebarViewport ->
            Evergreen.V61.AtChat.Types.SidebarViewport

        Evergreen.V59.AtChat.Types.MessagesViewport ->
            Evergreen.V61.AtChat.Types.MessagesViewport

        Evergreen.V59.AtChat.Types.MessageLink ->
            Evergreen.V61.AtChat.Types.MessageLink

        Evergreen.V59.AtChat.Types.MessageButton w3_x0 ->
            Evergreen.V61.AtChat.Types.MessageButton w3_x0

        Evergreen.V59.AtChat.Types.ReplyButton ->
            Evergreen.V61.AtChat.Types.ReplyButton

        Evergreen.V59.AtChat.Types.ThreadButton w3_x0 ->
            Evergreen.V61.AtChat.Types.ThreadButton w3_x0

        Evergreen.V59.AtChat.Types.EditButton ->
            Evergreen.V61.AtChat.Types.EditButton

        Evergreen.V59.AtChat.Types.DeleteButton ->
            Evergreen.V61.AtChat.Types.DeleteButton

        Evergreen.V59.AtChat.Types.QuickReaction w3_x0 ->
            Evergreen.V61.AtChat.Types.QuickReaction w3_x0

        Evergreen.V59.AtChat.Types.ReactionButton w3_x0 w3_x1 ->
            Evergreen.V61.AtChat.Types.ReactionButton w3_x0 w3_x1

        Evergreen.V59.AtChat.Types.PictureButton w3_x0 w3_x1 ->
            Evergreen.V61.AtChat.Types.PictureButton w3_x0 w3_x1

        Evergreen.V59.AtChat.Types.SearchInput ->
            Evergreen.V61.AtChat.Types.SearchInput

        Evergreen.V59.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2 ->
            Evergreen.V61.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Types.DmThreadListButton w3_x0 w3_x1 ->
            Evergreen.V61.AtChat.Types.DmThreadListButton w3_x0 w3_x1

        Evergreen.V59.AtChat.Types.PrivateKeyInput ->
            Evergreen.V61.AtChat.Types.PrivateKeyInput

        Evergreen.V59.AtChat.Types.PrivateKeyButton ->
            Evergreen.V61.AtChat.Types.PrivateKeyButton

        Evergreen.V59.AtChat.Types.AcceptE2eeButton ->
            Evergreen.V61.AtChat.Types.AcceptE2eeButton

        Evergreen.V59.AtChat.Types.DeclineE2eeButton ->
            Evergreen.V61.AtChat.Types.DeclineE2eeButton

        Evergreen.V59.AtChat.Types.CancelE2eeButton ->
            Evergreen.V61.AtChat.Types.CancelE2eeButton

        Evergreen.V59.AtChat.Types.RequestE2eeButton ->
            Evergreen.V61.AtChat.Types.RequestE2eeButton


migrate_DebugInfo_Types_UiId : Evergreen.V57.DebugInfo.Types.UiId -> Evergreen.V61.DebugInfo.Types.UiId
migrate_DebugInfo_Types_UiId old =
    case old of
        Evergreen.V57.DebugInfo.Types.RowsViewport ->
            Evergreen.V61.DebugInfo.Types.RowsViewport


migrate_Replay_Types_UiId : Evergreen.V60.Replay.Types.UiId -> Evergreen.V61.Replay.Types.UiId
migrate_Replay_Types_UiId old =
    case old of
        Evergreen.V60.Replay.Types.MsgsViewport ->
            Evergreen.V61.Replay.Types.MsgsViewport

        Evergreen.V60.Replay.Types.MsgButton w3_x0 ->
            Evergreen.V61.Replay.Types.MsgButton w3_x0

        Evergreen.V60.Replay.Types.ShowRoutineCheckbox ->
            Evergreen.V61.Replay.Types.ShowRoutineCheckbox

        Evergreen.V60.Replay.Types.RecordButton ->
            Evergreen.V61.Replay.Types.RecordButton

        Evergreen.V60.Replay.Types.DetailsViewport ->
            Evergreen.V61.Replay.Types.RecordButton

        {- DetailsViewport is gone in version 61 -}
        Evergreen.V60.Replay.Types.ValueButton w3_x0 ->
            Evergreen.V61.Replay.Types.ValueButton w3_x0

        Evergreen.V60.Replay.Types.StepButton w3_x0 ->
            Evergreen.V61.Replay.Types.RecordButton

        {- StepButton is gone in version 61 -}
        Evergreen.V60.Replay.Types.StopSteppingButton ->
            Evergreen.V61.Replay.Types.RecordButton

        {- StopSteppingButton is gone in version 61 -}
        Evergreen.V60.Replay.Types.LevelButton w3_x0 ->
            Evergreen.V61.Replay.Types.LevelButton w3_x0

        Evergreen.V60.Replay.Types.PlaceButton w3_x0 ->
            Evergreen.V61.Replay.Types.RecordButton

        Evergreen.V60.Replay.Types.LineButton w3_x0 ->
            Evergreen.V61.Replay.Types.LineButton w3_x0

        Evergreen.V60.Replay.Types.SearchInput ->
            Evergreen.V61.Replay.Types.RecordButton



{- SearchInput is gone in version 61 -}


migrate_UiId_LazyKey : Evergreen.V60.UiId.LazyKey -> Evergreen.V61.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V60.UiId.Restored ->
            Evergreen.V61.UiId.Restored


migrate_Weather_Forecast : Evergreen.V56.Weather.Forecast -> Evergreen.V61.Weather.Forecast
migrate_Weather_Forecast old =
    { temperature = old.temperature
    , humidity = old.humidity
    , wind = old.wind
    , code = old.code
    , time = old.time
    , days = List.map migrate_Weather_Day old.days
    , utcOffsetSeconds = old.utcOffsetSeconds
    , timeZone = Nothing

    {- timeZone is new in version 61 -}
    }


migrate_Weather_Place : Evergreen.V56.Weather.Place -> Evergreen.V61.Weather.Place
migrate_Weather_Place old =
    { latitude = old.latitude
    , longitude = old.longitude
    , name = old.name
    }


migrate_WebViewer_Mode : Evergreen.V59.WebViewer.Mode -> Evergreen.V61.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V59.WebViewer.ArticleMode ->
            Evergreen.V61.WebViewer.ArticleMode

        Evergreen.V59.WebViewer.TextMode ->
            Evergreen.V61.WebViewer.TextMode

        Evergreen.V59.WebViewer.HtmlMode ->
            Evergreen.V61.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V59.WebViewer.Page -> Evergreen.V61.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V59.WebViewer.NoPage ->
            Evergreen.V61.WebViewer.NoPage

        Evergreen.V59.WebViewer.Loading w3_x0 ->
            Evergreen.V61.WebViewer.Loading w3_x0

        Evergreen.V59.WebViewer.Loaded w3_x0 ->
            Evergreen.V61.WebViewer.Loaded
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

        Evergreen.V59.WebViewer.SoundPage w3_x0 ->
            Evergreen.V61.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V59.WebViewer.Failed w3_x0 ->
            Evergreen.V61.WebViewer.Failed w3_x0

        Evergreen.V59.WebViewer.Forgotten w3_x0 ->
            Evergreen.V61.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V59.WebViewer.Visit -> Evergreen.V61.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V59.Wikipedia.Page -> Evergreen.V61.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_AtChat_LoggedInData : Evergreen.V59.AtChat.LoggedInData -> Evergreen.V61.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = old.local
    , selected = old.selected
    , thread = old.thread
    , selectedMessage = old.selectedMessage
    , composing = migrate_AtChat_Composing old.composing
    , attachments = SeqDict.empty

    {- attachments is new in version 61 -}
    }


migrate_AtChat_LoginStep : Evergreen.V59.AtChat.LoginStep -> Evergreen.V61.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V59.AtChat.EnterEmail w3_x0 ->
            Evergreen.V61.AtChat.EnterEmail w3_x0

        Evergreen.V59.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V61.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V59.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V61.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V59.AtChat.EnterName w3_x0 ->
            Evergreen.V61.AtChat.EnterName w3_x0


migrate_Blogs_ListState : Evergreen.V59.Blogs.ListState -> Evergreen.V61.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V59.Blogs.ListLoading ->
            Evergreen.V61.Blogs.ListLoading

        Evergreen.V59.Blogs.ListLoaded ->
            Evergreen.V61.Blogs.ListLoaded

        Evergreen.V59.Blogs.ListFailed w3_x0 ->
            Evergreen.V61.Blogs.ListFailed w3_x0


migrate_Blogs_BodyState : Evergreen.V59.Blogs.BodyState -> Evergreen.V61.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V59.Blogs.BodyLoading ->
            Evergreen.V61.Blogs.BodyLoading

        Evergreen.V59.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V61.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V59.Blogs.BodyFailed w3_x0 ->
            Evergreen.V61.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V59.Blogs.CommentsState -> Evergreen.V61.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V59.Blogs.CommentsLoading ->
            Evergreen.V61.Blogs.CommentsLoading

        Evergreen.V59.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V61.Blogs.CommentsLoaded w3_x0

        Evergreen.V59.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V61.Blogs.CommentsUnavailable w3_x0


migrate_Blogs_SearchPart : Evergreen.V59.Blogs.SearchPart -> Evergreen.V61.Blogs.SearchPart
migrate_Blogs_SearchPart old =
    case old of
        Evergreen.V59.Blogs.SearchLoading ->
            Evergreen.V61.Blogs.SearchLoading

        Evergreen.V59.Blogs.SearchLoaded w3_x0 ->
            Evergreen.V61.Blogs.SearchLoaded w3_x0

        Evergreen.V59.Blogs.SearchFailed w3_x0 ->
            Evergreen.V61.Blogs.SearchFailed w3_x0


migrate_GameBoy_Machine : Evergreen.V59.GameBoy.Machine -> Evergreen.V61.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_PictureState : Evergreen.V59.GameBoy.PictureState -> Evergreen.V61.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V59.GameBoy.PictureLoading ->
            Evergreen.V61.GameBoy.PictureLoading

        Evergreen.V59.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V61.GameBoy.PictureLoaded w3_x0

        Evergreen.V59.GameBoy.PictureFailed ->
            Evergreen.V61.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V59.GameBoy.Picture -> Evergreen.V61.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V59.GameBoy.SoundChunk -> Evergreen.V61.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = migrate_Audio_Source old.source
    }


migrate_VideoFile_VideoFile : Evergreen.V59.VideoFile.VideoFile -> Evergreen.V61.VideoFile.VideoFile
migrate_VideoFile_VideoFile old =
    case old of
        Evergreen.V59.VideoFile.VideoFile w3_x0 ->
            Evergreen.V61.VideoFile.VideoFile
                ((\w3_r1 ->
                    { id = w3_r1.id
                    , bytes = w3_r1.bytes
                    , track = migrate_Mp4_VideoTrack w3_r1.track
                    , audio = Maybe.map migrate_AudioFile_AudioFile w3_r1.audio
                    }
                 )
                    w3_x0
                )


migrate_MediaViewer_Videos_Download :
    Evergreen.V59.MediaViewer.Videos.Download
    -> Evergreen.V61.MediaViewer.Videos.Download
migrate_MediaViewer_Videos_Download old =
    { number = old.number
    , title = old.title
    , url = old.url
    }


migrate_AudioFile_AudioFile : Evergreen.V59.AudioFile.AudioFile -> Evergreen.V61.AudioFile.AudioFile
migrate_AudioFile_AudioFile old =
    case old of
        Evergreen.V59.AudioFile.AudioFile w3_x0 ->
            Evergreen.V61.AudioFile.AudioFile
                ((\w3_r1 -> { id = w3_r1.id, bytes = w3_r1.bytes, format = migrate_AudioFile_Format w3_r1.format })
                    w3_x0
                )


migrate_PictureZoom_Leaving : Evergreen.V60.PictureZoom.Leaving -> Evergreen.V61.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V60.PictureZoom.Placement -> Evergreen.V61.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V60.PictureZoom.State -> Evergreen.V61.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V60.PictureZoom.Fetching w3_x0 ->
            Evergreen.V61.PictureZoom.Fetching w3_x0

        Evergreen.V60.PictureZoom.Decoding w3_x0 ->
            Evergreen.V61.PictureZoom.Decoding w3_x0

        Evergreen.V60.PictureZoom.Shown w3_x0 ->
            Evergreen.V61.PictureZoom.Shown w3_x0

        Evergreen.V60.PictureZoom.Failed ->
            Evergreen.V61.PictureZoom.Failed


migrate_Replay_Types_Key : Evergreen.V60.Replay.Types.Key -> Evergreen.V61.Replay.Types.Key
migrate_Replay_Types_Key old =
    old


migrate_Weather_Day : Evergreen.V56.Weather.Day -> Evergreen.V61.Weather.Day
migrate_Weather_Day old =
    { date = old.date
    , code = old.code
    , high = old.high
    , low = old.low
    }


migrate_WebViewer_PageImage : Evergreen.V59.WebViewer.PageImage -> Evergreen.V61.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V59.WebViewer.Sound -> Evergreen.V61.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V59.Wikipedia.Address -> Evergreen.V61.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V59.Wikipedia.Home ->
            Evergreen.V61.Wikipedia.Home

        Evergreen.V59.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V61.Wikipedia.SearchFor w3_x0

        Evergreen.V59.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V61.Wikipedia.ArticleAt w3_x0

        Evergreen.V59.Wikipedia.RandomArticle ->
            Evergreen.V61.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V59.Wikipedia.PageState -> Evergreen.V61.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V59.Wikipedia.Loading ->
            Evergreen.V61.Wikipedia.Loading

        Evergreen.V59.Wikipedia.Results w3_x0 ->
            Evergreen.V61.Wikipedia.Results w3_x0

        Evergreen.V59.Wikipedia.Article w3_x0 ->
            Evergreen.V61.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.Wikipedia.Failed w3_x0 ->
            Evergreen.V61.Wikipedia.Failed w3_x0

        Evergreen.V59.Wikipedia.Forgotten ->
            Evergreen.V61.Wikipedia.Forgotten


migrate_AtChat_Composing : Evergreen.V59.AtChat.Composing -> Evergreen.V61.AtChat.Composing
migrate_AtChat_Composing old =
    case old of
        Evergreen.V59.AtChat.NewMessage ->
            Evergreen.V61.AtChat.NewMessage

        Evergreen.V59.AtChat.ReplyingTo w3_x0 ->
            Evergreen.V61.AtChat.ReplyingTo w3_x0

        Evergreen.V59.AtChat.Editing w3_x0 ->
            Evergreen.V61.AtChat.Editing w3_x0

        Evergreen.V59.AtChat.ConfirmingDelete w3_x0 ->
            Evergreen.V61.AtChat.ConfirmingDelete w3_x0


migrate_Blogs_Content : Evergreen.V59.Blogs.Content -> Evergreen.V61.Blogs.Content
migrate_Blogs_Content old =
    { blocks = old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Audio_Source : Evergreen.V59.Audio.Source -> Evergreen.V61.Audio.Source
migrate_Audio_Source old =
    case old of
        Evergreen.V59.Audio.Source w3_x0 ->
            Evergreen.V61.Audio.Source (migrate_Audio_SourceContents w3_x0)


migrate_Mp4_VideoTrack : Evergreen.V59.Mp4.VideoTrack -> Evergreen.V61.Mp4.VideoTrack
migrate_Mp4_VideoTrack old =
    { width = old.width
    , height = old.height
    , turns = old.turns
    , bt709 = old.bt709
    , fullRange = old.fullRange
    , parameterSets = old.parameterSets
    , lengthSize = old.lengthSize
    , duration = Quantity.unsafe (Quantity.unwrap old.duration)
    , pictureCount = old.pictureCount
    , table = old.table
    }


migrate_AudioFile_Format : Evergreen.V59.AudioFile.Format -> Evergreen.V61.AudioFile.Format
migrate_AudioFile_Format old =
    case old of
        Evergreen.V59.AudioFile.Mp3Format w3_x0 ->
            Evergreen.V61.AudioFile.Mp3Format w3_x0

        Evergreen.V59.AudioFile.AacFormat w3_x0 ->
            Evergreen.V61.AudioFile.AacFormat (migrate_AudioFile_AacTrack w3_x0)


migrate_WebViewer_ImageState : Evergreen.V59.WebViewer.ImageState -> Evergreen.V61.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V59.WebViewer.ImageLoading ->
            Evergreen.V61.WebViewer.ImageLoading

        Evergreen.V59.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V61.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V59.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V61.WebViewer.ImageFailed w3_x0


migrate_Audio_SourceContents : Evergreen.V59.Audio.SourceContents -> Evergreen.V61.Audio.SourceContents
migrate_Audio_SourceContents old =
    case old of
        Evergreen.V59.Audio.Samples w3_x0 ->
            Evergreen.V61.Audio.Samples (migrate_Audio_SourceData w3_x0)

        Evergreen.V59.Audio.File w3_x0 ->
            Evergreen.V61.Audio.File (migrate_AudioFile_AudioFile w3_x0)


migrate_AudioFile_AacTrack : Evergreen.V59.AudioFile.AacTrack -> Evergreen.V61.AudioFile.AacTrack
migrate_AudioFile_AacTrack old =
    { info = old.info
    , skip = old.skip
    , samples = old.samples
    , frames = old.frames
    , table = old.table
    }


migrate_WebViewer_Picture : Evergreen.V59.WebViewer.Picture -> Evergreen.V61.WebViewer.Picture
migrate_WebViewer_Picture old =
    old


migrate_Audio_SourceData : Evergreen.V59.Audio.SourceData -> Evergreen.V61.Audio.SourceData
migrate_Audio_SourceData old =
    { id = old.id
    , sampleRate = old.sampleRate
    , channels = old.channels
    , samples = old.samples
    }
