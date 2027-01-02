module Evergreen.Migrate.V68 exposing (model)

{-| How a Model saved by version 67 becomes one of version 68 (changed: Editor.Types.UiId, Main.Model, Syncthing.FileState, Syncthing.Files, Syncthing.Folder, Syncthing.Model, Syncthing.Types.UiId, UiId.App, UiId.UiId, Workers.Job; new: Editor.Model, Editor.Question, Editor.Replacement, Editor.Types.FileName, Editor.Types.Formatting, Editor.Types.TextFile, GoGame.Bot.Analysis, GoGame.Bot.Job, GoGame.Bot.Level, GoGame.Game, GoGame.Judgement, GoGame.Model, GoGame.Phase, GoGame.Purpose, GoGame.Rules.Move, GoGame.Rules.Point, GoGame.Rules.Position, GoGame.Rules.Refusal, GoGame.Rules.Ruleset, GoGame.Rules.Side, GoGame.Thinking, GoGame.Types.JobId, GoGame.Types.UiId, SystemInfo.Types.FrameTiming, SystemInfo.Types.RendererInfo, SystemInfo.Types.SleepReport, SystemInfo.Types.Sleeps, SystemInfo.Types.SystemStats, SystemInfo.Types.UiId; gone: DebugInfo.Types.FrameTiming, DebugInfo.Types.RendererInfo, DebugInfo.Types.SleepReport, DebugInfo.Types.Sleeps, DebugInfo.Types.SystemStats, DebugInfo.Types.UiId).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V68.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 68 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V60.AppList, Evergreen.V66.AsciiCollab, Evergreen.V64.AsciiCollab.LocalGrid, Evergreen.V64.AsciiCollab.Types, Evergreen.V67.AtChat, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V67.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V63.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V63.AudioFile, Evergreen.V64.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V64.Blogs.Types, Evergreen.V64.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V64.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V64.Calculator, Evergreen.V64.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V64.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V64.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V66.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V64.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.Display, Evergreen.V53.Drawing, Evergreen.V63.Effect, Evergreen.V66.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V64.Email, Evergreen.V63.Email.Imap, Evergreen.V64.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V66.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V66.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V64.Git.Types, Evergreen.V64.HackerNews, Evergreen.V64.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V65.Install, Evergreen.V65.Install.Types, Evergreen.V67.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V67.MediaViewer, Evergreen.V64.MediaViewer.Types, Evergreen.V64.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V64.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V64.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V64.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V63.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V64.Music.Types, Evergreen.V64.Network, Evergreen.V29.Network.Ipv4, Evergreen.V64.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V64.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V64.Paint, Evergreen.V64.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V64.Reddit, Evergreen.V64.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V63.Reddit.PostId, Evergreen.V64.Reddit.Types, Evergreen.V66.Replay.Types, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V64.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V64.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V64.Streamed, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V64.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V67.Ui, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V64.VectorEditor.Types, Evergreen.V64.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V64.Weather.Types, Evergreen.V64.WebViewer, Evergreen.V64.WebViewer.Picture, Evergreen.V64.WebViewer.Types, Evergreen.V64.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V64.Wikipedia.Types, Evergreen.V64.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V64.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V66.YouTube, Evergreen.V66.YouTube.Api, Evergreen.V63.YouTube.Bilibili, Evergreen.V66.YouTube.Player, Evergreen.V62.YouTube.Subtitles, Evergreen.V66.YouTube.Types, Evergreen.V66.YouTube.Vimeo.
A function of version 68 can still be called as `Evergreen.V68.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V61.MsgHistory
import Evergreen.V64.DebugInfo.Types
import Evergreen.V64.Editor.Types
import Evergreen.V66.Replay
import Evergreen.V66.Replay.Stepper
import Evergreen.V67.FilePicker
import Evergreen.V67.Main
import Evergreen.V67.PictureZoom
import Evergreen.V67.Syncthing
import Evergreen.V67.Syncthing.Types
import Evergreen.V67.Ui
import Evergreen.V67.UiId
import Evergreen.V67.Workers
import Evergreen.V68.Editor
import Evergreen.V68.Editor.Types
import Evergreen.V68.FilePicker
import Evergreen.V68.GoGame
import Evergreen.V68.Main
import Evergreen.V68.MsgHistory
import Evergreen.V68.PictureZoom
import Evergreen.V68.Replay
import Evergreen.V68.Replay.Stepper
import Evergreen.V68.Syncthing
import Evergreen.V68.Syncthing.Types
import Evergreen.V68.SystemInfo.Types
import Evergreen.V68.UiId
import Evergreen.V68.Workers
import Quantity
import SeqDict


model : Evergreen.V67.Main.Model -> Evergreen.V68.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V67.Main.Model -> Evergreen.V68.Main.Model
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
    , renderer = Maybe.map migrate_SystemInfo_Types_RendererInfo old.renderer
    , stats = Maybe.map migrate_SystemInfo_Types_SystemStats old.stats
    , lastFrame = old.lastFrame
    , frameIntervals = old.frameIntervals
    , frames = old.frames
    , frameTimings = List.map migrate_SystemInfo_Types_FrameTiming old.frameTimings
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
    , weather = old.weather
    , lastSnapshot = old.lastSnapshot
    , time = old.time
    , utcOffsetMinutes = old.utcOffsetMinutes
    , timeZone = old.timeZone
    , geoUrl = old.geoUrl
    , weatherUrl = old.weatherUrl
    , system = old.system
    , sleeps = migrate_SystemInfo_Types_Sleeps old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , appVolumes =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appVolumes))
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = old.paint
    , vectorEditor = old.vectorEditor
    , editor = Evergreen.V68.Editor.init
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , notifications = old.notifications
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap = old.uiSourceMap
    , mediaViewer = old.mediaViewer
    , install = old.install
    , git = old.git
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
    , media = old.media
    , savedPictures = old.savedPictures
    , pictureZoom = migrate_PictureZoom_Model old.pictureZoom
    , filePicker = migrate_FilePicker_Model old.filePicker
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , olderSoundDriver = old.olderSoundDriver
    , startupSound = old.startupSound
    , lidClosed = old.lidClosed
    , notificationSoundAt = old.notificationSoundAt
    , asyncJobs = SeqDict.map (\_ -> migrate_Workers_Job) old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    , appListShortcut = old.appListShortcut
    , chess = old.chess
    , bluesky = old.bluesky
    , blogs = old.blogs
    , reddit = old.reddit
    , gameBoy = old.gameBoy
    , worldMap = old.worldMap
    , wikipedia = old.wikipedia
    , music = old.music
    , spreadsheet = old.spreadsheet
    , syncthing = migrate_Syncthing_Model old.syncthing
    , atChat = old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = migrate_MsgHistory_MsgHistory old.msgHistory
    , calendar = old.calendar
    , youTube = old.youTube
    , goGame = Evergreen.V68.GoGame.init
    }


migrate_FilePicker_Model : Evergreen.V67.FilePicker.Model -> Evergreen.V68.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_Main_PowerAction : Evergreen.V67.Main.PowerAction -> Evergreen.V68.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V67.Main.PowerOff ->
            Evergreen.V68.Main.PowerOff

        Evergreen.V67.Main.Restart ->
            Evergreen.V68.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V67.Main.ScreenCapture -> Evergreen.V68.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V67.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V68.Main.PrintScreenHeld w3_x0

        Evergreen.V67.Main.Recording w3_x0 ->
            Evergreen.V68.Main.Recording w3_x0


migrate_MsgHistory_MsgHistory : Evergreen.V61.MsgHistory.MsgHistory -> Evergreen.V68.MsgHistory.MsgHistory
migrate_MsgHistory_MsgHistory old =
    Evergreen.V68.MsgHistory.empty


migrate_PictureZoom_Model : Evergreen.V67.PictureZoom.Model -> Evergreen.V68.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Replay_Model : Evergreen.V66.Replay.Model -> Evergreen.V68.Replay.Model
migrate_Replay_Model old =
    { isShown = old.isShown
    , selected = old.selected
    , start = old.start
    , places = old.places
    , wanted = old.wanted
    , showRoutine = old.showRoutine
    , showList = old.showList
    , picked = old.picked
    , hovered = old.hovered
    , expanded = old.expanded
    , stepper = migrate_Replay_Stepper_Stepper old.stepper
    }


migrate_Syncthing_Model : Evergreen.V67.Syncthing.Model -> Evergreen.V68.Syncthing.Model
migrate_Syncthing_Model old =
    { identity = Maybe.map migrate_Syncthing_Identity old.identity
    , devices = SeqDict.map (\_ -> migrate_Syncthing_Device) old.devices
    , folders = SeqDict.map (\_ -> migrate_Syncthing_Folder) old.folders
    , nearby = SeqDict.map (\_ -> migrate_Syncthing_Nearby) old.nearby
    , address = old.address
    , trying = Maybe.map migrate_Syncthing_Opening old.trying
    , download = Maybe.map migrate_Syncthing_Download old.download
    , joining =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_Syncthing_JoinId w3_p1_k, migrate_Syncthing_Joining w3_p1_v ))
                (SeqDict.toList old.joining)
            )
    , reading =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_Syncthing_FileNumber w3_p1_k, migrate_Syncthing_Joining w3_p1_v ))
                (SeqDict.toList old.reading)
            )
    , studying = SeqDict.map (\_ -> migrate_Syncthing_File) old.studying
    , next = old.next
    , count = old.count
    , tickedAt = old.tickedAt
    , diskLow = old.diskLow
    , listed = Maybe.map migrate_Syncthing_Listed old.listed
    , removing = Nothing
    , error = old.error
    }


migrate_SystemInfo_Types_FrameTiming :
    Evergreen.V64.DebugInfo.Types.FrameTiming
    -> Evergreen.V68.SystemInfo.Types.FrameTiming
migrate_SystemInfo_Types_FrameTiming old =
    { interval = old.interval
    , elm = old.elm
    , submit = old.submit
    , received = old.received
    , queued = old.queued
    , gpu = old.gpu
    , shown = old.shown
    }


migrate_SystemInfo_Types_RendererInfo :
    Evergreen.V64.DebugInfo.Types.RendererInfo
    -> Evergreen.V68.SystemInfo.Types.RendererInfo
migrate_SystemInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_SystemInfo_Types_Sleeps : Evergreen.V64.DebugInfo.Types.Sleeps -> Evergreen.V68.SystemInfo.Types.Sleeps
migrate_SystemInfo_Types_Sleeps old =
    { reports = List.map migrate_SystemInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_SystemInfo_Types_SystemStats :
    Evergreen.V64.DebugInfo.Types.SystemStats
    -> Evergreen.V68.SystemInfo.Types.SystemStats
migrate_SystemInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    }


migrate_Ui_LazyCache : Evergreen.V67.Ui.LazyCache old_id -> Evergreen.V67.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V67.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V67.Ui.Model old_id -> Evergreen.V67.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_App : Evergreen.V67.UiId.App -> Evergreen.V68.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V67.UiId.AboutApp ->
            Evergreen.V68.UiId.AboutApp

        Evergreen.V67.UiId.NewsApp ->
            Evergreen.V68.UiId.NewsApp

        Evergreen.V67.UiId.HackerNewsApp ->
            Evergreen.V68.UiId.HackerNewsApp

        Evergreen.V67.UiId.EmailApp ->
            Evergreen.V68.UiId.EmailApp

        Evergreen.V67.UiId.WebViewerApp ->
            Evergreen.V68.UiId.WebViewerApp

        Evergreen.V67.UiId.AsciiCollabApp ->
            Evergreen.V68.UiId.AsciiCollabApp

        Evergreen.V67.UiId.CalculatorApp ->
            Evergreen.V68.UiId.CalculatorApp

        Evergreen.V67.UiId.TicTacToeApp ->
            Evergreen.V68.UiId.TicTacToeApp

        Evergreen.V67.UiId.PaintApp ->
            Evergreen.V68.UiId.PaintApp

        Evergreen.V67.UiId.VectorEditorApp ->
            Evergreen.V68.UiId.VectorEditorApp

        Evergreen.V67.UiId.EditorApp ->
            Evergreen.V68.UiId.EditorApp

        Evergreen.V67.UiId.CodeApp ->
            Evergreen.V68.UiId.CodeApp

        Evergreen.V67.UiId.MediaViewerApp ->
            Evergreen.V68.UiId.MediaViewerApp

        Evergreen.V67.UiId.InstallApp ->
            Evergreen.V68.UiId.InstallApp

        Evergreen.V67.UiId.GitApp ->
            Evergreen.V68.UiId.GitApp

        Evergreen.V67.UiId.ModelViewerApp ->
            Evergreen.V68.UiId.ModelViewerApp

        Evergreen.V67.UiId.MidiViewerApp ->
            Evergreen.V68.UiId.MidiViewerApp

        Evergreen.V67.UiId.DebugApp ->
            Evergreen.V68.UiId.SystemInfoApp

        {- DebugApp is gone in version 68 -}
        Evergreen.V67.UiId.NetworkApp ->
            Evergreen.V68.UiId.NetworkApp

        Evergreen.V67.UiId.WeatherApp ->
            Evergreen.V68.UiId.WeatherApp

        Evergreen.V67.UiId.ChessApp ->
            Evergreen.V68.UiId.ChessApp

        Evergreen.V67.UiId.BlueskyApp ->
            Evergreen.V68.UiId.BlueskyApp

        Evergreen.V67.UiId.BlogsApp ->
            Evergreen.V68.UiId.BlogsApp

        Evergreen.V67.UiId.RedditApp ->
            Evergreen.V68.UiId.RedditApp

        Evergreen.V67.UiId.GameBoyApp ->
            Evergreen.V68.UiId.GameBoyApp

        Evergreen.V67.UiId.WorldMapApp ->
            Evergreen.V68.UiId.WorldMapApp

        Evergreen.V67.UiId.WikipediaApp ->
            Evergreen.V68.UiId.WikipediaApp

        Evergreen.V67.UiId.MusicApp ->
            Evergreen.V68.UiId.MusicApp

        Evergreen.V67.UiId.SpreadsheetApp ->
            Evergreen.V68.UiId.SpreadsheetApp

        Evergreen.V67.UiId.SyncthingApp ->
            Evergreen.V68.UiId.SyncthingApp

        Evergreen.V67.UiId.AtChatApp ->
            Evergreen.V68.UiId.AtChatApp

        Evergreen.V67.UiId.CalendarApp ->
            Evergreen.V68.UiId.CalendarApp

        Evergreen.V67.UiId.YouTubeApp ->
            Evergreen.V68.UiId.YouTubeApp


migrate_UiId_UiId : Evergreen.V67.UiId.UiId -> Evergreen.V68.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V67.UiId.DebugInfo w3_x0 ->
            Evergreen.V68.UiId.SystemInfo (migrate_SystemInfo_Types_UiId w3_x0)

        Evergreen.V67.UiId.About w3_x0 ->
            Evergreen.V68.UiId.About w3_x0

        Evergreen.V67.UiId.Editor w3_x0 ->
            Evergreen.V68.UiId.Editor (migrate_Editor_Types_UiId w3_x0)

        Evergreen.V67.UiId.Weather w3_x0 ->
            Evergreen.V68.UiId.Weather w3_x0

        Evergreen.V67.UiId.PowerOffButton ->
            Evergreen.V68.UiId.PowerOffButton

        Evergreen.V67.UiId.RestartButton ->
            Evergreen.V68.UiId.RestartButton

        Evergreen.V67.UiId.ConfirmPowerButton ->
            Evergreen.V68.UiId.ConfirmPowerButton

        Evergreen.V67.UiId.CancelPowerButton ->
            Evergreen.V68.UiId.CancelPowerButton

        Evergreen.V67.UiId.RetryJobButton w3_x0 ->
            Evergreen.V68.UiId.RetryJobButton w3_x0

        Evergreen.V67.UiId.StopJobButton w3_x0 ->
            Evergreen.V68.UiId.StopJobButton w3_x0

        Evergreen.V67.UiId.NotificationButton w3_x0 ->
            Evergreen.V68.UiId.NotificationButton w3_x0

        Evergreen.V67.UiId.BrightnessDownButton ->
            Evergreen.V68.UiId.BrightnessDownButton

        Evergreen.V67.UiId.BrightnessUpButton ->
            Evergreen.V68.UiId.BrightnessUpButton

        Evergreen.V67.UiId.VolumeDownButton ->
            Evergreen.V68.UiId.VolumeDownButton

        Evergreen.V67.UiId.VolumeUpButton ->
            Evergreen.V68.UiId.VolumeUpButton

        Evergreen.V67.UiId.MuteButton ->
            Evergreen.V68.UiId.MuteButton

        Evergreen.V67.UiId.TestSoundButton ->
            Evergreen.V68.UiId.TestSoundButton

        Evergreen.V67.UiId.OlderSoundDriverButton ->
            Evergreen.V68.UiId.OlderSoundDriverButton

        Evergreen.V67.UiId.Network w3_x0 ->
            Evergreen.V68.UiId.Network w3_x0

        Evergreen.V67.UiId.Calculator w3_x0 ->
            Evergreen.V68.UiId.Calculator w3_x0

        Evergreen.V67.UiId.TicTacToe w3_x0 ->
            Evergreen.V68.UiId.TicTacToe w3_x0

        Evergreen.V67.UiId.Paint w3_x0 ->
            Evergreen.V68.UiId.Paint w3_x0

        Evergreen.V67.UiId.Code w3_x0 ->
            Evergreen.V68.UiId.Code w3_x0

        Evergreen.V67.UiId.News w3_x0 ->
            Evergreen.V68.UiId.News w3_x0

        Evergreen.V67.UiId.HackerNews w3_x0 ->
            Evergreen.V68.UiId.HackerNews w3_x0

        Evergreen.V67.UiId.AsciiCollab w3_x0 ->
            Evergreen.V68.UiId.AsciiCollab w3_x0

        Evergreen.V67.UiId.Email w3_x0 ->
            Evergreen.V68.UiId.Email w3_x0

        Evergreen.V67.UiId.WebViewer w3_x0 ->
            Evergreen.V68.UiId.WebViewer w3_x0

        Evergreen.V67.UiId.MediaViewer w3_x0 ->
            Evergreen.V68.UiId.MediaViewer w3_x0

        Evergreen.V67.UiId.Install w3_x0 ->
            Evergreen.V68.UiId.Install w3_x0

        Evergreen.V67.UiId.Git w3_x0 ->
            Evergreen.V68.UiId.Git w3_x0

        Evergreen.V67.UiId.ModelViewer w3_x0 ->
            Evergreen.V68.UiId.ModelViewer w3_x0

        Evergreen.V67.UiId.MidiViewer w3_x0 ->
            Evergreen.V68.UiId.MidiViewer w3_x0

        Evergreen.V67.UiId.VectorEditor w3_x0 ->
            Evergreen.V68.UiId.VectorEditor w3_x0

        Evergreen.V67.UiId.Chess w3_x0 ->
            Evergreen.V68.UiId.Chess w3_x0

        Evergreen.V67.UiId.Bluesky w3_x0 ->
            Evergreen.V68.UiId.Bluesky w3_x0

        Evergreen.V67.UiId.Blogs w3_x0 ->
            Evergreen.V68.UiId.Blogs w3_x0

        Evergreen.V67.UiId.Reddit w3_x0 ->
            Evergreen.V68.UiId.Reddit w3_x0

        Evergreen.V67.UiId.GameBoy w3_x0 ->
            Evergreen.V68.UiId.GameBoy w3_x0

        Evergreen.V67.UiId.WorldMap w3_x0 ->
            Evergreen.V68.UiId.WorldMap w3_x0

        Evergreen.V67.UiId.Wikipedia w3_x0 ->
            Evergreen.V68.UiId.Wikipedia w3_x0

        Evergreen.V67.UiId.Music w3_x0 ->
            Evergreen.V68.UiId.Music w3_x0

        Evergreen.V67.UiId.Spreadsheet w3_x0 ->
            Evergreen.V68.UiId.Spreadsheet w3_x0

        Evergreen.V67.UiId.Syncthing w3_x0 ->
            Evergreen.V68.UiId.Syncthing (migrate_Syncthing_Types_UiId w3_x0)

        Evergreen.V67.UiId.AtChat w3_x0 ->
            Evergreen.V68.UiId.AtChat w3_x0

        Evergreen.V67.UiId.Replay w3_x0 ->
            Evergreen.V68.UiId.Replay w3_x0

        Evergreen.V67.UiId.Calendar w3_x0 ->
            Evergreen.V68.UiId.Calendar w3_x0

        Evergreen.V67.UiId.SaveablePicture w3_x0 ->
            Evergreen.V68.UiId.SaveablePicture w3_x0

        Evergreen.V67.UiId.SavePictureButton w3_x0 ->
            Evergreen.V68.UiId.SavePictureButton w3_x0

        Evergreen.V67.UiId.PictureZoomOverlay ->
            Evergreen.V68.UiId.PictureZoomOverlay

        Evergreen.V67.UiId.FilePicker w3_x0 ->
            Evergreen.V68.UiId.FilePicker w3_x0

        Evergreen.V67.UiId.YouTube w3_x0 ->
            Evergreen.V68.UiId.YouTube w3_x0

        Evergreen.V67.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V68.UiId.UiSourceMapLine w3_x0

        Evergreen.V67.UiId.Lazy w3_x0 ->
            Evergreen.V68.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V67.UiId.AppListOverlay ->
            Evergreen.V68.UiId.AppListOverlay

        Evergreen.V67.UiId.AppListStart w3_x0 ->
            Evergreen.V68.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V67.UiId.AppListPanel ->
            Evergreen.V68.UiId.AppListPanel

        Evergreen.V67.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V68.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V67.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V68.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V67.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V68.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V67.UiId.AppListChooseKey ->
            Evergreen.V68.UiId.AppListChooseKey

        Evergreen.V67.UiId.AppListText ->
            Evergreen.V68.UiId.AppListText


migrate_Workers_Job : Evergreen.V67.Workers.Job -> Evergreen.V68.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V67.Workers.SelfTest w3_x0 ->
            Evergreen.V68.Workers.SelfTest w3_x0

        Evergreen.V67.Workers.TypeCheck w3_x0 ->
            Evergreen.V68.Workers.TypeCheck w3_x0

        Evergreen.V67.Workers.TypeCheckDeclarations w3_x0 ->
            Evergreen.V68.Workers.TypeCheckDeclarations w3_x0

        Evergreen.V67.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V68.Workers.TypeCheckRules w3_x0

        Evergreen.V67.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V68.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V67.Workers.StudyPicture w3_x0 ->
            Evergreen.V68.Workers.StudyPicture w3_x0

        Evergreen.V67.Workers.SyncthingList w3_x0 ->
            Evergreen.V68.Workers.SyncthingList w3_x0

        Evergreen.V67.Workers.SyncthingRead w3_x0 w3_x1 ->
            Evergreen.V68.Workers.SyncthingRead (migrate_Syncthing_Types_Kind w3_x0) w3_x1

        Evergreen.V67.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V68.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V67.Workers.ShieldFile w3_x0 w3_x1 ->
            Evergreen.V68.Workers.ShieldFile w3_x0 w3_x1

        Evergreen.V67.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V68.Workers.WorkOutChessMove w3_x0


migrate_PictureZoom_Zoom : Evergreen.V67.PictureZoom.Zoom -> Evergreen.V68.PictureZoom.Zoom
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


migrate_Replay_Stepper_Stepper : Evergreen.V66.Replay.Stepper.Stepper -> Evergreen.V68.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V68.Replay.Stepper.empty


migrate_Syncthing_Device : Evergreen.V67.Syncthing.Device -> Evergreen.V68.Syncthing.Device
migrate_Syncthing_Device old =
    { name = old.name
    , address = migrate_Syncthing_Address old.address
    , link = migrate_Syncthing_Link old.link
    , retryAt = old.retryAt
    , problem = old.problem
    , known = old.known
    , offers = old.offers
    }


migrate_Syncthing_Download : Evergreen.V67.Syncthing.Download -> Evergreen.V68.Syncthing.Download
migrate_Syncthing_Download old =
    { folder = old.folder
    , path = old.path
    , device = old.device
    , version = old.version
    , size = old.size
    , blocks = old.blocks
    , asked = old.asked
    , pending = old.pending
    , parts = old.parts
    }


migrate_Syncthing_File : Evergreen.V67.Syncthing.File -> Evergreen.V68.Syncthing.File
migrate_Syncthing_File old =
    { folder = old.folder
    , path = old.path
    , address = old.address
    , name = old.name
    }


migrate_Syncthing_FileNumber : Evergreen.V67.Syncthing.FileNumber -> Evergreen.V68.Syncthing.FileNumber
migrate_Syncthing_FileNumber old =
    case old of
        Evergreen.V67.Syncthing.FileNumber w3_x0 ->
            Evergreen.V68.Syncthing.FileNumber w3_x0


migrate_Syncthing_Folder : Evergreen.V67.Syncthing.Folder -> Evergreen.V68.Syncthing.Folder
migrate_Syncthing_Folder old =
    { label = old.label
    , isPaused = False
    , files = migrate_Syncthing_Files old.files
    , progress = old.progress
    }


migrate_Syncthing_Identity : Evergreen.V67.Syncthing.Identity -> Evergreen.V68.Syncthing.Identity
migrate_Syncthing_Identity old =
    { certificate = old.certificate
    , key = old.key
    , id = old.id
    }


migrate_Syncthing_JoinId : Evergreen.V67.Syncthing.JoinId -> Evergreen.V68.Syncthing.JoinId
migrate_Syncthing_JoinId old =
    case old of
        Evergreen.V67.Syncthing.JoinId w3_x0 ->
            Evergreen.V68.Syncthing.JoinId w3_x0


migrate_Syncthing_Joining : Evergreen.V67.Syncthing.Joining -> Evergreen.V68.Syncthing.Joining
migrate_Syncthing_Joining old =
    { folder = old.folder
    , path = old.path
    , device = old.device
    , version = old.version
    }


migrate_Syncthing_Listed : Evergreen.V67.Syncthing.Listed -> Evergreen.V68.Syncthing.Listed
migrate_Syncthing_Listed old =
    { folder = old.folder
    , search = old.search
    , paths = old.paths
    }


migrate_Syncthing_Nearby : Evergreen.V67.Syncthing.Nearby -> Evergreen.V68.Syncthing.Nearby
migrate_Syncthing_Nearby old =
    { address = migrate_Syncthing_Address old.address
    , heardAt = old.heardAt
    }


migrate_Syncthing_Opening : Evergreen.V67.Syncthing.Opening -> Evergreen.V68.Syncthing.Opening
migrate_Syncthing_Opening old =
    { connection = old.connection
    , address = migrate_Syncthing_Address old.address
    , since = old.since
    }


migrate_SystemInfo_Types_SleepReport :
    Evergreen.V64.DebugInfo.Types.SleepReport
    -> Evergreen.V68.SystemInfo.Types.SleepReport
migrate_SystemInfo_Types_SleepReport old =
    { at = old.at
    , asleepS = old.asleepS
    , kind = old.kind
    , lowPowerS = old.lowPowerS
    , wokeBy = old.wokeBy
    , alarmS = old.alarmS
    , alarmError = old.alarmError
    , error = old.error
    }


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V67.Ui.UiState old_id -> Evergreen.V67.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V67.Ui.UiState w3_x0 ->
            Evergreen.V67.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_Editor_Types_UiId : Evergreen.V64.Editor.Types.UiId -> Evergreen.V68.Editor.Types.UiId
migrate_Editor_Types_UiId old =
    case old of
        Evergreen.V64.Editor.Types.Input ->
            Evergreen.V68.Editor.Types.Input

        Evergreen.V64.Editor.Types.AppFrame ->
            Evergreen.V68.Editor.Types.AppFrame


migrate_Syncthing_Types_UiId : Evergreen.V67.Syncthing.Types.UiId -> Evergreen.V68.Syncthing.Types.UiId
migrate_Syncthing_Types_UiId old =
    case old of
        Evergreen.V67.Syncthing.Types.AppFrame ->
            Evergreen.V68.Syncthing.Types.AppFrame

        Evergreen.V67.Syncthing.Types.AddressInput ->
            Evergreen.V68.Syncthing.Types.AddressInput

        Evergreen.V67.Syncthing.Types.ConnectButton ->
            Evergreen.V68.Syncthing.Types.ConnectButton

        Evergreen.V67.Syncthing.Types.NearbyButton w3_x0 ->
            Evergreen.V68.Syncthing.Types.NearbyButton w3_x0

        Evergreen.V67.Syncthing.Types.RemoveDeviceButton w3_x0 ->
            Evergreen.V68.Syncthing.Types.RemoveDeviceButton w3_x0

        Evergreen.V67.Syncthing.Types.SyncButton w3_x0 ->
            Evergreen.V68.Syncthing.Types.SyncButton w3_x0

        Evergreen.V67.Syncthing.Types.StopButton w3_x0 ->
            Evergreen.V68.Syncthing.Types.AppFrame

        Evergreen.V67.Syncthing.Types.FilesButton w3_x0 ->
            Evergreen.V68.Syncthing.Types.FilesButton w3_x0

        Evergreen.V67.Syncthing.Types.OpenButton w3_x0 w3_x1 ->
            Evergreen.V68.Syncthing.Types.OpenButton w3_x0 w3_x1

        Evergreen.V67.Syncthing.Types.SearchInput ->
            Evergreen.V68.Syncthing.Types.SearchInput

        Evergreen.V67.Syncthing.Types.Viewport ->
            Evergreen.V68.Syncthing.Types.Viewport


migrate_SystemInfo_Types_UiId : Evergreen.V64.DebugInfo.Types.UiId -> Evergreen.V68.SystemInfo.Types.UiId
migrate_SystemInfo_Types_UiId old =
    case old of
        Evergreen.V64.DebugInfo.Types.AppFrame ->
            Evergreen.V68.SystemInfo.Types.AppFrame

        Evergreen.V64.DebugInfo.Types.RowsViewport ->
            Evergreen.V68.SystemInfo.Types.RowsViewport


migrate_UiId_LazyKey : Evergreen.V67.UiId.LazyKey -> Evergreen.V68.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V67.UiId.Restored ->
            Evergreen.V68.UiId.Restored


migrate_Syncthing_Types_Kind : Evergreen.V67.Syncthing.Types.Kind -> Evergreen.V68.Syncthing.Types.Kind
migrate_Syncthing_Types_Kind old =
    case old of
        Evergreen.V67.Syncthing.Types.Song ->
            Evergreen.V68.Syncthing.Types.Song

        Evergreen.V67.Syncthing.Types.Video ->
            Evergreen.V68.Syncthing.Types.Video

        Evergreen.V67.Syncthing.Types.Picture ->
            Evergreen.V68.Syncthing.Types.Picture

        Evergreen.V67.Syncthing.Types.Game ->
            Evergreen.V68.Syncthing.Types.Game

        Evergreen.V67.Syncthing.Types.Text ->
            Evergreen.V68.Syncthing.Types.Text


migrate_PictureZoom_Leaving : Evergreen.V67.PictureZoom.Leaving -> Evergreen.V68.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V67.PictureZoom.Placement -> Evergreen.V68.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V67.PictureZoom.State -> Evergreen.V68.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V67.PictureZoom.Fetching w3_x0 ->
            Evergreen.V68.PictureZoom.Fetching w3_x0

        Evergreen.V67.PictureZoom.Decoding w3_x0 ->
            Evergreen.V68.PictureZoom.Decoding w3_x0

        Evergreen.V67.PictureZoom.Shown w3_x0 ->
            Evergreen.V68.PictureZoom.Shown w3_x0

        Evergreen.V67.PictureZoom.Failed ->
            Evergreen.V68.PictureZoom.Failed


migrate_Syncthing_Address : Evergreen.V67.Syncthing.Address -> Evergreen.V68.Syncthing.Address
migrate_Syncthing_Address old =
    { host = old.host
    , portNumber = old.portNumber
    }


migrate_Syncthing_Link : Evergreen.V67.Syncthing.Link -> Evergreen.V68.Syncthing.Link
migrate_Syncthing_Link old =
    case old of
        Evergreen.V67.Syncthing.NotConnected ->
            Evergreen.V68.Syncthing.NotConnected

        Evergreen.V67.Syncthing.Connecting w3_x0 ->
            Evergreen.V68.Syncthing.Connecting (migrate_Syncthing_Opening w3_x0)

        Evergreen.V67.Syncthing.Connected w3_x0 ->
            Evergreen.V68.Syncthing.Connected (migrate_Syncthing_Connection w3_x0)


migrate_Syncthing_Files : Evergreen.V67.Syncthing.Files -> Evergreen.V68.Syncthing.Files
migrate_Syncthing_Files old =
    { waiting = SeqDict.map (\_ -> migrate_Syncthing_Entry) old.waiting
    , failed = SeqDict.map (\_ -> migrate_Syncthing_Entry) old.failed
    , skipped = SeqDict.map (\_ -> migrate_Syncthing_Entry) old.skipped
    , texts = SeqDict.map (\_ -> migrate_Syncthing_Entry) old.texts
    , given = SeqDict.map (\_ -> migrate_Syncthing_Entry) old.given
    , removed = SeqDict.empty
    , deleted = SeqDict.map (\_ -> migrate_Syncthing_Entry) old.deleted
    }


migrate_Syncthing_Connection : Evergreen.V67.Syncthing.Connection -> Evergreen.V68.Syncthing.Connection
migrate_Syncthing_Connection old =
    { id = old.id
    , done = old.done
    , lists =
        List.map
            (\w3_r2 ->
                { number = migrate_Syncthing_ListNumber w3_r2.number, isWhole = w3_r2.isWhole, body = w3_r2.body }
            )
            old.lists
    , accepted = old.accepted
    , heardAt = old.heardAt
    , sentAt = old.sentAt
    }


migrate_Syncthing_Entry : Evergreen.V67.Syncthing.Entry -> Evergreen.V68.Syncthing.Entry
migrate_Syncthing_Entry old =
    { version = old.version
    , modified = old.modified
    , size = old.size
    , blocks = old.blocks
    , sources = old.sources
    , state = migrate_Syncthing_FileState old.state
    }


migrate_Syncthing_ListNumber : Evergreen.V67.Syncthing.ListNumber -> Evergreen.V68.Syncthing.ListNumber
migrate_Syncthing_ListNumber old =
    case old of
        Evergreen.V67.Syncthing.ListNumber w3_x0 ->
            Evergreen.V68.Syncthing.ListNumber w3_x0


migrate_Syncthing_FileState : Evergreen.V67.Syncthing.FileState -> Evergreen.V68.Syncthing.FileState
migrate_Syncthing_FileState old =
    case old of
        Evergreen.V67.Syncthing.Deleted ->
            Evergreen.V68.Syncthing.Deleted

        Evergreen.V67.Syncthing.Skipped w3_x0 ->
            Evergreen.V68.Syncthing.Skipped w3_x0

        Evergreen.V67.Syncthing.Waiting ->
            Evergreen.V68.Syncthing.Waiting

        Evergreen.V67.Syncthing.Failed w3_x0 ->
            Evergreen.V68.Syncthing.Failed w3_x0

        Evergreen.V67.Syncthing.Synced w3_x0 ->
            Evergreen.V68.Syncthing.Synced w3_x0
