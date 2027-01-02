module Evergreen.Migrate.V72 exposing (model)

{-| How a Model saved by version 71 becomes one of version 72 (changed: MidiViewer.Types.UiId, Syncthing.Types.Kind).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V72.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 72 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V71.ActiveTime, Evergreen.V60.AppList, Evergreen.V69.AsciiCollab, Evergreen.V69.AsciiCollab.LocalGrid, Evergreen.V69.AsciiCollab.Types, Evergreen.V71.AtChat, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V69.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V70.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V70.AudioFile, Evergreen.V70.AuditLog, Evergreen.V71.Blogs, Evergreen.V63.Blogs.PostId, Evergreen.V69.Blogs.Types, Evergreen.V71.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V69.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V69.Calculator, Evergreen.V69.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V69.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V69.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V69.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V69.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.Display, Evergreen.V71.Doom, Evergreen.V71.Doom.Machine, Evergreen.V70.Doom.Screen, Evergreen.V70.Doom.Sounds, Evergreen.V71.Doom.Types, Evergreen.V70.Doom.Wads, Evergreen.V53.Drawing, Evergreen.V69.Editor, Evergreen.V69.Editor.Types, Evergreen.V63.Effect, Evergreen.V70.ElmDoom.Angle, Evergreen.V70.ElmDoom.Audio.Music, Evergreen.V70.ElmDoom.Audio.Sound, Evergreen.V71.ElmDoom.Automap, Evergreen.V70.ElmDoom.Config, Evergreen.V70.ElmDoom.Data, Evergreen.V70.ElmDoom.Defs, Evergreen.V70.ElmDoom.Demo, Evergreen.V71.ElmDoom.Engine, Evergreen.V70.ElmDoom.Event, Evergreen.V70.ElmDoom.Finale, Evergreen.V70.ElmDoom.Fixed, Evergreen.V70.ElmDoom.Game, Evergreen.V70.ElmDoom.Gfx, Evergreen.V70.ElmDoom.Hud.Messages, Evergreen.V70.ElmDoom.Hud.StatusBar, Evergreen.V70.ElmDoom.Info.MobjType, Evergreen.V70.ElmDoom.Info.Sfx, Evergreen.V70.ElmDoom.Info.Sprite, Evergreen.V70.ElmDoom.Info.State, Evergreen.V70.ElmDoom.Input, Evergreen.V70.ElmDoom.Intermission, Evergreen.V70.ElmDoom.Level, Evergreen.V70.ElmDoom.Menu, Evergreen.V70.ElmDoom.Mobj, Evergreen.V70.ElmDoom.Play.Env, Evergreen.V70.ElmDoom.Play.Setup, Evergreen.V70.ElmDoom.Player, Evergreen.V70.ElmDoom.Random, Evergreen.V71.ElmDoom.Render.Data, Evergreen.V71.ElmDoom.Render.Internal, Evergreen.V70.ElmDoom.Render.Mem, Evergreen.V71.ElmDoom.Shell, Evergreen.V70.ElmDoom.Sound, Evergreen.V70.ElmDoom.Thinker, Evergreen.V70.ElmDoom.Ticcmd, Evergreen.V70.ElmDoom.Video, Evergreen.V70.ElmDoom.Video.Internal, Evergreen.V70.ElmDoom.Wad, Evergreen.V70.ElmDoom.Wipe, Evergreen.V70.ElmDoom.World, Evergreen.V66.ElmSyntax, Evergreen.V69.Elmboy, Evergreen.V69.Email, Evergreen.V63.Email.Imap, Evergreen.V69.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V71.GameBoy, Evergreen.V57.GameBoy.Catalogue, Evergreen.V69.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V69.Git.Types, Evergreen.V70.GoGame, Evergreen.V68.GoGame.Bot, Evergreen.V68.GoGame.Rules, Evergreen.V69.GoGame.Types, Evergreen.V69.HackerNews, Evergreen.V69.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V68.Inspect, Evergreen.V69.Install, Evergreen.V69.Install.Types, Evergreen.V68.Interpreter.Machine, Evergreen.V68.Interpreter.Program, Evergreen.V71.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V68.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V71.MediaViewer, Evergreen.V69.MediaViewer.Types, Evergreen.V70.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V57.ModelViewer, Evergreen.V69.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V68.MsgHistory, Evergreen.V70.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V69.Music.Types, Evergreen.V69.Network, Evergreen.V29.Network.Ipv4, Evergreen.V69.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V69.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V71.Paint, Evergreen.V71.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V71.Reddit, Evergreen.V69.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V69.Reddit.Messages, Evergreen.V63.Reddit.PostId, Evergreen.V70.Reddit.Types, Evergreen.V70.Replay.Types, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V71.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V69.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V70.Streamed, Evergreen.V68.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V71.SystemInfo, Evergreen.V71.SystemInfo.Types, Evergreen.V70.TextCursor, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V69.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V71.Ui, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V69.VectorEditor.Types, Evergreen.V70.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V69.Weather.Types, Evergreen.V71.WebViewer, Evergreen.V71.WebViewer.Picture, Evergreen.V69.WebViewer.Types, Evergreen.V71.Wikipedia, Evergreen.V56.Wikipedia.Api, Evergreen.V69.Wikipedia.Types, Evergreen.V71.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V69.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V71.YouTube, Evergreen.V71.YouTube.Api, Evergreen.V63.YouTube.Bilibili, Evergreen.V71.YouTube.Player, Evergreen.V62.YouTube.Subtitles, Evergreen.V71.YouTube.Types, Evergreen.V71.YouTube.Vimeo.
A function of version 72 can still be called as `Evergreen.V72.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Evergreen.V69.MidiViewer
import Evergreen.V69.MidiViewer.Types
import Evergreen.V69.Syncthing.Types
import Evergreen.V70.Replay
import Evergreen.V70.Replay.Stepper
import Evergreen.V70.TextCursor
import Evergreen.V70.Workers
import Evergreen.V71.ActiveTime
import Evergreen.V71.FilePicker
import Evergreen.V71.Main
import Evergreen.V71.PictureZoom
import Evergreen.V71.Ui
import Evergreen.V71.UiId
import Evergreen.V72.FilePicker
import Evergreen.V72.Main
import Evergreen.V72.MidiViewer
import Evergreen.V72.MidiViewer.Types
import Evergreen.V72.PictureZoom
import Evergreen.V72.Replay
import Evergreen.V72.Replay.Stepper
import Evergreen.V72.Syncthing.Types
import Evergreen.V72.UiId
import Evergreen.V72.Workers
import Quantity
import SeqDict


model : Evergreen.V71.Main.Model -> Evergreen.V72.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V71.Main.Model -> Evergreen.V72.Main.Model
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
    , sleeps = old.sleeps
    , activeTime = migrate_ActiveTime_ActiveTime migrate_UiId_App old.activeTime
    , systemInfo = old.systemInfo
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
    , midiViewer = migrate_MidiViewer_Model old.midiViewer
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
    , syncthing = old.syncthing
    , atChat = old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = old.msgHistory
    , auditLog = old.auditLog
    , calendar = old.calendar
    , youTube = old.youTube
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


migrate_FilePicker_Model : Evergreen.V71.FilePicker.Model -> Evergreen.V72.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_Main_PowerAction : Evergreen.V71.Main.PowerAction -> Evergreen.V72.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V71.Main.PowerOff ->
            Evergreen.V72.Main.PowerOff

        Evergreen.V71.Main.Restart ->
            Evergreen.V72.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V71.Main.ScreenCapture -> Evergreen.V72.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V71.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V72.Main.PrintScreenHeld w3_x0

        Evergreen.V71.Main.Recording w3_x0 ->
            Evergreen.V72.Main.Recording w3_x0


migrate_MidiViewer_Model : Evergreen.V69.MidiViewer.Model -> Evergreen.V72.MidiViewer.Model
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
    , songList = Maybe.map migrate_MidiViewer_SongList old.songList
    }


migrate_PictureZoom_Model : Evergreen.V71.PictureZoom.Model -> Evergreen.V72.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Replay_Model : Evergreen.V70.Replay.Model -> Evergreen.V72.Replay.Model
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
    , log = Maybe.map migrate_Replay_LogPage old.log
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


migrate_UiId_App : Evergreen.V71.UiId.App -> Evergreen.V72.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V71.UiId.AboutApp ->
            Evergreen.V72.UiId.AboutApp

        Evergreen.V71.UiId.NewsApp ->
            Evergreen.V72.UiId.NewsApp

        Evergreen.V71.UiId.HackerNewsApp ->
            Evergreen.V72.UiId.HackerNewsApp

        Evergreen.V71.UiId.EmailApp ->
            Evergreen.V72.UiId.EmailApp

        Evergreen.V71.UiId.WebViewerApp ->
            Evergreen.V72.UiId.WebViewerApp

        Evergreen.V71.UiId.AsciiCollabApp ->
            Evergreen.V72.UiId.AsciiCollabApp

        Evergreen.V71.UiId.CalculatorApp ->
            Evergreen.V72.UiId.CalculatorApp

        Evergreen.V71.UiId.TicTacToeApp ->
            Evergreen.V72.UiId.TicTacToeApp

        Evergreen.V71.UiId.PaintApp ->
            Evergreen.V72.UiId.PaintApp

        Evergreen.V71.UiId.VectorEditorApp ->
            Evergreen.V72.UiId.VectorEditorApp

        Evergreen.V71.UiId.EditorApp ->
            Evergreen.V72.UiId.EditorApp

        Evergreen.V71.UiId.CodeApp ->
            Evergreen.V72.UiId.CodeApp

        Evergreen.V71.UiId.MediaViewerApp ->
            Evergreen.V72.UiId.MediaViewerApp

        Evergreen.V71.UiId.InstallApp ->
            Evergreen.V72.UiId.InstallApp

        Evergreen.V71.UiId.GitApp ->
            Evergreen.V72.UiId.GitApp

        Evergreen.V71.UiId.ModelViewerApp ->
            Evergreen.V72.UiId.ModelViewerApp

        Evergreen.V71.UiId.MidiViewerApp ->
            Evergreen.V72.UiId.MidiViewerApp

        Evergreen.V71.UiId.SystemInfoApp ->
            Evergreen.V72.UiId.SystemInfoApp

        Evergreen.V71.UiId.NetworkApp ->
            Evergreen.V72.UiId.NetworkApp

        Evergreen.V71.UiId.WeatherApp ->
            Evergreen.V72.UiId.WeatherApp

        Evergreen.V71.UiId.ChessApp ->
            Evergreen.V72.UiId.ChessApp

        Evergreen.V71.UiId.BlueskyApp ->
            Evergreen.V72.UiId.BlueskyApp

        Evergreen.V71.UiId.BlogsApp ->
            Evergreen.V72.UiId.BlogsApp

        Evergreen.V71.UiId.RedditApp ->
            Evergreen.V72.UiId.RedditApp

        Evergreen.V71.UiId.GameBoyApp ->
            Evergreen.V72.UiId.GameBoyApp

        Evergreen.V71.UiId.WorldMapApp ->
            Evergreen.V72.UiId.WorldMapApp

        Evergreen.V71.UiId.WikipediaApp ->
            Evergreen.V72.UiId.WikipediaApp

        Evergreen.V71.UiId.MusicApp ->
            Evergreen.V72.UiId.MusicApp

        Evergreen.V71.UiId.SpreadsheetApp ->
            Evergreen.V72.UiId.SpreadsheetApp

        Evergreen.V71.UiId.SyncthingApp ->
            Evergreen.V72.UiId.SyncthingApp

        Evergreen.V71.UiId.AtChatApp ->
            Evergreen.V72.UiId.AtChatApp

        Evergreen.V71.UiId.CalendarApp ->
            Evergreen.V72.UiId.CalendarApp

        Evergreen.V71.UiId.YouTubeApp ->
            Evergreen.V72.UiId.YouTubeApp

        Evergreen.V71.UiId.GoGameApp ->
            Evergreen.V72.UiId.GoGameApp

        Evergreen.V71.UiId.DoomApp ->
            Evergreen.V72.UiId.DoomApp


migrate_UiId_UiId : Evergreen.V71.UiId.UiId -> Evergreen.V72.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V71.UiId.SystemInfo w3_x0 ->
            Evergreen.V72.UiId.SystemInfo w3_x0

        Evergreen.V71.UiId.Editor w3_x0 ->
            Evergreen.V72.UiId.Editor w3_x0

        Evergreen.V71.UiId.Weather w3_x0 ->
            Evergreen.V72.UiId.Weather w3_x0

        Evergreen.V71.UiId.PowerOffButton ->
            Evergreen.V72.UiId.PowerOffButton

        Evergreen.V71.UiId.RestartButton ->
            Evergreen.V72.UiId.RestartButton

        Evergreen.V71.UiId.ConfirmPowerButton ->
            Evergreen.V72.UiId.ConfirmPowerButton

        Evergreen.V71.UiId.CancelPowerButton ->
            Evergreen.V72.UiId.CancelPowerButton

        Evergreen.V71.UiId.RetryJobButton w3_x0 ->
            Evergreen.V72.UiId.RetryJobButton w3_x0

        Evergreen.V71.UiId.StopJobButton w3_x0 ->
            Evergreen.V72.UiId.StopJobButton w3_x0

        Evergreen.V71.UiId.NotificationButton w3_x0 ->
            Evergreen.V72.UiId.NotificationButton w3_x0

        Evergreen.V71.UiId.BrightnessDownButton ->
            Evergreen.V72.UiId.BrightnessDownButton

        Evergreen.V71.UiId.BrightnessUpButton ->
            Evergreen.V72.UiId.BrightnessUpButton

        Evergreen.V71.UiId.VolumeDownButton ->
            Evergreen.V72.UiId.VolumeDownButton

        Evergreen.V71.UiId.VolumeUpButton ->
            Evergreen.V72.UiId.VolumeUpButton

        Evergreen.V71.UiId.MuteButton ->
            Evergreen.V72.UiId.MuteButton

        Evergreen.V71.UiId.TestSoundButton ->
            Evergreen.V72.UiId.TestSoundButton

        Evergreen.V71.UiId.OlderSoundDriverButton ->
            Evergreen.V72.UiId.OlderSoundDriverButton

        Evergreen.V71.UiId.Network w3_x0 ->
            Evergreen.V72.UiId.Network w3_x0

        Evergreen.V71.UiId.Calculator w3_x0 ->
            Evergreen.V72.UiId.Calculator w3_x0

        Evergreen.V71.UiId.TicTacToe w3_x0 ->
            Evergreen.V72.UiId.TicTacToe w3_x0

        Evergreen.V71.UiId.Paint w3_x0 ->
            Evergreen.V72.UiId.Paint w3_x0

        Evergreen.V71.UiId.Code w3_x0 ->
            Evergreen.V72.UiId.Code w3_x0

        Evergreen.V71.UiId.News w3_x0 ->
            Evergreen.V72.UiId.News w3_x0

        Evergreen.V71.UiId.HackerNews w3_x0 ->
            Evergreen.V72.UiId.HackerNews w3_x0

        Evergreen.V71.UiId.AsciiCollab w3_x0 ->
            Evergreen.V72.UiId.AsciiCollab w3_x0

        Evergreen.V71.UiId.Email w3_x0 ->
            Evergreen.V72.UiId.Email w3_x0

        Evergreen.V71.UiId.WebViewer w3_x0 ->
            Evergreen.V72.UiId.WebViewer w3_x0

        Evergreen.V71.UiId.MediaViewer w3_x0 ->
            Evergreen.V72.UiId.MediaViewer w3_x0

        Evergreen.V71.UiId.Install w3_x0 ->
            Evergreen.V72.UiId.Install w3_x0

        Evergreen.V71.UiId.Git w3_x0 ->
            Evergreen.V72.UiId.Git w3_x0

        Evergreen.V71.UiId.ModelViewer w3_x0 ->
            Evergreen.V72.UiId.ModelViewer w3_x0

        Evergreen.V71.UiId.MidiViewer w3_x0 ->
            Evergreen.V72.UiId.MidiViewer (migrate_MidiViewer_Types_UiId w3_x0)

        Evergreen.V71.UiId.VectorEditor w3_x0 ->
            Evergreen.V72.UiId.VectorEditor w3_x0

        Evergreen.V71.UiId.Chess w3_x0 ->
            Evergreen.V72.UiId.Chess w3_x0

        Evergreen.V71.UiId.Bluesky w3_x0 ->
            Evergreen.V72.UiId.Bluesky w3_x0

        Evergreen.V71.UiId.Blogs w3_x0 ->
            Evergreen.V72.UiId.Blogs w3_x0

        Evergreen.V71.UiId.Reddit w3_x0 ->
            Evergreen.V72.UiId.Reddit w3_x0

        Evergreen.V71.UiId.GameBoy w3_x0 ->
            Evergreen.V72.UiId.GameBoy w3_x0

        Evergreen.V71.UiId.WorldMap w3_x0 ->
            Evergreen.V72.UiId.WorldMap w3_x0

        Evergreen.V71.UiId.Wikipedia w3_x0 ->
            Evergreen.V72.UiId.Wikipedia w3_x0

        Evergreen.V71.UiId.Music w3_x0 ->
            Evergreen.V72.UiId.Music w3_x0

        Evergreen.V71.UiId.Spreadsheet w3_x0 ->
            Evergreen.V72.UiId.Spreadsheet w3_x0

        Evergreen.V71.UiId.Syncthing w3_x0 ->
            Evergreen.V72.UiId.Syncthing (migrate_Syncthing_Types_UiId w3_x0)

        Evergreen.V71.UiId.AtChat w3_x0 ->
            Evergreen.V72.UiId.AtChat w3_x0

        Evergreen.V71.UiId.Replay w3_x0 ->
            Evergreen.V72.UiId.Replay w3_x0

        Evergreen.V71.UiId.Calendar w3_x0 ->
            Evergreen.V72.UiId.Calendar w3_x0

        Evergreen.V71.UiId.SaveablePicture w3_x0 ->
            Evergreen.V72.UiId.SaveablePicture w3_x0

        Evergreen.V71.UiId.SavePictureButton w3_x0 ->
            Evergreen.V72.UiId.SavePictureButton w3_x0

        Evergreen.V71.UiId.PictureZoomOverlay ->
            Evergreen.V72.UiId.PictureZoomOverlay

        Evergreen.V71.UiId.FilePicker w3_x0 ->
            Evergreen.V72.UiId.FilePicker w3_x0

        Evergreen.V71.UiId.YouTube w3_x0 ->
            Evergreen.V72.UiId.YouTube w3_x0

        Evergreen.V71.UiId.GoGame w3_x0 ->
            Evergreen.V72.UiId.GoGame w3_x0

        Evergreen.V71.UiId.Doom w3_x0 ->
            Evergreen.V72.UiId.Doom w3_x0

        Evergreen.V71.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V72.UiId.UiSourceMapLine w3_x0

        Evergreen.V71.UiId.Lazy w3_x0 ->
            Evergreen.V72.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V71.UiId.AppFrame w3_x0 ->
            Evergreen.V72.UiId.AppFrame (migrate_UiId_App w3_x0)

        Evergreen.V71.UiId.AppListOverlay ->
            Evergreen.V72.UiId.AppListOverlay

        Evergreen.V71.UiId.AppListStart w3_x0 ->
            Evergreen.V72.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V71.UiId.AppListPanel ->
            Evergreen.V72.UiId.AppListPanel

        Evergreen.V71.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V72.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V71.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V72.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V71.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V72.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V71.UiId.AppListChooseKey ->
            Evergreen.V72.UiId.AppListChooseKey

        Evergreen.V71.UiId.AppListText ->
            Evergreen.V72.UiId.AppListText


migrate_Workers_Job : Evergreen.V70.Workers.Job -> Evergreen.V72.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V70.Workers.SelfTest w3_x0 ->
            Evergreen.V72.Workers.SelfTest w3_x0

        Evergreen.V70.Workers.TypeCheck w3_x0 ->
            Evergreen.V72.Workers.TypeCheck w3_x0

        Evergreen.V70.Workers.TypeCheckDeclarations w3_x0 ->
            Evergreen.V72.Workers.TypeCheckDeclarations w3_x0

        Evergreen.V70.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V72.Workers.TypeCheckRules w3_x0

        Evergreen.V70.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V72.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V70.Workers.StudyPicture w3_x0 ->
            Evergreen.V72.Workers.StudyPicture w3_x0

        Evergreen.V70.Workers.SyncthingList w3_x0 ->
            Evergreen.V72.Workers.SyncthingList w3_x0

        Evergreen.V70.Workers.SyncthingRead w3_x0 w3_x1 ->
            Evergreen.V72.Workers.SyncthingRead (migrate_Syncthing_Types_Kind w3_x0) w3_x1

        Evergreen.V70.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V72.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V70.Workers.ShieldFile w3_x0 w3_x1 ->
            Evergreen.V72.Workers.ShieldFile w3_x0 w3_x1

        Evergreen.V70.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V72.Workers.WorkOutChessMove w3_x0

        Evergreen.V70.Workers.WorkOutGoMove w3_x0 ->
            Evergreen.V72.Workers.WorkOutGoMove w3_x0

        Evergreen.V70.Workers.UnpackWad w3_x0 ->
            Evergreen.V72.Workers.UnpackWad w3_x0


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


migrate_MidiViewer_HeldNote : Evergreen.V69.MidiViewer.HeldNote -> Evergreen.V72.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V69.MidiViewer.PlayedNote -> Evergreen.V72.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V69.MidiViewer.Song -> Evergreen.V72.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = old.song
    , position = old.position
    , playingSince = old.playingSince
    , tempoPercent = old.tempoPercent
    , startPoint = old.startPoint
    }


migrate_MidiViewer_SongList : Evergreen.V69.MidiViewer.SongList -> Evergreen.V72.MidiViewer.SongList
migrate_MidiViewer_SongList old =
    { problem = old.problem
    }


migrate_MidiViewer_Types_Device : Evergreen.V69.MidiViewer.Types.Device -> Evergreen.V72.MidiViewer.Types.Device
migrate_MidiViewer_Types_Device old =
    { id = old.id
    , name = old.name
    }


migrate_PictureZoom_Zoom : Evergreen.V71.PictureZoom.Zoom -> Evergreen.V72.PictureZoom.Zoom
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


migrate_Replay_LogPage : Evergreen.V70.Replay.LogPage -> Evergreen.V72.Replay.LogPage
migrate_Replay_LogPage old =
    { reader = old.reader
    , newer = old.newer
    , start = old.start
    }


migrate_Replay_Stepper_Stepper : Evergreen.V70.Replay.Stepper.Stepper -> Evergreen.V72.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V72.Replay.Stepper.empty


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V71.Ui.UiState old_id -> Evergreen.V71.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V71.Ui.UiState w3_x0 ->
            Evergreen.V71.Ui.UiState
                (SeqDict.fromList
                    (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, w3_p1_v )) (SeqDict.toList w3_x0))
                )


migrate_MidiViewer_Types_UiId : Evergreen.V69.MidiViewer.Types.UiId -> Evergreen.V72.MidiViewer.Types.UiId
migrate_MidiViewer_Types_UiId old =
    case old of
        Evergreen.V69.MidiViewer.Types.ClearButton ->
            Evergreen.V72.MidiViewer.Types.ClearButton

        Evergreen.V69.MidiViewer.Types.PlayButton ->
            Evergreen.V72.MidiViewer.Types.PlayButton

        Evergreen.V69.MidiViewer.Types.ToStartButton ->
            Evergreen.V72.MidiViewer.Types.ToStartButton

        Evergreen.V69.MidiViewer.Types.SetStartButton ->
            Evergreen.V72.MidiViewer.Types.SetStartButton

        Evergreen.V69.MidiViewer.Types.BackButton ->
            Evergreen.V72.MidiViewer.Types.BackButton

        Evergreen.V69.MidiViewer.Types.ForwardButton ->
            Evergreen.V72.MidiViewer.Types.ForwardButton

        Evergreen.V69.MidiViewer.Types.MuteButton ->
            Evergreen.V72.MidiViewer.Types.MuteButton

        Evergreen.V69.MidiViewer.Types.SongsButton ->
            Evergreen.V72.MidiViewer.Types.SongsButton

        Evergreen.V69.MidiViewer.Types.CancelButton ->
            Evergreen.V72.MidiViewer.Types.CancelButton

        Evergreen.V69.MidiViewer.Types.BuiltInSong w3_x0 ->
            Evergreen.V72.MidiViewer.Types.BuiltInSong w3_x0

        Evergreen.V69.MidiViewer.Types.RollArea ->
            Evergreen.V72.MidiViewer.Types.RollArea

        Evergreen.V69.MidiViewer.Types.TempoInput ->
            Evergreen.V72.MidiViewer.Types.TempoInput

        Evergreen.V69.MidiViewer.Types.DelayInput ->
            Evergreen.V72.MidiViewer.Types.DelayInput

        Evergreen.V69.MidiViewer.Types.SeekBar ->
            Evergreen.V72.MidiViewer.Types.SeekBar


migrate_Syncthing_Types_UiId : Evergreen.V69.Syncthing.Types.UiId -> Evergreen.V72.Syncthing.Types.UiId
migrate_Syncthing_Types_UiId old =
    case old of
        Evergreen.V69.Syncthing.Types.AddressInput ->
            Evergreen.V72.Syncthing.Types.AddressInput

        Evergreen.V69.Syncthing.Types.ConnectButton ->
            Evergreen.V72.Syncthing.Types.ConnectButton

        Evergreen.V69.Syncthing.Types.NearbyButton w3_x0 ->
            Evergreen.V72.Syncthing.Types.NearbyButton w3_x0

        Evergreen.V69.Syncthing.Types.RemoveDeviceButton w3_x0 ->
            Evergreen.V72.Syncthing.Types.RemoveDeviceButton w3_x0

        Evergreen.V69.Syncthing.Types.SyncButton w3_x0 ->
            Evergreen.V72.Syncthing.Types.SyncButton w3_x0

        Evergreen.V69.Syncthing.Types.PauseButton w3_x0 ->
            Evergreen.V72.Syncthing.Types.PauseButton w3_x0

        Evergreen.V69.Syncthing.Types.RemoveFolderButton w3_x0 ->
            Evergreen.V72.Syncthing.Types.RemoveFolderButton w3_x0

        Evergreen.V69.Syncthing.Types.ConfirmRemoveButton w3_x0 ->
            Evergreen.V72.Syncthing.Types.ConfirmRemoveButton w3_x0

        Evergreen.V69.Syncthing.Types.CancelRemoveButton ->
            Evergreen.V72.Syncthing.Types.CancelRemoveButton

        Evergreen.V69.Syncthing.Types.FilesButton w3_x0 ->
            Evergreen.V72.Syncthing.Types.FilesButton w3_x0

        Evergreen.V69.Syncthing.Types.OpenButton w3_x0 w3_x1 ->
            Evergreen.V72.Syncthing.Types.OpenButton w3_x0 w3_x1

        Evergreen.V69.Syncthing.Types.FetchButton w3_x0 w3_x1 ->
            Evergreen.V72.Syncthing.Types.FetchButton w3_x0 w3_x1

        Evergreen.V69.Syncthing.Types.SearchInput ->
            Evergreen.V72.Syncthing.Types.SearchInput

        Evergreen.V69.Syncthing.Types.Viewport ->
            Evergreen.V72.Syncthing.Types.Viewport


migrate_UiId_LazyKey : Evergreen.V71.UiId.LazyKey -> Evergreen.V72.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V71.UiId.Restored ->
            Evergreen.V72.UiId.Restored


migrate_Syncthing_Types_Kind : Evergreen.V69.Syncthing.Types.Kind -> Evergreen.V72.Syncthing.Types.Kind
migrate_Syncthing_Types_Kind old =
    case old of
        Evergreen.V69.Syncthing.Types.Song ->
            Evergreen.V72.Syncthing.Types.Song

        Evergreen.V69.Syncthing.Types.Video ->
            Evergreen.V72.Syncthing.Types.Video

        Evergreen.V69.Syncthing.Types.Picture ->
            Evergreen.V72.Syncthing.Types.Picture

        Evergreen.V69.Syncthing.Types.Game ->
            Evergreen.V72.Syncthing.Types.Game

        Evergreen.V69.Syncthing.Types.Text ->
            Evergreen.V72.Syncthing.Types.Text


migrate_PictureZoom_Leaving : Evergreen.V71.PictureZoom.Leaving -> Evergreen.V72.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V71.PictureZoom.Placement -> Evergreen.V72.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V71.PictureZoom.State -> Evergreen.V72.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V71.PictureZoom.Fetching w3_x0 ->
            Evergreen.V72.PictureZoom.Fetching w3_x0

        Evergreen.V71.PictureZoom.Decoding w3_x0 ->
            Evergreen.V72.PictureZoom.Decoding w3_x0

        Evergreen.V71.PictureZoom.Shown w3_x0 ->
            Evergreen.V72.PictureZoom.Shown w3_x0

        Evergreen.V71.PictureZoom.Failed ->
            Evergreen.V72.PictureZoom.Failed
