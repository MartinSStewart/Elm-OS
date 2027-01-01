module Evergreen.Migrate.V73 exposing (model)

{-| How a Model saved by version 72 becomes one of version 73 (changed: Code.Model, Code.Types.GitWork, Code.Types.UiId, SystemInfo.Types.SystemStats, YouTube.Model, YouTube.Types.UiId; new: Code.Suggest.Item, Code.SuggestionList, Code.Suggestions, GithubApiKey.GithubApiKey, SystemInfo.Types.Usage).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V73.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 73 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V71.ActiveTime, Evergreen.V60.AppList, Evergreen.V69.AsciiCollab, Evergreen.V69.AsciiCollab.LocalGrid, Evergreen.V69.AsciiCollab.Types, Evergreen.V71.AtChat, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V69.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V70.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V70.AudioFile, Evergreen.V70.AuditLog, Evergreen.V71.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V69.Blogs.Types, Evergreen.V71.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V69.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V69.Calculator, Evergreen.V69.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V69.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V69.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.Display, Evergreen.V71.Doom, Evergreen.V71.Doom.Machine, Evergreen.V70.Doom.Screen, Evergreen.V70.Doom.Sounds, Evergreen.V71.Doom.Types, Evergreen.V70.Doom.Wads, Evergreen.V53.Drawing, Evergreen.V69.Editor, Evergreen.V69.Editor.Types, Evergreen.V63.Effect, Evergreen.V70.ElmDoom.Angle, Evergreen.V70.ElmDoom.Audio.Music, Evergreen.V70.ElmDoom.Audio.Sound, Evergreen.V71.ElmDoom.Automap, Evergreen.V70.ElmDoom.Config, Evergreen.V70.ElmDoom.Data, Evergreen.V70.ElmDoom.Defs, Evergreen.V70.ElmDoom.Demo, Evergreen.V71.ElmDoom.Engine, Evergreen.V70.ElmDoom.Event, Evergreen.V70.ElmDoom.Finale, Evergreen.V70.ElmDoom.Fixed, Evergreen.V70.ElmDoom.Game, Evergreen.V70.ElmDoom.Gfx, Evergreen.V70.ElmDoom.Hud.Messages, Evergreen.V70.ElmDoom.Hud.StatusBar, Evergreen.V70.ElmDoom.Info.MobjType, Evergreen.V70.ElmDoom.Info.Sfx, Evergreen.V70.ElmDoom.Info.Sprite, Evergreen.V70.ElmDoom.Info.State, Evergreen.V70.ElmDoom.Input, Evergreen.V70.ElmDoom.Intermission, Evergreen.V70.ElmDoom.Level, Evergreen.V70.ElmDoom.Menu, Evergreen.V70.ElmDoom.Mobj, Evergreen.V70.ElmDoom.Play.Env, Evergreen.V70.ElmDoom.Play.Setup, Evergreen.V70.ElmDoom.Player, Evergreen.V70.ElmDoom.Random, Evergreen.V71.ElmDoom.Render.Data, Evergreen.V71.ElmDoom.Render.Internal, Evergreen.V70.ElmDoom.Render.Mem, Evergreen.V71.ElmDoom.Shell, Evergreen.V70.ElmDoom.Sound, Evergreen.V70.ElmDoom.Thinker, Evergreen.V70.ElmDoom.Ticcmd, Evergreen.V70.ElmDoom.Video, Evergreen.V70.ElmDoom.Video.Internal, Evergreen.V70.ElmDoom.Wad, Evergreen.V70.ElmDoom.Wipe, Evergreen.V70.ElmDoom.World, Evergreen.V66.ElmSyntax, Evergreen.V69.Elmboy, Evergreen.V69.Email, Evergreen.V63.Email.Imap, Evergreen.V69.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V71.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V69.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V69.Git.Types, Evergreen.V70.GoGame, Evergreen.V68.GoGame.Bot, Evergreen.V68.GoGame.Rules, Evergreen.V69.GoGame.Types, Evergreen.V69.HackerNews, Evergreen.V69.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V68.Inspect, Evergreen.V69.Install, Evergreen.V69.Install.Types, Evergreen.V68.Interpreter.Machine, Evergreen.V68.Interpreter.Program, Evergreen.V72.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V68.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V71.MediaViewer, Evergreen.V69.MediaViewer.Types, Evergreen.V70.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V72.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V72.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V69.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V68.MsgHistory, Evergreen.V70.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V69.Music.Types, Evergreen.V69.Network, Evergreen.V29.Network.Ipv4, Evergreen.V69.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V69.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V71.Paint, Evergreen.V71.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V71.Reddit, Evergreen.V69.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V69.Reddit.Messages, Evergreen.V63.Reddit.PostId, Evergreen.V70.Reddit.Types, Evergreen.V72.Replay, Evergreen.V72.Replay.Stepper, Evergreen.V70.Replay.Types, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V71.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V69.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V70.Streamed, Evergreen.V68.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V72.Syncthing.Types, Evergreen.V70.TextCursor, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V69.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V71.Ui, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V69.VectorEditor.Types, Evergreen.V70.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V69.Weather.Types, Evergreen.V71.WebViewer, Evergreen.V71.WebViewer.Picture, Evergreen.V69.WebViewer.Types, Evergreen.V71.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V69.Wikipedia.Types, Evergreen.V72.Workers, Evergreen.V71.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V69.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V63.YouTube.Bilibili, Evergreen.V62.YouTube.Subtitles.
A function of version 73 can still be called as `Evergreen.V73.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V69.Code
import Evergreen.V69.Code.Types
import Evergreen.V70.TextCursor
import Evergreen.V71.ActiveTime
import Evergreen.V71.SystemInfo
import Evergreen.V71.SystemInfo.Types
import Evergreen.V71.Ui
import Evergreen.V71.YouTube
import Evergreen.V71.YouTube.Api
import Evergreen.V71.YouTube.Player
import Evergreen.V71.YouTube.Types
import Evergreen.V71.YouTube.Vimeo
import Evergreen.V72.FilePicker
import Evergreen.V72.Main
import Evergreen.V72.PictureZoom
import Evergreen.V72.UiId
import Evergreen.V73.Code
import Evergreen.V73.Code.Types
import Evergreen.V73.FilePicker
import Evergreen.V73.GithubApiKey
import Evergreen.V73.Main
import Evergreen.V73.PictureZoom
import Evergreen.V73.SystemInfo
import Evergreen.V73.SystemInfo.Types
import Evergreen.V73.UiId
import Evergreen.V73.YouTube
import Evergreen.V73.YouTube.Api
import Evergreen.V73.YouTube.Player
import Evergreen.V73.YouTube.Types
import Evergreen.V73.YouTube.Vimeo
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V72.Main.Model -> Evergreen.V73.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V72.Main.Model -> Evergreen.V73.Main.Model
migrate_Main_Model old =
    let
        uiState : Evergreen.V71.Ui.Model Evergreen.V73.UiId.UiId
        uiState =
            migrate_Ui_Model migrate_UiId_UiId old.uiState
    in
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
    , textCursor =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, cursor = migrate_TextCursor_Cursor migrate_UiId_UiId w3_r2.cursor })
            old.textCursor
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
    , activeTime = migrate_ActiveTime_ActiveTime migrate_UiId_App old.activeTime
    , systemInfo = migrate_SystemInfo_Model old.systemInfo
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
    , editor = old.editor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model uiState.uiState old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , notifications = old.notifications
    , uiState = uiState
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
    , asyncJobs = old.asyncJobs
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
    , syncthing = old.syncthing
    , atChat = old.atChat
    , replay = old.replay
    , msgHistory = old.msgHistory
    , auditLog = old.auditLog
    , calendar = old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    , goGame = old.goGame
    , doom = old.doom
    , pointerCaptured = old.pointerCaptured
    }


migrate_ActiveTime_ActiveTime :
    (old_app -> new_app)
    -> Evergreen.V71.ActiveTime.ActiveTime old_app
    -> Evergreen.V71.ActiveTime.ActiveTime new_app
migrate_ActiveTime_ActiveTime migrate_app old =
    case old of
        Evergreen.V71.ActiveTime.ActiveTime w3_x0 ->
            Evergreen.V71.ActiveTime.ActiveTime
                ((\w3_r1 ->
                    { days = SeqDict.map (\_ -> SeqDict.map (\_ -> migrate_ActiveTime_HourUse migrate_app)) w3_r1.days
                    , input = w3_r1.input
                    , used = Maybe.map (\w3_r3 -> { app = Maybe.map migrate_app w3_r3.app, at = w3_r3.at }) w3_r1.used
                    , lastTick = w3_r1.lastTick
                    }
                 )
                    w3_x0
                )


migrate_Code_Model :
    Evergreen.V71.Ui.UiState Evergreen.V73.UiId.UiId
    -> Evergreen.V69.Code.Model
    -> Evergreen.V73.Code.Model
migrate_Code_Model (Evergreen.V71.Ui.UiState uiState) old =
    { head = migrate_Code_Types_Head old.head
    , module_ = old.module_
    , saved = old.saved
    , removed = old.removed
    , stashes = List.map migrate_Code_Types_Stash old.stashes
    , nextId = old.nextId
    , program = old.program
    , asked = old.asked
    , build = Maybe.map migrate_Code_Types_BuildStatus old.build
    , showErrors = old.showErrors
    , committing = old.committing
    , git = migrate_Code_Types_Git old.git
    , githubApiKey =
        case SeqDict.get (Evergreen.V73.UiId.Code Evergreen.V73.Code.Types.TokenInput) uiState of
            Just (Evergreen.V71.Ui.TextInputState textInput) ->
                Evergreen.V73.GithubApiKey.GithubApiKey textInput.current.text |> Just

            _ ->
                Nothing
    , showOptions = False
    , newApp = old.newApp
    , finding = old.finding
    , findOptions = old.findOptions
    , back = List.map migrate_Code_Types_Place old.back
    , forward = List.map migrate_Code_Types_Place old.forward
    , lastPlace = Maybe.map migrate_Code_Types_Place old.lastPlace
    , moduleSearch = old.moduleSearch
    , showModules = old.showModules
    , lastShift = old.lastShift
    , lastKey = old.lastKey
    , usages = Maybe.map migrate_Code_Types_UsageList old.usages
    , actions = Maybe.map migrate_Code_Types_Actions old.actions
    , suggesting = Evergreen.V73.Code.NoSuggestions
    , histories = old.histories
    , shared = old.shared
    , confirmUndo = old.confirmUndo
    }


migrate_FilePicker_Model : Evergreen.V72.FilePicker.Model -> Evergreen.V73.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_Main_PowerAction : Evergreen.V72.Main.PowerAction -> Evergreen.V73.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V72.Main.PowerOff ->
            Evergreen.V73.Main.PowerOff

        Evergreen.V72.Main.Restart ->
            Evergreen.V73.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V72.Main.ScreenCapture -> Evergreen.V73.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V72.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V73.Main.PrintScreenHeld w3_x0

        Evergreen.V72.Main.Recording w3_x0 ->
            Evergreen.V73.Main.Recording w3_x0


migrate_PictureZoom_Model : Evergreen.V72.PictureZoom.Model -> Evergreen.V73.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_SystemInfo_Model : Evergreen.V71.SystemInfo.Model -> Evergreen.V73.SystemInfo.Model
migrate_SystemInfo_Model old =
    { tab = migrate_SystemInfo_Types_Tab old.tab
    , period = migrate_SystemInfo_Types_Period old.period
    , lastDay = old.lastDay
    }


migrate_SystemInfo_Types_FrameTiming :
    Evergreen.V71.SystemInfo.Types.FrameTiming
    -> Evergreen.V73.SystemInfo.Types.FrameTiming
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
    Evergreen.V71.SystemInfo.Types.RendererInfo
    -> Evergreen.V73.SystemInfo.Types.RendererInfo
migrate_SystemInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_SystemInfo_Types_Sleeps : Evergreen.V71.SystemInfo.Types.Sleeps -> Evergreen.V73.SystemInfo.Types.Sleeps
migrate_SystemInfo_Types_Sleeps old =
    { reports = List.map migrate_SystemInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_SystemInfo_Types_SystemStats :
    Evergreen.V71.SystemInfo.Types.SystemStats
    -> Evergreen.V73.SystemInfo.Types.SystemStats
migrate_SystemInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    , elmMemory = Nothing
    , dataDisk = Nothing
    }


migrate_TextCursor_Cursor :
    (old_id -> new_id)
    -> Evergreen.V70.TextCursor.Cursor old_id
    -> Evergreen.V70.TextCursor.Cursor new_id
migrate_TextCursor_Cursor migrate_id old =
    { scope = Maybe.map migrate_id old.scope
    , start = old.start
    , current = old.current
    , column = old.column
    }


migrate_Ui_LazyCache : Evergreen.V71.Ui.LazyCache old_id -> Evergreen.V71.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V71.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V71.Ui.Model old_id -> Evergreen.V71.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_UiId_App : Evergreen.V72.UiId.App -> Evergreen.V73.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V72.UiId.AboutApp ->
            Evergreen.V73.UiId.AboutApp

        Evergreen.V72.UiId.NewsApp ->
            Evergreen.V73.UiId.NewsApp

        Evergreen.V72.UiId.HackerNewsApp ->
            Evergreen.V73.UiId.HackerNewsApp

        Evergreen.V72.UiId.EmailApp ->
            Evergreen.V73.UiId.EmailApp

        Evergreen.V72.UiId.WebViewerApp ->
            Evergreen.V73.UiId.WebViewerApp

        Evergreen.V72.UiId.AsciiCollabApp ->
            Evergreen.V73.UiId.AsciiCollabApp

        Evergreen.V72.UiId.CalculatorApp ->
            Evergreen.V73.UiId.CalculatorApp

        Evergreen.V72.UiId.TicTacToeApp ->
            Evergreen.V73.UiId.TicTacToeApp

        Evergreen.V72.UiId.PaintApp ->
            Evergreen.V73.UiId.PaintApp

        Evergreen.V72.UiId.VectorEditorApp ->
            Evergreen.V73.UiId.VectorEditorApp

        Evergreen.V72.UiId.EditorApp ->
            Evergreen.V73.UiId.EditorApp

        Evergreen.V72.UiId.CodeApp ->
            Evergreen.V73.UiId.CodeApp

        Evergreen.V72.UiId.MediaViewerApp ->
            Evergreen.V73.UiId.MediaViewerApp

        Evergreen.V72.UiId.InstallApp ->
            Evergreen.V73.UiId.InstallApp

        Evergreen.V72.UiId.GitApp ->
            Evergreen.V73.UiId.GitApp

        Evergreen.V72.UiId.ModelViewerApp ->
            Evergreen.V73.UiId.ModelViewerApp

        Evergreen.V72.UiId.MidiViewerApp ->
            Evergreen.V73.UiId.MidiViewerApp

        Evergreen.V72.UiId.SystemInfoApp ->
            Evergreen.V73.UiId.SystemInfoApp

        Evergreen.V72.UiId.NetworkApp ->
            Evergreen.V73.UiId.NetworkApp

        Evergreen.V72.UiId.WeatherApp ->
            Evergreen.V73.UiId.WeatherApp

        Evergreen.V72.UiId.ChessApp ->
            Evergreen.V73.UiId.ChessApp

        Evergreen.V72.UiId.BlueskyApp ->
            Evergreen.V73.UiId.BlueskyApp

        Evergreen.V72.UiId.BlogsApp ->
            Evergreen.V73.UiId.BlogsApp

        Evergreen.V72.UiId.RedditApp ->
            Evergreen.V73.UiId.RedditApp

        Evergreen.V72.UiId.GameBoyApp ->
            Evergreen.V73.UiId.GameBoyApp

        Evergreen.V72.UiId.WorldMapApp ->
            Evergreen.V73.UiId.WorldMapApp

        Evergreen.V72.UiId.WikipediaApp ->
            Evergreen.V73.UiId.WikipediaApp

        Evergreen.V72.UiId.MusicApp ->
            Evergreen.V73.UiId.MusicApp

        Evergreen.V72.UiId.SpreadsheetApp ->
            Evergreen.V73.UiId.SpreadsheetApp

        Evergreen.V72.UiId.SyncthingApp ->
            Evergreen.V73.UiId.SyncthingApp

        Evergreen.V72.UiId.AtChatApp ->
            Evergreen.V73.UiId.AtChatApp

        Evergreen.V72.UiId.CalendarApp ->
            Evergreen.V73.UiId.CalendarApp

        Evergreen.V72.UiId.YouTubeApp ->
            Evergreen.V73.UiId.YouTubeApp

        Evergreen.V72.UiId.GoGameApp ->
            Evergreen.V73.UiId.GoGameApp

        Evergreen.V72.UiId.DoomApp ->
            Evergreen.V73.UiId.DoomApp


migrate_UiId_UiId : Evergreen.V72.UiId.UiId -> Evergreen.V73.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V72.UiId.SystemInfo w3_x0 ->
            Evergreen.V73.UiId.SystemInfo (migrate_SystemInfo_Types_UiId w3_x0)

        Evergreen.V72.UiId.Editor w3_x0 ->
            Evergreen.V73.UiId.Editor w3_x0

        Evergreen.V72.UiId.Weather w3_x0 ->
            Evergreen.V73.UiId.Weather w3_x0

        Evergreen.V72.UiId.PowerOffButton ->
            Evergreen.V73.UiId.PowerOffButton

        Evergreen.V72.UiId.RestartButton ->
            Evergreen.V73.UiId.RestartButton

        Evergreen.V72.UiId.ConfirmPowerButton ->
            Evergreen.V73.UiId.ConfirmPowerButton

        Evergreen.V72.UiId.CancelPowerButton ->
            Evergreen.V73.UiId.CancelPowerButton

        Evergreen.V72.UiId.RetryJobButton w3_x0 ->
            Evergreen.V73.UiId.RetryJobButton w3_x0

        Evergreen.V72.UiId.StopJobButton w3_x0 ->
            Evergreen.V73.UiId.StopJobButton w3_x0

        Evergreen.V72.UiId.NotificationButton w3_x0 ->
            Evergreen.V73.UiId.NotificationButton w3_x0

        Evergreen.V72.UiId.BrightnessDownButton ->
            Evergreen.V73.UiId.BrightnessDownButton

        Evergreen.V72.UiId.BrightnessUpButton ->
            Evergreen.V73.UiId.BrightnessUpButton

        Evergreen.V72.UiId.VolumeDownButton ->
            Evergreen.V73.UiId.VolumeDownButton

        Evergreen.V72.UiId.VolumeUpButton ->
            Evergreen.V73.UiId.VolumeUpButton

        Evergreen.V72.UiId.MuteButton ->
            Evergreen.V73.UiId.MuteButton

        Evergreen.V72.UiId.TestSoundButton ->
            Evergreen.V73.UiId.TestSoundButton

        Evergreen.V72.UiId.OlderSoundDriverButton ->
            Evergreen.V73.UiId.OlderSoundDriverButton

        Evergreen.V72.UiId.Network w3_x0 ->
            Evergreen.V73.UiId.Network w3_x0

        Evergreen.V72.UiId.Calculator w3_x0 ->
            Evergreen.V73.UiId.Calculator w3_x0

        Evergreen.V72.UiId.TicTacToe w3_x0 ->
            Evergreen.V73.UiId.TicTacToe w3_x0

        Evergreen.V72.UiId.Paint w3_x0 ->
            Evergreen.V73.UiId.Paint w3_x0

        Evergreen.V72.UiId.Code w3_x0 ->
            Evergreen.V73.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V72.UiId.News w3_x0 ->
            Evergreen.V73.UiId.News w3_x0

        Evergreen.V72.UiId.HackerNews w3_x0 ->
            Evergreen.V73.UiId.HackerNews w3_x0

        Evergreen.V72.UiId.AsciiCollab w3_x0 ->
            Evergreen.V73.UiId.AsciiCollab w3_x0

        Evergreen.V72.UiId.Email w3_x0 ->
            Evergreen.V73.UiId.Email w3_x0

        Evergreen.V72.UiId.WebViewer w3_x0 ->
            Evergreen.V73.UiId.WebViewer w3_x0

        Evergreen.V72.UiId.MediaViewer w3_x0 ->
            Evergreen.V73.UiId.MediaViewer w3_x0

        Evergreen.V72.UiId.Install w3_x0 ->
            Evergreen.V73.UiId.Install w3_x0

        Evergreen.V72.UiId.Git w3_x0 ->
            Evergreen.V73.UiId.Git w3_x0

        Evergreen.V72.UiId.ModelViewer w3_x0 ->
            Evergreen.V73.UiId.ModelViewer w3_x0

        Evergreen.V72.UiId.MidiViewer w3_x0 ->
            Evergreen.V73.UiId.MidiViewer w3_x0

        Evergreen.V72.UiId.VectorEditor w3_x0 ->
            Evergreen.V73.UiId.VectorEditor w3_x0

        Evergreen.V72.UiId.Chess w3_x0 ->
            Evergreen.V73.UiId.Chess w3_x0

        Evergreen.V72.UiId.Bluesky w3_x0 ->
            Evergreen.V73.UiId.Bluesky w3_x0

        Evergreen.V72.UiId.Blogs w3_x0 ->
            Evergreen.V73.UiId.Blogs w3_x0

        Evergreen.V72.UiId.Reddit w3_x0 ->
            Evergreen.V73.UiId.Reddit w3_x0

        Evergreen.V72.UiId.GameBoy w3_x0 ->
            Evergreen.V73.UiId.GameBoy w3_x0

        Evergreen.V72.UiId.WorldMap w3_x0 ->
            Evergreen.V73.UiId.WorldMap w3_x0

        Evergreen.V72.UiId.Wikipedia w3_x0 ->
            Evergreen.V73.UiId.Wikipedia w3_x0

        Evergreen.V72.UiId.Music w3_x0 ->
            Evergreen.V73.UiId.Music w3_x0

        Evergreen.V72.UiId.Spreadsheet w3_x0 ->
            Evergreen.V73.UiId.Spreadsheet w3_x0

        Evergreen.V72.UiId.Syncthing w3_x0 ->
            Evergreen.V73.UiId.Syncthing w3_x0

        Evergreen.V72.UiId.AtChat w3_x0 ->
            Evergreen.V73.UiId.AtChat w3_x0

        Evergreen.V72.UiId.Replay w3_x0 ->
            Evergreen.V73.UiId.Replay w3_x0

        Evergreen.V72.UiId.Calendar w3_x0 ->
            Evergreen.V73.UiId.Calendar w3_x0

        Evergreen.V72.UiId.SaveablePicture w3_x0 ->
            Evergreen.V73.UiId.SaveablePicture w3_x0

        Evergreen.V72.UiId.SavePictureButton w3_x0 ->
            Evergreen.V73.UiId.SavePictureButton w3_x0

        Evergreen.V72.UiId.PictureZoomOverlay ->
            Evergreen.V73.UiId.PictureZoomOverlay

        Evergreen.V72.UiId.FilePicker w3_x0 ->
            Evergreen.V73.UiId.FilePicker w3_x0

        Evergreen.V72.UiId.YouTube w3_x0 ->
            Evergreen.V73.UiId.YouTube (migrate_YouTube_Types_UiId w3_x0)

        Evergreen.V72.UiId.GoGame w3_x0 ->
            Evergreen.V73.UiId.GoGame w3_x0

        Evergreen.V72.UiId.Doom w3_x0 ->
            Evergreen.V73.UiId.Doom w3_x0

        Evergreen.V72.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V73.UiId.UiSourceMapLine w3_x0

        Evergreen.V72.UiId.Lazy w3_x0 ->
            Evergreen.V73.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V72.UiId.AppFrame w3_x0 ->
            Evergreen.V73.UiId.AppFrame (migrate_UiId_App w3_x0)

        Evergreen.V72.UiId.AppListOverlay ->
            Evergreen.V73.UiId.AppListOverlay

        Evergreen.V72.UiId.AppListStart w3_x0 ->
            Evergreen.V73.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V72.UiId.AppListPanel ->
            Evergreen.V73.UiId.AppListPanel

        Evergreen.V72.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V73.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V72.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V73.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V72.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V73.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V72.UiId.AppListChooseKey ->
            Evergreen.V73.UiId.AppListChooseKey

        Evergreen.V72.UiId.AppListText ->
            Evergreen.V73.UiId.AppListText


migrate_YouTube_Model : Evergreen.V71.YouTube.Model -> Evergreen.V73.YouTube.Model
migrate_YouTube_Model old =
    { visit = migrate_YouTube_Visit old.visit
    , back = List.map migrate_YouTube_Visit old.back
    , forward = List.map migrate_YouTube_Visit old.forward
    , player = Maybe.map migrate_YouTube_Player_Player old.player
    , subscriptions = List.map migrate_YouTube_Api_Channel old.subscriptions
    , feeds =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_YouTube_Types_ChannelId w3_p1_k, List.map migrate_YouTube_Api_Video w3_p1_v )
                )
                (SeqDict.toList old.feeds)
            )
    , feedRequests = SeqDict.map (\_ -> migrate_YouTube_Types_ChannelId) old.feedRequests
    , history = List.map migrate_YouTube_Watched old.history
    , filter = migrate_YouTube_Types_Filter old.filter
    , hiddenChannels =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_YouTube_Types_ChannelId w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.hiddenChannels)
            )
    , nameRequests = SeqDict.map (\_ -> migrate_YouTube_Types_ChannelId) old.nameRequests
    , hiddenThumbnails = SeqSet.fromList (List.map migrate_YouTube_Types_ChannelId (SeqSet.toList old.hiddenThumbnails))
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = old.showsSubtitles
    , subtitles = migrate_YouTube_Subtitles old.subtitles
    , hasCopiedLink = False
    , pictures =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_YouTube_PictureAddress w3_p1_k, migrate_YouTube_PictureEntry w3_p1_v )
                )
                (SeqDict.toList old.pictures)
            )
    , avatarRequests = SeqDict.map (\_ -> migrate_YouTube_Types_ChannelId) old.avatarRequests
    , counter = old.counter
    }


migrate_ActiveTime_HourUse :
    (old_app -> new_app)
    -> Evergreen.V71.ActiveTime.HourUse old_app
    -> Evergreen.V71.ActiveTime.HourUse new_app
migrate_ActiveTime_HourUse migrate_app old =
    { total = Quantity.unsafe (Quantity.unwrap old.total)
    , apps =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_app w3_p1_k, (\w3_e1 -> Quantity.unsafe (Quantity.unwrap w3_e1)) w3_p1_v )
                )
                (SeqDict.toList old.apps)
            )
    }


migrate_Code_Types_Actions : Evergreen.V69.Code.Types.Actions -> Evergreen.V73.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V69.Code.Types.BuildStatus -> Evergreen.V73.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V69.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V73.Code.Types.BuildRunning w3_x0

        Evergreen.V69.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V73.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V69.Code.Types.Built w3_x0 ->
            Evergreen.V73.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V69.Code.Types.Git -> Evergreen.V73.Code.Types.Git
migrate_Code_Types_Git old =
    { status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Head : Evergreen.V69.Code.Types.Head -> Evergreen.V73.Code.Types.Head
migrate_Code_Types_Head old =
    { commit = old.commit
    , branch = old.branch
    , files = old.files
    }


migrate_Code_Types_Place : Evergreen.V69.Code.Types.Place -> Evergreen.V73.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_Stash : Evergreen.V69.Code.Types.Stash -> Evergreen.V73.Code.Types.Stash
migrate_Code_Types_Stash old =
    { id = old.id
    , commit = old.commit
    , branch = old.branch
    , saved = old.saved
    , removed = old.removed
    , base = old.base
    , baseKnown = old.baseKnown
    , reason = old.reason
    }


migrate_Code_Types_UsageList : Evergreen.V69.Code.Types.UsageList -> Evergreen.V73.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_PictureZoom_Zoom : Evergreen.V72.PictureZoom.Zoom -> Evergreen.V73.PictureZoom.Zoom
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


migrate_SystemInfo_Types_Period : Evergreen.V71.SystemInfo.Types.Period -> Evergreen.V73.SystemInfo.Types.Period
migrate_SystemInfo_Types_Period old =
    case old of
        Evergreen.V71.SystemInfo.Types.OneDay ->
            Evergreen.V73.SystemInfo.Types.OneDay

        Evergreen.V71.SystemInfo.Types.SevenDays ->
            Evergreen.V73.SystemInfo.Types.SevenDays

        Evergreen.V71.SystemInfo.Types.ThirtyDays ->
            Evergreen.V73.SystemInfo.Types.ThirtyDays

        Evergreen.V71.SystemInfo.Types.AllTime ->
            Evergreen.V73.SystemInfo.Types.AllTime


migrate_SystemInfo_Types_Tab : Evergreen.V71.SystemInfo.Types.Tab -> Evergreen.V73.SystemInfo.Types.Tab
migrate_SystemInfo_Types_Tab old =
    case old of
        Evergreen.V71.SystemInfo.Types.ComputerTab ->
            Evergreen.V73.SystemInfo.Types.ComputerTab

        Evergreen.V71.SystemInfo.Types.ActiveTimeTab ->
            Evergreen.V73.SystemInfo.Types.ActiveTimeTab


migrate_SystemInfo_Types_SleepReport :
    Evergreen.V71.SystemInfo.Types.SleepReport
    -> Evergreen.V73.SystemInfo.Types.SleepReport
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


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V71.Ui.UiState old_id -> Evergreen.V71.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V71.Ui.UiState w3_x0 ->
            Evergreen.V71.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_Code_Types_UiId : Evergreen.V69.Code.Types.UiId -> Evergreen.V73.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V69.Code.Types.AroundText ->
            Evergreen.V73.Code.Types.AroundText

        Evergreen.V69.Code.Types.Input ->
            Evergreen.V73.Code.Types.Input

        Evergreen.V69.Code.Types.ModulesViewport ->
            Evergreen.V73.Code.Types.ModulesViewport

        Evergreen.V69.Code.Types.ModulesButton ->
            Evergreen.V73.Code.Types.ModulesButton

        Evergreen.V69.Code.Types.ModulesPanel ->
            Evergreen.V73.Code.Types.ModulesPanel

        Evergreen.V69.Code.Types.ModuleSearchInput ->
            Evergreen.V73.Code.Types.ModuleSearchInput

        Evergreen.V69.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V73.Code.Types.ModuleButton w3_x0

        Evergreen.V69.Code.Types.SaveButton ->
            Evergreen.V73.Code.Types.SaveButton

        Evergreen.V69.Code.Types.RevertButton ->
            Evergreen.V73.Code.Types.RevertButton

        Evergreen.V69.Code.Types.BuildButton ->
            Evergreen.V73.Code.Types.BuildButton

        Evergreen.V69.Code.Types.DeployedButton ->
            Evergreen.V73.Code.Types.DeployedButton

        Evergreen.V69.Code.Types.ErrorsCloseButton ->
            Evergreen.V73.Code.Types.ErrorsCloseButton

        Evergreen.V69.Code.Types.ErrorsViewport ->
            Evergreen.V73.Code.Types.ErrorsViewport

        Evergreen.V69.Code.Types.CommitButton ->
            Evergreen.V73.Code.Types.CommitButton

        Evergreen.V69.Code.Types.CommitCloseButton ->
            Evergreen.V73.Code.Types.CommitCloseButton

        Evergreen.V69.Code.Types.CommitViewport ->
            Evergreen.V73.Code.Types.CommitViewport

        Evergreen.V69.Code.Types.TokenInput ->
            Evergreen.V73.Code.Types.TokenInput

        Evergreen.V69.Code.Types.MessageInput ->
            Evergreen.V73.Code.Types.MessageInput

        Evergreen.V69.Code.Types.PushButton ->
            Evergreen.V73.Code.Types.PushButton

        Evergreen.V69.Code.Types.FindInput ->
            Evergreen.V73.Code.Types.FindInput

        Evergreen.V69.Code.Types.MatchCaseCheckbox ->
            Evergreen.V73.Code.Types.MatchCaseCheckbox

        Evergreen.V69.Code.Types.WholeWordCheckbox ->
            Evergreen.V73.Code.Types.WholeWordCheckbox

        Evergreen.V69.Code.Types.ReplaceInput ->
            Evergreen.V73.Code.Types.ReplaceInput

        Evergreen.V69.Code.Types.FindPreviousButton ->
            Evergreen.V73.Code.Types.FindPreviousButton

        Evergreen.V69.Code.Types.FindNextButton ->
            Evergreen.V73.Code.Types.FindNextButton

        Evergreen.V69.Code.Types.ReplaceButton ->
            Evergreen.V73.Code.Types.ReplaceButton

        Evergreen.V69.Code.Types.ReplaceAllButton ->
            Evergreen.V73.Code.Types.ReplaceAllButton

        Evergreen.V69.Code.Types.FindCloseButton ->
            Evergreen.V73.Code.Types.FindCloseButton

        Evergreen.V69.Code.Types.UsagesViewport ->
            Evergreen.V73.Code.Types.UsagesViewport

        Evergreen.V69.Code.Types.UsageButton w3_x0 ->
            Evergreen.V73.Code.Types.UsageButton w3_x0

        Evergreen.V69.Code.Types.UsagesCloseButton ->
            Evergreen.V73.Code.Types.UsagesCloseButton

        Evergreen.V69.Code.Types.ProblemsViewport ->
            Evergreen.V73.Code.Types.ProblemsViewport

        Evergreen.V69.Code.Types.NextProblem ->
            Evergreen.V73.Code.Types.NextProblem

        Evergreen.V69.Code.Types.FixButton ->
            Evergreen.V73.Code.Types.FixButton

        Evergreen.V69.Code.Types.ActionButton w3_x0 ->
            Evergreen.V73.Code.Types.ActionButton w3_x0

        Evergreen.V69.Code.Types.MoveTargetInput ->
            Evergreen.V73.Code.Types.MoveTargetInput

        Evergreen.V69.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V73.Code.Types.MoveTargetButton w3_x0

        Evergreen.V69.Code.Types.RenameInput ->
            Evergreen.V73.Code.Types.RenameInput

        Evergreen.V69.Code.Types.MigrationTypeInput ->
            Evergreen.V73.Code.Types.MigrationTypeInput

        Evergreen.V69.Code.Types.NewAppButton ->
            Evergreen.V73.Code.Types.NewAppButton

        Evergreen.V69.Code.Types.NewAppViewport ->
            Evergreen.V73.Code.Types.NewAppViewport

        Evergreen.V69.Code.Types.NewAppInput ->
            Evergreen.V73.Code.Types.NewAppInput

        Evergreen.V69.Code.Types.NewAppCreateButton ->
            Evergreen.V73.Code.Types.NewAppCreateButton

        Evergreen.V69.Code.Types.NewAppCloseButton ->
            Evergreen.V73.Code.Types.NewAppCloseButton


migrate_SystemInfo_Types_UiId : Evergreen.V71.SystemInfo.Types.UiId -> Evergreen.V73.SystemInfo.Types.UiId
migrate_SystemInfo_Types_UiId old =
    case old of
        Evergreen.V71.SystemInfo.Types.RowsViewport ->
            Evergreen.V73.SystemInfo.Types.RowsViewport

        Evergreen.V71.SystemInfo.Types.TabButton w3_x0 ->
            Evergreen.V73.SystemInfo.Types.TabButton (migrate_SystemInfo_Types_Tab w3_x0)

        Evergreen.V71.SystemInfo.Types.ActiveTimeViewport ->
            Evergreen.V73.SystemInfo.Types.ActiveTimeViewport

        Evergreen.V71.SystemInfo.Types.PeriodButton w3_x0 ->
            Evergreen.V73.SystemInfo.Types.PeriodButton (migrate_SystemInfo_Types_Period w3_x0)

        Evergreen.V71.SystemInfo.Types.EarlierButton ->
            Evergreen.V73.SystemInfo.Types.EarlierButton

        Evergreen.V71.SystemInfo.Types.LaterButton ->
            Evergreen.V73.SystemInfo.Types.LaterButton

        Evergreen.V71.SystemInfo.Types.DayBar w3_x0 ->
            Evergreen.V73.SystemInfo.Types.DayBar w3_x0


migrate_UiId_LazyKey : Evergreen.V72.UiId.LazyKey -> Evergreen.V73.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V72.UiId.Restored ->
            Evergreen.V73.UiId.Restored


migrate_YouTube_Types_UiId : Evergreen.V71.YouTube.Types.UiId -> Evergreen.V73.YouTube.Types.UiId
migrate_YouTube_Types_UiId old =
    case old of
        Evergreen.V71.YouTube.Types.SearchInput ->
            Evergreen.V73.YouTube.Types.SearchInput

        Evergreen.V71.YouTube.Types.SearchButton ->
            Evergreen.V73.YouTube.Types.SearchButton

        Evergreen.V71.YouTube.Types.SearchBilibiliButton ->
            Evergreen.V73.YouTube.Types.SearchBilibiliButton

        Evergreen.V71.YouTube.Types.BackButton ->
            Evergreen.V73.YouTube.Types.BackButton

        Evergreen.V71.YouTube.Types.ForwardButton ->
            Evergreen.V73.YouTube.Types.ForwardButton

        Evergreen.V71.YouTube.Types.SubscriptionsButton ->
            Evergreen.V73.YouTube.Types.SubscriptionsButton

        Evergreen.V71.YouTube.Types.HistoryButton ->
            Evergreen.V73.YouTube.Types.HistoryButton

        Evergreen.V71.YouTube.Types.BilibiliButton ->
            Evergreen.V73.YouTube.Types.BilibiliButton

        Evergreen.V71.YouTube.Types.VimeoButton ->
            Evergreen.V73.YouTube.Types.VimeoButton

        Evergreen.V71.YouTube.Types.RefreshButton ->
            Evergreen.V73.YouTube.Types.RefreshButton

        Evergreen.V71.YouTube.Types.MoreButton ->
            Evergreen.V73.YouTube.Types.MoreButton

        Evergreen.V71.YouTube.Types.PageViewport w3_x0 ->
            Evergreen.V73.YouTube.Types.PageViewport w3_x0

        Evergreen.V71.YouTube.Types.RelatedViewport ->
            Evergreen.V73.YouTube.Types.RelatedViewport

        Evergreen.V71.YouTube.Types.ItemButton w3_x0 ->
            Evergreen.V73.YouTube.Types.ItemButton w3_x0

        Evergreen.V71.YouTube.Types.ItemChannelButton w3_x0 ->
            Evergreen.V73.YouTube.Types.ItemChannelButton w3_x0

        Evergreen.V71.YouTube.Types.ChannelButton w3_x0 ->
            Evergreen.V73.YouTube.Types.ChannelButton (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V71.YouTube.Types.SubscribeButton ->
            Evergreen.V73.YouTube.Types.SubscribeButton

        Evergreen.V71.YouTube.Types.ClearHistoryButton ->
            Evergreen.V73.YouTube.Types.ClearHistoryButton

        Evergreen.V71.YouTube.Types.FilterButton w3_x0 ->
            Evergreen.V73.YouTube.Types.FilterButton (migrate_YouTube_Types_Filter w3_x0)

        Evergreen.V71.YouTube.Types.HideChannelButton w3_x0 ->
            Evergreen.V73.YouTube.Types.HideChannelButton w3_x0

        Evergreen.V71.YouTube.Types.UnhideChannelButton w3_x0 ->
            Evergreen.V73.YouTube.Types.UnhideChannelButton (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V71.YouTube.Types.HideThumbnailsButton w3_x0 ->
            Evergreen.V73.YouTube.Types.HideThumbnailsButton w3_x0

        Evergreen.V71.YouTube.Types.ChannelThumbnailsButton ->
            Evergreen.V73.YouTube.Types.ChannelThumbnailsButton

        Evergreen.V71.YouTube.Types.OptionsButton ->
            Evergreen.V73.YouTube.Types.OptionsButton

        Evergreen.V71.YouTube.Types.OptionsViewport ->
            Evergreen.V73.YouTube.Types.OptionsViewport

        Evergreen.V71.YouTube.Types.Picture ->
            Evergreen.V73.YouTube.Types.Picture

        Evergreen.V71.YouTube.Types.PlayButton ->
            Evergreen.V73.YouTube.Types.PlayButton

        Evergreen.V71.YouTube.Types.SeekBar ->
            Evergreen.V73.YouTube.Types.SeekBar

        Evergreen.V71.YouTube.Types.MuteButton ->
            Evergreen.V73.YouTube.Types.MuteButton

        Evergreen.V71.YouTube.Types.VolumeSlider ->
            Evergreen.V73.YouTube.Types.VolumeSlider

        Evergreen.V71.YouTube.Types.WideButton ->
            Evergreen.V73.YouTube.Types.WideButton

        Evergreen.V71.YouTube.Types.SubtitlesButton ->
            Evergreen.V73.YouTube.Types.SubtitlesButton

        Evergreen.V71.YouTube.Types.QualityButton w3_x0 ->
            Evergreen.V73.YouTube.Types.QualityButton w3_x0

        Evergreen.V71.YouTube.Types.TryAgainButton ->
            Evergreen.V73.YouTube.Types.TryAgainButton

        Evergreen.V71.YouTube.Types.TextLink ->
            Evergreen.V73.YouTube.Types.TextLink


migrate_YouTube_PictureAddress : Evergreen.V71.YouTube.PictureAddress -> Evergreen.V73.YouTube.PictureAddress
migrate_YouTube_PictureAddress old =
    case old of
        Evergreen.V71.YouTube.PictureAddress w3_x0 ->
            Evergreen.V73.YouTube.PictureAddress w3_x0


migrate_YouTube_PictureEntry : Evergreen.V71.YouTube.PictureEntry -> Evergreen.V73.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Subtitles : Evergreen.V71.YouTube.Subtitles -> Evergreen.V73.YouTube.Subtitles
migrate_YouTube_Subtitles old =
    case old of
        Evergreen.V71.YouTube.NotAsked ->
            Evergreen.V73.YouTube.NotAsked

        Evergreen.V71.YouTube.WaitingForSubtitles w3_x0 ->
            Evergreen.V73.YouTube.WaitingForSubtitles w3_x0

        Evergreen.V71.YouTube.GotSubtitles w3_x0 ->
            Evergreen.V73.YouTube.GotSubtitles w3_x0

        Evergreen.V71.YouTube.SubtitlesFailed w3_x0 ->
            Evergreen.V73.YouTube.SubtitlesFailed w3_x0


migrate_YouTube_Visit : Evergreen.V71.YouTube.Visit -> Evergreen.V73.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = Maybe.map migrate_YouTube_Api_Channel old.channel
    , items = List.map migrate_YouTube_Api_Item old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V71.YouTube.Watched -> Evergreen.V73.YouTube.Watched
migrate_YouTube_Watched old =
    { video = migrate_YouTube_Api_Video old.video
    , position = old.position
    }


migrate_YouTube_Api_Channel : Evergreen.V71.YouTube.Api.Channel -> Evergreen.V73.YouTube.Api.Channel
migrate_YouTube_Api_Channel old =
    { id = migrate_YouTube_Types_ChannelId old.id
    , name = old.name
    , about = old.about
    , avatar = old.avatar
    }


migrate_YouTube_Api_Video : Evergreen.V71.YouTube.Api.Video -> Evergreen.V73.YouTube.Api.Video
migrate_YouTube_Api_Video old =
    { id = migrate_YouTube_Types_VideoId old.id
    , title = old.title
    , channel = old.channel
    , channelId = Maybe.map migrate_YouTube_Types_ChannelId old.channelId
    , thumbnail = old.thumbnail
    , length = old.length
    , views = old.views
    , age = migrate_YouTube_Api_Age old.age
    , isShort = old.isShort
    }


migrate_YouTube_Player_Player : Evergreen.V71.YouTube.Player.Player -> Evergreen.V73.YouTube.Player.Player
migrate_YouTube_Player_Player old =
    case old of
        Evergreen.V71.YouTube.Player.Player w3_x0 ->
            Evergreen.V73.YouTube.Player.Player
                ((\w3_r1 ->
                    { id = migrate_YouTube_Types_VideoId w3_r1.id
                    , info = Maybe.map migrate_YouTube_Api_Info w3_r1.info
                    , asking = migrate_YouTube_Player_Asking w3_r1.asking
                    , isStale = w3_r1.isStale
                    , stage = migrate_YouTube_Player_Stage w3_r1.stage
                    , quality = w3_r1.quality
                    , position = w3_r1.position
                    , playingSince = w3_r1.playingSince
                    , wantsToPlay = w3_r1.wantsToPlay
                    , lastFrame = w3_r1.lastFrame
                    , waitingFor = SeqDict.map (\_ -> migrate_YouTube_Player_Wanted) w3_r1.waitingFor
                    , failures = w3_r1.failures
                    , retryAt = w3_r1.retryAt
                    , error = w3_r1.error
                    }
                 )
                    w3_x0
                )


migrate_YouTube_Types_ChannelId : Evergreen.V71.YouTube.Types.ChannelId -> Evergreen.V73.YouTube.Types.ChannelId
migrate_YouTube_Types_ChannelId old =
    case old of
        Evergreen.V71.YouTube.Types.YouTubeChannel w3_x0 ->
            Evergreen.V73.YouTube.Types.YouTubeChannel w3_x0

        Evergreen.V71.YouTube.Types.VimeoChannel w3_x0 ->
            Evergreen.V73.YouTube.Types.VimeoChannel w3_x0


migrate_YouTube_Types_Filter : Evergreen.V71.YouTube.Types.Filter -> Evergreen.V73.YouTube.Types.Filter
migrate_YouTube_Types_Filter old =
    case old of
        Evergreen.V71.YouTube.Types.AllVideos ->
            Evergreen.V73.YouTube.Types.AllVideos

        Evergreen.V71.YouTube.Types.NormalVideos ->
            Evergreen.V73.YouTube.Types.NormalVideos

        Evergreen.V71.YouTube.Types.ShortVideos ->
            Evergreen.V73.YouTube.Types.ShortVideos


migrate_Code_Types_ActionsStep : Evergreen.V69.Code.Types.ActionsStep -> Evergreen.V73.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V69.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V73.Code.Types.ChoosingAction w3_x0

        Evergreen.V69.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V73.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V69.Code.Types.Renaming ->
            Evergreen.V73.Code.Types.Renaming

        Evergreen.V69.Code.Types.WritingMigration w3_x0 w3_x1 ->
            Evergreen.V73.Code.Types.WritingMigration w3_x0 w3_x1

        Evergreen.V69.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V73.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V69.Code.Types.GitStatus -> Evergreen.V73.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V69.Code.Types.GitIdle ->
            Evergreen.V73.Code.Types.GitIdle

        Evergreen.V69.Code.Types.GitWorking w3_x0 ->
            Evergreen.V73.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V69.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V73.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V69.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V73.Code.Types.GitFailed w3_x0 w3_x1


migrate_PictureZoom_Leaving : Evergreen.V72.PictureZoom.Leaving -> Evergreen.V73.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V72.PictureZoom.Placement -> Evergreen.V73.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V72.PictureZoom.State -> Evergreen.V73.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V72.PictureZoom.Fetching w3_x0 ->
            Evergreen.V73.PictureZoom.Fetching w3_x0

        Evergreen.V72.PictureZoom.Decoding w3_x0 ->
            Evergreen.V73.PictureZoom.Decoding w3_x0

        Evergreen.V72.PictureZoom.Shown w3_x0 ->
            Evergreen.V73.PictureZoom.Shown w3_x0

        Evergreen.V72.PictureZoom.Failed ->
            Evergreen.V73.PictureZoom.Failed


migrate_YouTube_PictureState : Evergreen.V71.YouTube.PictureState -> Evergreen.V73.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V71.YouTube.PictureLoading ->
            Evergreen.V73.YouTube.PictureLoading

        Evergreen.V71.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V73.YouTube.PictureLoaded w3_x0

        Evergreen.V71.YouTube.PictureFailed ->
            Evergreen.V73.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V71.YouTube.Page -> Evergreen.V73.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V71.YouTube.SubscriptionsPage ->
            Evergreen.V73.YouTube.SubscriptionsPage

        Evergreen.V71.YouTube.HistoryPage ->
            Evergreen.V73.YouTube.HistoryPage

        Evergreen.V71.YouTube.ResultsPage w3_x0 ->
            Evergreen.V73.YouTube.ResultsPage w3_x0

        Evergreen.V71.YouTube.BilibiliResultsPage w3_x0 ->
            Evergreen.V73.YouTube.BilibiliResultsPage w3_x0

        Evergreen.V71.YouTube.BilibiliPage ->
            Evergreen.V73.YouTube.BilibiliPage

        Evergreen.V71.YouTube.ChannelPage w3_x0 ->
            Evergreen.V73.YouTube.ChannelPage (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V71.YouTube.WatchPage w3_x0 ->
            Evergreen.V73.YouTube.WatchPage (migrate_YouTube_Api_Video w3_x0)

        Evergreen.V71.YouTube.OptionsPage ->
            Evergreen.V73.YouTube.OptionsPage


migrate_YouTube_Waiting : Evergreen.V71.YouTube.Waiting -> Evergreen.V73.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V71.YouTube.NotWaiting ->
            Evergreen.V73.YouTube.NotWaiting

        Evergreen.V71.YouTube.WaitingForList w3_x0 ->
            Evergreen.V73.YouTube.WaitingForList w3_x0

        Evergreen.V71.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V73.YouTube.WaitingForMore w3_x0


migrate_YouTube_Api_Item : Evergreen.V71.YouTube.Api.Item -> Evergreen.V73.YouTube.Api.Item
migrate_YouTube_Api_Item old =
    case old of
        Evergreen.V71.YouTube.Api.VideoItem w3_x0 ->
            Evergreen.V73.YouTube.Api.VideoItem (migrate_YouTube_Api_Video w3_x0)

        Evergreen.V71.YouTube.Api.ChannelItem w3_x0 ->
            Evergreen.V73.YouTube.Api.ChannelItem (migrate_YouTube_Api_Channel w3_x0)


migrate_YouTube_Api_Age : Evergreen.V71.YouTube.Api.Age -> Evergreen.V73.YouTube.Api.Age
migrate_YouTube_Api_Age old =
    case old of
        Evergreen.V71.YouTube.Api.Ago w3_x0 ->
            Evergreen.V73.YouTube.Api.Ago w3_x0

        Evergreen.V71.YouTube.Api.At w3_x0 ->
            Evergreen.V73.YouTube.Api.At w3_x0


migrate_YouTube_Types_VideoId : Evergreen.V71.YouTube.Types.VideoId -> Evergreen.V73.YouTube.Types.VideoId
migrate_YouTube_Types_VideoId old =
    case old of
        Evergreen.V71.YouTube.Types.YouTubeVideo w3_x0 ->
            Evergreen.V73.YouTube.Types.YouTubeVideo w3_x0

        Evergreen.V71.YouTube.Types.VimeoVideo w3_x0 ->
            Evergreen.V73.YouTube.Types.VimeoVideo w3_x0

        Evergreen.V71.YouTube.Types.BilibiliVideo w3_x0 ->
            Evergreen.V73.YouTube.Types.BilibiliVideo w3_x0


migrate_YouTube_Api_Info : Evergreen.V71.YouTube.Api.Info -> Evergreen.V73.YouTube.Api.Info
migrate_YouTube_Api_Info old =
    { title = old.title
    , channel = old.channel
    , channelId = Maybe.map migrate_YouTube_Types_ChannelId old.channelId
    , thumbnail = old.thumbnail
    , description = old.description
    , views = old.views
    , seconds = old.seconds
    , formats = List.map migrate_YouTube_Api_Format old.formats
    , sound = migrate_YouTube_Api_Format old.sound
    }


migrate_YouTube_Player_Asking : Evergreen.V71.YouTube.Player.Asking -> Evergreen.V73.YouTube.Player.Asking
migrate_YouTube_Player_Asking old =
    case old of
        Evergreen.V71.YouTube.Player.AskedNothing ->
            Evergreen.V73.YouTube.Player.AskedNothing

        Evergreen.V71.YouTube.Player.HasVimeoConfig w3_x0 ->
            Evergreen.V73.YouTube.Player.HasVimeoConfig (migrate_YouTube_Vimeo_Config w3_x0)

        Evergreen.V71.YouTube.Player.HasBilibiliVisitor w3_x0 ->
            Evergreen.V73.YouTube.Player.HasBilibiliVisitor w3_x0

        Evergreen.V71.YouTube.Player.HasBilibiliDetails w3_x0 ->
            Evergreen.V73.YouTube.Player.HasBilibiliDetails w3_x0


migrate_YouTube_Player_Stage : Evergreen.V71.YouTube.Player.Stage -> Evergreen.V73.YouTube.Player.Stage
migrate_YouTube_Player_Stage old =
    case old of
        Evergreen.V71.YouTube.Player.Starting w3_x0 ->
            Evergreen.V73.YouTube.Player.Starting w3_x0

        Evergreen.V71.YouTube.Player.Started w3_x0 ->
            Evergreen.V73.YouTube.Player.Started w3_x0


migrate_YouTube_Player_Wanted : Evergreen.V71.YouTube.Player.Wanted -> Evergreen.V73.YouTube.Player.Wanted
migrate_YouTube_Player_Wanted old =
    case old of
        Evergreen.V71.YouTube.Player.InfoWanted ->
            Evergreen.V73.YouTube.Player.InfoWanted

        Evergreen.V71.YouTube.Player.StartWanted w3_x0 ->
            Evergreen.V73.YouTube.Player.StartWanted w3_x0

        Evergreen.V71.YouTube.Player.PieceWanted w3_x0 w3_x1 ->
            Evergreen.V73.YouTube.Player.PieceWanted w3_x0 w3_x1


migrate_Code_Types_GitWork : Evergreen.V69.Code.Types.GitWork -> Evergreen.V73.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = Evergreen.V73.GithubApiKey.GithubApiKey old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    , removed = old.removed
    , files = old.files
    , blobs = old.blobs
    }


migrate_YouTube_Api_Format : Evergreen.V71.YouTube.Api.Format -> Evergreen.V73.YouTube.Api.Format
migrate_YouTube_Api_Format old =
    { lines = old.lines
    , framesPerSecond = old.framesPerSecond
    , source = migrate_YouTube_Api_Source old.source
    }


migrate_YouTube_Vimeo_Config : Evergreen.V71.YouTube.Vimeo.Config -> Evergreen.V73.YouTube.Vimeo.Config
migrate_YouTube_Vimeo_Config old =
    { title = old.title
    , channel = old.channel
    , channelId = Maybe.map migrate_YouTube_Types_ChannelId old.channelId
    , thumbnail = old.thumbnail
    , seconds = old.seconds
    , playlist = old.playlist
    }


migrate_Code_Types_GitStep : Evergreen.V69.Code.Types.GitStep -> Evergreen.V73.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V69.Code.Types.GettingBase ->
            Evergreen.V73.Code.Types.GettingBase

        Evergreen.V69.Code.Types.SendingFile w3_x0 ->
            Evergreen.V73.Code.Types.SendingFile w3_x0

        Evergreen.V69.Code.Types.MakingTree ->
            Evergreen.V73.Code.Types.MakingTree

        Evergreen.V69.Code.Types.MakingCommit ->
            Evergreen.V73.Code.Types.MakingCommit

        Evergreen.V69.Code.Types.Pushing w3_x0 ->
            Evergreen.V73.Code.Types.Pushing w3_x0

        Evergreen.V69.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V73.Code.Types.MakingBranch w3_x0 w3_x1


migrate_YouTube_Api_Source : Evergreen.V71.YouTube.Api.Source -> Evergreen.V73.YouTube.Api.Source
migrate_YouTube_Api_Source old =
    case old of
        Evergreen.V71.YouTube.Api.OneFile w3_x0 ->
            Evergreen.V73.YouTube.Api.OneFile w3_x0

        Evergreen.V71.YouTube.Api.Segmented w3_x0 ->
            Evergreen.V73.YouTube.Api.Segmented w3_x0
