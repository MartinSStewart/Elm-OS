module Evergreen.Migrate.V64 exposing (migrate_Ui_ScreenRecording, migrate_WebViewer_Picture, migrate_WebViewer_Picture_Picture, model)

{-| How a Model saved by version 63 becomes one of version 64 (changed: AsciiCollab.Types.UiId, AtChat.Model, AtChat.Types.UiId, Blogs.Types.UiId, Bluesky.Types.UiId, Calculator.Types.UiId, Calendar.Types.UiId, Chess.Types.UiId, Code.Types.UiId, DebugInfo.Types.UiId, Editor.Types.UiId, Email.Types.UiId, FilePicker.Types.UiId, GameBoy.Types.UiId, Git.Types.UiId, HackerNews.Types.UiId, Install.Types.UiId, MediaViewer.Types.UiId, MidiViewer.Types.UiId, ModelViewer.Types.UiId, Music.Types.UiId, Network.Types.UiId, News.Types.UiId, Paint.Types.UiId, Reddit.Types.UiId, Replay.Types.UiId, Spreadsheet.Types.UiId, Syncthing.Types.UiId, TicTacToe.Types.UiId, UiId.UiId, VectorEditor.Model, VectorEditor.Types.UiId, VideoFile.FileId.FileId, VideoFile.VideoFile, Weather.Types.UiId, WebViewer.Types.UiId, Wikipedia.Types.UiId, WorldMap.Types.UiId, YouTube.Api.Video, YouTube.Model, YouTube.Types.UiId; new: About.Types.UiId, AtChat.CallVideoId, AtChat.CallVideoSource, AtChat.MicrophoneState, LiveVideo.LiveVideo, Microphone.Microphone, Opus.Encoder.Encoder, YouTube.Types.Filter).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V64.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 64 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V60.AppList, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V59.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V59.AtChat.DmChannelId, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V59.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V59.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V59.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V59.AtChat.Local, Evergreen.V59.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V59.AtChat.MuteSettings, Evergreen.V59.AtChat.Pagination, Evergreen.V59.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V59.AtChat.Range, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V59.AtChat.Slack, Evergreen.V59.AtChat.TextEditor, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V59.AtChat.ToBackendLog, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V59.AtChat.VisibleMessages, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V63.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V63.AudioFile, Evergreen.V63.Blogs.PostId, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V61.Calendar.Zone, Evergreen.V63.Chess.Api, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V63.Chess.UserId, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V60.Code.Undo, Evergreen.V60.CodeEditor.Declarations, Evergreen.V60.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V29.Data.Map, Evergreen.V53.Drawing, Evergreen.V63.Effect, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V63.Email.Imap, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V57.GameBoy.Catalogue, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V46.HostMessage, Evergreen.V63.ImageCache, Evergreen.V60.Inspect, Evergreen.V60.Interpreter.Machine, Evergreen.V60.Interpreter.Program, Evergreen.V63.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V60.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V57.ModelViewer, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V61.MsgHistory, Evergreen.V63.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Wpa2Password, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V63.Paint.ColorSpace, Evergreen.V56.PictureInfo, Evergreen.V63.Reddit.CommentId, Evergreen.V63.Reddit.PostId, Evergreen.V60.Rules.Ast, Evergreen.V62.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V60.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V62.Rules.Run, Evergreen.V56.Scroll, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V63.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V63.Syncthing.Protocol, Evergreen.V57.TicTacToe, Evergreen.V62.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V62.TypeCheck.Run, Evergreen.V62.TypeCheck.Saved, Evergreen.V54.Units, Evergreen.V49.VectorEditor.Fill, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V56.Wikipedia.Api, Evergreen.V62.Workers, Evergreen.V59.WorldMap.Api, Evergreen.V61.Xm, Evergreen.V63.YouTube.Bilibili, Evergreen.V63.YouTube.ChannelId, Evergreen.V62.YouTube.Subtitles, Evergreen.V63.YouTube.VideoId, Evergreen.V63.YouTube.Vimeo.
A function of version 64 can still be called as `Evergreen.V64.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V29.About.Types
import Evergreen.V51.Calculator.Types
import Evergreen.V51.Editor.Types
import Evergreen.V51.Install.Types
import Evergreen.V51.TicTacToe.Types
import Evergreen.V51.Weather.Types
import Evergreen.V52.NonemptyArray
import Evergreen.V56.HackerNews.Types
import Evergreen.V56.MidiViewer.Types
import Evergreen.V56.ModelViewer.Types
import Evergreen.V56.Network
import Evergreen.V56.Network.Types
import Evergreen.V56.Reddit.Types
import Evergreen.V56.Spreadsheet.Types
import Evergreen.V56.WebViewer.Types
import Evergreen.V56.Wikipedia.Types
import Evergreen.V57.Calculator
import Evergreen.V57.Image
import Evergreen.V57.Install
import Evergreen.V57.SavedPictures
import Evergreen.V57.WebViewer.Picture
import Evergreen.V58.MidiViewer
import Evergreen.V59.AsciiCollab
import Evergreen.V59.AsciiCollab.Cursor
import Evergreen.V59.AsciiCollab.LocalGrid
import Evergreen.V59.AsciiCollab.Types
import Evergreen.V59.AtChat.CustomEmoji
import Evergreen.V59.AtChat.DmChannel
import Evergreen.V59.AtChat.Drawing
import Evergreen.V59.AtChat.Embed
import Evergreen.V59.AtChat.Encryption
import Evergreen.V59.AtChat.FileStatus
import Evergreen.V59.AtChat.Game
import Evergreen.V59.AtChat.Id
import Evergreen.V59.AtChat.IdArray
import Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers
import Evergreen.V59.AtChat.Local
import Evergreen.V59.AtChat.LocalState
import Evergreen.V59.AtChat.MembersAndOwner
import Evergreen.V59.AtChat.Message
import Evergreen.V59.AtChat.MessageArray
import Evergreen.V59.AtChat.Pages.Admin
import Evergreen.V59.AtChat.Pagination
import Evergreen.V59.AtChat.Protocol
import Evergreen.V59.AtChat.RichText
import Evergreen.V59.AtChat.SetViewing
import Evergreen.V59.AtChat.SheepGame
import Evergreen.V59.AtChat.Sticker
import Evergreen.V59.AtChat.Thread
import Evergreen.V59.AtChat.User
import Evergreen.V59.AtChat.UserSession
import Evergreen.V59.AtChat.WordSpellingGame
import Evergreen.V59.Button
import Evergreen.V59.Chess.Board
import Evergreen.V59.Coord
import Evergreen.V59.Display
import Evergreen.V59.MediaViewer.Types
import Evergreen.V59.Nonempty
import Evergreen.V59.NonemptyDict
import Evergreen.V59.NonemptySet
import Evergreen.V59.WorldMap
import Evergreen.V59.WorldMap.Types
import Evergreen.V60.Paint.Types
import Evergreen.V60.VectorEditor
import Evergreen.V60.VectorEditor.Types
import Evergreen.V61.DebugInfo.Types
import Evergreen.V61.FilePicker.Types
import Evergreen.V61.Replay.Types
import Evergreen.V63.AtChat
import Evergreen.V63.AtChat.Types
import Evergreen.V63.Blogs
import Evergreen.V63.Blogs.Types
import Evergreen.V63.Bluesky
import Evergreen.V63.Bluesky.Types
import Evergreen.V63.Calendar.Types
import Evergreen.V63.Chess
import Evergreen.V63.Chess.Types
import Evergreen.V63.Code
import Evergreen.V63.Code.Types
import Evergreen.V63.CodeEditor
import Evergreen.V63.Email
import Evergreen.V63.Email.Types
import Evergreen.V63.FilePicker
import Evergreen.V63.GameBoy
import Evergreen.V63.GameBoy.Types
import Evergreen.V63.Git.Types
import Evergreen.V63.HackerNews
import Evergreen.V63.Main
import Evergreen.V63.MediaViewer
import Evergreen.V63.MediaViewer.Videos
import Evergreen.V63.Music.Types
import Evergreen.V63.News.Types
import Evergreen.V63.Paint
import Evergreen.V63.PictureZoom
import Evergreen.V63.Reddit
import Evergreen.V63.Reddit.Api
import Evergreen.V63.Replay
import Evergreen.V63.Replay.Stepper
import Evergreen.V63.Sprite
import Evergreen.V63.Streamed
import Evergreen.V63.Syncthing.Types
import Evergreen.V63.TextInput
import Evergreen.V63.TextInputMultiline
import Evergreen.V63.Ui
import Evergreen.V63.UiId
import Evergreen.V63.VideoFile
import Evergreen.V63.VideoFile.FileId
import Evergreen.V63.VideoStream
import Evergreen.V63.WebViewer
import Evergreen.V63.Wikipedia
import Evergreen.V63.YouTube
import Evergreen.V63.YouTube.Api
import Evergreen.V63.YouTube.Player
import Evergreen.V63.YouTube.Types
import Evergreen.V64.About.Types
import Evergreen.V64.AsciiCollab
import Evergreen.V64.AsciiCollab.Cursor
import Evergreen.V64.AsciiCollab.LocalGrid
import Evergreen.V64.AsciiCollab.Types
import Evergreen.V64.AtChat
import Evergreen.V64.AtChat.CustomEmoji
import Evergreen.V64.AtChat.DmChannel
import Evergreen.V64.AtChat.Drawing
import Evergreen.V64.AtChat.Embed
import Evergreen.V64.AtChat.FileStatus
import Evergreen.V64.AtChat.Game
import Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers
import Evergreen.V64.AtChat.LocalState
import Evergreen.V64.AtChat.Message
import Evergreen.V64.AtChat.MessageArray
import Evergreen.V64.AtChat.Pages.Admin
import Evergreen.V64.AtChat.Protocol
import Evergreen.V64.AtChat.RichText
import Evergreen.V64.AtChat.SetViewing
import Evergreen.V64.AtChat.SheepGame
import Evergreen.V64.AtChat.Sticker
import Evergreen.V64.AtChat.Thread
import Evergreen.V64.AtChat.Types
import Evergreen.V64.AtChat.User
import Evergreen.V64.AtChat.UserSession
import Evergreen.V64.AtChat.WordSpellingGame
import Evergreen.V64.Blogs
import Evergreen.V64.Blogs.Types
import Evergreen.V64.Bluesky
import Evergreen.V64.Bluesky.Types
import Evergreen.V64.Button
import Evergreen.V64.Calculator
import Evergreen.V64.Calculator.Types
import Evergreen.V64.Calendar.Types
import Evergreen.V64.Chess
import Evergreen.V64.Chess.Board
import Evergreen.V64.Chess.Types
import Evergreen.V64.Code
import Evergreen.V64.Code.Types
import Evergreen.V64.CodeEditor
import Evergreen.V64.Coord
import Evergreen.V64.DebugInfo.Types
import Evergreen.V64.Display
import Evergreen.V64.Editor.Types
import Evergreen.V64.Email
import Evergreen.V64.Email.Types
import Evergreen.V64.FilePicker
import Evergreen.V64.FilePicker.Types
import Evergreen.V64.GameBoy
import Evergreen.V64.GameBoy.Types
import Evergreen.V64.Git.Types
import Evergreen.V64.HackerNews
import Evergreen.V64.HackerNews.Types
import Evergreen.V64.Image
import Evergreen.V64.Install
import Evergreen.V64.Install.Types
import Evergreen.V64.Main
import Evergreen.V64.MediaViewer
import Evergreen.V64.MediaViewer.Types
import Evergreen.V64.MediaViewer.Videos
import Evergreen.V64.MidiViewer
import Evergreen.V64.MidiViewer.Types
import Evergreen.V64.ModelViewer.Types
import Evergreen.V64.Music.Types
import Evergreen.V64.Network
import Evergreen.V64.Network.Types
import Evergreen.V64.News.Types
import Evergreen.V64.Paint
import Evergreen.V64.Paint.Types
import Evergreen.V64.PictureZoom
import Evergreen.V64.Reddit
import Evergreen.V64.Reddit.Api
import Evergreen.V64.Reddit.Types
import Evergreen.V64.Replay
import Evergreen.V64.Replay.Stepper
import Evergreen.V64.Replay.Types
import Evergreen.V64.SavedPictures
import Evergreen.V64.Spreadsheet.Types
import Evergreen.V64.Sprite
import Evergreen.V64.Streamed
import Evergreen.V64.Syncthing.Types
import Evergreen.V64.TextInput
import Evergreen.V64.TextInputMultiline
import Evergreen.V64.TicTacToe.Types
import Evergreen.V64.Ui
import Evergreen.V64.UiId
import Evergreen.V64.VectorEditor
import Evergreen.V64.VectorEditor.Types
import Evergreen.V64.VideoFile
import Evergreen.V64.VideoFile.FileId
import Evergreen.V64.VideoStream
import Evergreen.V64.Weather.Types
import Evergreen.V64.WebViewer
import Evergreen.V64.WebViewer.Picture
import Evergreen.V64.WebViewer.Types
import Evergreen.V64.Wikipedia
import Evergreen.V64.Wikipedia.Types
import Evergreen.V64.WorldMap
import Evergreen.V64.WorldMap.Types
import Evergreen.V64.YouTube
import Evergreen.V64.YouTube.Api
import Evergreen.V64.YouTube.Player
import Evergreen.V64.YouTube.Types
import Interned
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V63.Main.Model -> Evergreen.V64.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V63.Main.Model -> Evergreen.V64.Main.Model
migrate_Main_Model old =
    { displays = List.map migrate_Display_Display old.displays
    , appDisplays =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appDisplays))
    , windowSlots =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.windowSlots))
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
    , imageCache = old.imageCache
    , videoStreams = migrate_VideoStream_VideoStreams old.videoStreams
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
    , weather = old.weather
    , lastSnapshot = old.lastSnapshot
    , time = old.time
    , utcOffsetMinutes = old.utcOffsetMinutes
    , timeZone = old.timeZone
    , geoUrl = old.geoUrl
    , weatherUrl = old.weatherUrl
    , system = Maybe.map migrate_About_Types_SystemInfo old.system
    , sleeps = migrate_DebugInfo_Types_Sleeps old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , appVolumes =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appVolumes))
    , news = migrate_News_Types_NewsState old.news
    , hackerNews = migrate_HackerNews_Model old.hackerNews
    , email = migrate_Email_Model old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = migrate_Calculator_Model old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = migrate_VectorEditor_Model old.vectorEditor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , notifications = old.notifications
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap =
        Maybe.map
            (\w3_r2 -> { display = w3_r2.display, sources = List.map migrate_Ui_Source w3_r2.sources })
            old.uiSourceMap
    , mediaViewer = migrate_MediaViewer_Model old.mediaViewer
    , install = migrate_Install_Model old.install
    , git = migrate_Git_Types_Model old.git
    , modelViewer = old.modelViewer
    , midiViewer = migrate_MidiViewer_Model old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
    , media = List.map migrate_MediaViewer_Item old.media
    , savedPictures = migrate_SavedPictures_Model old.savedPictures
    , pictureZoom = migrate_PictureZoom_Model old.pictureZoom
    , filePicker = migrate_FilePicker_Model old.filePicker
    , testFacts = old.testFacts
    , testSoundAt = old.testSoundAt
    , startupSound = old.startupSound
    , lidClosed = old.lidClosed
    , notificationSoundAt = old.notificationSoundAt
    , asyncJobs = old.asyncJobs
    , outOfMemory = old.outOfMemory
    , memoryLow = old.memoryLow
    , storage = old.storage
    , showAppList = old.showAppList
    , appListShortcut = old.appListShortcut
    , chess = migrate_Chess_Model old.chess
    , bluesky = migrate_Bluesky_Model old.bluesky
    , blogs = migrate_Blogs_Model old.blogs
    , reddit = migrate_Reddit_Model old.reddit
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , worldMap = migrate_WorldMap_Model old.worldMap
    , wikipedia = migrate_Wikipedia_Model old.wikipedia
    , music = old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = old.msgHistory
    , calendar = old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    }


migrate_About_Types_SystemInfo : Evergreen.V29.About.Types.SystemInfo -> Evergreen.V64.About.Types.SystemInfo
migrate_About_Types_SystemInfo old =
    { kernel = old.kernel
    , cpu = old.cpu
    , commit = old.commit
    , build = old.build
    , restarts = old.restarts
    }


migrate_AsciiCollab_Model : Evergreen.V59.AsciiCollab.Model -> Evergreen.V64.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    { connection = migrate_AsciiCollab_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , appVersion = old.appVersion
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , state = migrate_AsciiCollab_State old.state
    , cursor = migrate_AsciiCollab_Cursor_Cursor old.cursor
    , viewPoint = old.viewPoint
    , zoom = old.zoom
    , tool = migrate_AsciiCollab_Types_Tool old.tool
    , leftButton = Maybe.map migrate_AsciiCollab_Press old.leftButton
    , middleButton = Maybe.map migrate_AsciiCollab_Press old.middleButton
    , lastLeftUp = Maybe.map (\w3_r2 -> { at = w3_r2.at, position = migrate_Coord_Coord w3_r2.position }) old.lastLeftUp
    , hovered = migrate_AsciiCollab_Hovered old.hovered
    , contextMenu =
        Maybe.map
            (\w3_r2 -> { userId = migrate_AsciiCollab_Types_UserId w3_r2.userId, at = migrate_Coord_Coord w3_r2.at })
            old.contextMenu
    , highlightedAt = old.highlightedAt
    , notifyMe = migrate_AsciiCollab_NotifyMe old.notifyMe
    , pendingChanges = List.map migrate_AsciiCollab_Types_LocalChange old.pendingChanges
    , now = old.now
    , lastUndoPoint = old.lastUndoPoint
    , lastSent = old.lastSent
    }


migrate_AtChat_Model : Evergreen.V63.AtChat.Model -> Evergreen.V64.AtChat.Model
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
    , uploadCounter = old.uploadCounter
    , call = old.call
    , lamderaId = old.lamderaId
    , callVoices = old.callVoices
    , callSound = old.callSound
    , callVideos = SeqDict.empty

    {- callVideos is new in version 64 -}
    , callVideoCounter = 0

    {- callVideoCounter is new in version 64 -}
    , bigCallVideo = Nothing

    {- bigCallVideo is new in version 64 -}
    , microphone = Evergreen.V64.AtChat.MicrophoneOff Nothing

    {- microphone is new in version 64 -}
    }


migrate_Blogs_Model : Evergreen.V63.Blogs.Model -> Evergreen.V64.Blogs.Model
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


migrate_Bluesky_Model : Evergreen.V63.Bluesky.Model -> Evergreen.V64.Bluesky.Model
migrate_Bluesky_Model old =
    { visit = migrate_Bluesky_Visit old.visit
    , back = List.map migrate_Bluesky_Visit old.back
    , forward = List.map migrate_Bluesky_Visit old.forward
    , pictures = SeqDict.map (\_ -> migrate_Bluesky_PictureEntry) old.pictures
    , counter = old.counter
    , adultAllowed = old.adultAllowed
    , signedOutShown = old.signedOutShown
    , showOptions = old.showOptions
    , hideReposts = old.hideReposts
    }


migrate_Calculator_Model : Evergreen.V57.Calculator.Model -> Evergreen.V64.Calculator.Model
migrate_Calculator_Model old =
    { entry = migrate_Calculator_Entry old.entry
    , pending = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Calculator_Types_Operator w3_t2_1 )) old.pending
    , repeat = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Calculator_Types_Operator w3_t2_0, w3_t2_1 )) old.repeat
    }


migrate_Chess_Model : Evergreen.V63.Chess.Model -> Evergreen.V64.Chess.Model
migrate_Chess_Model old =
    { token = old.token
    , tokenTyped = old.tokenTyped
    , account = old.account
    , loggingIn = old.loggingIn
    , challengeName = old.challengeName
    , timeControl = old.timeControl
    , rated = old.rated
    , games = old.games
    , challenges = old.challenges
    , events = Maybe.map migrate_Chess_Connection old.events
    , waiting = Maybe.map migrate_Chess_Waiting old.waiting
    , expecting = old.expecting
    , game = Maybe.map migrate_Chess_Game old.game
    , computer = old.computer
    , drag = Maybe.map migrate_Chess_Board_Drag old.drag
    , browsing = old.browsing
    , error = old.error
    , connectionCount = old.connectionCount
    , retryAt = old.retryAt
    }


migrate_Code_Model : Evergreen.V63.Code.Model -> Evergreen.V64.Code.Model
migrate_Code_Model old =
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
    , suggestion = old.suggestion
    , histories = SeqDict.map (\_ -> migrate_CodeEditor_History) old.histories
    , shared = old.shared
    , confirmUndo = old.confirmUndo
    }


migrate_Coord_Coord : Evergreen.V59.Coord.Coord old_units -> Evergreen.V64.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_DebugInfo_Types_FrameTiming :
    Evergreen.V61.DebugInfo.Types.FrameTiming
    -> Evergreen.V64.DebugInfo.Types.FrameTiming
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
    Evergreen.V61.DebugInfo.Types.RendererInfo
    -> Evergreen.V64.DebugInfo.Types.RendererInfo
migrate_DebugInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_DebugInfo_Types_Sleeps : Evergreen.V61.DebugInfo.Types.Sleeps -> Evergreen.V64.DebugInfo.Types.Sleeps
migrate_DebugInfo_Types_Sleeps old =
    { reports = List.map migrate_DebugInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_DebugInfo_Types_SystemStats :
    Evergreen.V61.DebugInfo.Types.SystemStats
    -> Evergreen.V64.DebugInfo.Types.SystemStats
migrate_DebugInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
    }


migrate_Display_Display : Evergreen.V59.Display.Display -> Evergreen.V64.Display.Display
migrate_Display_Display old =
    { id = old.id
    , name = old.name
    , position = migrate_Coord_Coord old.position
    , size = migrate_Coord_Coord old.size
    , sizeMm = old.sizeMm
    }


migrate_Email_Model : Evergreen.V63.Email.Model -> Evergreen.V64.Email.Model
migrate_Email_Model old =
    { account = Maybe.map migrate_Email_Account old.account
    , inbox = List.map migrate_Email_Summary old.inbox
    , total = old.total
    , read = SeqDict.map (\_ -> migrate_Email_Message) old.read
    , page = migrate_Email_Page old.page
    , session = Maybe.map migrate_Email_Session old.session
    , sessionCount = old.sessionCount
    , listDue = old.listDue
    , error = old.error
    }


migrate_FilePicker_Model : Evergreen.V63.FilePicker.Model -> Evergreen.V64.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = migrate_FilePicker_Types_Tab w3_r2.tab }) old


migrate_GameBoy_Model : Evergreen.V63.GameBoy.Model -> Evergreen.V64.GameBoy.Model
migrate_GameBoy_Model old =
    { address = old.address
    , games = List.map migrate_GameBoy_Game old.games
    , playing = Maybe.map migrate_GameBoy_Playing old.playing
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


migrate_Git_Types_Model : Evergreen.V63.Git.Types.Model -> Evergreen.V64.Git.Types.Model
migrate_Git_Types_Model old =
    { generation = old.generation
    , waiting = old.waiting
    , heads = List.map migrate_Git_Types_Head old.heads
    , commits = SeqDict.map (\_ -> migrate_Git_Types_Commit) old.commits
    , error = old.error
    , selected = old.selected
    , details = SeqDict.map (\_ -> migrate_Git_Types_Detail) old.details
    , baseCommit = old.baseCommit
    , bases = old.bases
    , baseGeneration = old.baseGeneration
    , baseWaiting = old.baseWaiting
    , asked = old.asked
    , checkout = Maybe.map migrate_Git_Types_Checkout old.checkout
    }


migrate_HackerNews_Model : Evergreen.V63.HackerNews.Model -> Evergreen.V64.HackerNews.Model
migrate_HackerNews_Model old =
    { data = migrate_HackerNews_HackerNewsState old.data
    , morePosts = migrate_HackerNews_MorePosts old.morePosts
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


migrate_Install_Model : Evergreen.V57.Install.Model -> Evergreen.V64.Install.Model
migrate_Install_Model old =
    { disks = Maybe.map (List.map migrate_Install_Types_Disk) old.disks
    , chosen = Maybe.map migrate_Install_Choice old.chosen
    , keepData = old.keepData
    , confirming = old.confirming
    , status = Maybe.map migrate_Install_Types_Status old.status
    }


migrate_Main_PowerAction : Evergreen.V63.Main.PowerAction -> Evergreen.V64.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V63.Main.PowerOff ->
            Evergreen.V64.Main.PowerOff

        Evergreen.V63.Main.Restart ->
            Evergreen.V64.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V63.Main.ScreenCapture -> Evergreen.V64.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V63.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V64.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = migrate_Display_Display w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Main.Recording w3_x0 ->
            Evergreen.V64.Main.Recording
                ((\w3_r1 ->
                    { display = migrate_Display_Display w3_r1.display
                    , recording = migrate_Ui_ScreenRecording w3_r1.recording
                    }
                 )
                    w3_x0
                )


migrate_MediaViewer_Item : Evergreen.V63.MediaViewer.Item -> Evergreen.V64.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V63.MediaViewer.Recording w3_x0 ->
            Evergreen.V64.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V63.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V64.MediaViewer.SavedPicture (migrate_SavedPictures_SavedPicture w3_x0)

        Evergreen.V63.MediaViewer.Video w3_x0 ->
            Evergreen.V64.MediaViewer.Video (migrate_MediaViewer_Videos_Video w3_x0)


migrate_MediaViewer_Model : Evergreen.V63.MediaViewer.Model -> Evergreen.V64.MediaViewer.Model
migrate_MediaViewer_Model old =
    { selected = old.selected
    , zoom = old.zoom
    , offset = old.offset
    , isFit = old.isFit
    , dragging = old.dragging
    , deleting = old.deleting
    , position = old.position
    , playingSince = old.playingSince
    , leftOff =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_VideoFile_FileId_FileId w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.leftOff)
            )
    , videos = migrate_MediaViewer_Videos_Model old.videos
    }


migrate_MidiViewer_Model : Evergreen.V58.MidiViewer.Model -> Evergreen.V64.MidiViewer.Model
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
    , browser = Maybe.map migrate_MidiViewer_Browser old.browser
    }


migrate_Network_Network : Evergreen.V56.Network.Network -> Evergreen.V64.Network.Network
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


migrate_News_Types_NewsState : Evergreen.V63.News.Types.NewsState -> Evergreen.V64.News.Types.NewsState
migrate_News_Types_NewsState old =
    case old of
        Evergreen.V63.News.Types.NewsNotRequested ->
            Evergreen.V64.News.Types.NewsNotRequested

        Evergreen.V63.News.Types.LoadingNews w3_x0 ->
            Evergreen.V64.News.Types.LoadingNews (Maybe.map (List.map migrate_News_Types_Day) w3_x0)

        Evergreen.V63.News.Types.LoadedNews w3_x0 ->
            Evergreen.V64.News.Types.LoadedNews (List.map migrate_News_Types_Day w3_x0)

        Evergreen.V63.News.Types.NewsFailed w3_x0 ->
            Evergreen.V64.News.Types.NewsFailed w3_x0


migrate_Paint_Model : Evergreen.V63.Paint.Model -> Evergreen.V64.Paint.Model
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
    , lastPoint = old.lastPoint
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_PictureZoom_Model : Evergreen.V63.PictureZoom.Model -> Evergreen.V64.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Reddit_Model : Evergreen.V63.Reddit.Model -> Evergreen.V64.Reddit.Model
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


migrate_Replay_Model : Evergreen.V63.Replay.Model -> Evergreen.V64.Replay.Model
migrate_Replay_Model old =
    { isShown = old.isShown
    , selected = old.selected
    , start = migrate_Replay_Types_Start old.start
    , places = List.map migrate_Replay_Types_Place old.places
    , wanted = old.wanted
    , showRoutine = old.showRoutine
    , showList = old.showList
    , expanded = old.expanded
    , openLines = old.openLines
    , stepper = migrate_Replay_Stepper_Stepper old.stepper
    }


migrate_SavedPictures_Model : Evergreen.V57.SavedPictures.Model -> Evergreen.V64.SavedPictures.Model
migrate_SavedPictures_Model old =
    { saves = SeqDict.map (\_ -> migrate_SavedPictures_Save) old.saves
    , count = old.count
    }


migrate_Ui_LazyCache : Evergreen.V63.Ui.LazyCache old_id -> Evergreen.V64.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V64.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V63.Ui.Model old_id -> Evergreen.V64.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = migrate_Coord_Coord w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Source : Evergreen.V63.Ui.Source -> Evergreen.V64.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V63.UiId.App -> Evergreen.V64.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V63.UiId.AboutApp ->
            Evergreen.V64.UiId.AboutApp

        Evergreen.V63.UiId.NewsApp ->
            Evergreen.V64.UiId.NewsApp

        Evergreen.V63.UiId.HackerNewsApp ->
            Evergreen.V64.UiId.HackerNewsApp

        Evergreen.V63.UiId.EmailApp ->
            Evergreen.V64.UiId.EmailApp

        Evergreen.V63.UiId.WebViewerApp ->
            Evergreen.V64.UiId.WebViewerApp

        Evergreen.V63.UiId.AsciiCollabApp ->
            Evergreen.V64.UiId.AsciiCollabApp

        Evergreen.V63.UiId.CalculatorApp ->
            Evergreen.V64.UiId.CalculatorApp

        Evergreen.V63.UiId.TicTacToeApp ->
            Evergreen.V64.UiId.TicTacToeApp

        Evergreen.V63.UiId.PaintApp ->
            Evergreen.V64.UiId.PaintApp

        Evergreen.V63.UiId.VectorEditorApp ->
            Evergreen.V64.UiId.VectorEditorApp

        Evergreen.V63.UiId.EditorApp ->
            Evergreen.V64.UiId.EditorApp

        Evergreen.V63.UiId.CodeApp ->
            Evergreen.V64.UiId.CodeApp

        Evergreen.V63.UiId.MediaViewerApp ->
            Evergreen.V64.UiId.MediaViewerApp

        Evergreen.V63.UiId.InstallApp ->
            Evergreen.V64.UiId.InstallApp

        Evergreen.V63.UiId.GitApp ->
            Evergreen.V64.UiId.GitApp

        Evergreen.V63.UiId.ModelViewerApp ->
            Evergreen.V64.UiId.ModelViewerApp

        Evergreen.V63.UiId.MidiViewerApp ->
            Evergreen.V64.UiId.MidiViewerApp

        Evergreen.V63.UiId.DebugApp ->
            Evergreen.V64.UiId.DebugApp

        Evergreen.V63.UiId.NetworkApp ->
            Evergreen.V64.UiId.NetworkApp

        Evergreen.V63.UiId.WeatherApp ->
            Evergreen.V64.UiId.WeatherApp

        Evergreen.V63.UiId.ChessApp ->
            Evergreen.V64.UiId.ChessApp

        Evergreen.V63.UiId.BlueskyApp ->
            Evergreen.V64.UiId.BlueskyApp

        Evergreen.V63.UiId.BlogsApp ->
            Evergreen.V64.UiId.BlogsApp

        Evergreen.V63.UiId.RedditApp ->
            Evergreen.V64.UiId.RedditApp

        Evergreen.V63.UiId.GameBoyApp ->
            Evergreen.V64.UiId.GameBoyApp

        Evergreen.V63.UiId.WorldMapApp ->
            Evergreen.V64.UiId.WorldMapApp

        Evergreen.V63.UiId.WikipediaApp ->
            Evergreen.V64.UiId.WikipediaApp

        Evergreen.V63.UiId.MusicApp ->
            Evergreen.V64.UiId.MusicApp

        Evergreen.V63.UiId.SpreadsheetApp ->
            Evergreen.V64.UiId.SpreadsheetApp

        Evergreen.V63.UiId.SyncthingApp ->
            Evergreen.V64.UiId.SyncthingApp

        Evergreen.V63.UiId.AtChatApp ->
            Evergreen.V64.UiId.AtChatApp

        Evergreen.V63.UiId.CalendarApp ->
            Evergreen.V64.UiId.CalendarApp

        Evergreen.V63.UiId.YouTubeApp ->
            Evergreen.V64.UiId.YouTubeApp


migrate_UiId_UiId : Evergreen.V63.UiId.UiId -> Evergreen.V64.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V63.UiId.DebugInfo w3_x0 ->
            Evergreen.V64.UiId.DebugInfo (migrate_DebugInfo_Types_UiId w3_x0)

        Evergreen.V63.UiId.Editor w3_x0 ->
            Evergreen.V64.UiId.Editor (migrate_Editor_Types_UiId w3_x0)

        Evergreen.V63.UiId.Weather w3_x0 ->
            Evergreen.V64.UiId.Weather (migrate_Weather_Types_UiId w3_x0)

        Evergreen.V63.UiId.PowerOffButton ->
            Evergreen.V64.UiId.PowerOffButton

        Evergreen.V63.UiId.RestartButton ->
            Evergreen.V64.UiId.RestartButton

        Evergreen.V63.UiId.ConfirmPowerButton ->
            Evergreen.V64.UiId.ConfirmPowerButton

        Evergreen.V63.UiId.CancelPowerButton ->
            Evergreen.V64.UiId.CancelPowerButton

        Evergreen.V63.UiId.RetryJobButton w3_x0 ->
            Evergreen.V64.UiId.RetryJobButton w3_x0

        Evergreen.V63.UiId.StopJobButton w3_x0 ->
            Evergreen.V64.UiId.StopJobButton w3_x0

        Evergreen.V63.UiId.NotificationButton w3_x0 ->
            Evergreen.V64.UiId.NotificationButton w3_x0

        Evergreen.V63.UiId.BrightnessDownButton ->
            Evergreen.V64.UiId.BrightnessDownButton

        Evergreen.V63.UiId.BrightnessUpButton ->
            Evergreen.V64.UiId.BrightnessUpButton

        Evergreen.V63.UiId.VolumeDownButton ->
            Evergreen.V64.UiId.VolumeDownButton

        Evergreen.V63.UiId.VolumeUpButton ->
            Evergreen.V64.UiId.VolumeUpButton

        Evergreen.V63.UiId.MuteButton ->
            Evergreen.V64.UiId.MuteButton

        Evergreen.V63.UiId.TestSoundButton ->
            Evergreen.V64.UiId.TestSoundButton

        Evergreen.V63.UiId.Network w3_x0 ->
            Evergreen.V64.UiId.Network (migrate_Network_Types_UiId w3_x0)

        Evergreen.V63.UiId.Calculator w3_x0 ->
            Evergreen.V64.UiId.Calculator (migrate_Calculator_Types_UiId w3_x0)

        Evergreen.V63.UiId.TicTacToe w3_x0 ->
            Evergreen.V64.UiId.TicTacToe (migrate_TicTacToe_Types_UiId w3_x0)

        Evergreen.V63.UiId.Paint w3_x0 ->
            Evergreen.V64.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V63.UiId.Code w3_x0 ->
            Evergreen.V64.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V63.UiId.News w3_x0 ->
            Evergreen.V64.UiId.News (migrate_News_Types_UiId w3_x0)

        Evergreen.V63.UiId.HackerNews w3_x0 ->
            Evergreen.V64.UiId.HackerNews (migrate_HackerNews_Types_UiId w3_x0)

        Evergreen.V63.UiId.AsciiCollab w3_x0 ->
            Evergreen.V64.UiId.AsciiCollab (migrate_AsciiCollab_Types_UiId w3_x0)

        Evergreen.V63.UiId.Email w3_x0 ->
            Evergreen.V64.UiId.Email (migrate_Email_Types_UiId w3_x0)

        Evergreen.V63.UiId.WebViewer w3_x0 ->
            Evergreen.V64.UiId.WebViewer (migrate_WebViewer_Types_UiId w3_x0)

        Evergreen.V63.UiId.MediaViewer w3_x0 ->
            Evergreen.V64.UiId.MediaViewer (migrate_MediaViewer_Types_UiId w3_x0)

        Evergreen.V63.UiId.Install w3_x0 ->
            Evergreen.V64.UiId.Install (migrate_Install_Types_UiId w3_x0)

        Evergreen.V63.UiId.Git w3_x0 ->
            Evergreen.V64.UiId.Git (migrate_Git_Types_UiId w3_x0)

        Evergreen.V63.UiId.ModelViewer w3_x0 ->
            Evergreen.V64.UiId.ModelViewer (migrate_ModelViewer_Types_UiId w3_x0)

        Evergreen.V63.UiId.MidiViewer w3_x0 ->
            Evergreen.V64.UiId.MidiViewer (migrate_MidiViewer_Types_UiId w3_x0)

        Evergreen.V63.UiId.VectorEditor w3_x0 ->
            Evergreen.V64.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V63.UiId.Chess w3_x0 ->
            Evergreen.V64.UiId.Chess (migrate_Chess_Types_UiId w3_x0)

        Evergreen.V63.UiId.Bluesky w3_x0 ->
            Evergreen.V64.UiId.Bluesky (migrate_Bluesky_Types_UiId w3_x0)

        Evergreen.V63.UiId.Blogs w3_x0 ->
            Evergreen.V64.UiId.Blogs (migrate_Blogs_Types_UiId w3_x0)

        Evergreen.V63.UiId.Reddit w3_x0 ->
            Evergreen.V64.UiId.Reddit (migrate_Reddit_Types_UiId w3_x0)

        Evergreen.V63.UiId.GameBoy w3_x0 ->
            Evergreen.V64.UiId.GameBoy (migrate_GameBoy_Types_UiId w3_x0)

        Evergreen.V63.UiId.WorldMap w3_x0 ->
            Evergreen.V64.UiId.WorldMap (migrate_WorldMap_Types_UiId w3_x0)

        Evergreen.V63.UiId.Wikipedia w3_x0 ->
            Evergreen.V64.UiId.Wikipedia (migrate_Wikipedia_Types_UiId w3_x0)

        Evergreen.V63.UiId.Music w3_x0 ->
            Evergreen.V64.UiId.Music (migrate_Music_Types_UiId w3_x0)

        Evergreen.V63.UiId.Spreadsheet w3_x0 ->
            Evergreen.V64.UiId.Spreadsheet (migrate_Spreadsheet_Types_UiId w3_x0)

        Evergreen.V63.UiId.Syncthing w3_x0 ->
            Evergreen.V64.UiId.Syncthing (migrate_Syncthing_Types_UiId w3_x0)

        Evergreen.V63.UiId.AtChat w3_x0 ->
            Evergreen.V64.UiId.AtChat (migrate_AtChat_Types_UiId w3_x0)

        Evergreen.V63.UiId.Replay w3_x0 ->
            Evergreen.V64.UiId.Replay (migrate_Replay_Types_UiId w3_x0)

        Evergreen.V63.UiId.Calendar w3_x0 ->
            Evergreen.V64.UiId.Calendar (migrate_Calendar_Types_UiId w3_x0)

        Evergreen.V63.UiId.SaveablePicture w3_x0 ->
            Evergreen.V64.UiId.SaveablePicture w3_x0

        Evergreen.V63.UiId.SavePictureButton w3_x0 ->
            Evergreen.V64.UiId.SavePictureButton w3_x0

        Evergreen.V63.UiId.PictureZoomOverlay ->
            Evergreen.V64.UiId.PictureZoomOverlay

        Evergreen.V63.UiId.FilePicker w3_x0 ->
            Evergreen.V64.UiId.FilePicker (migrate_FilePicker_Types_UiId w3_x0)

        Evergreen.V63.UiId.YouTube w3_x0 ->
            Evergreen.V64.UiId.YouTube (migrate_YouTube_Types_UiId w3_x0)

        Evergreen.V63.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V64.UiId.UiSourceMapLine w3_x0

        Evergreen.V63.UiId.Lazy w3_x0 ->
            Evergreen.V64.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V63.UiId.AppListOverlay ->
            Evergreen.V64.UiId.AppListOverlay

        Evergreen.V63.UiId.AppListStart w3_x0 ->
            Evergreen.V64.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V63.UiId.AppListPanel ->
            Evergreen.V64.UiId.AppListPanel

        Evergreen.V63.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V64.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V63.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V64.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V63.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V64.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V63.UiId.AppListChooseKey ->
            Evergreen.V64.UiId.AppListChooseKey

        Evergreen.V63.UiId.AppListText ->
            Evergreen.V64.UiId.AppListText


migrate_VectorEditor_Model : Evergreen.V60.VectorEditor.Model -> Evergreen.V64.VectorEditor.Model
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
    , deleting = old.deleting
    , picking = False

    {- picking is new in version 64 -}
    }


migrate_VideoStream_VideoStreams : Evergreen.V63.VideoStream.VideoStreams -> Evergreen.V64.VideoStream.VideoStreams
migrate_VideoStream_VideoStreams old =
    Evergreen.V64.VideoStream.noStreams


migrate_WebViewer_Model : Evergreen.V63.WebViewer.Model -> Evergreen.V64.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V63.Wikipedia.Model -> Evergreen.V64.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_WorldMap_Model : Evergreen.V59.WorldMap.Model -> Evergreen.V64.WorldMap.Model
migrate_WorldMap_Model old =
    { x = old.x
    , y = old.y
    , zoom = old.zoom
    , zoomScrolled = old.zoomScrolled
    , dragging = old.dragging
    , tiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_WorldMap_TileId w3_p1_k, migrate_WorldMap_Tile w3_p1_v ))
                (SeqDict.toList old.tiles)
            )
    , refused = old.refused
    , typed = old.typed
    , search = migrate_WorldMap_Search old.search
    , searches = old.searches
    , marker = Maybe.map migrate_WorldMap_Marker old.marker
    }


migrate_YouTube_Model : Evergreen.V63.YouTube.Model -> Evergreen.V64.YouTube.Model
migrate_YouTube_Model old =
    { visit = migrate_YouTube_Visit old.visit
    , back = List.map migrate_YouTube_Visit old.back
    , forward = List.map migrate_YouTube_Visit old.forward
    , player = Maybe.map migrate_YouTube_Player_Player old.player
    , subscriptions = List.map migrate_YouTube_Api_Channel old.subscriptions
    , feeds = SeqDict.map (\_ -> List.map migrate_YouTube_Api_Video) old.feeds
    , feedRequests = old.feedRequests
    , history = List.map migrate_YouTube_Watched old.history
    , filter = Evergreen.V64.YouTube.Types.AllVideos

    {- filter is new in version 64 -}
    , hiddenChannels = SeqDict.empty

    {- hiddenChannels is new in version 64 -}
    , nameRequests = SeqDict.empty

    {- nameRequests is new in version 64 -}
    , showsOptions = False

    {- showsOptions is new in version 64 -}
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = old.showsSubtitles
    , subtitles = migrate_YouTube_Subtitles old.subtitles
    , pictures = SeqDict.map (\_ -> migrate_YouTube_PictureEntry) old.pictures
    , counter = old.counter
    }


migrate_AsciiCollab_Connection : Evergreen.V59.AsciiCollab.Connection -> Evergreen.V64.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V59.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V64.AsciiCollab.Disconnected w3_x0

        Evergreen.V59.AsciiCollab.WaitingForId ->
            Evergreen.V64.AsciiCollab.WaitingForId

        Evergreen.V59.AsciiCollab.Connecting ->
            Evergreen.V64.AsciiCollab.Connecting

        Evergreen.V59.AsciiCollab.Connected ->
            Evergreen.V64.AsciiCollab.Connected


migrate_AsciiCollab_Hovered : Evergreen.V59.AsciiCollab.Hovered -> Evergreen.V64.AsciiCollab.Hovered
migrate_AsciiCollab_Hovered old =
    case old of
        Evergreen.V59.AsciiCollab.HoveringNothing ->
            Evergreen.V64.AsciiCollab.HoveringNothing

        Evergreen.V59.AsciiCollab.HoveringGrid w3_x0 ->
            Evergreen.V64.AsciiCollab.HoveringGrid (migrate_Coord_Coord w3_x0)

        Evergreen.V59.AsciiCollab.HoveringUser w3_x0 ->
            Evergreen.V64.AsciiCollab.HoveringUser (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AsciiCollab_NotifyMe : Evergreen.V59.AsciiCollab.NotifyMe -> Evergreen.V64.AsciiCollab.NotifyMe
migrate_AsciiCollab_NotifyMe old =
    case old of
        Evergreen.V59.AsciiCollab.NotShown ->
            Evergreen.V64.AsciiCollab.NotShown

        Evergreen.V59.AsciiCollab.Form w3_x0 ->
            Evergreen.V64.AsciiCollab.Form
                ((\w3_r1 ->
                    { status = migrate_AsciiCollab_SubmitStatus w3_r1.status
                    , email = w3_r1.email
                    , frequency = Maybe.map migrate_AsciiCollab_Types_Frequency w3_r1.frequency
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.AsciiCollab.Confirmed ->
            Evergreen.V64.AsciiCollab.Confirmed

        Evergreen.V59.AsciiCollab.SubmitFailed ->
            Evergreen.V64.AsciiCollab.SubmitFailed


migrate_AsciiCollab_Press : Evergreen.V59.AsciiCollab.Press -> Evergreen.V64.AsciiCollab.Press
migrate_AsciiCollab_Press old =
    { start = migrate_Coord_Coord old.start
    , startCharacter = migrate_Coord_Coord old.startCharacter
    , current = migrate_Coord_Coord old.current
    }


migrate_AsciiCollab_State : Evergreen.V59.AsciiCollab.State -> Evergreen.V64.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V59.AsciiCollab.NotLoaded ->
            Evergreen.V64.AsciiCollab.NotLoaded

        Evergreen.V59.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V64.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_AsciiCollab_Cursor_Cursor : Evergreen.V59.AsciiCollab.Cursor.Cursor -> Evergreen.V64.AsciiCollab.Cursor.Cursor
migrate_AsciiCollab_Cursor_Cursor old =
    { position = migrate_Coord_Coord old.position
    , startingColumn = old.startingColumn
    , size = migrate_Coord_Coord old.size
    }


migrate_AsciiCollab_Types_LocalChange :
    Evergreen.V59.AsciiCollab.Types.LocalChange
    -> Evergreen.V64.AsciiCollab.Types.LocalChange
migrate_AsciiCollab_Types_LocalChange old =
    case old of
        Evergreen.V59.AsciiCollab.Types.LocalGridChange w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.LocalGridChange (migrate_AsciiCollab_Types_LocalGridChangeData w3_x0)

        Evergreen.V59.AsciiCollab.Types.LocalUndo ->
            Evergreen.V64.AsciiCollab.Types.LocalUndo

        Evergreen.V59.AsciiCollab.Types.LocalRedo ->
            Evergreen.V64.AsciiCollab.Types.LocalRedo

        Evergreen.V59.AsciiCollab.Types.LocalAddUndo ->
            Evergreen.V64.AsciiCollab.Types.LocalAddUndo

        Evergreen.V59.AsciiCollab.Types.LocalHideUser w3_x0 w3_x1 ->
            Evergreen.V64.AsciiCollab.Types.LocalHideUser
                (migrate_AsciiCollab_Types_UserId w3_x0)
                (migrate_Coord_Coord w3_x1)

        Evergreen.V59.AsciiCollab.Types.LocalUnhideUser w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.LocalUnhideUser (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V59.AsciiCollab.Types.LocalToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.LocalToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AsciiCollab_Types_Tool : Evergreen.V59.AsciiCollab.Types.Tool -> Evergreen.V64.AsciiCollab.Types.Tool
migrate_AsciiCollab_Types_Tool old =
    case old of
        Evergreen.V59.AsciiCollab.Types.DragTool ->
            Evergreen.V64.AsciiCollab.Types.DragTool

        Evergreen.V59.AsciiCollab.Types.SelectTool ->
            Evergreen.V64.AsciiCollab.Types.SelectTool

        Evergreen.V59.AsciiCollab.Types.HighlightTool ->
            Evergreen.V64.AsciiCollab.Types.HighlightTool


migrate_AsciiCollab_Types_UserId : Evergreen.V59.AsciiCollab.Types.UserId -> Evergreen.V64.AsciiCollab.Types.UserId
migrate_AsciiCollab_Types_UserId old =
    case old of
        Evergreen.V59.AsciiCollab.Types.UserId w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.UserId w3_x0


migrate_AtChat_Connection : Evergreen.V63.AtChat.Connection -> Evergreen.V64.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V63.AtChat.Disconnected w3_x0 ->
            Evergreen.V64.AtChat.Disconnected w3_x0

        Evergreen.V63.AtChat.WaitingForId ->
            Evergreen.V64.AtChat.WaitingForId

        Evergreen.V63.AtChat.Connecting ->
            Evergreen.V64.AtChat.Connecting

        Evergreen.V63.AtChat.Connected ->
            Evergreen.V64.AtChat.Connected

        Evergreen.V63.AtChat.Outdated w3_x0 ->
            Evergreen.V64.AtChat.Outdated w3_x0


migrate_AtChat_Content : Evergreen.V63.AtChat.Content -> Evergreen.V64.AtChat.Content
migrate_AtChat_Content old =
    migrate_AtChat_Message_MessageContent identity identity old


migrate_AtChat_PictureState : Evergreen.V63.AtChat.PictureState -> Evergreen.V64.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V63.AtChat.PictureLoading ->
            Evergreen.V64.AtChat.PictureLoading

        Evergreen.V63.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V64.AtChat.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V63.AtChat.PictureFailed ->
            Evergreen.V64.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V63.AtChat.State -> Evergreen.V64.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V63.AtChat.CheckingLogin ->
            Evergreen.V64.AtChat.CheckingLogin

        Evergreen.V63.AtChat.LoginForm w3_x0 ->
            Evergreen.V64.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V63.AtChat.LoggedIn w3_x0 ->
            Evergreen.V64.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_Blogs_Blog : Evergreen.V63.Blogs.Blog -> Evergreen.V64.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = migrate_Blogs_Types_Source old.source
    }


migrate_Blogs_BlogState : Evergreen.V63.Blogs.BlogState -> Evergreen.V64.Blogs.BlogState
migrate_Blogs_BlogState old =
    { number = old.number
    , opened = old.opened
    , source = migrate_Blogs_Types_Source old.source
    , title = old.title
    , posts = List.map migrate_Blogs_Types_Post old.posts
    , nextCursor = old.nextCursor
    , state = migrate_Blogs_ListState old.state
    , wanted = old.wanted
    , fromSearch = old.fromSearch
    }


migrate_Blogs_Page : Evergreen.V63.Blogs.Page -> Evergreen.V64.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V63.Blogs.BlogsPage ->
            Evergreen.V64.Blogs.BlogsPage

        Evergreen.V63.Blogs.SearchPage ->
            Evergreen.V64.Blogs.SearchPage

        Evergreen.V63.Blogs.PostsPage ->
            Evergreen.V64.Blogs.PostsPage

        Evergreen.V63.Blogs.PostPage ->
            Evergreen.V64.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V63.Blogs.PostState -> Evergreen.V64.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = migrate_Blogs_Types_Source old.source
    , key = old.key
    , post = Maybe.map migrate_Blogs_Types_Post old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Blogs_SearchState : Evergreen.V63.Blogs.SearchState -> Evergreen.V64.Blogs.SearchState
migrate_Blogs_SearchState old =
    { number = old.number
    , query = old.query
    , substack = migrate_Blogs_SearchPart old.substack
    , medium = migrate_Blogs_SearchPart old.medium
    }


migrate_Bluesky_PictureEntry : Evergreen.V63.Bluesky.PictureEntry -> Evergreen.V64.Bluesky.PictureEntry
migrate_Bluesky_PictureEntry old =
    { number = old.number
    , state = migrate_Bluesky_PictureState old.state
    }


migrate_Bluesky_Visit : Evergreen.V63.Bluesky.Visit -> Evergreen.V64.Bluesky.Visit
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


migrate_Calculator_Entry : Evergreen.V57.Calculator.Entry -> Evergreen.V64.Calculator.Entry
migrate_Calculator_Entry old =
    case old of
        Evergreen.V57.Calculator.Typed w3_x0 ->
            Evergreen.V64.Calculator.Typed w3_x0

        Evergreen.V57.Calculator.Shown w3_x0 ->
            Evergreen.V64.Calculator.Shown w3_x0

        Evergreen.V57.Calculator.Error ->
            Evergreen.V64.Calculator.Error


migrate_Calculator_Types_Operator : Evergreen.V51.Calculator.Types.Operator -> Evergreen.V64.Calculator.Types.Operator
migrate_Calculator_Types_Operator old =
    case old of
        Evergreen.V51.Calculator.Types.Add ->
            Evergreen.V64.Calculator.Types.Add

        Evergreen.V51.Calculator.Types.Subtract ->
            Evergreen.V64.Calculator.Types.Subtract

        Evergreen.V51.Calculator.Types.Multiply ->
            Evergreen.V64.Calculator.Types.Multiply

        Evergreen.V51.Calculator.Types.Divide ->
            Evergreen.V64.Calculator.Types.Divide


migrate_Chess_Connection : Evergreen.V63.Chess.Connection -> Evergreen.V64.Chess.Connection
migrate_Chess_Connection old =
    { id = old.id
    , request = old.request
    , response = old.response
    , heardAt = old.heardAt
    }


migrate_Chess_Game : Evergreen.V63.Chess.Game -> Evergreen.V64.Chess.Game
migrate_Chess_Game old =
    { id = old.id
    , connection = Maybe.map migrate_Chess_Connection old.connection
    , full = old.full
    , state = old.state
    , stateAt = old.stateAt
    , position = old.position
    , plays = old.plays
    , selected = old.selected
    , promoting = old.promoting
    , sounds = old.sounds
    , pending = old.pending
    , premove = old.premove
    , gone = old.gone
    , confirmResign = old.confirmResign
    }


migrate_Chess_Waiting : Evergreen.V63.Chess.Waiting -> Evergreen.V64.Chess.Waiting
migrate_Chess_Waiting old =
    { description = old.description
    , connection = migrate_Chess_Connection old.connection
    }


migrate_Chess_Board_Drag : Evergreen.V59.Chess.Board.Drag -> Evergreen.V64.Chess.Board.Drag
migrate_Chess_Board_Drag old =
    { from = old.from
    , again = old.again
    , start = migrate_Coord_Coord old.start
    , at = migrate_Coord_Coord old.at
    , moved = old.moved
    , layout = migrate_Chess_Board_Layout old.layout
    }


migrate_Code_Types_Actions : Evergreen.V63.Code.Types.Actions -> Evergreen.V64.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V63.Code.Types.BuildStatus -> Evergreen.V64.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V63.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V64.Code.Types.BuildRunning w3_x0

        Evergreen.V63.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V64.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V63.Code.Types.Built w3_x0 ->
            Evergreen.V64.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V63.Code.Types.Git -> Evergreen.V64.Code.Types.Git
migrate_Code_Types_Git old =
    { status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Head : Evergreen.V63.Code.Types.Head -> Evergreen.V64.Code.Types.Head
migrate_Code_Types_Head old =
    { commit = old.commit
    , branch = old.branch
    , files = old.files
    }


migrate_Code_Types_Place : Evergreen.V63.Code.Types.Place -> Evergreen.V64.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_Stash : Evergreen.V63.Code.Types.Stash -> Evergreen.V64.Code.Types.Stash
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


migrate_Code_Types_UsageList : Evergreen.V63.Code.Types.UsageList -> Evergreen.V64.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_CodeEditor_History : Evergreen.V63.CodeEditor.History -> Evergreen.V64.CodeEditor.History
migrate_CodeEditor_History old =
    { text = old.text
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , revision = old.revision
    , nextRevision = old.nextRevision
    }


migrate_DebugInfo_Types_SleepReport :
    Evergreen.V61.DebugInfo.Types.SleepReport
    -> Evergreen.V64.DebugInfo.Types.SleepReport
migrate_DebugInfo_Types_SleepReport old =
    { at = old.at
    , asleepS = old.asleepS
    , kind = old.kind
    , lowPowerS = old.lowPowerS
    , wokeBy = old.wokeBy
    , alarmS = old.alarmS
    , alarmError = old.alarmError
    , error = old.error
    }


migrate_Email_Account : Evergreen.V63.Email.Account -> Evergreen.V64.Email.Account
migrate_Email_Account old =
    { server = old.server
    , address = old.address
    , password = old.password
    }


migrate_Email_Message : Evergreen.V63.Email.Message -> Evergreen.V64.Email.Message
migrate_Email_Message old =
    { blocks = List.map migrate_WebViewer_Types_Block old.blocks
    , pictures = old.pictures
    , attachments = old.attachments
    }


migrate_Email_Page : Evergreen.V63.Email.Page -> Evergreen.V64.Email.Page
migrate_Email_Page old =
    case old of
        Evergreen.V63.Email.InboxPage ->
            Evergreen.V64.Email.InboxPage

        Evergreen.V63.Email.MessagePage w3_x0 ->
            Evergreen.V64.Email.MessagePage w3_x0


migrate_Email_Session : Evergreen.V63.Email.Session -> Evergreen.V64.Email.Session
migrate_Email_Session old =
    { id = old.id
    , job = migrate_Email_Job old.job
    , stage = migrate_Email_Stage old.stage
    , buffer = old.buffer
    , exists = old.exists
    , results = old.results
    , startedAt = old.startedAt
    }


migrate_Email_Summary : Evergreen.V63.Email.Summary -> Evergreen.V64.Email.Summary
migrate_Email_Summary old =
    { uid = old.uid
    , from = old.from
    , subject = old.subject
    , date = old.date
    , seen = old.seen
    }


migrate_FilePicker_Types_Tab : Evergreen.V61.FilePicker.Types.Tab -> Evergreen.V64.FilePicker.Types.Tab
migrate_FilePicker_Types_Tab old =
    case old of
        Evergreen.V61.FilePicker.Types.Pictures ->
            Evergreen.V64.FilePicker.Types.Pictures

        Evergreen.V61.FilePicker.Types.Drawings ->
            Evergreen.V64.FilePicker.Types.Drawings

        Evergreen.V61.FilePicker.Types.Songs ->
            Evergreen.V64.FilePicker.Types.Songs

        Evergreen.V61.FilePicker.Types.Videos ->
            Evergreen.V64.FilePicker.Types.Videos

        Evergreen.V61.FilePicker.Types.TextFiles ->
            Evergreen.V64.FilePicker.Types.TextFiles


migrate_GameBoy_Catalogue : Evergreen.V63.GameBoy.Catalogue -> Evergreen.V64.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V63.GameBoy.NotLoaded ->
            Evergreen.V64.GameBoy.NotLoaded

        Evergreen.V63.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V64.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V63.GameBoy.Loaded w3_x0 ->
            Evergreen.V64.GameBoy.Loaded w3_x0

        Evergreen.V63.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V64.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V63.GameBoy.Download -> Evergreen.V64.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V63.GameBoy.Game -> Evergreen.V64.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    }


migrate_GameBoy_Notice : Evergreen.V63.GameBoy.Notice -> Evergreen.V64.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V63.GameBoy.NoNotice ->
            Evergreen.V64.GameBoy.NoNotice

        Evergreen.V63.GameBoy.Problem w3_x0 ->
            Evergreen.V64.GameBoy.Problem w3_x0

        Evergreen.V63.GameBoy.Downloaded w3_x0 ->
            Evergreen.V64.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V63.GameBoy.PictureEntry -> Evergreen.V64.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V63.GameBoy.Playing -> Evergreen.V64.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen = Maybe.map migrate_GameBoy_Picture old.screen
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    }


migrate_GameBoy_Search : Evergreen.V63.GameBoy.Search -> Evergreen.V64.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_Git_Types_Checkout : Evergreen.V63.Git.Types.Checkout -> Evergreen.V64.Git.Types.Checkout
migrate_Git_Types_Checkout old =
    { sha = old.sha
    , generation = old.generation
    , todo = old.todo
    , waiting = old.waiting
    , files = old.files
    , error = old.error
    , forStash = old.forStash
    }


migrate_Git_Types_Commit : Evergreen.V63.Git.Types.Commit -> Evergreen.V64.Git.Types.Commit
migrate_Git_Types_Commit old =
    { sha = old.sha
    , parents = old.parents
    , subject = old.subject
    , description = old.description
    , author = old.author
    , time = old.time
    }


migrate_Git_Types_Detail : Evergreen.V63.Git.Types.Detail -> Evergreen.V64.Git.Types.Detail
migrate_Git_Types_Detail old =
    case old of
        Evergreen.V63.Git.Types.DetailLoading ->
            Evergreen.V64.Git.Types.DetailLoading

        Evergreen.V63.Git.Types.DetailFailed w3_x0 ->
            Evergreen.V64.Git.Types.DetailFailed w3_x0

        Evergreen.V63.Git.Types.DetailFiles w3_x0 ->
            Evergreen.V64.Git.Types.DetailFiles (List.map migrate_Git_Types_FileChange w3_x0)


migrate_Git_Types_Head : Evergreen.V63.Git.Types.Head -> Evergreen.V64.Git.Types.Head
migrate_Git_Types_Head old =
    { name = old.name
    , sha = old.sha
    }


migrate_HackerNews_CommentsState : Evergreen.V63.HackerNews.CommentsState -> Evergreen.V64.HackerNews.CommentsState
migrate_HackerNews_CommentsState old =
    case old of
        Evergreen.V63.HackerNews.CommentsLoading ->
            Evergreen.V64.HackerNews.CommentsLoading

        Evergreen.V63.HackerNews.CommentsLoaded w3_x0 ->
            Evergreen.V64.HackerNews.CommentsLoaded (migrate_HackerNews_PostPage w3_x0)

        Evergreen.V63.HackerNews.CommentsLoadFailed w3_x0 ->
            Evergreen.V64.HackerNews.CommentsLoadFailed w3_x0


migrate_HackerNews_HackerNewsState :
    Evergreen.V63.HackerNews.HackerNewsState
    -> Evergreen.V64.HackerNews.HackerNewsState
migrate_HackerNews_HackerNewsState old =
    case old of
        Evergreen.V63.HackerNews.NotLoading ->
            Evergreen.V64.HackerNews.NotLoading

        Evergreen.V63.HackerNews.Loading w3_x0 ->
            Evergreen.V64.HackerNews.Loading (Maybe.map (List.map migrate_HackerNews_Types_Post) w3_x0)

        Evergreen.V63.HackerNews.Loaded w3_x0 ->
            Evergreen.V64.HackerNews.Loaded (List.map migrate_HackerNews_Types_Post w3_x0)

        Evergreen.V63.HackerNews.LoadFailed w3_x0 w3_x1 ->
            Evergreen.V64.HackerNews.LoadFailed w3_x0 (List.map migrate_HackerNews_Types_Post w3_x1)


migrate_HackerNews_MorePosts : Evergreen.V63.HackerNews.MorePosts -> Evergreen.V64.HackerNews.MorePosts
migrate_HackerNews_MorePosts old =
    { pages = old.pages
    , state = migrate_HackerNews_MorePostsState old.state
    }


migrate_HackerNews_Page : Evergreen.V63.HackerNews.Page -> Evergreen.V64.HackerNews.Page
migrate_HackerNews_Page old =
    case old of
        Evergreen.V63.HackerNews.PostsPage ->
            Evergreen.V64.HackerNews.PostsPage

        Evergreen.V63.HackerNews.CommentsPage w3_x0 w3_x1 ->
            Evergreen.V64.HackerNews.CommentsPage (migrate_HackerNews_Types_PostId w3_x0) w3_x1


migrate_HackerNews_Types_PostId : Evergreen.V56.HackerNews.Types.PostId -> Evergreen.V64.HackerNews.Types.PostId
migrate_HackerNews_Types_PostId old =
    case old of
        Evergreen.V56.HackerNews.Types.PostId w3_x0 ->
            Evergreen.V64.HackerNews.Types.PostId w3_x0


migrate_Install_Choice : Evergreen.V57.Install.Choice -> Evergreen.V64.Install.Choice
migrate_Install_Choice old =
    case old of
        Evergreen.V57.Install.InstallOn w3_x0 w3_x1 ->
            Evergreen.V64.Install.InstallOn w3_x0 (migrate_Install_Types_Target w3_x1)

        Evergreen.V57.Install.UpdateOn w3_x0 ->
            Evergreen.V64.Install.UpdateOn w3_x0


migrate_Install_Types_Disk : Evergreen.V51.Install.Types.Disk -> Evergreen.V64.Install.Types.Disk
migrate_Install_Types_Disk old =
    { name = old.name
    , model = old.model
    , bytes = old.bytes
    , usb = old.usb
    , booted = old.booted
    , busy = old.busy
    , installed = old.installed
    , layout = old.layout
    , table = migrate_Install_Types_Table old.table
    , regions = List.map migrate_Install_Types_Region old.regions
    }


migrate_Install_Types_Status : Evergreen.V51.Install.Types.Status -> Evergreen.V64.Install.Types.Status
migrate_Install_Types_Status old =
    case old of
        Evergreen.V51.Install.Types.Running w3_x0 ->
            Evergreen.V64.Install.Types.Running w3_x0

        Evergreen.V51.Install.Types.Failed w3_x0 ->
            Evergreen.V64.Install.Types.Failed w3_x0

        Evergreen.V51.Install.Types.Installed w3_x0 ->
            Evergreen.V64.Install.Types.Installed w3_x0


migrate_Ui_ScreenRecording : Evergreen.V63.Ui.ScreenRecording -> Evergreen.V64.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V63.Ui.Screenshot -> Evergreen.V64.Ui.Screenshot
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


migrate_MediaViewer_Videos_Video : Evergreen.V63.MediaViewer.Videos.Video -> Evergreen.V64.MediaViewer.Videos.Video
migrate_MediaViewer_Videos_Video old =
    { title = old.title
    , url = old.url
    , file = migrate_VideoFile_VideoFile old.file
    }


migrate_SavedPictures_SavedPicture :
    Evergreen.V57.SavedPictures.SavedPicture
    -> Evergreen.V64.SavedPictures.SavedPicture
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


migrate_MediaViewer_Videos_Model : Evergreen.V63.MediaViewer.Videos.Model -> Evergreen.V64.MediaViewer.Videos.Model
migrate_MediaViewer_Videos_Model old =
    { isOpen = old.isOpen
    , address = old.address
    , downloads = List.map migrate_MediaViewer_Videos_Download old.downloads
    , requests = old.requests
    , error = old.error
    }


migrate_VideoFile_FileId_FileId : Evergreen.V63.VideoFile.FileId.FileId -> Evergreen.V64.VideoFile.FileId.FileId
migrate_VideoFile_FileId_FileId old =
    case old of
        Evergreen.V63.VideoFile.FileId.FileId w3_x0 ->
            Evergreen.V64.VideoFile.FileId.FileId w3_x0


migrate_MidiViewer_Browser : Evergreen.V58.MidiViewer.Browser -> Evergreen.V64.MidiViewer.Browser
migrate_MidiViewer_Browser old =
    { path = old.path
    , entries = old.entries
    , problem = old.problem
    }


migrate_MidiViewer_HeldNote : Evergreen.V58.MidiViewer.HeldNote -> Evergreen.V64.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V58.MidiViewer.PlayedNote -> Evergreen.V64.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V58.MidiViewer.Song -> Evergreen.V64.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = old.song
    , position = old.position
    , playingSince = old.playingSince
    , tempoPercent = old.tempoPercent
    , startPoint = old.startPoint
    }


migrate_MidiViewer_Types_Device : Evergreen.V56.MidiViewer.Types.Device -> Evergreen.V64.MidiViewer.Types.Device
migrate_MidiViewer_Types_Device old =
    { id = old.id
    , name = old.name
    }


migrate_Network_WifiDevice : Evergreen.V56.Network.WifiDevice -> Evergreen.V64.Network.WifiDevice
migrate_Network_WifiDevice old =
    case old of
        Evergreen.V56.Network.Unknown ->
            Evergreen.V64.Network.Unknown

        Evergreen.V56.Network.NoCard ->
            Evergreen.V64.Network.NoCard

        Evergreen.V56.Network.Card w3_x0 ->
            Evergreen.V64.Network.Card w3_x0


migrate_Network_WifiNetwork : Evergreen.V56.Network.WifiNetwork -> Evergreen.V64.Network.WifiNetwork
migrate_Network_WifiNetwork old =
    { ssid = migrate_Network_Types_Ssid old.ssid
    , signal = old.signal
    , security = migrate_Network_WifiSecurity old.security
    }


migrate_Network_WifiStatus : Evergreen.V56.Network.WifiStatus -> Evergreen.V64.Network.WifiStatus
migrate_Network_WifiStatus old =
    { state = migrate_Network_WifiState old.state
    , ssid = migrate_Network_Types_Ssid old.ssid
    , ip = old.ip
    , error = old.error
    }


migrate_Network_WiredLink : Evergreen.V56.Network.WiredLink -> Evergreen.V64.Network.WiredLink
migrate_Network_WiredLink old =
    { name = old.name
    , state = migrate_Network_WiredState old.state
    , ip = old.ip
    }


migrate_Network_Types_Ssid : Evergreen.V56.Network.Types.Ssid -> Evergreen.V64.Network.Types.Ssid
migrate_Network_Types_Ssid old =
    case old of
        Evergreen.V56.Network.Types.Ssid w3_x0 ->
            Evergreen.V64.Network.Types.Ssid w3_x0


migrate_News_Types_Day : Evergreen.V63.News.Types.Day -> Evergreen.V64.News.Types.Day
migrate_News_Types_Day old =
    { date = old.date
    , topics = List.map migrate_News_Types_Topic old.topics
    }


migrate_Paint_Canvas : Evergreen.V63.Paint.Canvas -> Evergreen.V64.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V63.Paint.Saved -> Evergreen.V64.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V63.Paint.Stroke -> Evergreen.V64.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V60.Paint.Types.Space -> Evergreen.V64.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V60.Paint.Types.Rgb ->
            Evergreen.V64.Paint.Types.Rgb

        Evergreen.V60.Paint.Types.Hsl ->
            Evergreen.V64.Paint.Types.Hsl

        Evergreen.V60.Paint.Types.Hsv ->
            Evergreen.V64.Paint.Types.Hsv

        Evergreen.V60.Paint.Types.Lab ->
            Evergreen.V64.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V60.Paint.Types.Tool -> Evergreen.V64.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V60.Paint.Types.Pen ->
            Evergreen.V64.Paint.Types.Pen

        Evergreen.V60.Paint.Types.Fill ->
            Evergreen.V64.Paint.Types.Fill


migrate_PictureZoom_Zoom : Evergreen.V63.PictureZoom.Zoom -> Evergreen.V64.PictureZoom.Zoom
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


migrate_Reddit_PictureEntry : Evergreen.V63.Reddit.PictureEntry -> Evergreen.V64.Reddit.PictureEntry
migrate_Reddit_PictureEntry old =
    { number = old.number
    , state = migrate_Reddit_PictureState old.state
    }


migrate_Reddit_Visit : Evergreen.V63.Reddit.Visit -> Evergreen.V64.Reddit.Visit
migrate_Reddit_Visit old =
    { number = old.number
    , screen = migrate_Reddit_Api_Screen old.screen
    , posts = List.map migrate_Reddit_Api_Post old.posts
    , comments = List.map migrate_Reddit_Api_CommentRow old.comments
    , folded = old.folded
    , after = old.after
    , waiting = migrate_Reddit_Waiting old.waiting
    , error = old.error
    }


migrate_Replay_Stepper_Stepper : Evergreen.V63.Replay.Stepper.Stepper -> Evergreen.V64.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V64.Replay.Stepper.empty


migrate_Replay_Types_Place : Evergreen.V61.Replay.Types.Place -> Evergreen.V64.Replay.Types.Place
migrate_Replay_Types_Place old =
    case old of
        Evergreen.V61.Replay.Types.CallAt w3_x0 ->
            Evergreen.V64.Replay.Types.CallAt (migrate_Replay_Types_Key w3_x0)

        Evergreen.V61.Replay.Types.InnerCall w3_x0 w3_x1 ->
            Evergreen.V64.Replay.Types.InnerCall (migrate_Replay_Types_Key w3_x0) w3_x1


migrate_Replay_Types_Start : Evergreen.V61.Replay.Types.Start -> Evergreen.V64.Replay.Types.Start
migrate_Replay_Types_Start old =
    case old of
        Evergreen.V61.Replay.Types.AtRoot w3_x0 ->
            Evergreen.V64.Replay.Types.AtRoot (migrate_Replay_Types_Root w3_x0)

        Evergreen.V61.Replay.Types.AtFoundCall w3_x0 ->
            Evergreen.V64.Replay.Types.AtFoundCall w3_x0


migrate_SavedPictures_Save : Evergreen.V57.SavedPictures.Save -> Evergreen.V64.SavedPictures.Save
migrate_SavedPictures_Save old =
    { number = old.number
    , description = old.description
    , state = migrate_SavedPictures_State old.state
    }


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V63.Ui.UiState old_id -> Evergreen.V64.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V63.Ui.UiState w3_x0 ->
            Evergreen.V64.Ui.UiState
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )


migrate_AsciiCollab_Types_UiId : Evergreen.V59.AsciiCollab.Types.UiId -> Evergreen.V64.AsciiCollab.Types.UiId
migrate_AsciiCollab_Types_UiId old =
    case old of
        Evergreen.V59.AsciiCollab.Types.GridArea ->
            Evergreen.V64.AsciiCollab.Types.GridArea

        Evergreen.V59.AsciiCollab.Types.ZoomButton w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.ZoomButton w3_x0

        Evergreen.V59.AsciiCollab.Types.ToolButton w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.ToolButton (migrate_AsciiCollab_Types_Tool w3_x0)

        Evergreen.V59.AsciiCollab.Types.UndoButton ->
            Evergreen.V64.AsciiCollab.Types.UndoButton

        Evergreen.V59.AsciiCollab.Types.RedoButton ->
            Evergreen.V64.AsciiCollab.Types.RedoButton

        Evergreen.V59.AsciiCollab.Types.CopyButton ->
            Evergreen.V64.AsciiCollab.Types.CopyButton

        Evergreen.V59.AsciiCollab.Types.CutButton ->
            Evergreen.V64.AsciiCollab.Types.CutButton

        Evergreen.V59.AsciiCollab.Types.YouTag ->
            Evergreen.V64.AsciiCollab.Types.YouTag

        Evergreen.V59.AsciiCollab.Types.UnhideButton w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.UnhideButton (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V59.AsciiCollab.Types.HideButton w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.HideButton
                ((\w3_r1 ->
                    { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, at = migrate_Coord_Coord w3_r1.at }
                 )
                    w3_x0
                )

        Evergreen.V59.AsciiCollab.Types.NotifyBackdrop ->
            Evergreen.V64.AsciiCollab.Types.NotifyBackdrop

        Evergreen.V59.AsciiCollab.Types.NotifyForm ->
            Evergreen.V64.AsciiCollab.Types.NotifyForm

        Evergreen.V59.AsciiCollab.Types.EmailInput ->
            Evergreen.V64.AsciiCollab.Types.EmailInput

        Evergreen.V59.AsciiCollab.Types.FrequencyButton w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.FrequencyButton (migrate_AsciiCollab_Types_Frequency w3_x0)

        Evergreen.V59.AsciiCollab.Types.SubmitButton ->
            Evergreen.V64.AsciiCollab.Types.SubmitButton

        Evergreen.V59.AsciiCollab.Types.CancelButton ->
            Evergreen.V64.AsciiCollab.Types.CancelButton


migrate_AtChat_Types_UiId : Evergreen.V63.AtChat.Types.UiId -> Evergreen.V64.AtChat.Types.UiId
migrate_AtChat_Types_UiId old =
    case old of
        Evergreen.V63.AtChat.Types.EmailInput ->
            Evergreen.V64.AtChat.Types.EmailInput

        Evergreen.V63.AtChat.Types.CodeInput ->
            Evergreen.V64.AtChat.Types.CodeInput

        Evergreen.V63.AtChat.Types.NameInput ->
            Evergreen.V64.AtChat.Types.NameInput

        Evergreen.V63.AtChat.Types.SubmitButton ->
            Evergreen.V64.AtChat.Types.SubmitButton

        Evergreen.V63.AtChat.Types.StartOverButton ->
            Evergreen.V64.AtChat.Types.StartOverButton

        Evergreen.V63.AtChat.Types.ChannelButton w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Types.ChannelButton w3_x0 w3_x1

        Evergreen.V63.AtChat.Types.DmButton w3_x0 ->
            Evergreen.V64.AtChat.Types.DmButton w3_x0

        Evergreen.V63.AtChat.Types.BackButton ->
            Evergreen.V64.AtChat.Types.BackButton

        Evergreen.V63.AtChat.Types.OlderMessagesButton ->
            Evergreen.V64.AtChat.Types.OlderMessagesButton

        Evergreen.V63.AtChat.Types.MessageInput ->
            Evergreen.V64.AtChat.Types.MessageInput

        Evergreen.V63.AtChat.Types.SendButton ->
            Evergreen.V64.AtChat.Types.SendButton

        Evergreen.V63.AtChat.Types.CancelButton ->
            Evergreen.V64.AtChat.Types.CancelButton

        Evergreen.V63.AtChat.Types.SidebarViewport ->
            Evergreen.V64.AtChat.Types.SidebarViewport

        Evergreen.V63.AtChat.Types.MessagesViewport ->
            Evergreen.V64.AtChat.Types.MessagesViewport

        Evergreen.V63.AtChat.Types.MessageLink w3_x0 ->
            Evergreen.V64.AtChat.Types.MessageLink w3_x0

        Evergreen.V63.AtChat.Types.MessageHover w3_x0 ->
            Evergreen.V64.AtChat.Types.MessageHover w3_x0

        Evergreen.V63.AtChat.Types.ReplyButton w3_x0 ->
            Evergreen.V64.AtChat.Types.ReplyButton w3_x0

        Evergreen.V63.AtChat.Types.ThreadButton w3_x0 ->
            Evergreen.V64.AtChat.Types.ThreadButton w3_x0

        Evergreen.V63.AtChat.Types.EditButton w3_x0 ->
            Evergreen.V64.AtChat.Types.EditButton w3_x0

        Evergreen.V63.AtChat.Types.DeleteButton w3_x0 ->
            Evergreen.V64.AtChat.Types.DeleteButton w3_x0

        Evergreen.V63.AtChat.Types.QuickReaction w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Types.QuickReaction w3_x0 w3_x1

        Evergreen.V63.AtChat.Types.ReactionButton w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Types.ReactionButton w3_x0 w3_x1

        Evergreen.V63.AtChat.Types.PictureButton w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Types.PictureButton w3_x0 w3_x1

        Evergreen.V63.AtChat.Types.SearchInput ->
            Evergreen.V64.AtChat.Types.SearchInput

        Evergreen.V63.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2

        Evergreen.V63.AtChat.Types.DmThreadListButton w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Types.DmThreadListButton w3_x0 w3_x1

        Evergreen.V63.AtChat.Types.PrivateKeyInput ->
            Evergreen.V64.AtChat.Types.PrivateKeyInput

        Evergreen.V63.AtChat.Types.PrivateKeyButton ->
            Evergreen.V64.AtChat.Types.PrivateKeyButton

        Evergreen.V63.AtChat.Types.AcceptE2eeButton ->
            Evergreen.V64.AtChat.Types.AcceptE2eeButton

        Evergreen.V63.AtChat.Types.DeclineE2eeButton ->
            Evergreen.V64.AtChat.Types.DeclineE2eeButton

        Evergreen.V63.AtChat.Types.CancelE2eeButton ->
            Evergreen.V64.AtChat.Types.CancelE2eeButton

        Evergreen.V63.AtChat.Types.RequestE2eeButton ->
            Evergreen.V64.AtChat.Types.RequestE2eeButton

        Evergreen.V63.AtChat.Types.AttachButton ->
            Evergreen.V64.AtChat.Types.AttachButton

        Evergreen.V63.AtChat.Types.RemoveAttachmentButton w3_x0 ->
            Evergreen.V64.AtChat.Types.RemoveAttachmentButton w3_x0

        Evergreen.V63.AtChat.Types.CallButton ->
            Evergreen.V64.AtChat.Types.CallButton


migrate_Blogs_Types_UiId : Evergreen.V63.Blogs.Types.UiId -> Evergreen.V64.Blogs.Types.UiId
migrate_Blogs_Types_UiId old =
    case old of
        Evergreen.V63.Blogs.Types.AddressInput ->
            Evergreen.V64.Blogs.Types.AddressInput

        Evergreen.V63.Blogs.Types.GoButton ->
            Evergreen.V64.Blogs.Types.GoButton

        Evergreen.V63.Blogs.Types.BlogsButton ->
            Evergreen.V64.Blogs.Types.BlogsButton

        Evergreen.V63.Blogs.Types.PostsButton ->
            Evergreen.V64.Blogs.Types.PostsButton

        Evergreen.V63.Blogs.Types.RefreshButton ->
            Evergreen.V64.Blogs.Types.RefreshButton

        Evergreen.V63.Blogs.Types.MorePostsButton ->
            Evergreen.V64.Blogs.Types.MorePostsButton

        Evergreen.V63.Blogs.Types.SavedBlogButton w3_x0 ->
            Evergreen.V64.Blogs.Types.SavedBlogButton w3_x0

        Evergreen.V63.Blogs.Types.RemoveBlogButton w3_x0 ->
            Evergreen.V64.Blogs.Types.RemoveBlogButton w3_x0

        Evergreen.V63.Blogs.Types.SavedFavoriteButton w3_x0 ->
            Evergreen.V64.Blogs.Types.SavedFavoriteButton w3_x0

        Evergreen.V63.Blogs.Types.FavoriteButton w3_x0 ->
            Evergreen.V64.Blogs.Types.FavoriteButton w3_x0

        Evergreen.V63.Blogs.Types.UnfavoriteButton w3_x0 ->
            Evergreen.V64.Blogs.Types.UnfavoriteButton w3_x0

        Evergreen.V63.Blogs.Types.ShownFavoriteButton ->
            Evergreen.V64.Blogs.Types.ShownFavoriteButton

        Evergreen.V63.Blogs.Types.FoundButton w3_x0 w3_x1 ->
            Evergreen.V64.Blogs.Types.FoundButton (migrate_Blogs_Types_Site w3_x0) w3_x1

        Evergreen.V63.Blogs.Types.FoundFavoriteButton w3_x0 w3_x1 ->
            Evergreen.V64.Blogs.Types.FoundFavoriteButton (migrate_Blogs_Types_Site w3_x0) w3_x1

        Evergreen.V63.Blogs.Types.SearchButton ->
            Evergreen.V64.Blogs.Types.SearchButton

        Evergreen.V63.Blogs.Types.PostButton w3_x0 ->
            Evergreen.V64.Blogs.Types.PostButton w3_x0

        Evergreen.V63.Blogs.Types.CommentToggle w3_x0 ->
            Evergreen.V64.Blogs.Types.CommentToggle w3_x0

        Evergreen.V63.Blogs.Types.Link ->
            Evergreen.V64.Blogs.Types.Link

        Evergreen.V63.Blogs.Types.BlogsViewport ->
            Evergreen.V64.Blogs.Types.BlogsViewport

        Evergreen.V63.Blogs.Types.SearchViewport w3_x0 ->
            Evergreen.V64.Blogs.Types.SearchViewport w3_x0

        Evergreen.V63.Blogs.Types.PostsViewport w3_x0 ->
            Evergreen.V64.Blogs.Types.PostsViewport w3_x0

        Evergreen.V63.Blogs.Types.PostViewport w3_x0 ->
            Evergreen.V64.Blogs.Types.PostViewport w3_x0


migrate_Bluesky_Types_UiId : Evergreen.V63.Bluesky.Types.UiId -> Evergreen.V64.Bluesky.Types.UiId
migrate_Bluesky_Types_UiId old =
    case old of
        Evergreen.V63.Bluesky.Types.HandleInput ->
            Evergreen.V64.Bluesky.Types.HandleInput

        Evergreen.V63.Bluesky.Types.GoButton ->
            Evergreen.V64.Bluesky.Types.GoButton

        Evergreen.V63.Bluesky.Types.BackButton ->
            Evergreen.V64.Bluesky.Types.BackButton

        Evergreen.V63.Bluesky.Types.ForwardButton ->
            Evergreen.V64.Bluesky.Types.ForwardButton

        Evergreen.V63.Bluesky.Types.HideRepostsButton ->
            Evergreen.V64.Bluesky.Types.HideRepostsButton

        Evergreen.V63.Bluesky.Types.PopularButton ->
            Evergreen.V64.Bluesky.Types.PopularButton

        Evergreen.V63.Bluesky.Types.RefreshButton ->
            Evergreen.V64.Bluesky.Types.RefreshButton

        Evergreen.V63.Bluesky.Types.MoreButton ->
            Evergreen.V64.Bluesky.Types.MoreButton

        Evergreen.V63.Bluesky.Types.PostsViewport w3_x0 ->
            Evergreen.V64.Bluesky.Types.PostsViewport w3_x0

        Evergreen.V63.Bluesky.Types.AuthorButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.AuthorButton w3_x0

        Evergreen.V63.Bluesky.Types.ThreadButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.ThreadButton w3_x0

        Evergreen.V63.Bluesky.Types.QuoteButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.QuoteButton w3_x0

        Evergreen.V63.Bluesky.Types.OptionsButton ->
            Evergreen.V64.Bluesky.Types.OptionsButton

        Evergreen.V63.Bluesky.Types.OptionsViewport ->
            Evergreen.V64.Bluesky.Types.OptionsViewport

        Evergreen.V63.Bluesky.Types.AllowAdultButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.AllowAdultButton w3_x0

        Evergreen.V63.Bluesky.Types.ShowAccountButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.ShowAccountButton w3_x0

        Evergreen.V63.Bluesky.Types.ShowQuotedButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.ShowQuotedButton w3_x0

        Evergreen.V63.Bluesky.Types.ProfileAllowAdultButton ->
            Evergreen.V64.Bluesky.Types.ProfileAllowAdultButton

        Evergreen.V63.Bluesky.Types.ProfileShowButton ->
            Evergreen.V64.Bluesky.Types.ProfileShowButton

        Evergreen.V63.Bluesky.Types.RemoveAdultButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.RemoveAdultButton w3_x0

        Evergreen.V63.Bluesky.Types.RemoveShownButton w3_x0 ->
            Evergreen.V64.Bluesky.Types.RemoveShownButton w3_x0

        Evergreen.V63.Bluesky.Types.PostLink ->
            Evergreen.V64.Bluesky.Types.PostLink


migrate_Calculator_Types_UiId : Evergreen.V51.Calculator.Types.UiId -> Evergreen.V64.Calculator.Types.UiId
migrate_Calculator_Types_UiId old =
    case old of
        Evergreen.V51.Calculator.Types.KeyButton w3_x0 ->
            Evergreen.V64.Calculator.Types.KeyButton (migrate_Calculator_Types_Key w3_x0)

        Evergreen.V51.Calculator.Types.Panel ->
            Evergreen.V64.Calculator.Types.KeyButton Evergreen.V64.Calculator.Types.Clear



{- Panel is gone in version 64 -}


migrate_Calendar_Types_UiId : Evergreen.V63.Calendar.Types.UiId -> Evergreen.V64.Calendar.Types.UiId
migrate_Calendar_Types_UiId old =
    case old of
        Evergreen.V63.Calendar.Types.PreviousMonthButton ->
            Evergreen.V64.Calendar.Types.PreviousMonthButton

        Evergreen.V63.Calendar.Types.NextMonthButton ->
            Evergreen.V64.Calendar.Types.NextMonthButton

        Evergreen.V63.Calendar.Types.TodayButton ->
            Evergreen.V64.Calendar.Types.TodayButton

        Evergreen.V63.Calendar.Types.DayButton w3_x0 ->
            Evergreen.V64.Calendar.Types.DayButton w3_x0

        Evergreen.V63.Calendar.Types.EventInput ->
            Evergreen.V64.Calendar.Types.EventInput

        Evergreen.V63.Calendar.Types.AddEventButton ->
            Evergreen.V64.Calendar.Types.AddEventButton

        Evergreen.V63.Calendar.Types.DeleteEventButton w3_x0 ->
            Evergreen.V64.Calendar.Types.DeleteEventButton w3_x0

        Evergreen.V63.Calendar.Types.EventsViewport ->
            Evergreen.V64.Calendar.Types.EventsViewport

        Evergreen.V63.Calendar.Types.LinkInput ->
            Evergreen.V64.Calendar.Types.LinkInput

        Evergreen.V63.Calendar.Types.AddLinkButton ->
            Evergreen.V64.Calendar.Types.AddLinkButton

        Evergreen.V63.Calendar.Types.RemoveLinkButton w3_x0 ->
            Evergreen.V64.Calendar.Types.RemoveLinkButton w3_x0

        Evergreen.V63.Calendar.Types.LinksViewport ->
            Evergreen.V64.Calendar.Types.LinksViewport


migrate_Chess_Types_UiId : Evergreen.V63.Chess.Types.UiId -> Evergreen.V64.Chess.Types.UiId
migrate_Chess_Types_UiId old =
    case old of
        Evergreen.V63.Chess.Types.Panel ->
            Evergreen.V64.Chess.Types.TokenBox

        {- Panel is gone in version 64 -}
        Evergreen.V63.Chess.Types.TokenBox ->
            Evergreen.V64.Chess.Types.TokenBox

        Evergreen.V63.Chess.Types.LogIn ->
            Evergreen.V64.Chess.Types.LogIn

        Evergreen.V63.Chess.Types.LogOut ->
            Evergreen.V64.Chess.Types.LogOut

        Evergreen.V63.Chess.Types.ChooseTime w3_x0 ->
            Evergreen.V64.Chess.Types.ChooseTime w3_x0

        Evergreen.V63.Chess.Types.ToggleRated ->
            Evergreen.V64.Chess.Types.ToggleRated

        Evergreen.V63.Chess.Types.FindOpponent ->
            Evergreen.V64.Chess.Types.FindOpponent

        Evergreen.V63.Chess.Types.ChallengeBox ->
            Evergreen.V64.Chess.Types.ChallengeBox

        Evergreen.V63.Chess.Types.SendChallenge ->
            Evergreen.V64.Chess.Types.SendChallenge

        Evergreen.V63.Chess.Types.CancelWaiting ->
            Evergreen.V64.Chess.Types.CancelWaiting

        Evergreen.V63.Chess.Types.AcceptChallenge w3_x0 ->
            Evergreen.V64.Chess.Types.AcceptChallenge w3_x0

        Evergreen.V63.Chess.Types.DeclineChallenge w3_x0 ->
            Evergreen.V64.Chess.Types.DeclineChallenge w3_x0

        Evergreen.V63.Chess.Types.OpenGame w3_x0 ->
            Evergreen.V64.Chess.Types.OpenGame w3_x0

        Evergreen.V63.Chess.Types.Square w3_x0 ->
            Evergreen.V64.Chess.Types.Square w3_x0

        Evergreen.V63.Chess.Types.SquareCopy w3_x0 w3_x1 ->
            Evergreen.V64.Chess.Types.SquareCopy w3_x0 w3_x1

        Evergreen.V63.Chess.Types.Promote w3_x0 ->
            Evergreen.V64.Chess.Types.Promote w3_x0

        Evergreen.V63.Chess.Types.CancelPromotion ->
            Evergreen.V64.Chess.Types.CancelPromotion

        Evergreen.V63.Chess.Types.ShowMove w3_x0 ->
            Evergreen.V64.Chess.Types.ShowMove w3_x0

        Evergreen.V63.Chess.Types.MovesViewport ->
            Evergreen.V64.Chess.Types.MovesViewport

        Evergreen.V63.Chess.Types.Resign ->
            Evergreen.V64.Chess.Types.Resign

        Evergreen.V63.Chess.Types.CancelResign ->
            Evergreen.V64.Chess.Types.CancelResign

        Evergreen.V63.Chess.Types.Abort ->
            Evergreen.V64.Chess.Types.Abort

        Evergreen.V63.Chess.Types.OfferDraw ->
            Evergreen.V64.Chess.Types.OfferDraw

        Evergreen.V63.Chess.Types.DeclineDraw ->
            Evergreen.V64.Chess.Types.DeclineDraw

        Evergreen.V63.Chess.Types.AcceptTakeback ->
            Evergreen.V64.Chess.Types.AcceptTakeback

        Evergreen.V63.Chess.Types.DeclineTakeback ->
            Evergreen.V64.Chess.Types.DeclineTakeback

        Evergreen.V63.Chess.Types.ClaimWin ->
            Evergreen.V64.Chess.Types.ClaimWin

        Evergreen.V63.Chess.Types.BackToLobby ->
            Evergreen.V64.Chess.Types.BackToLobby

        Evergreen.V63.Chess.Types.Computer w3_x0 ->
            Evergreen.V64.Chess.Types.Computer (migrate_Chess_Types_ComputerId w3_x0)


migrate_Code_Types_UiId : Evergreen.V63.Code.Types.UiId -> Evergreen.V64.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V63.Code.Types.Window ->
            Evergreen.V64.Code.Types.Input

        {- Window is gone in version 64 -}
        Evergreen.V63.Code.Types.Input ->
            Evergreen.V64.Code.Types.Input

        Evergreen.V63.Code.Types.ModulesViewport ->
            Evergreen.V64.Code.Types.ModulesViewport

        Evergreen.V63.Code.Types.ModulesButton ->
            Evergreen.V64.Code.Types.ModulesButton

        Evergreen.V63.Code.Types.ModulesPanel ->
            Evergreen.V64.Code.Types.ModulesPanel

        Evergreen.V63.Code.Types.ModuleSearchInput ->
            Evergreen.V64.Code.Types.ModuleSearchInput

        Evergreen.V63.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V64.Code.Types.ModuleButton w3_x0

        Evergreen.V63.Code.Types.SaveButton ->
            Evergreen.V64.Code.Types.SaveButton

        Evergreen.V63.Code.Types.RevertButton ->
            Evergreen.V64.Code.Types.RevertButton

        Evergreen.V63.Code.Types.BuildButton ->
            Evergreen.V64.Code.Types.BuildButton

        Evergreen.V63.Code.Types.DeployedButton ->
            Evergreen.V64.Code.Types.DeployedButton

        Evergreen.V63.Code.Types.ErrorsCloseButton ->
            Evergreen.V64.Code.Types.ErrorsCloseButton

        Evergreen.V63.Code.Types.ErrorsViewport ->
            Evergreen.V64.Code.Types.ErrorsViewport

        Evergreen.V63.Code.Types.CommitButton ->
            Evergreen.V64.Code.Types.CommitButton

        Evergreen.V63.Code.Types.CommitCloseButton ->
            Evergreen.V64.Code.Types.CommitCloseButton

        Evergreen.V63.Code.Types.CommitViewport ->
            Evergreen.V64.Code.Types.CommitViewport

        Evergreen.V63.Code.Types.TokenInput ->
            Evergreen.V64.Code.Types.TokenInput

        Evergreen.V63.Code.Types.MessageInput ->
            Evergreen.V64.Code.Types.MessageInput

        Evergreen.V63.Code.Types.PushButton ->
            Evergreen.V64.Code.Types.PushButton

        Evergreen.V63.Code.Types.FindInput ->
            Evergreen.V64.Code.Types.FindInput

        Evergreen.V63.Code.Types.MatchCaseCheckbox ->
            Evergreen.V64.Code.Types.MatchCaseCheckbox

        Evergreen.V63.Code.Types.WholeWordCheckbox ->
            Evergreen.V64.Code.Types.WholeWordCheckbox

        Evergreen.V63.Code.Types.ReplaceInput ->
            Evergreen.V64.Code.Types.ReplaceInput

        Evergreen.V63.Code.Types.FindPreviousButton ->
            Evergreen.V64.Code.Types.FindPreviousButton

        Evergreen.V63.Code.Types.FindNextButton ->
            Evergreen.V64.Code.Types.FindNextButton

        Evergreen.V63.Code.Types.ReplaceButton ->
            Evergreen.V64.Code.Types.ReplaceButton

        Evergreen.V63.Code.Types.ReplaceAllButton ->
            Evergreen.V64.Code.Types.ReplaceAllButton

        Evergreen.V63.Code.Types.FindCloseButton ->
            Evergreen.V64.Code.Types.FindCloseButton

        Evergreen.V63.Code.Types.UsagesViewport ->
            Evergreen.V64.Code.Types.UsagesViewport

        Evergreen.V63.Code.Types.UsageButton w3_x0 ->
            Evergreen.V64.Code.Types.UsageButton w3_x0

        Evergreen.V63.Code.Types.UsagesCloseButton ->
            Evergreen.V64.Code.Types.UsagesCloseButton

        Evergreen.V63.Code.Types.ProblemsViewport ->
            Evergreen.V64.Code.Types.ProblemsViewport

        Evergreen.V63.Code.Types.NextProblem ->
            Evergreen.V64.Code.Types.NextProblem

        Evergreen.V63.Code.Types.FixButton ->
            Evergreen.V64.Code.Types.FixButton

        Evergreen.V63.Code.Types.ActionButton w3_x0 ->
            Evergreen.V64.Code.Types.ActionButton w3_x0

        Evergreen.V63.Code.Types.MoveTargetInput ->
            Evergreen.V64.Code.Types.MoveTargetInput

        Evergreen.V63.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V64.Code.Types.MoveTargetButton w3_x0

        Evergreen.V63.Code.Types.RenameInput ->
            Evergreen.V64.Code.Types.RenameInput

        Evergreen.V63.Code.Types.MigrationTypeInput ->
            Evergreen.V64.Code.Types.MigrationTypeInput

        Evergreen.V63.Code.Types.NewAppButton ->
            Evergreen.V64.Code.Types.NewAppButton

        Evergreen.V63.Code.Types.NewAppViewport ->
            Evergreen.V64.Code.Types.NewAppViewport

        Evergreen.V63.Code.Types.NewAppInput ->
            Evergreen.V64.Code.Types.NewAppInput

        Evergreen.V63.Code.Types.NewAppCreateButton ->
            Evergreen.V64.Code.Types.NewAppCreateButton

        Evergreen.V63.Code.Types.NewAppCloseButton ->
            Evergreen.V64.Code.Types.NewAppCloseButton


migrate_DebugInfo_Types_UiId : Evergreen.V61.DebugInfo.Types.UiId -> Evergreen.V64.DebugInfo.Types.UiId
migrate_DebugInfo_Types_UiId old =
    case old of
        Evergreen.V61.DebugInfo.Types.RowsViewport ->
            Evergreen.V64.DebugInfo.Types.RowsViewport


migrate_Editor_Types_UiId : Evergreen.V51.Editor.Types.UiId -> Evergreen.V64.Editor.Types.UiId
migrate_Editor_Types_UiId old =
    case old of
        Evergreen.V51.Editor.Types.Input ->
            Evergreen.V64.Editor.Types.Input

        Evergreen.V51.Editor.Types.Window ->
            Evergreen.V64.Editor.Types.Input



{- Window is gone in version 64 -}


migrate_Email_Types_UiId : Evergreen.V63.Email.Types.UiId -> Evergreen.V64.Email.Types.UiId
migrate_Email_Types_UiId old =
    case old of
        Evergreen.V63.Email.Types.InputField w3_x0 ->
            Evergreen.V64.Email.Types.InputField (migrate_Email_Types_Field w3_x0)

        Evergreen.V63.Email.Types.LinkButton ->
            Evergreen.V64.Email.Types.LinkButton

        Evergreen.V63.Email.Types.RefreshButton ->
            Evergreen.V64.Email.Types.RefreshButton

        Evergreen.V63.Email.Types.SignOutButton ->
            Evergreen.V64.Email.Types.SignOutButton

        Evergreen.V63.Email.Types.BackButton ->
            Evergreen.V64.Email.Types.BackButton

        Evergreen.V63.Email.Types.MessageButton w3_x0 ->
            Evergreen.V64.Email.Types.MessageButton w3_x0

        Evergreen.V63.Email.Types.OlderMessagesButton ->
            Evergreen.V64.Email.Types.OlderMessagesButton

        Evergreen.V63.Email.Types.NewerButton ->
            Evergreen.V64.Email.Types.NewerButton

        Evergreen.V63.Email.Types.OlderButton ->
            Evergreen.V64.Email.Types.OlderButton

        Evergreen.V63.Email.Types.ListViewport ->
            Evergreen.V64.Email.Types.ListViewport

        Evergreen.V63.Email.Types.MessageViewport w3_x0 ->
            Evergreen.V64.Email.Types.MessageViewport w3_x0

        Evergreen.V63.Email.Types.MessageLink ->
            Evergreen.V64.Email.Types.MessageLink


migrate_FilePicker_Types_UiId : Evergreen.V61.FilePicker.Types.UiId -> Evergreen.V64.FilePicker.Types.UiId
migrate_FilePicker_Types_UiId old =
    case old of
        Evergreen.V61.FilePicker.Types.TabButton w3_x0 ->
            Evergreen.V64.FilePicker.Types.TabButton (migrate_FilePicker_Types_Tab w3_x0)

        Evergreen.V61.FilePicker.Types.ChooseButton w3_x0 ->
            Evergreen.V64.FilePicker.Types.ChooseButton w3_x0

        Evergreen.V61.FilePicker.Types.CancelButton ->
            Evergreen.V64.FilePicker.Types.CancelButton

        Evergreen.V61.FilePicker.Types.Viewport ->
            Evergreen.V64.FilePicker.Types.Viewport

        Evergreen.V61.FilePicker.Types.Overlay ->
            Evergreen.V64.FilePicker.Types.Overlay


migrate_GameBoy_Types_UiId : Evergreen.V63.GameBoy.Types.UiId -> Evergreen.V64.GameBoy.Types.UiId
migrate_GameBoy_Types_UiId old =
    case old of
        Evergreen.V63.GameBoy.Types.AddressInput ->
            Evergreen.V64.GameBoy.Types.AddressInput

        Evergreen.V63.GameBoy.Types.DownloadAddressButton ->
            Evergreen.V64.GameBoy.Types.DownloadAddressButton

        Evergreen.V63.GameBoy.Types.PlayButton w3_x0 ->
            Evergreen.V64.GameBoy.Types.PlayButton w3_x0

        Evergreen.V63.GameBoy.Types.RemoveButton w3_x0 ->
            Evergreen.V64.GameBoy.Types.RemoveButton w3_x0

        Evergreen.V63.GameBoy.Types.DownloadButton w3_x0 ->
            Evergreen.V64.GameBoy.Types.DownloadButton w3_x0

        Evergreen.V63.GameBoy.Types.ReloadListButton ->
            Evergreen.V64.GameBoy.Types.ReloadListButton

        Evergreen.V63.GameBoy.Types.TitleInput ->
            Evergreen.V64.GameBoy.Types.TitleInput

        Evergreen.V63.GameBoy.Types.AuthorInput ->
            Evergreen.V64.GameBoy.Types.AuthorInput

        Evergreen.V63.GameBoy.Types.ClearSearchButton ->
            Evergreen.V64.GameBoy.Types.ClearSearchButton

        Evergreen.V63.GameBoy.Types.MoreButton ->
            Evergreen.V64.GameBoy.Types.MoreButton

        Evergreen.V63.GameBoy.Types.AuthorLink ->
            Evergreen.V64.GameBoy.Types.AuthorLink

        Evergreen.V63.GameBoy.Types.GamesViewport ->
            Evergreen.V64.GameBoy.Types.GamesViewport

        Evergreen.V63.GameBoy.Types.Panel ->
            Evergreen.V64.GameBoy.Types.AuthorLink

        {- Panel is gone in version 64 -}
        Evergreen.V63.GameBoy.Types.GamesButton ->
            Evergreen.V64.GameBoy.Types.GamesButton

        Evergreen.V63.GameBoy.Types.PauseButton ->
            Evergreen.V64.GameBoy.Types.PauseButton

        Evergreen.V63.GameBoy.Types.StartOverButton ->
            Evergreen.V64.GameBoy.Types.StartOverButton

        Evergreen.V63.GameBoy.Types.Slider w3_x0 ->
            Evergreen.V64.GameBoy.Types.Slider (migrate_GameBoy_Types_Slider w3_x0)

        Evergreen.V63.GameBoy.Types.Link ->
            Evergreen.V64.GameBoy.Types.Link


migrate_Git_Types_UiId : Evergreen.V63.Git.Types.UiId -> Evergreen.V64.Git.Types.UiId
migrate_Git_Types_UiId old =
    case old of
        Evergreen.V63.Git.Types.RefreshButton ->
            Evergreen.V64.Git.Types.RefreshButton

        Evergreen.V63.Git.Types.PullButton ->
            Evergreen.V64.Git.Types.PullButton

        Evergreen.V63.Git.Types.ListViewport ->
            Evergreen.V64.Git.Types.ListViewport

        Evergreen.V63.Git.Types.RowButton w3_x0 ->
            Evergreen.V64.Git.Types.RowButton w3_x0

        Evergreen.V63.Git.Types.CheckoutButton w3_x0 ->
            Evergreen.V64.Git.Types.CheckoutButton w3_x0

        Evergreen.V63.Git.Types.ApplyStashButton w3_x0 ->
            Evergreen.V64.Git.Types.ApplyStashButton w3_x0

        Evergreen.V63.Git.Types.DropStashButton w3_x0 ->
            Evergreen.V64.Git.Types.DropStashButton w3_x0

        Evergreen.V63.Git.Types.DetailViewport ->
            Evergreen.V64.Git.Types.DetailViewport

        Evergreen.V63.Git.Types.OlderButton ->
            Evergreen.V64.Git.Types.OlderButton


migrate_HackerNews_Types_UiId : Evergreen.V56.HackerNews.Types.UiId -> Evergreen.V64.HackerNews.Types.UiId
migrate_HackerNews_Types_UiId old =
    case old of
        Evergreen.V56.HackerNews.Types.PostButton w3_x0 ->
            Evergreen.V64.HackerNews.Types.PostButton (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V56.HackerNews.Types.PostsViewport ->
            Evergreen.V64.HackerNews.Types.PostsViewport

        Evergreen.V56.HackerNews.Types.CommentsViewport w3_x0 ->
            Evergreen.V64.HackerNews.Types.CommentsViewport (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V56.HackerNews.Types.BackButton ->
            Evergreen.V64.HackerNews.Types.BackButton

        Evergreen.V56.HackerNews.Types.RefreshButton ->
            Evergreen.V64.HackerNews.Types.RefreshButton

        Evergreen.V56.HackerNews.Types.MorePostsButton ->
            Evergreen.V64.HackerNews.Types.MorePostsButton

        Evergreen.V56.HackerNews.Types.CommentToggle w3_x0 ->
            Evergreen.V64.HackerNews.Types.CommentToggle w3_x0

        Evergreen.V56.HackerNews.Types.CommentLink ->
            Evergreen.V64.HackerNews.Types.CommentLink


migrate_Install_Types_UiId : Evergreen.V51.Install.Types.UiId -> Evergreen.V64.Install.Types.UiId
migrate_Install_Types_UiId old =
    case old of
        Evergreen.V51.Install.Types.RefreshButton ->
            Evergreen.V64.Install.Types.RefreshButton

        Evergreen.V51.Install.Types.RegionButton w3_x0 w3_x1 ->
            Evergreen.V64.Install.Types.RegionButton w3_x0 w3_x1

        Evergreen.V51.Install.Types.WholeDiskButton w3_x0 ->
            Evergreen.V64.Install.Types.WholeDiskButton w3_x0

        Evergreen.V51.Install.Types.UpdateButton w3_x0 ->
            Evergreen.V64.Install.Types.UpdateButton w3_x0

        Evergreen.V51.Install.Types.KeepDataButton ->
            Evergreen.V64.Install.Types.KeepDataButton

        Evergreen.V51.Install.Types.InstallButton ->
            Evergreen.V64.Install.Types.InstallButton

        Evergreen.V51.Install.Types.ConfirmButton ->
            Evergreen.V64.Install.Types.ConfirmButton

        Evergreen.V51.Install.Types.CancelButton ->
            Evergreen.V64.Install.Types.CancelButton

        Evergreen.V51.Install.Types.DoneButton ->
            Evergreen.V64.Install.Types.DoneButton

        Evergreen.V51.Install.Types.ListViewport ->
            Evergreen.V64.Install.Types.ListViewport


migrate_MediaViewer_Types_UiId : Evergreen.V59.MediaViewer.Types.UiId -> Evergreen.V64.MediaViewer.Types.UiId
migrate_MediaViewer_Types_UiId old =
    case old of
        Evergreen.V59.MediaViewer.Types.PreviewList ->
            Evergreen.V64.MediaViewer.Types.PreviewList

        Evergreen.V59.MediaViewer.Types.Preview w3_x0 ->
            Evergreen.V64.MediaViewer.Types.Preview w3_x0

        Evergreen.V59.MediaViewer.Types.ImageArea ->
            Evergreen.V64.MediaViewer.Types.ImageArea

        Evergreen.V59.MediaViewer.Types.ZoomInButton ->
            Evergreen.V64.MediaViewer.Types.ZoomInButton

        Evergreen.V59.MediaViewer.Types.ZoomOutButton ->
            Evergreen.V64.MediaViewer.Types.ZoomOutButton

        Evergreen.V59.MediaViewer.Types.ActualSizeButton ->
            Evergreen.V64.MediaViewer.Types.ActualSizeButton

        Evergreen.V59.MediaViewer.Types.FitButton ->
            Evergreen.V64.MediaViewer.Types.FitButton

        Evergreen.V59.MediaViewer.Types.DeleteButton ->
            Evergreen.V64.MediaViewer.Types.DeleteButton

        Evergreen.V59.MediaViewer.Types.PlayButton ->
            Evergreen.V64.MediaViewer.Types.PlayButton

        Evergreen.V59.MediaViewer.Types.SeekBar ->
            Evergreen.V64.MediaViewer.Types.SeekBar

        Evergreen.V59.MediaViewer.Types.DetailsViewport ->
            Evergreen.V64.MediaViewer.Types.DetailsViewport

        Evergreen.V59.MediaViewer.Types.MapButton ->
            Evergreen.V64.MediaViewer.Types.MapButton

        Evergreen.V59.MediaViewer.Types.AddVideoButton ->
            Evergreen.V64.MediaViewer.Types.AddVideoButton

        Evergreen.V59.MediaViewer.Types.AddressInput ->
            Evergreen.V64.MediaViewer.Types.AddressInput

        Evergreen.V59.MediaViewer.Types.AddButton ->
            Evergreen.V64.MediaViewer.Types.AddButton

        Evergreen.V59.MediaViewer.Types.FilmButton w3_x0 ->
            Evergreen.V64.MediaViewer.Types.FilmButton w3_x0


migrate_MidiViewer_Types_UiId : Evergreen.V56.MidiViewer.Types.UiId -> Evergreen.V64.MidiViewer.Types.UiId
migrate_MidiViewer_Types_UiId old =
    case old of
        Evergreen.V56.MidiViewer.Types.ClearButton ->
            Evergreen.V64.MidiViewer.Types.ClearButton

        Evergreen.V56.MidiViewer.Types.PlayButton ->
            Evergreen.V64.MidiViewer.Types.PlayButton

        Evergreen.V56.MidiViewer.Types.ToStartButton ->
            Evergreen.V64.MidiViewer.Types.ToStartButton

        Evergreen.V56.MidiViewer.Types.SetStartButton ->
            Evergreen.V64.MidiViewer.Types.SetStartButton

        Evergreen.V56.MidiViewer.Types.BackButton ->
            Evergreen.V64.MidiViewer.Types.BackButton

        Evergreen.V56.MidiViewer.Types.ForwardButton ->
            Evergreen.V64.MidiViewer.Types.ForwardButton

        Evergreen.V56.MidiViewer.Types.MuteButton ->
            Evergreen.V64.MidiViewer.Types.MuteButton

        Evergreen.V56.MidiViewer.Types.OpenFileButton ->
            Evergreen.V64.MidiViewer.Types.OpenFileButton

        Evergreen.V56.MidiViewer.Types.UpButton ->
            Evergreen.V64.MidiViewer.Types.UpButton

        Evergreen.V56.MidiViewer.Types.CancelButton ->
            Evergreen.V64.MidiViewer.Types.CancelButton

        Evergreen.V56.MidiViewer.Types.FileEntry w3_x0 ->
            Evergreen.V64.MidiViewer.Types.FileEntry w3_x0

        Evergreen.V56.MidiViewer.Types.BuiltInSong w3_x0 ->
            Evergreen.V64.MidiViewer.Types.BuiltInSong w3_x0

        Evergreen.V56.MidiViewer.Types.FilesViewport ->
            Evergreen.V64.MidiViewer.Types.FilesViewport

        Evergreen.V56.MidiViewer.Types.RollArea ->
            Evergreen.V64.MidiViewer.Types.RollArea

        Evergreen.V56.MidiViewer.Types.TempoInput ->
            Evergreen.V64.MidiViewer.Types.TempoInput

        Evergreen.V56.MidiViewer.Types.DelayInput ->
            Evergreen.V64.MidiViewer.Types.DelayInput

        Evergreen.V56.MidiViewer.Types.SeekBar ->
            Evergreen.V64.MidiViewer.Types.SeekBar


migrate_ModelViewer_Types_UiId : Evergreen.V56.ModelViewer.Types.UiId -> Evergreen.V64.ModelViewer.Types.UiId
migrate_ModelViewer_Types_UiId old =
    case old of
        Evergreen.V56.ModelViewer.Types.ListViewport ->
            Evergreen.V64.ModelViewer.Types.ListViewport

        Evergreen.V56.ModelViewer.Types.Row w3_x0 ->
            Evergreen.V64.ModelViewer.Types.Row w3_x0

        Evergreen.V56.ModelViewer.Types.Choice w3_x0 w3_x1 ->
            Evergreen.V64.ModelViewer.Types.Choice w3_x0 w3_x1

        Evergreen.V56.ModelViewer.Types.EditInput ->
            Evergreen.V64.ModelViewer.Types.EditInput

        Evergreen.V56.ModelViewer.Types.CloseAllButton ->
            Evergreen.V64.ModelViewer.Types.CloseAllButton

        Evergreen.V56.ModelViewer.Types.SaveButton ->
            Evergreen.V64.ModelViewer.Types.SaveButton

        Evergreen.V56.ModelViewer.Types.CancelButton ->
            Evergreen.V64.ModelViewer.Types.CancelButton


migrate_Music_Types_UiId : Evergreen.V63.Music.Types.UiId -> Evergreen.V64.Music.Types.UiId
migrate_Music_Types_UiId old =
    case old of
        Evergreen.V63.Music.Types.LibraryButton ->
            Evergreen.V64.Music.Types.LibraryButton

        Evergreen.V63.Music.Types.FindButton ->
            Evergreen.V64.Music.Types.FindButton

        Evergreen.V63.Music.Types.AddressInput ->
            Evergreen.V64.Music.Types.AddressInput

        Evergreen.V63.Music.Types.AddButton ->
            Evergreen.V64.Music.Types.AddButton

        Evergreen.V63.Music.Types.PreviousButton ->
            Evergreen.V64.Music.Types.PreviousButton

        Evergreen.V63.Music.Types.PlayButton ->
            Evergreen.V64.Music.Types.PlayButton

        Evergreen.V63.Music.Types.NextButton ->
            Evergreen.V64.Music.Types.NextButton

        Evergreen.V63.Music.Types.SeekBar ->
            Evergreen.V64.Music.Types.SeekBar

        Evergreen.V63.Music.Types.LibraryViewport ->
            Evergreen.V64.Music.Types.LibraryViewport

        Evergreen.V63.Music.Types.SongButton w3_x0 ->
            Evergreen.V64.Music.Types.SongButton w3_x0

        Evergreen.V63.Music.Types.RemoveButton w3_x0 ->
            Evergreen.V64.Music.Types.RemoveButton w3_x0

        Evergreen.V63.Music.Types.SearchInput ->
            Evergreen.V64.Music.Types.SearchInput

        Evergreen.V63.Music.Types.SearchButton ->
            Evergreen.V64.Music.Types.SearchButton

        Evergreen.V63.Music.Types.BackButton ->
            Evergreen.V64.Music.Types.BackButton

        Evergreen.V63.Music.Types.FindViewport ->
            Evergreen.V64.Music.Types.FindViewport

        Evergreen.V63.Music.Types.AlbumButton w3_x0 ->
            Evergreen.V64.Music.Types.AlbumButton w3_x0

        Evergreen.V63.Music.Types.TrackButton w3_x0 ->
            Evergreen.V64.Music.Types.TrackButton w3_x0

        Evergreen.V63.Music.Types.AddAllButton ->
            Evergreen.V64.Music.Types.AddAllButton


migrate_Network_Types_UiId : Evergreen.V56.Network.Types.UiId -> Evergreen.V64.Network.Types.UiId
migrate_Network_Types_UiId old =
    case old of
        Evergreen.V56.Network.Types.RefreshButton ->
            Evergreen.V64.Network.Types.RefreshButton

        Evergreen.V56.Network.Types.NetworkButton w3_x0 ->
            Evergreen.V64.Network.Types.NetworkButton (migrate_Network_Types_Ssid w3_x0)

        Evergreen.V56.Network.Types.PasswordInput ->
            Evergreen.V64.Network.Types.PasswordInput

        Evergreen.V56.Network.Types.ShowPasswordButton ->
            Evergreen.V64.Network.Types.ShowPasswordButton

        Evergreen.V56.Network.Types.ConnectButton ->
            Evergreen.V64.Network.Types.ConnectButton

        Evergreen.V56.Network.Types.DisconnectButton ->
            Evergreen.V64.Network.Types.DisconnectButton

        Evergreen.V56.Network.Types.ForgetButton ->
            Evergreen.V64.Network.Types.ForgetButton

        Evergreen.V56.Network.Types.NetworkListViewport ->
            Evergreen.V64.Network.Types.NetworkListViewport


migrate_News_Types_UiId : Evergreen.V63.News.Types.UiId -> Evergreen.V64.News.Types.UiId
migrate_News_Types_UiId old =
    case old of
        Evergreen.V63.News.Types.Viewport ->
            Evergreen.V64.News.Types.Viewport


migrate_Paint_Types_UiId : Evergreen.V60.Paint.Types.UiId -> Evergreen.V64.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V60.Paint.Types.ClearButton ->
            Evergreen.V64.Paint.Types.ClearButton

        Evergreen.V60.Paint.Types.UndoButton ->
            Evergreen.V64.Paint.Types.UndoButton

        Evergreen.V60.Paint.Types.RedoButton ->
            Evergreen.V64.Paint.Types.RedoButton

        Evergreen.V60.Paint.Types.Canvas ->
            Evergreen.V64.Paint.Types.Canvas

        Evergreen.V60.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V64.Paint.Types.ColorButton w3_x0

        Evergreen.V60.Paint.Types.TransparentButton ->
            Evergreen.V64.Paint.Types.TransparentButton

        Evergreen.V60.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V64.Paint.Types.BrushButton w3_x0

        Evergreen.V60.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V64.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V60.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V64.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V60.Paint.Types.SaveButton ->
            Evergreen.V64.Paint.Types.SaveButton

        Evergreen.V60.Paint.Types.NameInput ->
            Evergreen.V64.Paint.Types.NameInput

        Evergreen.V60.Paint.Types.LoadButton ->
            Evergreen.V64.Paint.Types.LoadButton

        Evergreen.V60.Paint.Types.PicturesViewport ->
            Evergreen.V64.Paint.Types.PicturesViewport

        Evergreen.V60.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V64.Paint.Types.SavedButton w3_x0

        Evergreen.V60.Paint.Types.RevertButton w3_x0 ->
            Evergreen.V64.Paint.Types.RevertButton w3_x0

        Evergreen.V60.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V64.Paint.Types.DeleteButton w3_x0

        Evergreen.V60.Paint.Types.UsagesViewport ->
            Evergreen.V64.Paint.Types.UsagesViewport

        Evergreen.V60.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V64.Paint.Types.UsageButton w3_x0

        Evergreen.V60.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V64.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V60.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V64.Paint.Types.ColorSlider w3_x0

        Evergreen.V60.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V64.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V60.Paint.Types.PickButton ->
            Evergreen.V64.Paint.Types.PickButton

        Evergreen.V60.Paint.Types.ZoomOutButton ->
            Evergreen.V64.Paint.Types.ZoomOutButton

        Evergreen.V60.Paint.Types.ZoomInButton ->
            Evergreen.V64.Paint.Types.ZoomInButton

        Evergreen.V60.Paint.Types.ActualSizeButton ->
            Evergreen.V64.Paint.Types.ActualSizeButton

        Evergreen.V60.Paint.Types.FitButton ->
            Evergreen.V64.Paint.Types.FitButton


migrate_Reddit_Types_UiId : Evergreen.V56.Reddit.Types.UiId -> Evergreen.V64.Reddit.Types.UiId
migrate_Reddit_Types_UiId old =
    case old of
        Evergreen.V56.Reddit.Types.CookieInput ->
            Evergreen.V64.Reddit.Types.CookieInput

        Evergreen.V56.Reddit.Types.LoginButton ->
            Evergreen.V64.Reddit.Types.LoginButton

        Evergreen.V56.Reddit.Types.UsbButton ->
            Evergreen.V64.Reddit.Types.UsbButton

        Evergreen.V56.Reddit.Types.LogoutButton ->
            Evergreen.V64.Reddit.Types.LogoutButton

        Evergreen.V56.Reddit.Types.SubredditInput ->
            Evergreen.V64.Reddit.Types.SubredditInput

        Evergreen.V56.Reddit.Types.GoButton ->
            Evergreen.V64.Reddit.Types.GoButton

        Evergreen.V56.Reddit.Types.BackButton ->
            Evergreen.V64.Reddit.Types.BackButton

        Evergreen.V56.Reddit.Types.HomeButton ->
            Evergreen.V64.Reddit.Types.HomeButton

        Evergreen.V56.Reddit.Types.PopularButton ->
            Evergreen.V64.Reddit.Types.PopularButton

        Evergreen.V56.Reddit.Types.RefreshButton ->
            Evergreen.V64.Reddit.Types.RefreshButton

        Evergreen.V56.Reddit.Types.HotButton ->
            Evergreen.V64.Reddit.Types.HotButton

        Evergreen.V56.Reddit.Types.NewButton ->
            Evergreen.V64.Reddit.Types.NewButton

        Evergreen.V56.Reddit.Types.TopButton ->
            Evergreen.V64.Reddit.Types.TopButton

        Evergreen.V56.Reddit.Types.MoreButton ->
            Evergreen.V64.Reddit.Types.MoreButton

        Evergreen.V56.Reddit.Types.PostsViewport w3_x0 ->
            Evergreen.V64.Reddit.Types.PostsViewport w3_x0

        Evergreen.V56.Reddit.Types.TitleButton w3_x0 ->
            Evergreen.V64.Reddit.Types.TitleButton w3_x0

        Evergreen.V56.Reddit.Types.CommentsButton w3_x0 ->
            Evergreen.V64.Reddit.Types.CommentsButton w3_x0

        Evergreen.V56.Reddit.Types.SubredditButton w3_x0 ->
            Evergreen.V64.Reddit.Types.SubredditButton w3_x0

        Evergreen.V56.Reddit.Types.RevealButton w3_x0 ->
            Evergreen.V64.Reddit.Types.RevealButton w3_x0

        Evergreen.V56.Reddit.Types.CommentButton w3_x0 ->
            Evergreen.V64.Reddit.Types.CommentButton w3_x0

        Evergreen.V56.Reddit.Types.RepliesButton w3_x0 ->
            Evergreen.V64.Reddit.Types.RepliesButton w3_x0

        Evergreen.V56.Reddit.Types.PostLink ->
            Evergreen.V64.Reddit.Types.PostLink


migrate_Replay_Types_UiId : Evergreen.V61.Replay.Types.UiId -> Evergreen.V64.Replay.Types.UiId
migrate_Replay_Types_UiId old =
    case old of
        Evergreen.V61.Replay.Types.ModulesTab ->
            Evergreen.V64.Replay.Types.ModulesTab

        Evergreen.V61.Replay.Types.MsgsTab ->
            Evergreen.V64.Replay.Types.MsgsTab

        Evergreen.V61.Replay.Types.MsgsViewport ->
            Evergreen.V64.Replay.Types.MsgsViewport

        Evergreen.V61.Replay.Types.MsgButton w3_x0 ->
            Evergreen.V64.Replay.Types.MsgButton w3_x0

        Evergreen.V61.Replay.Types.ShowRoutineCheckbox ->
            Evergreen.V64.Replay.Types.ShowRoutineCheckbox

        Evergreen.V61.Replay.Types.RecordButton ->
            Evergreen.V64.Replay.Types.RecordButton

        Evergreen.V61.Replay.Types.BackToEditingButton ->
            Evergreen.V64.Replay.Types.BackToEditingButton

        Evergreen.V61.Replay.Types.EditFunctionButton ->
            Evergreen.V64.Replay.Types.EditFunctionButton

        Evergreen.V61.Replay.Types.StartButton w3_x0 ->
            Evergreen.V64.Replay.Types.StartButton (migrate_Replay_Types_Start w3_x0)

        Evergreen.V61.Replay.Types.FoundCallsButton ->
            Evergreen.V64.Replay.Types.FoundCallsButton

        Evergreen.V61.Replay.Types.FoundCallsViewport ->
            Evergreen.V64.Replay.Types.FoundCallsViewport

        Evergreen.V61.Replay.Types.FoundCallButton w3_x0 w3_x1 ->
            Evergreen.V64.Replay.Types.FoundCallButton w3_x0 w3_x1

        Evergreen.V61.Replay.Types.LevelButton w3_x0 ->
            Evergreen.V64.Replay.Types.LevelButton w3_x0

        Evergreen.V61.Replay.Types.CodeViewport ->
            Evergreen.V64.Replay.Types.CodeViewport

        Evergreen.V61.Replay.Types.PlaceButton w3_x0 ->
            Evergreen.V64.Replay.Types.PlaceButton (migrate_Replay_Types_Place w3_x0)

        Evergreen.V61.Replay.Types.LineButton w3_x0 ->
            Evergreen.V64.Replay.Types.LineButton w3_x0

        Evergreen.V61.Replay.Types.ValuesViewport ->
            Evergreen.V64.Replay.Types.ValuesViewport

        Evergreen.V61.Replay.Types.ValueButton w3_x0 ->
            Evergreen.V64.Replay.Types.ValueButton w3_x0


migrate_Spreadsheet_Types_UiId : Evergreen.V56.Spreadsheet.Types.UiId -> Evergreen.V64.Spreadsheet.Types.UiId
migrate_Spreadsheet_Types_UiId old =
    case old of
        Evergreen.V56.Spreadsheet.Types.FormulaBar ->
            Evergreen.V64.Spreadsheet.Types.FormulaBar

        Evergreen.V56.Spreadsheet.Types.Cell w3_x0 ->
            Evergreen.V64.Spreadsheet.Types.Cell w3_x0

        Evergreen.V56.Spreadsheet.Types.Rows ->
            Evergreen.V64.Spreadsheet.Types.Rows


migrate_Syncthing_Types_UiId : Evergreen.V63.Syncthing.Types.UiId -> Evergreen.V64.Syncthing.Types.UiId
migrate_Syncthing_Types_UiId old =
    case old of
        Evergreen.V63.Syncthing.Types.AddressInput ->
            Evergreen.V64.Syncthing.Types.AddressInput

        Evergreen.V63.Syncthing.Types.ConnectButton ->
            Evergreen.V64.Syncthing.Types.ConnectButton

        Evergreen.V63.Syncthing.Types.NearbyButton w3_x0 ->
            Evergreen.V64.Syncthing.Types.NearbyButton w3_x0

        Evergreen.V63.Syncthing.Types.RemoveDeviceButton w3_x0 ->
            Evergreen.V64.Syncthing.Types.RemoveDeviceButton w3_x0

        Evergreen.V63.Syncthing.Types.SyncButton w3_x0 ->
            Evergreen.V64.Syncthing.Types.SyncButton w3_x0

        Evergreen.V63.Syncthing.Types.StopButton w3_x0 ->
            Evergreen.V64.Syncthing.Types.StopButton w3_x0

        Evergreen.V63.Syncthing.Types.FilesButton w3_x0 ->
            Evergreen.V64.Syncthing.Types.FilesButton w3_x0

        Evergreen.V63.Syncthing.Types.OpenButton w3_x0 w3_x1 ->
            Evergreen.V64.Syncthing.Types.OpenButton w3_x0 w3_x1

        Evergreen.V63.Syncthing.Types.Viewport ->
            Evergreen.V64.Syncthing.Types.Viewport


migrate_TicTacToe_Types_UiId : Evergreen.V51.TicTacToe.Types.UiId -> Evergreen.V64.TicTacToe.Types.UiId
migrate_TicTacToe_Types_UiId old =
    case old of
        Evergreen.V51.TicTacToe.Types.Square w3_x0 ->
            Evergreen.V64.TicTacToe.Types.Square w3_x0

        Evergreen.V51.TicTacToe.Types.NewGameButton ->
            Evergreen.V64.TicTacToe.Types.NewGameButton

        Evergreen.V51.TicTacToe.Types.Panel ->
            Evergreen.V64.TicTacToe.Types.NewGameButton



{- Panel is gone in version 64 -}


migrate_UiId_LazyKey : Evergreen.V63.UiId.LazyKey -> Evergreen.V64.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V63.UiId.Restored ->
            Evergreen.V64.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V60.VectorEditor.Types.UiId -> Evergreen.V64.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V60.VectorEditor.Types.Canvas ->
            Evergreen.V64.VectorEditor.Types.Canvas

        Evergreen.V60.VectorEditor.Types.UndoButton ->
            Evergreen.V64.VectorEditor.Types.UndoButton

        Evergreen.V60.VectorEditor.Types.RedoButton ->
            Evergreen.V64.VectorEditor.Types.RedoButton

        Evergreen.V60.VectorEditor.Types.AddLayerButton ->
            Evergreen.V64.VectorEditor.Types.AddLayerButton

        Evergreen.V60.VectorEditor.Types.DuplicateButton ->
            Evergreen.V64.VectorEditor.Types.DuplicateButton

        Evergreen.V60.VectorEditor.Types.MirrorButton ->
            Evergreen.V64.VectorEditor.Types.MirrorButton

        Evergreen.V60.VectorEditor.Types.LayersViewport ->
            Evergreen.V64.VectorEditor.Types.LayersViewport

        Evergreen.V60.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V60.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V60.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V60.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V60.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V60.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.ColorButton w3_x0

        Evergreen.V60.VectorEditor.Types.SaveButton ->
            Evergreen.V64.VectorEditor.Types.SaveButton

        Evergreen.V60.VectorEditor.Types.NameInput ->
            Evergreen.V64.VectorEditor.Types.NameInput

        Evergreen.V60.VectorEditor.Types.SavedViewport ->
            Evergreen.V64.VectorEditor.Types.SavedViewport

        Evergreen.V60.VectorEditor.Types.SavedButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.SavedButton w3_x0

        Evergreen.V60.VectorEditor.Types.DeleteSavedButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.DeleteSavedButton w3_x0

        Evergreen.V60.VectorEditor.Types.RevertButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.RevertButton w3_x0

        Evergreen.V60.VectorEditor.Types.UsagesViewport ->
            Evergreen.V64.VectorEditor.Types.UsagesViewport

        Evergreen.V60.VectorEditor.Types.UsageButton w3_x0 ->
            Evergreen.V64.VectorEditor.Types.UsageButton w3_x0


migrate_Weather_Types_UiId : Evergreen.V51.Weather.Types.UiId -> Evergreen.V64.Weather.Types.UiId
migrate_Weather_Types_UiId old =
    case old of
        Evergreen.V51.Weather.Types.RefreshButton ->
            Evergreen.V64.Weather.Types.RefreshButton


migrate_WebViewer_Types_UiId : Evergreen.V56.WebViewer.Types.UiId -> Evergreen.V64.WebViewer.Types.UiId
migrate_WebViewer_Types_UiId old =
    case old of
        Evergreen.V56.WebViewer.Types.UrlInput ->
            Evergreen.V64.WebViewer.Types.UrlInput

        Evergreen.V56.WebViewer.Types.GoButton ->
            Evergreen.V64.WebViewer.Types.GoButton

        Evergreen.V56.WebViewer.Types.BackButton ->
            Evergreen.V64.WebViewer.Types.BackButton

        Evergreen.V56.WebViewer.Types.ForwardButton ->
            Evergreen.V64.WebViewer.Types.ForwardButton

        Evergreen.V56.WebViewer.Types.ReloadButton ->
            Evergreen.V64.WebViewer.Types.ReloadButton

        Evergreen.V56.WebViewer.Types.ArticleModeButton ->
            Evergreen.V64.WebViewer.Types.ArticleModeButton

        Evergreen.V56.WebViewer.Types.TextModeButton ->
            Evergreen.V64.WebViewer.Types.TextModeButton

        Evergreen.V56.WebViewer.Types.HtmlModeButton ->
            Evergreen.V64.WebViewer.Types.HtmlModeButton

        Evergreen.V56.WebViewer.Types.PlayButton ->
            Evergreen.V64.WebViewer.Types.PlayButton

        Evergreen.V56.WebViewer.Types.SeekBar ->
            Evergreen.V64.WebViewer.Types.SeekBar

        Evergreen.V56.WebViewer.Types.TextViewport w3_x0 ->
            Evergreen.V64.WebViewer.Types.TextViewport w3_x0

        Evergreen.V56.WebViewer.Types.HtmlViewport w3_x0 ->
            Evergreen.V64.WebViewer.Types.HtmlViewport w3_x0

        Evergreen.V56.WebViewer.Types.PageLink ->
            Evergreen.V64.WebViewer.Types.PageLink


migrate_Wikipedia_Types_UiId : Evergreen.V56.Wikipedia.Types.UiId -> Evergreen.V64.Wikipedia.Types.UiId
migrate_Wikipedia_Types_UiId old =
    case old of
        Evergreen.V56.Wikipedia.Types.SearchInput ->
            Evergreen.V64.Wikipedia.Types.SearchInput

        Evergreen.V56.Wikipedia.Types.SearchButton ->
            Evergreen.V64.Wikipedia.Types.SearchButton

        Evergreen.V56.Wikipedia.Types.BackButton ->
            Evergreen.V64.Wikipedia.Types.BackButton

        Evergreen.V56.Wikipedia.Types.ForwardButton ->
            Evergreen.V64.Wikipedia.Types.ForwardButton

        Evergreen.V56.Wikipedia.Types.RandomButton ->
            Evergreen.V64.Wikipedia.Types.RandomButton

        Evergreen.V56.Wikipedia.Types.ResultButton w3_x0 ->
            Evergreen.V64.Wikipedia.Types.ResultButton w3_x0

        Evergreen.V56.Wikipedia.Types.Link ->
            Evergreen.V64.Wikipedia.Types.Link

        Evergreen.V56.Wikipedia.Types.PageViewport w3_x0 ->
            Evergreen.V64.Wikipedia.Types.PageViewport w3_x0


migrate_WorldMap_Types_UiId : Evergreen.V59.WorldMap.Types.UiId -> Evergreen.V64.WorldMap.Types.UiId
migrate_WorldMap_Types_UiId old =
    case old of
        Evergreen.V59.WorldMap.Types.SearchInput ->
            Evergreen.V64.WorldMap.Types.SearchInput

        Evergreen.V59.WorldMap.Types.SearchButton ->
            Evergreen.V64.WorldMap.Types.SearchButton

        Evergreen.V59.WorldMap.Types.ZoomInButton ->
            Evergreen.V64.WorldMap.Types.ZoomInButton

        Evergreen.V59.WorldMap.Types.ZoomOutButton ->
            Evergreen.V64.WorldMap.Types.ZoomOutButton

        Evergreen.V59.WorldMap.Types.Canvas ->
            Evergreen.V64.WorldMap.Types.Canvas

        Evergreen.V59.WorldMap.Types.ResultButton w3_x0 ->
            Evergreen.V64.WorldMap.Types.ResultButton w3_x0

        Evergreen.V59.WorldMap.Types.ResultsCloseButton ->
            Evergreen.V64.WorldMap.Types.ResultsCloseButton


migrate_YouTube_Types_UiId : Evergreen.V63.YouTube.Types.UiId -> Evergreen.V64.YouTube.Types.UiId
migrate_YouTube_Types_UiId old =
    case old of
        Evergreen.V63.YouTube.Types.SearchInput ->
            Evergreen.V64.YouTube.Types.SearchInput

        Evergreen.V63.YouTube.Types.SearchButton ->
            Evergreen.V64.YouTube.Types.SearchButton

        Evergreen.V63.YouTube.Types.SearchBilibiliButton ->
            Evergreen.V64.YouTube.Types.SearchBilibiliButton

        Evergreen.V63.YouTube.Types.BackButton ->
            Evergreen.V64.YouTube.Types.BackButton

        Evergreen.V63.YouTube.Types.ForwardButton ->
            Evergreen.V64.YouTube.Types.ForwardButton

        Evergreen.V63.YouTube.Types.SubscriptionsButton ->
            Evergreen.V64.YouTube.Types.SubscriptionsButton

        Evergreen.V63.YouTube.Types.HistoryButton ->
            Evergreen.V64.YouTube.Types.HistoryButton

        Evergreen.V63.YouTube.Types.BilibiliButton ->
            Evergreen.V64.YouTube.Types.BilibiliButton

        Evergreen.V63.YouTube.Types.VimeoButton ->
            Evergreen.V64.YouTube.Types.VimeoButton

        Evergreen.V63.YouTube.Types.RefreshButton ->
            Evergreen.V64.YouTube.Types.RefreshButton

        Evergreen.V63.YouTube.Types.MoreButton ->
            Evergreen.V64.YouTube.Types.MoreButton

        Evergreen.V63.YouTube.Types.PageViewport w3_x0 ->
            Evergreen.V64.YouTube.Types.PageViewport w3_x0

        Evergreen.V63.YouTube.Types.RelatedViewport ->
            Evergreen.V64.YouTube.Types.RelatedViewport

        Evergreen.V63.YouTube.Types.ItemButton w3_x0 ->
            Evergreen.V64.YouTube.Types.ItemButton w3_x0

        Evergreen.V63.YouTube.Types.ItemChannelButton w3_x0 ->
            Evergreen.V64.YouTube.Types.ItemChannelButton w3_x0

        Evergreen.V63.YouTube.Types.ChannelButton w3_x0 ->
            Evergreen.V64.YouTube.Types.ChannelButton w3_x0

        Evergreen.V63.YouTube.Types.SubscribeButton ->
            Evergreen.V64.YouTube.Types.SubscribeButton

        Evergreen.V63.YouTube.Types.ClearHistoryButton ->
            Evergreen.V64.YouTube.Types.ClearHistoryButton

        Evergreen.V63.YouTube.Types.Picture ->
            Evergreen.V64.YouTube.Types.Picture

        Evergreen.V63.YouTube.Types.PlayButton ->
            Evergreen.V64.YouTube.Types.PlayButton

        Evergreen.V63.YouTube.Types.SeekBar ->
            Evergreen.V64.YouTube.Types.SeekBar

        Evergreen.V63.YouTube.Types.MuteButton ->
            Evergreen.V64.YouTube.Types.MuteButton

        Evergreen.V63.YouTube.Types.VolumeSlider ->
            Evergreen.V64.YouTube.Types.VolumeSlider

        Evergreen.V63.YouTube.Types.WideButton ->
            Evergreen.V64.YouTube.Types.WideButton

        Evergreen.V63.YouTube.Types.SubtitlesButton ->
            Evergreen.V64.YouTube.Types.SubtitlesButton

        Evergreen.V63.YouTube.Types.QualityButton w3_x0 ->
            Evergreen.V64.YouTube.Types.QualityButton w3_x0

        Evergreen.V63.YouTube.Types.TryAgainButton ->
            Evergreen.V64.YouTube.Types.TryAgainButton

        Evergreen.V63.YouTube.Types.TextLink ->
            Evergreen.V64.YouTube.Types.TextLink


migrate_VectorEditor_EditorState : Evergreen.V60.VectorEditor.EditorState -> Evergreen.V64.VectorEditor.EditorState
migrate_VectorEditor_EditorState old =
    { layers = List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_VectorEditor_Layer w3_t2_1 )) old.layers
    , currentLayer = old.currentLayer
    , selectedNodes = List.map migrate_VectorEditor_NodeId old.selectedNodes
    }


migrate_VectorEditor_NodeId : Evergreen.V60.VectorEditor.NodeId -> Evergreen.V64.VectorEditor.NodeId
migrate_VectorEditor_NodeId old =
    { pathIndex = old.pathIndex
    , nodeIndex = old.nodeIndex
    }


migrate_WebViewer_Mode : Evergreen.V63.WebViewer.Mode -> Evergreen.V64.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V63.WebViewer.ArticleMode ->
            Evergreen.V64.WebViewer.ArticleMode

        Evergreen.V63.WebViewer.TextMode ->
            Evergreen.V64.WebViewer.TextMode

        Evergreen.V63.WebViewer.HtmlMode ->
            Evergreen.V64.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V63.WebViewer.Page -> Evergreen.V64.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V63.WebViewer.NoPage ->
            Evergreen.V64.WebViewer.NoPage

        Evergreen.V63.WebViewer.Loading w3_x0 ->
            Evergreen.V64.WebViewer.Loading w3_x0

        Evergreen.V63.WebViewer.Loaded w3_x0 ->
            Evergreen.V64.WebViewer.Loaded
                ((\w3_r1 ->
                    { url = w3_r1.url
                    , status = w3_r1.status
                    , html = w3_r1.html
                    , blocks = List.map migrate_WebViewer_Types_Block w3_r1.blocks
                    , article = w3_r1.article
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.WebViewer.SoundPage w3_x0 ->
            Evergreen.V64.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V63.WebViewer.Failed w3_x0 ->
            Evergreen.V64.WebViewer.Failed w3_x0

        Evergreen.V63.WebViewer.Forgotten w3_x0 ->
            Evergreen.V64.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V63.WebViewer.Visit -> Evergreen.V64.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V63.Wikipedia.Page -> Evergreen.V64.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_WorldMap_Marker : Evergreen.V59.WorldMap.Marker -> Evergreen.V64.WorldMap.Marker
migrate_WorldMap_Marker old =
    { place = old.place
    , picture = Maybe.map LargeData.migrate old.picture
    }


migrate_WorldMap_Search : Evergreen.V59.WorldMap.Search -> Evergreen.V64.WorldMap.Search
migrate_WorldMap_Search old =
    case old of
        Evergreen.V59.WorldMap.NoSearch ->
            Evergreen.V64.WorldMap.NoSearch

        Evergreen.V59.WorldMap.Searching w3_x0 w3_x1 ->
            Evergreen.V64.WorldMap.Searching w3_x0 w3_x1

        Evergreen.V59.WorldMap.Found w3_x0 w3_x1 ->
            Evergreen.V64.WorldMap.Found w3_x0 w3_x1

        Evergreen.V59.WorldMap.SearchFailed w3_x0 ->
            Evergreen.V64.WorldMap.SearchFailed w3_x0


migrate_WorldMap_Tile : Evergreen.V59.WorldMap.Tile -> Evergreen.V64.WorldMap.Tile
migrate_WorldMap_Tile old =
    { picture = Maybe.map LargeData.migrate old.picture
    , asked = old.asked
    , state = migrate_WorldMap_TileState old.state
    }


migrate_WorldMap_TileId : Evergreen.V59.WorldMap.TileId -> Evergreen.V64.WorldMap.TileId
migrate_WorldMap_TileId old =
    { zoom = old.zoom
    , x = old.x
    , y = old.y
    }


migrate_YouTube_PictureEntry : Evergreen.V63.YouTube.PictureEntry -> Evergreen.V64.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Subtitles : Evergreen.V63.YouTube.Subtitles -> Evergreen.V64.YouTube.Subtitles
migrate_YouTube_Subtitles old =
    case old of
        Evergreen.V63.YouTube.NotAsked ->
            Evergreen.V64.YouTube.NotAsked

        Evergreen.V63.YouTube.WaitingForSubtitles w3_x0 ->
            Evergreen.V64.YouTube.WaitingForSubtitles w3_x0

        Evergreen.V63.YouTube.GotSubtitles w3_x0 ->
            Evergreen.V64.YouTube.GotSubtitles w3_x0

        Evergreen.V63.YouTube.SubtitlesFailed w3_x0 ->
            Evergreen.V64.YouTube.SubtitlesFailed w3_x0


migrate_YouTube_Visit : Evergreen.V63.YouTube.Visit -> Evergreen.V64.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = Maybe.map migrate_YouTube_Api_Channel old.channel
    , items = List.map migrate_YouTube_Api_Item old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V63.YouTube.Watched -> Evergreen.V64.YouTube.Watched
migrate_YouTube_Watched old =
    { video = migrate_YouTube_Api_Video old.video
    , position = old.position
    }


migrate_YouTube_Api_Channel : Evergreen.V63.YouTube.Api.Channel -> Evergreen.V64.YouTube.Api.Channel
migrate_YouTube_Api_Channel old =
    { id = old.id
    , name = old.name
    , about = old.about
    }


migrate_YouTube_Api_Video : Evergreen.V63.YouTube.Api.Video -> Evergreen.V64.YouTube.Api.Video
migrate_YouTube_Api_Video old =
    { id = old.id
    , title = old.title
    , channel = old.channel
    , channelId = old.channelId
    , thumbnail = old.thumbnail
    , length = old.length
    , views = old.views
    , age = migrate_YouTube_Api_Age old.age
    , isShort = False

    {- isShort is new in version 64 -}
    }


migrate_YouTube_Player_Player : Evergreen.V63.YouTube.Player.Player -> Evergreen.V64.YouTube.Player.Player
migrate_YouTube_Player_Player old =
    case old of
        Evergreen.V63.YouTube.Player.Player w3_x0 ->
            Evergreen.V64.YouTube.Player.Player
                ((\w3_r1 ->
                    { id = w3_r1.id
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


migrate_AsciiCollab_SubmitStatus : Evergreen.V59.AsciiCollab.SubmitStatus -> Evergreen.V64.AsciiCollab.SubmitStatus
migrate_AsciiCollab_SubmitStatus old =
    case old of
        Evergreen.V59.AsciiCollab.Editing ->
            Evergreen.V64.AsciiCollab.Editing

        Evergreen.V59.AsciiCollab.EditingWithError ->
            Evergreen.V64.AsciiCollab.EditingWithError

        Evergreen.V59.AsciiCollab.SendingToBackend ->
            Evergreen.V64.AsciiCollab.SendingToBackend

        Evergreen.V59.AsciiCollab.WaitingOnConfirmation ->
            Evergreen.V64.AsciiCollab.WaitingOnConfirmation


migrate_AsciiCollab_Types_Frequency :
    Evergreen.V59.AsciiCollab.Types.Frequency
    -> Evergreen.V64.AsciiCollab.Types.Frequency
migrate_AsciiCollab_Types_Frequency old =
    case old of
        Evergreen.V59.AsciiCollab.Types.Every3Hours ->
            Evergreen.V64.AsciiCollab.Types.Every3Hours

        Evergreen.V59.AsciiCollab.Types.Every12Hours ->
            Evergreen.V64.AsciiCollab.Types.Every12Hours

        Evergreen.V59.AsciiCollab.Types.Daily ->
            Evergreen.V64.AsciiCollab.Types.Daily

        Evergreen.V59.AsciiCollab.Types.Weekly ->
            Evergreen.V64.AsciiCollab.Types.Weekly

        Evergreen.V59.AsciiCollab.Types.Monthly ->
            Evergreen.V64.AsciiCollab.Types.Monthly


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V59.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V64.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = List.map migrate_AsciiCollab_Types_Change old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_AsciiCollab_Types_LocalGridChangeData :
    Evergreen.V59.AsciiCollab.Types.LocalGridChangeData
    -> Evergreen.V64.AsciiCollab.Types.LocalGridChangeData
migrate_AsciiCollab_Types_LocalGridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    }


migrate_AtChat_Message_MessageContent :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.Message.MessageContent old_userId old_channelId
    -> Evergreen.V64.AtChat.Message.MessageContent new_userId new_channelId
migrate_AtChat_Message_MessageContent migrate_userId migrate_channelId old =
    { content =
        migrate_Nonempty_Nonempty
            (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId)
            old.content
    , embeds = Array.map migrate_AtChat_Embed_Embed old.embeds
    , attachedFiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                )
                (SeqDict.toList old.attachedFiles)
            )
    }


migrate_WebViewer_Picture_Picture : Evergreen.V57.WebViewer.Picture.Picture -> Evergreen.V64.WebViewer.Picture.Picture
migrate_WebViewer_Picture_Picture old =
    { width = old.width
    , height = old.height
    , image = migrate_Image_Image old.image
    }


migrate_AtChat_LoggedInData : Evergreen.V63.AtChat.LoggedInData -> Evergreen.V64.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = migrate_AtChat_Local_Local migrate_AtChat_Protocol_LocalMsg migrate_AtChat_LocalState_LocalState old.local
    , selected = old.selected
    , thread = old.thread
    , composing = migrate_AtChat_Composing old.composing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    , calls = SeqDict.map (\_ -> migrate_AtChat_CallPeers) old.calls
    }


migrate_AtChat_LoginStep : Evergreen.V63.AtChat.LoginStep -> Evergreen.V64.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V63.AtChat.EnterEmail w3_x0 ->
            Evergreen.V64.AtChat.EnterEmail w3_x0

        Evergreen.V63.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V63.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V64.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V63.AtChat.EnterName w3_x0 ->
            Evergreen.V64.AtChat.EnterName w3_x0


migrate_Blogs_Types_Source : Evergreen.V63.Blogs.Types.Source -> Evergreen.V64.Blogs.Types.Source
migrate_Blogs_Types_Source old =
    case old of
        Evergreen.V63.Blogs.Types.Substack w3_x0 ->
            Evergreen.V64.Blogs.Types.Substack w3_x0

        Evergreen.V63.Blogs.Types.Feed w3_x0 ->
            Evergreen.V64.Blogs.Types.Feed w3_x0


migrate_Blogs_ListState : Evergreen.V63.Blogs.ListState -> Evergreen.V64.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V63.Blogs.ListLoading ->
            Evergreen.V64.Blogs.ListLoading

        Evergreen.V63.Blogs.ListLoaded ->
            Evergreen.V64.Blogs.ListLoaded

        Evergreen.V63.Blogs.ListFailed w3_x0 ->
            Evergreen.V64.Blogs.ListFailed w3_x0


migrate_Blogs_Types_Post : Evergreen.V63.Blogs.Types.Post -> Evergreen.V64.Blogs.Types.Post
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


migrate_Blogs_BodyState : Evergreen.V63.Blogs.BodyState -> Evergreen.V64.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V63.Blogs.BodyLoading ->
            Evergreen.V64.Blogs.BodyLoading

        Evergreen.V63.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V64.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V63.Blogs.BodyFailed w3_x0 ->
            Evergreen.V64.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V63.Blogs.CommentsState -> Evergreen.V64.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V63.Blogs.CommentsLoading ->
            Evergreen.V64.Blogs.CommentsLoading

        Evergreen.V63.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V64.Blogs.CommentsLoaded (List.map migrate_Blogs_Types_Comment w3_x0)

        Evergreen.V63.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V64.Blogs.CommentsUnavailable w3_x0


migrate_Blogs_SearchPart : Evergreen.V63.Blogs.SearchPart -> Evergreen.V64.Blogs.SearchPart
migrate_Blogs_SearchPart old =
    case old of
        Evergreen.V63.Blogs.SearchLoading ->
            Evergreen.V64.Blogs.SearchLoading

        Evergreen.V63.Blogs.SearchLoaded w3_x0 ->
            Evergreen.V64.Blogs.SearchLoaded (List.map migrate_Blogs_Types_Found w3_x0)

        Evergreen.V63.Blogs.SearchFailed w3_x0 ->
            Evergreen.V64.Blogs.SearchFailed w3_x0


migrate_Bluesky_PictureState : Evergreen.V63.Bluesky.PictureState -> Evergreen.V64.Bluesky.PictureState
migrate_Bluesky_PictureState old =
    case old of
        Evergreen.V63.Bluesky.PictureLoading ->
            Evergreen.V64.Bluesky.PictureLoading

        Evergreen.V63.Bluesky.PictureLoaded w3_x0 ->
            Evergreen.V64.Bluesky.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V63.Bluesky.PictureFailed ->
            Evergreen.V64.Bluesky.PictureFailed


migrate_Bluesky_Waiting : Evergreen.V63.Bluesky.Waiting -> Evergreen.V64.Bluesky.Waiting
migrate_Bluesky_Waiting old =
    case old of
        Evergreen.V63.Bluesky.NotWaiting ->
            Evergreen.V64.Bluesky.NotWaiting

        Evergreen.V63.Bluesky.WaitingForPosts w3_x0 ->
            Evergreen.V64.Bluesky.WaitingForPosts w3_x0

        Evergreen.V63.Bluesky.WaitingForMore w3_x0 ->
            Evergreen.V64.Bluesky.WaitingForMore w3_x0


migrate_Chess_Board_Layout : Evergreen.V59.Chess.Board.Layout -> Evergreen.V64.Chess.Board.Layout
migrate_Chess_Board_Layout old =
    { squareSize = old.squareSize
    , copies = old.copies
    }


migrate_Code_Types_ActionsStep : Evergreen.V63.Code.Types.ActionsStep -> Evergreen.V64.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V63.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V64.Code.Types.ChoosingAction w3_x0

        Evergreen.V63.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V64.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V63.Code.Types.Renaming ->
            Evergreen.V64.Code.Types.Renaming

        Evergreen.V63.Code.Types.WritingMigration w3_x0 w3_x1 ->
            Evergreen.V64.Code.Types.WritingMigration w3_x0 w3_x1

        Evergreen.V63.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V64.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V63.Code.Types.GitStatus -> Evergreen.V64.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V63.Code.Types.GitIdle ->
            Evergreen.V64.Code.Types.GitIdle

        Evergreen.V63.Code.Types.GitWorking w3_x0 ->
            Evergreen.V64.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V63.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V64.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V63.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V64.Code.Types.GitFailed w3_x0 w3_x1


migrate_CodeEditor_Step : Evergreen.V63.CodeEditor.Step -> Evergreen.V64.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    , shared = old.shared
    }


migrate_WebViewer_Types_Block : Evergreen.V56.WebViewer.Types.Block -> Evergreen.V64.WebViewer.Types.Block
migrate_WebViewer_Types_Block old =
    case old of
        Evergreen.V56.WebViewer.Types.TextBlock w3_x0 ->
            Evergreen.V64.WebViewer.Types.TextBlock
                ((\w3_r1 ->
                    { kind = migrate_WebViewer_Types_Kind w3_r1.kind
                    , spaceBefore = w3_r1.spaceBefore
                    , spans = List.map migrate_WebViewer_Types_Span w3_r1.spans
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.WebViewer.Types.ImageBlock w3_x0 ->
            Evergreen.V64.WebViewer.Types.ImageBlock w3_x0


migrate_Email_Job : Evergreen.V63.Email.Job -> Evergreen.V64.Email.Job
migrate_Email_Job old =
    case old of
        Evergreen.V63.Email.ListInbox ->
            Evergreen.V64.Email.ListInbox

        Evergreen.V63.Email.ListOlder ->
            Evergreen.V64.Email.ListOlder

        Evergreen.V63.Email.ReadMessage w3_x0 ->
            Evergreen.V64.Email.ReadMessage w3_x0


migrate_Email_Stage : Evergreen.V63.Email.Stage -> Evergreen.V64.Email.Stage
migrate_Email_Stage old =
    case old of
        Evergreen.V63.Email.Connecting ->
            Evergreen.V64.Email.Connecting

        Evergreen.V63.Email.WaitingForGreeting ->
            Evergreen.V64.Email.WaitingForGreeting

        Evergreen.V63.Email.LoggingIn ->
            Evergreen.V64.Email.LoggingIn

        Evergreen.V63.Email.Selecting ->
            Evergreen.V64.Email.Selecting

        Evergreen.V63.Email.Fetching ->
            Evergreen.V64.Email.Fetching


migrate_GameBoy_Machine : Evergreen.V63.GameBoy.Machine -> Evergreen.V64.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_PictureState : Evergreen.V63.GameBoy.PictureState -> Evergreen.V64.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V63.GameBoy.PictureLoading ->
            Evergreen.V64.GameBoy.PictureLoading

        Evergreen.V63.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V64.GameBoy.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V63.GameBoy.PictureFailed ->
            Evergreen.V64.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V63.GameBoy.Picture -> Evergreen.V64.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = migrate_Image_Image old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V63.GameBoy.SoundChunk -> Evergreen.V64.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = old.source
    }


migrate_Git_Types_FileChange : Evergreen.V63.Git.Types.FileChange -> Evergreen.V64.Git.Types.FileChange
migrate_Git_Types_FileChange old =
    { filename = old.filename
    , status = old.status
    , patch = old.patch
    }


migrate_HackerNews_PostPage : Evergreen.V63.HackerNews.PostPage -> Evergreen.V64.HackerNews.PostPage
migrate_HackerNews_PostPage old =
    { post = Maybe.map migrate_HackerNews_Types_Post old.post
    , text = List.map migrate_HackerNews_Types_Span old.text
    , comments = List.map migrate_HackerNews_Types_Comment old.comments
    }


migrate_HackerNews_Types_Post : Evergreen.V56.HackerNews.Types.Post -> Evergreen.V64.HackerNews.Types.Post
migrate_HackerNews_Types_Post old =
    { id = migrate_HackerNews_Types_PostId old.id
    , title = old.title
    , url = old.url
    , site = old.site
    , points = old.points
    , author = old.author
    , age = old.age
    , comments = old.comments
    }


migrate_HackerNews_MorePostsState : Evergreen.V63.HackerNews.MorePostsState -> Evergreen.V64.HackerNews.MorePostsState
migrate_HackerNews_MorePostsState old =
    case old of
        Evergreen.V63.HackerNews.MoreNotLoading ->
            Evergreen.V64.HackerNews.MoreNotLoading

        Evergreen.V63.HackerNews.MoreLoading ->
            Evergreen.V64.HackerNews.MoreLoading

        Evergreen.V63.HackerNews.MoreFailed w3_x0 ->
            Evergreen.V64.HackerNews.MoreFailed w3_x0


migrate_Install_Types_Target : Evergreen.V51.Install.Types.Target -> Evergreen.V64.Install.Types.Target
migrate_Install_Types_Target old =
    case old of
        Evergreen.V51.Install.Types.FreeSpace w3_x0 ->
            Evergreen.V64.Install.Types.FreeSpace w3_x0

        Evergreen.V51.Install.Types.InPartition w3_x0 ->
            Evergreen.V64.Install.Types.InPartition w3_x0

        Evergreen.V51.Install.Types.WholeDisk ->
            Evergreen.V64.Install.Types.WholeDisk


migrate_Install_Types_Region : Evergreen.V51.Install.Types.Region -> Evergreen.V64.Install.Types.Region
migrate_Install_Types_Region old =
    { start = old.start
    , bytes = old.bytes
    , partition = Maybe.map migrate_Install_Types_Partition old.partition
    }


migrate_Install_Types_Table : Evergreen.V51.Install.Types.Table -> Evergreen.V64.Install.Types.Table
migrate_Install_Types_Table old =
    case old of
        Evergreen.V51.Install.Types.Gpt ->
            Evergreen.V64.Install.Types.Gpt

        Evergreen.V51.Install.Types.Mbr ->
            Evergreen.V64.Install.Types.Mbr

        Evergreen.V51.Install.Types.NoTable ->
            Evergreen.V64.Install.Types.NoTable


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V63.Ui.ElementCompact -> Evergreen.V64.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V63.Ui.CompactTextInput w3_x0 ->
            Evergreen.V64.Ui.CompactTextInput
                ((\w3_r1 ->
                    { state = migrate_TextInput_Model w3_r1.state
                    , style = migrate_TextInput_Style w3_r1.style
                    , isValid = w3_r1.isValid
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V64.Ui.CompactTextInputMultiline
                ((\w3_r1 ->
                    { state = migrate_TextInputMultiline_Model w3_r1.state
                    , style = migrate_TextInputMultiline_Style w3_r1.style
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V64.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Ui.CompactText w3_x0 ->
            Evergreen.V64.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = migrate_Sprite_FontSize w3_r1.fontSize
                    , segments = List.map migrate_Sprite_Segment w3_r1.segments
                    , cachedSize = migrate_Coord_Coord w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V64.Ui.CompactButton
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

        Evergreen.V63.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V64.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V63.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V64.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V63.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V64.Ui.CompactSingle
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

        Evergreen.V63.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V64.Ui.CompactInFront
                ((\w3_r1 -> { cachedSize = migrate_Coord_Coord w3_r1.cachedSize }) w3_x0)
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V63.Ui.CompactQuads w3_x0 ->
            Evergreen.V64.Ui.CompactQuads
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , triangles = List.map migrate_Sprite_Triangle w3_r1.triangles
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Ui.CompactPicture w3_x0 ->
            Evergreen.V64.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = migrate_Coord_Coord w3_r1.size
                    , scale = w3_r1.scale
                    , image = migrate_Image_Image w3_r1.image
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Ui.CompactEmpty ->
            Evergreen.V64.Ui.CompactEmpty

        Evergreen.V63.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V64.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V63.Ui.Frame -> Evergreen.V64.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_VideoFile_VideoFile : Evergreen.V63.VideoFile.VideoFile -> Evergreen.V64.VideoFile.VideoFile
migrate_VideoFile_VideoFile old =
    case old of
        Evergreen.V63.VideoFile.VideoFile w3_x0 ->
            Evergreen.V64.VideoFile.VideoFile
                ((\w3_r1 ->
                    { id = migrate_VideoFile_FileId_FileId w3_r1.id
                    , bytes = w3_r1.bytes
                    , track = w3_r1.track
                    , audio = w3_r1.audio
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.VideoFile.InPieces w3_x0 ->
            Evergreen.V64.VideoFile.InPieces
                ((\w3_r1 ->
                    { id = migrate_VideoFile_FileId_FileId w3_r1.id
                    , track = w3_r1.track
                    , pieces = w3_r1.pieces
                    , have = Dict.map (\_ -> migrate_VideoFile_Piece) w3_r1.have
                    }
                 )
                    w3_x0
                )


migrate_MediaViewer_Videos_Download :
    Evergreen.V63.MediaViewer.Videos.Download
    -> Evergreen.V64.MediaViewer.Videos.Download
migrate_MediaViewer_Videos_Download old =
    { number = old.number
    , title = old.title
    , url = old.url
    }


migrate_Network_WifiSecurity : Evergreen.V56.Network.WifiSecurity -> Evergreen.V64.Network.WifiSecurity
migrate_Network_WifiSecurity old =
    case old of
        Evergreen.V56.Network.Open ->
            Evergreen.V64.Network.Open

        Evergreen.V56.Network.Wpa ->
            Evergreen.V64.Network.Wpa

        Evergreen.V56.Network.Enterprise ->
            Evergreen.V64.Network.Enterprise

        Evergreen.V56.Network.Wep ->
            Evergreen.V64.Network.Wep

        Evergreen.V56.Network.Wpa3 ->
            Evergreen.V64.Network.Wpa3


migrate_Network_WifiState : Evergreen.V56.Network.WifiState -> Evergreen.V64.Network.WifiState
migrate_Network_WifiState old =
    case old of
        Evergreen.V56.Network.Idle ->
            Evergreen.V64.Network.Idle

        Evergreen.V56.Network.DisconnectedByUser ->
            Evergreen.V64.Network.DisconnectedByUser

        Evergreen.V56.Network.Connecting ->
            Evergreen.V64.Network.Connecting

        Evergreen.V56.Network.Dhcp ->
            Evergreen.V64.Network.Dhcp

        Evergreen.V56.Network.Connected ->
            Evergreen.V64.Network.Connected

        Evergreen.V56.Network.Failed ->
            Evergreen.V64.Network.Failed


migrate_Network_WiredState : Evergreen.V56.Network.WiredState -> Evergreen.V64.Network.WiredState
migrate_Network_WiredState old =
    case old of
        Evergreen.V56.Network.WiredNoCable ->
            Evergreen.V64.Network.WiredNoCable

        Evergreen.V56.Network.WiredDhcp ->
            Evergreen.V64.Network.WiredDhcp

        Evergreen.V56.Network.WiredConnected ->
            Evergreen.V64.Network.WiredConnected

        Evergreen.V56.Network.WiredFailed ->
            Evergreen.V64.Network.WiredFailed


migrate_News_Types_Topic : Evergreen.V63.News.Types.Topic -> Evergreen.V64.News.Types.Topic
migrate_News_Types_Topic old =
    { heading = old.heading
    , items = List.map migrate_News_Types_Item old.items
    }


migrate_PictureZoom_Leaving : Evergreen.V63.PictureZoom.Leaving -> Evergreen.V64.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V63.PictureZoom.Placement -> Evergreen.V64.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V63.PictureZoom.State -> Evergreen.V64.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V63.PictureZoom.Fetching w3_x0 ->
            Evergreen.V64.PictureZoom.Fetching w3_x0

        Evergreen.V63.PictureZoom.Decoding w3_x0 ->
            Evergreen.V64.PictureZoom.Decoding w3_x0

        Evergreen.V63.PictureZoom.Shown w3_x0 ->
            Evergreen.V64.PictureZoom.Shown (LargeData.migrate w3_x0)

        Evergreen.V63.PictureZoom.Failed ->
            Evergreen.V64.PictureZoom.Failed


migrate_Reddit_PictureState : Evergreen.V63.Reddit.PictureState -> Evergreen.V64.Reddit.PictureState
migrate_Reddit_PictureState old =
    case old of
        Evergreen.V63.Reddit.PictureLoading ->
            Evergreen.V64.Reddit.PictureLoading

        Evergreen.V63.Reddit.PictureLoaded w3_x0 ->
            Evergreen.V64.Reddit.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V63.Reddit.PictureFailed ->
            Evergreen.V64.Reddit.PictureFailed


migrate_Reddit_Waiting : Evergreen.V63.Reddit.Waiting -> Evergreen.V64.Reddit.Waiting
migrate_Reddit_Waiting old =
    case old of
        Evergreen.V63.Reddit.NotWaiting ->
            Evergreen.V64.Reddit.NotWaiting

        Evergreen.V63.Reddit.WaitingForPosts w3_x0 ->
            Evergreen.V64.Reddit.WaitingForPosts w3_x0

        Evergreen.V63.Reddit.WaitingForMore w3_x0 ->
            Evergreen.V64.Reddit.WaitingForMore w3_x0


migrate_Reddit_Api_CommentRow : Evergreen.V63.Reddit.Api.CommentRow -> Evergreen.V64.Reddit.Api.CommentRow
migrate_Reddit_Api_CommentRow old =
    case old of
        Evergreen.V63.Reddit.Api.CommentRow w3_x0 ->
            Evergreen.V64.Reddit.Api.CommentRow (migrate_Reddit_Api_Comment w3_x0)

        Evergreen.V63.Reddit.Api.MoreReplies w3_x0 ->
            Evergreen.V64.Reddit.Api.MoreReplies w3_x0


migrate_Reddit_Api_Post : Evergreen.V63.Reddit.Api.Post -> Evergreen.V64.Reddit.Api.Post
migrate_Reddit_Api_Post old =
    { id = old.id
    , title = old.title
    , subreddit = old.subreddit
    , author = old.author
    , score = old.score
    , comments = old.comments
    , created = old.created
    , permalink = old.permalink
    , url = old.url
    , domain = old.domain
    , flair = old.flair
    , pinned = old.pinned
    , hidden = old.hidden
    , video = old.video
    , pictures = List.map migrate_Reddit_Api_Picture old.pictures
    , body = List.map migrate_WebViewer_Types_Block old.body
    }


migrate_Reddit_Api_Screen : Evergreen.V63.Reddit.Api.Screen -> Evergreen.V64.Reddit.Api.Screen
migrate_Reddit_Api_Screen old =
    case old of
        Evergreen.V63.Reddit.Api.ListingScreen w3_x0 w3_x1 ->
            Evergreen.V64.Reddit.Api.ListingScreen (migrate_Reddit_Api_Listing w3_x0) (migrate_Reddit_Api_Sort w3_x1)

        Evergreen.V63.Reddit.Api.ThreadScreen w3_x0 ->
            Evergreen.V64.Reddit.Api.ThreadScreen w3_x0


migrate_Replay_Types_Key : Evergreen.V61.Replay.Types.Key -> Evergreen.V64.Replay.Types.Key
migrate_Replay_Types_Key old =
    old


migrate_Replay_Types_Root : Evergreen.V61.Replay.Types.Root -> Evergreen.V64.Replay.Types.Root
migrate_Replay_Types_Root old =
    case old of
        Evergreen.V61.Replay.Types.UpdateRoot ->
            Evergreen.V64.Replay.Types.UpdateRoot

        Evergreen.V61.Replay.Types.DrawRoot w3_x0 ->
            Evergreen.V64.Replay.Types.DrawRoot w3_x0


migrate_SavedPictures_State : Evergreen.V57.SavedPictures.State -> Evergreen.V64.SavedPictures.State
migrate_SavedPictures_State old =
    case old of
        Evergreen.V57.SavedPictures.Fetching w3_x0 ->
            Evergreen.V64.SavedPictures.Fetching w3_x0

        Evergreen.V57.SavedPictures.Studying w3_x0 w3_x1 ->
            Evergreen.V64.SavedPictures.Studying w3_x0 w3_x1

        Evergreen.V57.SavedPictures.Saved ->
            Evergreen.V64.SavedPictures.Saved

        Evergreen.V57.SavedPictures.Failed ->
            Evergreen.V64.SavedPictures.Failed


migrate_Ui_ElementState : Evergreen.V63.Ui.ElementState -> Evergreen.V64.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V63.Ui.TextInputState w3_x0 ->
            Evergreen.V64.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V63.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V64.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V63.Ui.CodeEditorState w3_x0 ->
            Evergreen.V64.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V63.Ui.ViewportState w3_x0 ->
            Evergreen.V64.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V63.Ui.ButtonState w3_x0 ->
            Evergreen.V64.Ui.ButtonState (migrate_Button_Model w3_x0)


migrate_Blogs_Types_Site : Evergreen.V63.Blogs.Types.Site -> Evergreen.V64.Blogs.Types.Site
migrate_Blogs_Types_Site old =
    case old of
        Evergreen.V63.Blogs.Types.SubstackSite ->
            Evergreen.V64.Blogs.Types.SubstackSite

        Evergreen.V63.Blogs.Types.MediumSite ->
            Evergreen.V64.Blogs.Types.MediumSite


migrate_Calculator_Types_Key : Evergreen.V51.Calculator.Types.Key -> Evergreen.V64.Calculator.Types.Key
migrate_Calculator_Types_Key old =
    case old of
        Evergreen.V51.Calculator.Types.Digit w3_x0 ->
            Evergreen.V64.Calculator.Types.Digit w3_x0

        Evergreen.V51.Calculator.Types.Point ->
            Evergreen.V64.Calculator.Types.Point

        Evergreen.V51.Calculator.Types.Operator w3_x0 ->
            Evergreen.V64.Calculator.Types.Operator (migrate_Calculator_Types_Operator w3_x0)

        Evergreen.V51.Calculator.Types.Equals ->
            Evergreen.V64.Calculator.Types.Equals

        Evergreen.V51.Calculator.Types.Negate ->
            Evergreen.V64.Calculator.Types.Negate

        Evergreen.V51.Calculator.Types.Backspace ->
            Evergreen.V64.Calculator.Types.Backspace

        Evergreen.V51.Calculator.Types.Clear ->
            Evergreen.V64.Calculator.Types.Clear


migrate_Chess_Types_ComputerId : Evergreen.V63.Chess.Types.ComputerId -> Evergreen.V64.Chess.Types.ComputerId
migrate_Chess_Types_ComputerId old =
    case old of
        Evergreen.V63.Chess.Types.SetUp ->
            Evergreen.V64.Chess.Types.SetUp

        Evergreen.V63.Chess.Types.ChooseLevel w3_x0 ->
            Evergreen.V64.Chess.Types.ChooseLevel w3_x0

        Evergreen.V63.Chess.Types.ChooseSide w3_x0 ->
            Evergreen.V64.Chess.Types.ChooseSide w3_x0

        Evergreen.V63.Chess.Types.MinutesBox ->
            Evergreen.V64.Chess.Types.MinutesBox

        Evergreen.V63.Chess.Types.IncrementBox ->
            Evergreen.V64.Chess.Types.IncrementBox

        Evergreen.V63.Chess.Types.ToggleWraps ->
            Evergreen.V64.Chess.Types.ToggleWraps

        Evergreen.V63.Chess.Types.StartGame ->
            Evergreen.V64.Chess.Types.StartGame

        Evergreen.V63.Chess.Types.ResignGame ->
            Evergreen.V64.Chess.Types.ResignGame

        Evergreen.V63.Chess.Types.CancelResignGame ->
            Evergreen.V64.Chess.Types.CancelResignGame

        Evergreen.V63.Chess.Types.TakeBack ->
            Evergreen.V64.Chess.Types.TakeBack

        Evergreen.V63.Chess.Types.NewGame ->
            Evergreen.V64.Chess.Types.NewGame

        Evergreen.V63.Chess.Types.LeaveGame ->
            Evergreen.V64.Chess.Types.LeaveGame


migrate_Email_Types_Field : Evergreen.V63.Email.Types.Field -> Evergreen.V64.Email.Types.Field
migrate_Email_Types_Field old =
    case old of
        Evergreen.V63.Email.Types.AddressField ->
            Evergreen.V64.Email.Types.AddressField

        Evergreen.V63.Email.Types.PasswordField ->
            Evergreen.V64.Email.Types.PasswordField

        Evergreen.V63.Email.Types.ServerField ->
            Evergreen.V64.Email.Types.ServerField


migrate_GameBoy_Types_Slider : Evergreen.V63.GameBoy.Types.Slider -> Evergreen.V64.GameBoy.Types.Slider
migrate_GameBoy_Types_Slider old =
    case old of
        Evergreen.V63.GameBoy.Types.Brightness ->
            Evergreen.V64.GameBoy.Types.Brightness

        Evergreen.V63.GameBoy.Types.Contrast ->
            Evergreen.V64.GameBoy.Types.Contrast


migrate_VectorEditor_Layer : Evergreen.V60.VectorEditor.Layer -> Evergreen.V64.VectorEditor.Layer
migrate_VectorEditor_Layer old =
    { paths = List.map (List.map migrate_VectorEditor_Node) old.paths
    , color = old.color
    }


migrate_WebViewer_PageImage : Evergreen.V63.WebViewer.PageImage -> Evergreen.V64.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V63.WebViewer.Sound -> Evergreen.V64.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V63.Wikipedia.Address -> Evergreen.V64.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V63.Wikipedia.Home ->
            Evergreen.V64.Wikipedia.Home

        Evergreen.V63.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V64.Wikipedia.SearchFor w3_x0

        Evergreen.V63.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V64.Wikipedia.ArticleAt w3_x0

        Evergreen.V63.Wikipedia.RandomArticle ->
            Evergreen.V64.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V63.Wikipedia.PageState -> Evergreen.V64.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V63.Wikipedia.Loading ->
            Evergreen.V64.Wikipedia.Loading

        Evergreen.V63.Wikipedia.Results w3_x0 ->
            Evergreen.V64.Wikipedia.Results w3_x0

        Evergreen.V63.Wikipedia.Article w3_x0 ->
            Evergreen.V64.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = List.map migrate_WebViewer_Types_Block w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Wikipedia.Failed w3_x0 ->
            Evergreen.V64.Wikipedia.Failed w3_x0

        Evergreen.V63.Wikipedia.Forgotten ->
            Evergreen.V64.Wikipedia.Forgotten


migrate_WorldMap_TileState : Evergreen.V59.WorldMap.TileState -> Evergreen.V64.WorldMap.TileState
migrate_WorldMap_TileState old =
    case old of
        Evergreen.V59.WorldMap.Pending ->
            Evergreen.V64.WorldMap.Pending

        Evergreen.V59.WorldMap.Done ->
            Evergreen.V64.WorldMap.Done

        Evergreen.V59.WorldMap.Failed ->
            Evergreen.V64.WorldMap.Failed


migrate_YouTube_PictureState : Evergreen.V63.YouTube.PictureState -> Evergreen.V64.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V63.YouTube.PictureLoading ->
            Evergreen.V64.YouTube.PictureLoading

        Evergreen.V63.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V64.YouTube.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V63.YouTube.PictureFailed ->
            Evergreen.V64.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V63.YouTube.Page -> Evergreen.V64.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V63.YouTube.SubscriptionsPage ->
            Evergreen.V64.YouTube.SubscriptionsPage

        Evergreen.V63.YouTube.HistoryPage ->
            Evergreen.V64.YouTube.HistoryPage

        Evergreen.V63.YouTube.ResultsPage w3_x0 ->
            Evergreen.V64.YouTube.ResultsPage w3_x0

        Evergreen.V63.YouTube.BilibiliResultsPage w3_x0 ->
            Evergreen.V64.YouTube.BilibiliResultsPage w3_x0

        Evergreen.V63.YouTube.BilibiliPage ->
            Evergreen.V64.YouTube.BilibiliPage

        Evergreen.V63.YouTube.ChannelPage w3_x0 ->
            Evergreen.V64.YouTube.ChannelPage w3_x0

        Evergreen.V63.YouTube.WatchPage w3_x0 ->
            Evergreen.V64.YouTube.WatchPage (migrate_YouTube_Api_Video w3_x0)


migrate_YouTube_Waiting : Evergreen.V63.YouTube.Waiting -> Evergreen.V64.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V63.YouTube.NotWaiting ->
            Evergreen.V64.YouTube.NotWaiting

        Evergreen.V63.YouTube.WaitingForList w3_x0 ->
            Evergreen.V64.YouTube.WaitingForList w3_x0

        Evergreen.V63.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V64.YouTube.WaitingForMore w3_x0


migrate_YouTube_Api_Item : Evergreen.V63.YouTube.Api.Item -> Evergreen.V64.YouTube.Api.Item
migrate_YouTube_Api_Item old =
    case old of
        Evergreen.V63.YouTube.Api.VideoItem w3_x0 ->
            Evergreen.V64.YouTube.Api.VideoItem (migrate_YouTube_Api_Video w3_x0)

        Evergreen.V63.YouTube.Api.ChannelItem w3_x0 ->
            Evergreen.V64.YouTube.Api.ChannelItem (migrate_YouTube_Api_Channel w3_x0)


migrate_YouTube_Api_Age : Evergreen.V63.YouTube.Api.Age -> Evergreen.V64.YouTube.Api.Age
migrate_YouTube_Api_Age old =
    case old of
        Evergreen.V63.YouTube.Api.Ago w3_x0 ->
            Evergreen.V64.YouTube.Api.Ago w3_x0

        Evergreen.V63.YouTube.Api.At w3_x0 ->
            Evergreen.V64.YouTube.Api.At w3_x0


migrate_YouTube_Api_Info : Evergreen.V63.YouTube.Api.Info -> Evergreen.V64.YouTube.Api.Info
migrate_YouTube_Api_Info old =
    { title = old.title
    , channel = old.channel
    , channelId = old.channelId
    , thumbnail = old.thumbnail
    , description = old.description
    , views = old.views
    , seconds = old.seconds
    , formats = List.map migrate_YouTube_Api_Format old.formats
    , sound = migrate_YouTube_Api_Format old.sound
    }


migrate_YouTube_Player_Asking : Evergreen.V63.YouTube.Player.Asking -> Evergreen.V64.YouTube.Player.Asking
migrate_YouTube_Player_Asking old =
    case old of
        Evergreen.V63.YouTube.Player.AskedNothing ->
            Evergreen.V64.YouTube.Player.AskedNothing

        Evergreen.V63.YouTube.Player.HasVimeoConfig w3_x0 ->
            Evergreen.V64.YouTube.Player.HasVimeoConfig w3_x0

        Evergreen.V63.YouTube.Player.HasBilibiliVisitor w3_x0 ->
            Evergreen.V64.YouTube.Player.HasBilibiliVisitor w3_x0

        Evergreen.V63.YouTube.Player.HasBilibiliDetails w3_x0 ->
            Evergreen.V64.YouTube.Player.HasBilibiliDetails w3_x0


migrate_YouTube_Player_Stage : Evergreen.V63.YouTube.Player.Stage -> Evergreen.V64.YouTube.Player.Stage
migrate_YouTube_Player_Stage old =
    case old of
        Evergreen.V63.YouTube.Player.Starting w3_x0 ->
            Evergreen.V64.YouTube.Player.Starting w3_x0

        Evergreen.V63.YouTube.Player.Started w3_x0 ->
            Evergreen.V64.YouTube.Player.Started (migrate_Streamed_Streamed w3_x0)


migrate_YouTube_Player_Wanted : Evergreen.V63.YouTube.Player.Wanted -> Evergreen.V64.YouTube.Player.Wanted
migrate_YouTube_Player_Wanted old =
    case old of
        Evergreen.V63.YouTube.Player.InfoWanted ->
            Evergreen.V64.YouTube.Player.InfoWanted

        Evergreen.V63.YouTube.Player.StartWanted w3_x0 ->
            Evergreen.V64.YouTube.Player.StartWanted (migrate_Streamed_Track w3_x0)

        Evergreen.V63.YouTube.Player.PieceWanted w3_x0 w3_x1 ->
            Evergreen.V64.YouTube.Player.PieceWanted (migrate_Streamed_Track w3_x0) w3_x1


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V59.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V64.AsciiCollab.LocalGrid.LocalGrid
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


migrate_AsciiCollab_Types_Change : Evergreen.V59.AsciiCollab.Types.Change -> Evergreen.V64.AsciiCollab.Types.Change
migrate_AsciiCollab_Types_Change old =
    case old of
        Evergreen.V59.AsciiCollab.Types.LocalChange w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.LocalChange (migrate_AsciiCollab_Types_LocalChange w3_x0)

        Evergreen.V59.AsciiCollab.Types.ServerChange w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.ServerChange (migrate_AsciiCollab_Types_ServerChange w3_x0)

        Evergreen.V59.AsciiCollab.Types.ClientChange w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.ClientChange (migrate_AsciiCollab_Types_ClientChange w3_x0)


migrate_AsciiCollab_Types_Ascii : Evergreen.V59.AsciiCollab.Types.Ascii -> Evergreen.V64.AsciiCollab.Types.Ascii
migrate_AsciiCollab_Types_Ascii old =
    case old of
        Evergreen.V59.AsciiCollab.Types.Ascii w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.Ascii w3_x0


migrate_AsciiCollab_Types_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V59.AsciiCollab.Types.Nonempty old_a
    -> Evergreen.V64.AsciiCollab.Types.Nonempty new_a
migrate_AsciiCollab_Types_Nonempty migrate_a old =
    case old of
        Evergreen.V59.AsciiCollab.Types.Nonempty w3_x0 w3_x1 ->
            Evergreen.V64.AsciiCollab.Types.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_AtChat_Embed_Embed : Evergreen.V59.AtChat.Embed.Embed -> Evergreen.V64.AtChat.Embed.Embed
migrate_AtChat_Embed_Embed old =
    case old of
        Evergreen.V59.AtChat.Embed.EmbedLoading ->
            Evergreen.V64.AtChat.Embed.EmbedLoading

        Evergreen.V59.AtChat.Embed.EmbedLoaded w3_x0 ->
            Evergreen.V64.AtChat.Embed.EmbedLoaded (migrate_AtChat_Embed_EmbedData w3_x0)


migrate_AtChat_FileStatus_Attachment :
    Evergreen.V59.AtChat.FileStatus.Attachment
    -> Evergreen.V64.AtChat.FileStatus.Attachment
migrate_AtChat_FileStatus_Attachment old =
    case old of
        Evergreen.V59.AtChat.FileStatus.Stored w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.Stored (migrate_AtChat_FileStatus_FileData w3_x0)

        Evergreen.V59.AtChat.FileStatus.PeerToPeer w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.PeerToPeer (migrate_AtChat_FileStatus_PeerToPeerFile w3_x0)


migrate_AtChat_Id_Id : Evergreen.V59.AtChat.Id.Id old_a -> Evergreen.V59.AtChat.Id.Id new_a
migrate_AtChat_Id_Id old =
    case old of
        Evergreen.V59.AtChat.Id.Id w3_x0 ->
            Evergreen.V59.AtChat.Id.Id w3_x0


migrate_AtChat_RichText_RichText :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.RichText.RichText old_userId old_channelId
    -> Evergreen.V64.AtChat.RichText.RichText new_userId new_channelId
migrate_AtChat_RichText_RichText migrate_userId migrate_channelId old =
    case old of
        Evergreen.V59.AtChat.RichText.UserMention w3_x0 ->
            Evergreen.V64.AtChat.RichText.UserMention (migrate_userId w3_x0)

        Evergreen.V59.AtChat.RichText.ChannelMention w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.RichText.ChannelMention (migrate_channelId w3_x0) w3_x1

        Evergreen.V59.AtChat.RichText.NormalText w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.RichText.NormalText w3_x0 w3_x1

        Evergreen.V59.AtChat.RichText.Bold w3_x0 ->
            Evergreen.V64.AtChat.RichText.Bold
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V59.AtChat.RichText.Italic w3_x0 ->
            Evergreen.V64.AtChat.RichText.Italic
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V59.AtChat.RichText.Underline w3_x0 ->
            Evergreen.V64.AtChat.RichText.Underline
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V59.AtChat.RichText.Strikethrough w3_x0 ->
            Evergreen.V64.AtChat.RichText.Strikethrough
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V59.AtChat.RichText.Spoiler w3_x0 ->
            Evergreen.V64.AtChat.RichText.Spoiler
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x0)

        Evergreen.V59.AtChat.RichText.BlockQuote w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.RichText.BlockQuote
                (migrate_AtChat_RichText_HasLeadingLineBreak w3_x0)
                (List.map (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x1)

        Evergreen.V59.AtChat.RichText.Heading w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.RichText.Heading
                (migrate_AtChat_RichText_HeadingLevel w3_x0)
                (migrate_AtChat_RichText_HasLeadingLineBreak w3_x1)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId) w3_x2)

        Evergreen.V59.AtChat.RichText.Hyperlink w3_x0 ->
            Evergreen.V64.AtChat.RichText.Hyperlink w3_x0

        Evergreen.V59.AtChat.RichText.MarkdownLink w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.RichText.MarkdownLink w3_x0 w3_x1

        Evergreen.V59.AtChat.RichText.InlineCode w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.RichText.InlineCode w3_x0 w3_x1

        Evergreen.V59.AtChat.RichText.CodeBlock w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.RichText.CodeBlock (migrate_AtChat_RichText_Language w3_x0) w3_x1

        Evergreen.V59.AtChat.RichText.AttachedFile w3_x0 ->
            Evergreen.V64.AtChat.RichText.AttachedFile (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.RichText.EscapedChar w3_x0 ->
            Evergreen.V64.AtChat.RichText.EscapedChar (migrate_AtChat_RichText_EscapedChar w3_x0)

        Evergreen.V59.AtChat.RichText.Sticker w3_x0 ->
            Evergreen.V64.AtChat.RichText.Sticker w3_x0

        Evergreen.V59.AtChat.RichText.CustomEmoji w3_x0 ->
            Evergreen.V64.AtChat.RichText.CustomEmoji w3_x0

        Evergreen.V59.AtChat.RichText.BulletPoint w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.RichText.BulletPoint
                (migrate_AtChat_RichText_HasLeadingLineBreak w3_x0)
                (migrate_Nonempty_Nonempty
                    (List.map (migrate_AtChat_RichText_RichText migrate_userId migrate_channelId))
                    w3_x1
                )

        Evergreen.V59.AtChat.RichText.Timestamp w3_x0 ->
            Evergreen.V64.AtChat.RichText.Timestamp w3_x0


migrate_Nonempty_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V59.Nonempty.Nonempty old_a
    -> Evergreen.V59.Nonempty.Nonempty new_a
migrate_Nonempty_Nonempty migrate_a old =
    case old of
        Evergreen.V59.Nonempty.Nonempty w3_x0 w3_x1 ->
            Evergreen.V59.Nonempty.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_Image_Image : Evergreen.V57.Image.Image -> Evergreen.V64.Image.Image
migrate_Image_Image old =
    { across = old.across
    , chunks = Array.map migrate_Image_Chunk old.chunks
    }


migrate_AtChat_Attachment : Evergreen.V63.AtChat.Attachment -> Evergreen.V64.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_CallPeers : Evergreen.V63.AtChat.CallPeers -> Evergreen.V64.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_AtChat_Composing : Evergreen.V63.AtChat.Composing -> Evergreen.V64.AtChat.Composing
migrate_AtChat_Composing old =
    case old of
        Evergreen.V63.AtChat.NewMessage ->
            Evergreen.V64.AtChat.NewMessage

        Evergreen.V63.AtChat.ReplyingTo w3_x0 ->
            Evergreen.V64.AtChat.ReplyingTo w3_x0

        Evergreen.V63.AtChat.Editing w3_x0 ->
            Evergreen.V64.AtChat.Editing w3_x0

        Evergreen.V63.AtChat.ConfirmingDelete w3_x0 ->
            Evergreen.V64.AtChat.ConfirmingDelete w3_x0


migrate_AtChat_Local_Local :
    (old_msg -> new_msg)
    -> (old_model -> new_model)
    -> Evergreen.V59.AtChat.Local.Local old_msg old_model
    -> Evergreen.V59.AtChat.Local.Local new_msg new_model
migrate_AtChat_Local_Local migrate_msg migrate_model old =
    case old of
        Evergreen.V59.AtChat.Local.Local w3_x0 ->
            Evergreen.V59.AtChat.Local.Local
                ((\w3_r1 ->
                    { localMsgs =
                        Dict.map
                            (\_ -> \w3_r3 -> { createdAt = w3_r3.createdAt, msg = migrate_msg w3_r3.msg })
                            w3_r1.localMsgs
                    , localModel = migrate_model w3_r1.localModel
                    , serverModel = migrate_model w3_r1.serverModel
                    , counter = w3_r1.counter
                    }
                 )
                    w3_x0
                )


migrate_AtChat_LocalState_LocalState :
    Evergreen.V59.AtChat.LocalState.LocalState
    -> Evergreen.V64.AtChat.LocalState.LocalState
migrate_AtChat_LocalState_LocalState old =
    { adminData = migrate_AtChat_LocalState_AdminStatus old.adminData
    , guilds = SeqDict.map (\_ -> migrate_AtChat_LocalState_FrontendGuild) old.guilds
    , discordGuilds = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordFrontendGuild) old.discordGuilds
    , dmChannels = SeqDict.map (\_ -> migrate_AtChat_DmChannel_FrontendDmChannel) old.dmChannels
    , discordDmChannels = SeqDict.map (\_ -> migrate_AtChat_DmChannel_DiscordFrontendDmChannel) old.discordDmChannels
    , slackWorkspaces = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendWorkspace) old.slackWorkspaces
    , slackDmChannels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendDmChannel) old.slackDmChannels
    , joinGuildError = Maybe.map migrate_AtChat_LocalState_JoinGuildError old.joinGuildError
    , localUser = migrate_AtChat_User_LocalUser old.localUser
    , otherSessions = SeqDict.map (\_ -> migrate_AtChat_UserSession_FrontendUserSession) old.otherSessions
    , publicVapidKey = old.publicVapidKey
    , textEditor = old.textEditor
    }


migrate_AtChat_Protocol_LocalMsg : Evergreen.V59.AtChat.Protocol.LocalMsg -> Evergreen.V64.AtChat.Protocol.LocalMsg
migrate_AtChat_Protocol_LocalMsg old =
    case old of
        Evergreen.V59.AtChat.Protocol.LocalChange w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.LocalChange w3_x0 (migrate_AtChat_Protocol_LocalChange w3_x1)

        Evergreen.V59.AtChat.Protocol.ServerChange w3_x0 ->
            Evergreen.V64.AtChat.Protocol.ServerChange (migrate_AtChat_Protocol_ServerChange w3_x0)


migrate_Blogs_Content : Evergreen.V63.Blogs.Content -> Evergreen.V64.Blogs.Content
migrate_Blogs_Content old =
    { blocks = List.map migrate_WebViewer_Types_Block old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Blogs_Types_Comment : Evergreen.V63.Blogs.Types.Comment -> Evergreen.V64.Blogs.Types.Comment
migrate_Blogs_Types_Comment old =
    case old of
        Evergreen.V63.Blogs.Types.Comment w3_x0 ->
            Evergreen.V64.Blogs.Types.Comment
                ((\w3_r1 ->
                    { index = w3_r1.index
                    , author = w3_r1.author
                    , date = w3_r1.date
                    , likes = w3_r1.likes
                    , content = List.map migrate_WebViewer_Types_Span w3_r1.content
                    , children = List.map migrate_Blogs_Types_Comment w3_r1.children
                    , descendants = w3_r1.descendants
                    , isExpanded = w3_r1.isExpanded
                    , indentsReplies = w3_r1.indentsReplies
                    }
                 )
                    w3_x0
                )


migrate_Blogs_Types_Found : Evergreen.V63.Blogs.Types.Found -> Evergreen.V64.Blogs.Types.Found
migrate_Blogs_Types_Found old =
    { title = old.title
    , source = migrate_Blogs_Types_Source old.source
    , about = old.about
    }


migrate_Code_Types_GitWork : Evergreen.V63.Code.Types.GitWork -> Evergreen.V64.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = old.base
    , branch = old.branch
    , modules = old.modules
    , removed = old.removed
    , files = old.files
    , blobs = old.blobs
    }


migrate_CodeEditor_Change : Evergreen.V63.CodeEditor.Change -> Evergreen.V64.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V63.CodeEditor.Selection -> Evergreen.V64.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_WebViewer_Types_Kind : Evergreen.V56.WebViewer.Types.Kind -> Evergreen.V64.WebViewer.Types.Kind
migrate_WebViewer_Types_Kind old =
    case old of
        Evergreen.V56.WebViewer.Types.Paragraph ->
            Evergreen.V64.WebViewer.Types.Paragraph

        Evergreen.V56.WebViewer.Types.BigHeading ->
            Evergreen.V64.WebViewer.Types.BigHeading

        Evergreen.V56.WebViewer.Types.Heading ->
            Evergreen.V64.WebViewer.Types.Heading

        Evergreen.V56.WebViewer.Types.Preformatted ->
            Evergreen.V64.WebViewer.Types.Preformatted


migrate_WebViewer_Types_Span : Evergreen.V56.WebViewer.Types.Span -> Evergreen.V64.WebViewer.Types.Span
migrate_WebViewer_Types_Span old =
    { text = old.text
    , style = migrate_WebViewer_Types_Style old.style
    , link = old.link
    }


migrate_HackerNews_Types_Comment : Evergreen.V56.HackerNews.Types.Comment -> Evergreen.V64.HackerNews.Types.Comment
migrate_HackerNews_Types_Comment old =
    case old of
        Evergreen.V56.HackerNews.Types.Comment w3_x0 ->
            Evergreen.V64.HackerNews.Types.Comment
                ((\w3_r1 ->
                    { index = w3_r1.index
                    , author = w3_r1.author
                    , date = w3_r1.date
                    , grey = w3_r1.grey
                    , content = List.map migrate_HackerNews_Types_Span w3_r1.content
                    , children = List.map migrate_HackerNews_Types_Comment w3_r1.children
                    , descendants = w3_r1.descendants
                    , isExpanded = w3_r1.isExpanded
                    }
                 )
                    w3_x0
                )


migrate_HackerNews_Types_Span : Evergreen.V56.HackerNews.Types.Span -> Evergreen.V64.HackerNews.Types.Span
migrate_HackerNews_Types_Span old =
    { text = old.text
    , link = old.link
    , isItalic = old.isItalic
    }


migrate_Install_Types_Partition : Evergreen.V51.Install.Types.Partition -> Evergreen.V64.Install.Types.Partition
migrate_Install_Types_Partition old =
    { number = old.number
    , name = old.name
    , contents = migrate_Install_Types_Contents old.contents
    }


migrate_Button_Model : Evergreen.V59.Button.Model -> Evergreen.V64.Button.Model
migrate_Button_Model old =
    { buttonDown = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Coord_Coord w3_t2_1 )) old.buttonDown
    }


migrate_CodeEditor_Model : Evergreen.V63.CodeEditor.Model -> Evergreen.V64.CodeEditor.Model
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


migrate_CodeEditor_Style : Evergreen.V63.CodeEditor.Style -> Evergreen.V64.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V63.CodeEditor.Underlines -> Evergreen.V64.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Sprite_FontSize : Evergreen.V63.Sprite.FontSize -> Evergreen.V64.Sprite.FontSize
migrate_Sprite_FontSize old =
    case old of
        Evergreen.V63.Sprite.Small ->
            Evergreen.V64.Sprite.Small

        Evergreen.V63.Sprite.Big ->
            Evergreen.V64.Sprite.Big


migrate_Sprite_Sampling : Evergreen.V63.Sprite.Sampling -> Evergreen.V64.Sprite.Sampling
migrate_Sprite_Sampling old =
    case old of
        Evergreen.V63.Sprite.Nearest ->
            Evergreen.V64.Sprite.Nearest

        Evergreen.V63.Sprite.Linear ->
            Evergreen.V64.Sprite.Linear


migrate_Sprite_Segment : Evergreen.V63.Sprite.Segment -> Evergreen.V64.Sprite.Segment
migrate_Sprite_Segment old =
    { text = old.text
    , color = old.color
    , font = migrate_Sprite_Font old.font
    , decorations = List.map migrate_Sprite_Decoration old.decorations
    , link = old.link
    }


migrate_Sprite_Triangle : Evergreen.V63.Sprite.Triangle old_units -> Evergreen.V64.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V63.Sprite.Triangle w3_x0 ->
            Evergreen.V64.Sprite.Triangle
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


migrate_TextInput_Model : Evergreen.V63.TextInput.Model -> Evergreen.V64.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInput_Style : Evergreen.V63.TextInput.Style -> Evergreen.V64.TextInput.Style
migrate_TextInput_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , masked = old.masked
    }


migrate_TextInputMultiline_Model : Evergreen.V63.TextInputMultiline.Model -> Evergreen.V64.TextInputMultiline.Model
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


migrate_TextInputMultiline_Style : Evergreen.V63.TextInputMultiline.Style -> Evergreen.V64.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_NodeId : Evergreen.V63.Ui.NodeId -> Evergreen.V64.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V63.Ui.Padding -> Evergreen.V64.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V63.Ui.RowColumn -> Evergreen.V64.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = migrate_Coord_Coord old.cachedSize
    }


migrate_Ui_Style : Evergreen.V63.Ui.Style -> Evergreen.V64.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V63.Ui.NoBorderOrFill ->
            Evergreen.V64.Ui.NoBorderOrFill

        Evergreen.V63.Ui.BorderOnly w3_x0 ->
            Evergreen.V64.Ui.BorderOnly w3_x0

        Evergreen.V63.Ui.FillOnly w3_x0 ->
            Evergreen.V64.Ui.FillOnly w3_x0

        Evergreen.V63.Ui.BorderAndFill w3_x0 ->
            Evergreen.V64.Ui.BorderAndFill w3_x0

        Evergreen.V63.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V64.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V63.Ui.ViewportModel -> Evergreen.V64.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_VideoFile_Piece : Evergreen.V63.VideoFile.Piece -> Evergreen.V64.VideoFile.Piece
migrate_VideoFile_Piece old =
    { bytes = old.bytes
    , pictures = old.pictures
    }


migrate_News_Types_Item : Evergreen.V63.News.Types.Item -> Evergreen.V64.News.Types.Item
migrate_News_Types_Item old =
    case old of
        Evergreen.V63.News.Types.Item w3_x0 ->
            Evergreen.V64.News.Types.Item
                ((\w3_r1 ->
                    { content = List.map migrate_News_Types_Inline w3_r1.content
                    , children = List.map migrate_News_Types_Item w3_r1.children
                    }
                 )
                    w3_x0
                )


migrate_Reddit_Api_Comment : Evergreen.V63.Reddit.Api.Comment -> Evergreen.V64.Reddit.Api.Comment
migrate_Reddit_Api_Comment old =
    { id = old.id
    , author = old.author
    , score = old.score
    , created = old.created
    , depth = old.depth
    , pinned = old.pinned
    , body = List.map migrate_WebViewer_Types_Block old.body
    }


migrate_Reddit_Api_Picture : Evergreen.V63.Reddit.Api.Picture -> Evergreen.V64.Reddit.Api.Picture
migrate_Reddit_Api_Picture old =
    { url = old.url
    , width = old.width
    , height = old.height
    }


migrate_Reddit_Api_Listing : Evergreen.V63.Reddit.Api.Listing -> Evergreen.V64.Reddit.Api.Listing
migrate_Reddit_Api_Listing old =
    case old of
        Evergreen.V63.Reddit.Api.Home ->
            Evergreen.V64.Reddit.Api.Home

        Evergreen.V63.Reddit.Api.Popular ->
            Evergreen.V64.Reddit.Api.Popular

        Evergreen.V63.Reddit.Api.Subreddit w3_x0 ->
            Evergreen.V64.Reddit.Api.Subreddit w3_x0


migrate_Reddit_Api_Sort : Evergreen.V63.Reddit.Api.Sort -> Evergreen.V64.Reddit.Api.Sort
migrate_Reddit_Api_Sort old =
    case old of
        Evergreen.V63.Reddit.Api.Hot ->
            Evergreen.V64.Reddit.Api.Hot

        Evergreen.V63.Reddit.Api.New ->
            Evergreen.V64.Reddit.Api.New

        Evergreen.V63.Reddit.Api.Top ->
            Evergreen.V64.Reddit.Api.Top


migrate_VectorEditor_Node : Evergreen.V60.VectorEditor.Node -> Evergreen.V64.VectorEditor.Node
migrate_VectorEditor_Node old =
    { position = old.position
    , handlePrevious = old.handlePrevious
    , handleNext = old.handleNext
    }


migrate_WebViewer_ImageState : Evergreen.V63.WebViewer.ImageState -> Evergreen.V64.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V63.WebViewer.ImageLoading ->
            Evergreen.V64.WebViewer.ImageLoading

        Evergreen.V63.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V64.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V63.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V64.WebViewer.ImageFailed w3_x0


migrate_YouTube_Api_Format : Evergreen.V63.YouTube.Api.Format -> Evergreen.V64.YouTube.Api.Format
migrate_YouTube_Api_Format old =
    { lines = old.lines
    , framesPerSecond = old.framesPerSecond
    , source = migrate_YouTube_Api_Source old.source
    }


migrate_Streamed_Streamed : Evergreen.V63.Streamed.Streamed -> Evergreen.V64.Streamed.Streamed
migrate_Streamed_Streamed old =
    case old of
        Evergreen.V63.Streamed.Streamed w3_x0 ->
            Evergreen.V64.Streamed.Streamed
                ((\w3_r1 -> { video = migrate_VideoFile_VideoFile w3_r1.video, sound = w3_r1.sound }) w3_x0)


migrate_Streamed_Track : Evergreen.V63.Streamed.Track -> Evergreen.V64.Streamed.Track
migrate_Streamed_Track old =
    case old of
        Evergreen.V63.Streamed.Pictures ->
            Evergreen.V64.Streamed.Pictures

        Evergreen.V63.Streamed.Sound ->
            Evergreen.V64.Streamed.Sound


migrate_AsciiCollab_Types_Bounds :
    Evergreen.V59.AsciiCollab.Types.Bounds old_unit
    -> Evergreen.V64.AsciiCollab.Types.Bounds new_unit
migrate_AsciiCollab_Types_Bounds old =
    case old of
        Evergreen.V59.AsciiCollab.Types.Bounds w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.Bounds
                ((\w3_r1 -> { min = migrate_Coord_Coord w3_r1.min, max = migrate_Coord_Coord w3_r1.max }) w3_x0)


migrate_AsciiCollab_Types_Grid : Evergreen.V59.AsciiCollab.Types.Grid -> Evergreen.V64.AsciiCollab.Types.Grid
migrate_AsciiCollab_Types_Grid old =
    case old of
        Evergreen.V59.AsciiCollab.Types.Grid w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.Grid (Dict.map (\_ -> migrate_AsciiCollab_Types_Cell) w3_x0)


migrate_AsciiCollab_Types_ClientChange :
    Evergreen.V59.AsciiCollab.Types.ClientChange
    -> Evergreen.V64.AsciiCollab.Types.ClientChange
migrate_AsciiCollab_Types_ClientChange old =
    case old of
        Evergreen.V59.AsciiCollab.Types.ViewBoundsChange w3_x0 w3_x1 ->
            Evergreen.V64.AsciiCollab.Types.ViewBoundsChange
                (migrate_AsciiCollab_Types_Bounds w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_AsciiCollab_Types_Cell w3_t2_1 ))
                    w3_x1
                )


migrate_AsciiCollab_Types_ServerChange :
    Evergreen.V59.AsciiCollab.Types.ServerChange
    -> Evergreen.V64.AsciiCollab.Types.ServerChange
migrate_AsciiCollab_Types_ServerChange old =
    case old of
        Evergreen.V59.AsciiCollab.Types.ServerGridChange w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.ServerGridChange (migrate_AsciiCollab_Types_GridChangeData w3_x0)

        Evergreen.V59.AsciiCollab.Types.ServerUndoPoint w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.ServerUndoPoint
                ((\w3_r1 -> { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, undoPoints = w3_r1.undoPoints })
                    w3_x0
                )

        Evergreen.V59.AsciiCollab.Types.ServerToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.ServerToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AtChat_Embed_EmbedData : Evergreen.V59.AtChat.Embed.EmbedData -> Evergreen.V64.AtChat.Embed.EmbedData
migrate_AtChat_Embed_EmbedData old =
    { title = old.title
    , image = Maybe.map migrate_AtChat_Embed_EmbedImageData old.image
    , description = old.description
    , createdAt = old.createdAt
    }


migrate_AtChat_FileStatus_FileData :
    Evergreen.V59.AtChat.FileStatus.FileData
    -> Evergreen.V64.AtChat.FileStatus.FileData
migrate_AtChat_FileStatus_FileData old =
    { fileName = old.fileName
    , fileSize = old.fileSize
    , metadata = Maybe.map migrate_AtChat_FileStatus_FileMetadata old.metadata
    , contentType = migrate_AtChat_FileStatus_ContentType old.contentType
    , fileHash = migrate_AtChat_FileStatus_FileHash old.fileHash
    , isEncrypted = migrate_AtChat_FileStatus_IsEncrypted old.isEncrypted
    }


migrate_AtChat_FileStatus_PeerToPeerFile :
    Evergreen.V59.AtChat.FileStatus.PeerToPeerFile
    -> Evergreen.V64.AtChat.FileStatus.PeerToPeerFile
migrate_AtChat_FileStatus_PeerToPeerFile old =
    { fileName = old.fileName
    , fileSize = old.fileSize
    , contentType = migrate_AtChat_FileStatus_ContentType old.contentType
    , peerToPeerId = migrate_AtChat_FileStatus_PeerToPeerId old.peerToPeerId
    }


migrate_AtChat_RichText_EscapedChar :
    Evergreen.V59.AtChat.RichText.EscapedChar
    -> Evergreen.V64.AtChat.RichText.EscapedChar
migrate_AtChat_RichText_EscapedChar old =
    case old of
        Evergreen.V59.AtChat.RichText.EscapedSquareBracket ->
            Evergreen.V64.AtChat.RichText.EscapedSquareBracket

        Evergreen.V59.AtChat.RichText.EscapedBackslash ->
            Evergreen.V64.AtChat.RichText.EscapedBackslash

        Evergreen.V59.AtChat.RichText.EscapedBacktick ->
            Evergreen.V64.AtChat.RichText.EscapedBacktick

        Evergreen.V59.AtChat.RichText.EscapedAtSymbol ->
            Evergreen.V64.AtChat.RichText.EscapedAtSymbol

        Evergreen.V59.AtChat.RichText.EscapedBold ->
            Evergreen.V64.AtChat.RichText.EscapedBold

        Evergreen.V59.AtChat.RichText.EscapedItalic ->
            Evergreen.V64.AtChat.RichText.EscapedItalic

        Evergreen.V59.AtChat.RichText.EscapedStrikethrough ->
            Evergreen.V64.AtChat.RichText.EscapedStrikethrough

        Evergreen.V59.AtChat.RichText.EscapedSpoilered ->
            Evergreen.V64.AtChat.RichText.EscapedSpoilered


migrate_AtChat_RichText_HasLeadingLineBreak :
    Evergreen.V59.AtChat.RichText.HasLeadingLineBreak
    -> Evergreen.V64.AtChat.RichText.HasLeadingLineBreak
migrate_AtChat_RichText_HasLeadingLineBreak old =
    case old of
        Evergreen.V59.AtChat.RichText.HasLeadingLineBreak ->
            Evergreen.V64.AtChat.RichText.HasLeadingLineBreak

        Evergreen.V59.AtChat.RichText.NoLeadingLineBreak ->
            Evergreen.V64.AtChat.RichText.NoLeadingLineBreak


migrate_AtChat_RichText_HeadingLevel :
    Evergreen.V59.AtChat.RichText.HeadingLevel
    -> Evergreen.V64.AtChat.RichText.HeadingLevel
migrate_AtChat_RichText_HeadingLevel old =
    case old of
        Evergreen.V59.AtChat.RichText.H1 ->
            Evergreen.V64.AtChat.RichText.H1

        Evergreen.V59.AtChat.RichText.H2 ->
            Evergreen.V64.AtChat.RichText.H2

        Evergreen.V59.AtChat.RichText.H3 ->
            Evergreen.V64.AtChat.RichText.H3

        Evergreen.V59.AtChat.RichText.Small ->
            Evergreen.V64.AtChat.RichText.Small


migrate_AtChat_RichText_Language : Evergreen.V59.AtChat.RichText.Language -> Evergreen.V64.AtChat.RichText.Language
migrate_AtChat_RichText_Language old =
    case old of
        Evergreen.V59.AtChat.RichText.Language w3_x0 ->
            Evergreen.V64.AtChat.RichText.Language w3_x0

        Evergreen.V59.AtChat.RichText.NoLanguage ->
            Evergreen.V64.AtChat.RichText.NoLanguage


migrate_Image_Chunk : Evergreen.V57.Image.Chunk -> Evergreen.V64.Image.Chunk
migrate_Image_Chunk old =
    { hash = old.hash
    , pixels = old.pixels
    }


migrate_AtChat_UploadState : Evergreen.V63.AtChat.UploadState -> Evergreen.V64.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V63.AtChat.Encrypting ->
            Evergreen.V64.AtChat.Encrypting

        Evergreen.V63.AtChat.Uploading ->
            Evergreen.V64.AtChat.Uploading

        Evergreen.V63.AtChat.Uploaded w3_x0 ->
            Evergreen.V64.AtChat.Uploaded (migrate_AtChat_FileStatus_FileHash w3_x0)

        Evergreen.V63.AtChat.UploadFailed w3_x0 ->
            Evergreen.V64.AtChat.UploadFailed w3_x0


migrate_AtChat_DmChannel_DiscordFrontendDmChannel :
    Evergreen.V59.AtChat.DmChannel.DiscordFrontendDmChannel
    -> Evergreen.V64.AtChat.DmChannel.DiscordFrontendDmChannel
migrate_AtChat_DmChannel_DiscordFrontendDmChannel old =
    { messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , lastTypedAt = old.lastTypedAt
    , members = old.members
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    }


migrate_AtChat_DmChannel_FrontendDmChannel :
    Evergreen.V59.AtChat.DmChannel.FrontendDmChannel
    -> Evergreen.V64.AtChat.DmChannel.FrontendDmChannel
migrate_AtChat_DmChannel_FrontendDmChannel old =
    { messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , lastTypedAt = old.lastTypedAt
    , threads = SeqDict.map (\_ -> migrate_AtChat_Thread_FrontendThread) old.threads
    , games = SeqDict.map (\_ -> migrate_AtChat_Game_MatchData) old.games
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    , e2ee = migrate_AtChat_DmChannel_E2eeStatus old.e2ee
    }


migrate_AtChat_LocalState_AdminStatus :
    Evergreen.V59.AtChat.LocalState.AdminStatus
    -> Evergreen.V64.AtChat.LocalState.AdminStatus
migrate_AtChat_LocalState_AdminStatus old =
    case old of
        Evergreen.V59.AtChat.LocalState.IsAdmin w3_x0 ->
            Evergreen.V64.AtChat.LocalState.IsAdmin (migrate_AtChat_LocalState_AdminData w3_x0)

        Evergreen.V59.AtChat.LocalState.IsAdminButDataNotLoaded ->
            Evergreen.V64.AtChat.LocalState.IsAdminButDataNotLoaded

        Evergreen.V59.AtChat.LocalState.IsNotAdmin ->
            Evergreen.V64.AtChat.LocalState.IsNotAdmin


migrate_AtChat_LocalState_DiscordFrontendGuild :
    Evergreen.V59.AtChat.LocalState.DiscordFrontendGuild
    -> Evergreen.V64.AtChat.LocalState.DiscordFrontendGuild
migrate_AtChat_LocalState_DiscordFrontendGuild old =
    { name = old.name
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordFrontendChannel) old.channels
    , categories = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordCategory) old.categories
    , membersAndOwner = old.membersAndOwner
    , stickers = old.stickers
    , customEmojis = old.customEmojis
    , roles = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) old.roles
    , lastTypedAt = SeqDict.map (\_ -> migrate_AtChat_Thread_LastTypedAt identity) old.lastTypedAt
    }


migrate_AtChat_LocalState_FrontendGuild :
    Evergreen.V59.AtChat.LocalState.FrontendGuild
    -> Evergreen.V64.AtChat.LocalState.FrontendGuild
migrate_AtChat_LocalState_FrontendGuild old =
    { createdAt = old.createdAt
    , createdBy = old.createdBy
    , name = old.name
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_FrontendChannel) old.channels
    , membersAndOwner =
        migrate_AtChat_MembersAndOwner_MembersAndOwner
            identity
            migrate_AtChat_LocalState_GuildMember
            old.membersAndOwner
    , invites = old.invites
    , lastTypedAt = SeqDict.map (\_ -> migrate_AtChat_Thread_LastTypedAt identity) old.lastTypedAt
    }


migrate_AtChat_LocalState_JoinGuildError :
    Evergreen.V59.AtChat.LocalState.JoinGuildError
    -> Evergreen.V64.AtChat.LocalState.JoinGuildError
migrate_AtChat_LocalState_JoinGuildError old =
    case old of
        Evergreen.V59.AtChat.LocalState.AlreadyJoined ->
            Evergreen.V64.AtChat.LocalState.AlreadyJoined

        Evergreen.V59.AtChat.LocalState.InviteIsInvalid ->
            Evergreen.V64.AtChat.LocalState.InviteIsInvalid

        Evergreen.V59.AtChat.LocalState.YouAreBanned ->
            Evergreen.V64.AtChat.LocalState.YouAreBanned


migrate_AtChat_LocalState_SlackFrontendDmChannel :
    Evergreen.V59.AtChat.LocalState.SlackFrontendDmChannel
    -> Evergreen.V64.AtChat.LocalState.SlackFrontendDmChannel
migrate_AtChat_LocalState_SlackFrontendDmChannel old =
    { teamId = old.teamId
    , members = old.members
    , messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , threads = SeqDict.map (\_ -> migrate_AtChat_Thread_SlackFrontendThread) old.threads
    }


migrate_AtChat_LocalState_SlackFrontendWorkspace :
    Evergreen.V59.AtChat.LocalState.SlackFrontendWorkspace
    -> Evergreen.V64.AtChat.LocalState.SlackFrontendWorkspace
migrate_AtChat_LocalState_SlackFrontendWorkspace old =
    { name = old.name
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendChannel) old.channels
    , customEmojis = old.customEmojis
    }


migrate_AtChat_User_LocalUser : Evergreen.V59.AtChat.User.LocalUser -> Evergreen.V64.AtChat.User.LocalUser
migrate_AtChat_User_LocalUser old =
    { session = migrate_AtChat_UserSession_UserSession old.session
    , currentlyViewing = migrate_AtChat_UserSession_Viewing old.currentlyViewing
    , user = migrate_AtChat_User_FrontendCurrentUser old.user
    , otherUsers = SeqDict.map (\_ -> migrate_AtChat_User_FrontendUser) old.otherUsers
    , discordUsers = migrate_AtChat_LinkedAndOtherDiscordUsers_LinkedAndOtherDiscordUsers old.discordUsers
    , slackUsers = SeqDict.map (\_ -> migrate_AtChat_UserSession_SlackFrontendUser) old.slackUsers
    , linkedSlackUsers = old.linkedSlackUsers
    , slackUsersNeedingAuth = old.slackUsersNeedingAuth
    , timezone = old.timezone
    , userAgent = old.userAgent
    , stickers = SeqDict.map (\_ -> migrate_AtChat_Sticker_StickerData) old.stickers
    , customEmojis = SeqDict.map (\_ -> migrate_AtChat_CustomEmoji_CustomEmojiData) old.customEmojis
    }


migrate_AtChat_UserSession_FrontendUserSession :
    Evergreen.V59.AtChat.UserSession.FrontendUserSession
    -> Evergreen.V64.AtChat.UserSession.FrontendUserSession
migrate_AtChat_UserSession_FrontendUserSession old =
    { notificationMode = migrate_AtChat_UserSession_NotificationMode old.notificationMode
    , currentlyViewing = SeqDict.map (\_ -> migrate_AtChat_UserSession_Viewing) old.currentlyViewing
    , userAgent = old.userAgent
    , lastActiveAt = old.lastActiveAt
    }


migrate_AtChat_Protocol_LocalChange :
    Evergreen.V59.AtChat.Protocol.LocalChange
    -> Evergreen.V64.AtChat.Protocol.LocalChange
migrate_AtChat_Protocol_LocalChange old =
    case old of
        Evergreen.V59.AtChat.Protocol.Local_Invalid ->
            Evergreen.V64.AtChat.Protocol.Local_Invalid

        Evergreen.V59.AtChat.Protocol.Local_Admin w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_Admin (migrate_AtChat_Pages_Admin_AdminChange w3_x0)

        Evergreen.V59.AtChat.Protocol.Local_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V64.AtChat.Protocol.Local_SendMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                (migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_x4)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x5)
                    )
                )
                w3_x6

        Evergreen.V59.AtChat.Protocol.Local_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Local_Discord_SendMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V59.AtChat.Protocol.Local_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Local_Slack_SendMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V59.AtChat.Protocol.Local_Slack_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Local_Slack_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V59.AtChat.Protocol.Local_Slack_UnlinkUser w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_Slack_UnlinkUser w3_x0

        Evergreen.V59.AtChat.Protocol.Local_Slack_ReloadUser w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_Slack_ReloadUser w3_x0

        Evergreen.V59.AtChat.Protocol.Local_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_NewChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Local_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_EditChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Local_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_DeleteChannel w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_EditGuildName w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_DeleteGuild w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_DeleteGuild w3_x0

        Evergreen.V59.AtChat.Protocol.Local_LeaveGuild w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_LeaveGuild w3_x0

        Evergreen.V59.AtChat.Protocol.Local_NewInviteLink w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_NewInviteLink
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x2)

        Evergreen.V59.AtChat.Protocol.Local_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_DeleteInviteLink w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_BanMember w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_BanMember w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_NewGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_NewGuild
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x2)

        Evergreen.V59.AtChat.Protocol.Local_MemberTyping w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_MemberTyping w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_AddReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_AddReactionEmoji w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_RemoveReactionEmoji w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Local_SendEditMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V59.AtChat.Protocol.Local_Discord_SendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V64.AtChat.Protocol.Local_Discord_SendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V59.AtChat.Protocol.Local_Discord_SendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Local_Discord_SendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V59.AtChat.Protocol.Local_MemberEditTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_MemberEditTyping w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_SetLastViewed w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_SetLastViewed w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_DeleteMessage w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_CurrentlyViewing w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_CurrentlyViewing w3_x0 (migrate_AtChat_SetViewing_SetViewing w3_x1)

        Evergreen.V59.AtChat.Protocol.Local_SetName w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetName w3_x0

        Evergreen.V59.AtChat.Protocol.Local_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_LoadChannelMessages
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x2)

        Evergreen.V59.AtChat.Protocol.Local_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_LoadThreadMessages
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x3
                )

        Evergreen.V59.AtChat.Protocol.Local_Slack_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_Slack_LoadChannelMessages
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Local_Slack_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_Slack_LoadThreadMessages
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x3
                )

        Evergreen.V59.AtChat.Protocol.Local_Discord_LoadChannelMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_Discord_LoadChannelMessages
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Local_Discord_LoadThreadMessages w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_Discord_LoadThreadMessages
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x3
                )

        Evergreen.V59.AtChat.Protocol.Local_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_SetGuildNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V59.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_SetDiscordGuildNotificationLevel
                w3_x0
                w3_x1
                (migrate_AtChat_User_NotificationLevel w3_x2)

        Evergreen.V59.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_SetSlackWorkspaceNotificationLevel
                w3_x0
                w3_x1
                (migrate_AtChat_User_NotificationLevel w3_x2)

        Evergreen.V59.AtChat.Protocol.Local_SetNotificationMode w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetNotificationMode (migrate_AtChat_UserSession_NotificationMode w3_x0)

        Evergreen.V59.AtChat.Protocol.Local_ExpandUserOptionSection w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_ExpandUserOptionSection
                (migrate_AtChat_UserSession_UserOptionSection w3_x0)
                w3_x1

        Evergreen.V59.AtChat.Protocol.Local_CollapseUserOptionSection w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_CollapseUserOptionSection
                (migrate_AtChat_UserSession_UserOptionSection w3_x0)

        Evergreen.V59.AtChat.Protocol.Local_SetSheepGameQuestions w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetSheepGameQuestions
                (migrate_AtChat_IdArray_IdArray migrate_AtChat_UserSession_SheepGameQuestion w3_x0)

        Evergreen.V59.AtChat.Protocol.Local_SetEmailNotifications w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetEmailNotifications (migrate_AtChat_User_EmailNotifications w3_x0)

        Evergreen.V59.AtChat.Protocol.Local_SetEmbedVisibility w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetEmbedVisibility (migrate_AtChat_User_EmbedVisibility w3_x0)

        Evergreen.V59.AtChat.Protocol.Local_SetDeletedMessageVisibility w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetDeletedMessageVisibility
                (migrate_AtChat_User_DeletedMessageVisibility w3_x0)

        Evergreen.V59.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_ScheduleAccountDeletion w3_x0

        Evergreen.V59.AtChat.Protocol.Local_CancelAccountDeletion ->
            Evergreen.V64.AtChat.Protocol.Local_CancelAccountDeletion

        Evergreen.V59.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_RegisterPushSubscription w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_TextEditor w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_TextEditor w3_x0

        Evergreen.V59.AtChat.Protocol.Local_UnlinkDiscordUser w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_UnlinkDiscordUser w3_x0

        Evergreen.V59.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_StartReloadingDiscordUser w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_LinkDiscordAcknowledgementIsChecked w3_x0

        Evergreen.V59.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_LinkSlackAcknowledgementIsChecked w3_x0

        Evergreen.V59.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_SetDomainWhitelist w3_x0 (migrate_AtChat_RichText_Domain w3_x1)

        Evergreen.V59.AtChat.Protocol.Local_SetEmojiSkinTone w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetEmojiSkinTone w3_x0

        Evergreen.V59.AtChat.Protocol.Local_SetUserColor w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetUserColor w3_x0

        Evergreen.V59.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_AddCustomEmojisAndStickersToUser w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_VoiceChatChange w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_VoiceChatChange w3_x0

        Evergreen.V59.AtChat.Protocol.Local_Game w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_Game w3_x0 (migrate_AtChat_Game_LocalChange w3_x1)

        Evergreen.V59.AtChat.Protocol.Local_Drawing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_Drawing
                w3_x0
                (migrate_AtChat_Drawing_AnchorType w3_x1)
                (migrate_AtChat_Drawing_LocalChange w3_x2)

        Evergreen.V59.AtChat.Protocol.Local_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteChannel w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Local_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Local_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V59.AtChat.Protocol.Local_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteGuild w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Local_SetMuteDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordGuild w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_SetMuteSlackWorkspace w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackWorkspace w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Local_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V59.AtChat.Protocol.Local_SetMuteDiscordDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteDiscordDm w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_SetMuteSlackDm w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackDm w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Local_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Local_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Local_RequestE2ee w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_RequestE2ee w3_x0

        Evergreen.V59.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator w3_x0

        Evergreen.V59.AtChat.Protocol.Local_DeclineE2eeRequest w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_DeclineE2eeRequest w3_x0

        Evergreen.V59.AtChat.Protocol.Local_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_SetPublicKey
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Protocol_ChannelDataToEncrypt))
                    w3_x1
                )

        Evergreen.V59.AtChat.Protocol.Local_EncryptOldMessages w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_EncryptOldMessages
                w3_x0
                (List.map
                    (\( w3_t2_0, w3_t2_1, w3_t2_2 ) ->
                        ( w3_t2_0
                        , SeqSet.fromList (List.map migrate_AtChat_FileStatus_FileHash (SeqSet.toList w3_t2_1))
                        , migrate_AtChat_Encryption_EncryptedData w3_t2_2
                        )
                    )
                    w3_x1
                )

        Evergreen.V59.AtChat.Protocol.Local_DisableE2ee w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Local_DisableE2ee
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Protocol_ChannelDataToDecrypt w3_x1)

        Evergreen.V59.AtChat.Protocol.Local_DecryptOldMessages w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_DecryptOldMessages
                w3_x0
                w3_x1
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) ->
                        ( w3_t2_0, migrate_AtChat_Message_MessageContent identity identity w3_t2_1 )
                    )
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetE2eeRisksAccepted w3_x0

        Evergreen.V59.AtChat.Protocol.Local_SetGuildOrder w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Local_SetGuildOrder w3_x0

        Evergreen.V59.AtChat.Protocol.Local_AcceptE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Local_AcceptE2ee
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Protocol_ChannelDataToEncrypt))
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Local_SendEncryptedMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Local_SendEncryptedMessage
                w3_x0
                w3_x1
                (SeqSet.fromList (List.map migrate_AtChat_FileStatus_FileHash (SeqSet.toList w3_x2)))
                (migrate_AtChat_Encryption_EncryptedData w3_x3)
                w3_x4
                (migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_x5)

        Evergreen.V59.AtChat.Protocol.Local_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Local_SendEncryptedEditMessage
                w3_x0
                w3_x1
                w3_x2
                (SeqSet.fromList (List.map migrate_AtChat_FileStatus_FileHash (SeqSet.toList w3_x3)))
                (migrate_AtChat_Encryption_EncryptedData w3_x4)


migrate_AtChat_Protocol_ServerChange :
    Evergreen.V59.AtChat.Protocol.ServerChange
    -> Evergreen.V64.AtChat.Protocol.ServerChange
migrate_AtChat_Protocol_ServerChange old =
    case old of
        Evergreen.V59.AtChat.Protocol.Server_SendMessage w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_SendMessage
                ((\w3_r1 ->
                    { senderId = w3_r1.senderId
                    , sender = migrate_AtChat_User_FrontendUser w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , guildOrDmId = w3_r1.guildOrDmId
                    , content =
                        migrate_Nonempty_Nonempty
                            (migrate_AtChat_RichText_RichText identity identity)
                            w3_r1.content
                    , threadRoute = migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_r1.threadRoute
                    , attachedFiles =
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_Id_Id w3_p2_k, migrate_AtChat_FileStatus_Attachment w3_p2_v )
                                )
                                (SeqDict.toList w3_r1.attachedFiles)
                            )
                    , stickers = SeqDict.map (\_ -> migrate_AtChat_Sticker_StickerData) w3_r1.stickers
                    , repliedToData = migrate_AtChat_Protocol_RepliedToData w3_r1.repliedToData
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.AtChat.Protocol.Server_Slack_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_SendMessage
                w3_x0
                w3_x1
                w3_x2
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x3)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x4)
                    )
                )
                (Maybe.map (migrate_AtChat_Message_Message identity identity) w3_x5)

        Evergreen.V59.AtChat.Protocol.Server_Slack_EditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_EditMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x4)

        Evergreen.V59.AtChat.Protocol.Server_Slack_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_DeleteMessage w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_Slack_UnlinkUser w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_UnlinkUser w3_x0

        Evergreen.V59.AtChat.Protocol.Server_Slack_UserLoaded w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_UserLoaded
                w3_x0
                (migrate_AtChat_UserSession_SlackFrontendUser w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_Slack_WorkspaceRenamed w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_WorkspaceRenamed w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_Slack_ChannelRenamed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_ChannelRenamed w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_Slack_NeedsAuthAgain w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_NeedsAuthAgain w3_x0

        Evergreen.V59.AtChat.Protocol.Server_Slack_GotMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_GotMessageEmbed
                w3_x0
                w3_x1
                ((\( w3_t1_0, w3_t1_1 ) ->
                    ( w3_t1_0, Result.mapError identity (Result.map migrate_AtChat_Embed_EmbedData w3_t1_1) )
                 )
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Server_Slack_LinkedUserLoaded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_LinkedUserLoaded
                w3_x0
                w3_x1
                ((\w3_r1 ->
                    { workspaces = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendWorkspace) w3_r1.workspaces
                    , dmChannels = SeqDict.map (\_ -> migrate_AtChat_LocalState_SlackFrontendDmChannel) w3_r1.dmChannels
                    , users = SeqDict.map (\_ -> migrate_AtChat_UserSession_SlackFrontendUser) w3_r1.users
                    , customEmojis = SeqDict.map (\_ -> migrate_AtChat_CustomEmoji_CustomEmojiData) w3_r1.customEmojis
                    , markNewDmsAsViewed = w3_r1.markNewDmsAsViewed
                    }
                 )
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Server_Slack_CustomEmojisLoaded w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_CustomEmojisLoaded
                (SeqDict.map (\_ -> migrate_AtChat_CustomEmoji_CustomEmojiData) w3_x0)

        Evergreen.V59.AtChat.Protocol.Server_Slack_CustomEmojiAdded w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_CustomEmojiAdded
                w3_x0
                w3_x1
                (migrate_AtChat_CustomEmoji_CustomEmojiData w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_Slack_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_Slack_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_Slack_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_Discord_SendMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V64.AtChat.Protocol.Server_Discord_SendMessage
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_DiscordFrontendUser w3_x2)
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x3)
                w3_x4
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x5)
                    )
                )
                (SeqDict.map (\_ -> migrate_AtChat_Sticker_StickerData) w3_x6)

        Evergreen.V59.AtChat.Protocol.Server_NewChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_NewChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_ImportedChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_ImportedChannel
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_FrontendChannel w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_EditChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_EditChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_DeleteChannel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DeleteChannel w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_EditGuildName w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_EditGuildName w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DeleteGuild w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_DeleteGuild w3_x0

        Evergreen.V59.AtChat.Protocol.Server_NewInviteLink w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_NewInviteLink w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_DeleteInviteLink w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DeleteInviteLink w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_MemberJoined w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_MemberJoined w3_x0 w3_x1 w3_x2 (migrate_AtChat_User_FrontendUser w3_x3)

        Evergreen.V59.AtChat.Protocol.Server_MemberLeft w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_MemberLeft w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_YouJoinedGuildByInvite w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_YouJoinedGuildByInvite
                (Result.mapError
                    migrate_AtChat_LocalState_JoinGuildError
                    (Result.map
                        (\w3_r2 ->
                            { guildId = w3_r2.guildId
                            , guild = migrate_AtChat_LocalState_FrontendGuild w3_r2.guild
                            , owner = migrate_AtChat_User_FrontendUser w3_r2.owner
                            , members = SeqDict.map (\_ -> migrate_AtChat_User_FrontendUser) w3_r2.members
                            }
                        )
                        w3_x0
                    )
                )

        Evergreen.V59.AtChat.Protocol.Server_MemberTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_MemberTyping w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_DiscordGuildMemberTyping w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordGuildMemberTyping w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V59.AtChat.Protocol.Server_DiscordDmMemberTyping w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordDmMemberTyping w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_AddReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_CallRecordingStarted w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_CallRecordingStarted w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_CallRecordingUploadProgress w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_CallRecordingUploadProgress
                w3_x0
                w3_x1
                (migrate_AtChat_Message_CallRecordingFile identity w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_CallRecordingUploadFinished w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_CallRecordingUploadFinished w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_CallRecordingZipBuilt w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_CallRecordingZipBuilt
                w3_x0
                w3_x1
                (migrate_AtChat_Message_CallRecordingZip w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_RemoveReactionEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordAddReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V59.AtChat.Protocol.Server_DiscordAddReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordAddReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordRemoveReactionGuildEmoji w3_x0 w3_x1 w3_x2 w3_x3 w3_x4

        Evergreen.V59.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordRemoveReactionDmEmoji w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_SendEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Server_SendEditMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x4)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x5)
                    )
                )

        Evergreen.V59.AtChat.Protocol.Server_DiscordSendEditGuildMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordSendEditGuildMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                w3_x4
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x5)
                (migrate_AtChat_Message_ChangeAttachments w3_x6)

        Evergreen.V59.AtChat.Protocol.Server_DiscordSendEditDmMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordSendEditDmMessage
                w3_x0
                w3_x1
                w3_x2
                (migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) w3_x3)
                (migrate_AtChat_Message_ChangeAttachments w3_x4)

        Evergreen.V59.AtChat.Protocol.Server_MemberEditTyping w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_MemberEditTyping w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_DeleteMessage w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DeleteMessage w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DiscordDeleteGuildMessage w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordDeleteGuildMessage w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_DiscordForumPostDeleted w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordForumPostDeleted w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_DiscordDeleteDmMessage w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordDeleteDmMessage w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetName w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetName w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetUserColor w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetUserColor w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetUserIcon w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetUserIcon w3_x0 (Maybe.map migrate_AtChat_FileStatus_FileHash w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_SetGuildIcon w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetGuildIcon w3_x0 (Maybe.map migrate_AtChat_FileStatus_FileHash w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_PushNotificationsReset w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_PushNotificationsReset w3_x0

        Evergreen.V59.AtChat.Protocol.Server_SetGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetGuildNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetDiscordGuildNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetSlackWorkspaceNotificationLevel
                w3_x0
                (migrate_AtChat_User_NotificationLevel w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_PushNotificationFailed w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_NewSession w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_NewSession w3_x0 (migrate_AtChat_UserSession_FrontendUserSession w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_LoggedOut w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_LoggedOut w3_x0

        Evergreen.V59.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_CurrentlyViewing w3_x0 w3_x1 (migrate_AtChat_UserSession_Viewing w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_ClientDisconnected w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_TextEditor w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_TextEditor w3_x0

        Evergreen.V59.AtChat.Protocol.Server_LinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_LinkDiscordUser
                w3_x0
                (migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_UnlinkDiscordUser w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_UnlinkDiscordUser w3_x0

        Evergreen.V59.AtChat.Protocol.Server_DiscordChannelCreated w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 w3_x7 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordChannelCreated w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 w3_x7

        Evergreen.V59.AtChat.Protocol.Server_DiscordDmChannelCreated w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordDmChannelCreated w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordDmChannelRecipientRemoved w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DiscordNeedsAuthAgain w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordNeedsAuthAgain w3_x0

        Evergreen.V59.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordUserLoadingDataIsDone
                w3_x0
                (Result.mapError
                    identity
                    (Result.map
                        (\w3_r2 ->
                            { discordGuilds =
                                SeqDict.map
                                    (\_ -> migrate_AtChat_LocalState_DiscordFrontendGuild)
                                    w3_r2.discordGuilds
                            , discordDms =
                                SeqDict.map
                                    (\_ -> migrate_AtChat_DmChannel_DiscordFrontendDmChannel)
                                    w3_r2.discordDms
                            , discordUsers =
                                SeqDict.map
                                    (\_ -> migrate_AtChat_UserSession_DiscordFrontendUser)
                                    w3_r2.discordUsers
                            , markEverythingAsViewed = w3_r2.markEverythingAsViewed
                            }
                        )
                        w3_x1
                    )
                )

        Evergreen.V59.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_StartReloadingDiscordUser w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_LoadingDiscordChannelChanged w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_LoadingDiscordChannelChanged
                w3_x0
                (Maybe.map (migrate_AtChat_LocalState_LoadingDiscordChannel identity) w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_LoadAdminData w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_LoadAdminData (migrate_AtChat_Pages_Admin_InitAdminData w3_x0)

        Evergreen.V59.AtChat.Protocol.Server_NewLog w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_NewLog w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_BackupGenerated w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_BackupGenerated (migrate_AtChat_LocalState_LastBackup w3_x0)

        Evergreen.V59.AtChat.Protocol.Server_GotGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_GotGuildMessageEmbed
                w3_x0
                w3_x1
                w3_x2
                ((\( w3_t1_0, w3_t1_1 ) ->
                    ( w3_t1_0, Result.mapError identity (Result.map migrate_AtChat_Embed_EmbedData w3_t1_1) )
                 )
                    w3_x3
                )

        Evergreen.V59.AtChat.Protocol.Server_GotDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_GotDmMessageEmbed
                w3_x0
                w3_x1
                ((\( w3_t1_0, w3_t1_1 ) ->
                    ( w3_t1_0, Result.mapError identity (Result.map migrate_AtChat_Embed_EmbedData w3_t1_1) )
                 )
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_GotDiscordGuildMessageEmbed
                w3_x0
                w3_x1
                w3_x2
                ((\( w3_t1_0, w3_t1_1 ) ->
                    ( w3_t1_0, Result.mapError identity (Result.map migrate_AtChat_Embed_EmbedData w3_t1_1) )
                 )
                    w3_x3
                )

        Evergreen.V59.AtChat.Protocol.Server_GotDiscordDmMessageEmbed w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_GotDiscordDmMessageEmbed
                w3_x0
                w3_x1
                ((\( w3_t1_0, w3_t1_1 ) ->
                    ( w3_t1_0, Result.mapError identity (Result.map migrate_AtChat_Embed_EmbedData w3_t1_1) )
                 )
                    w3_x2
                )

        Evergreen.V59.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordGuildJoinedOrCreated
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordFrontendGuild w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordGuildLeftOrDeleted w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DiscordUpdateChannel w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateChannel w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 w3_x6

        Evergreen.V59.AtChat.Protocol.Server_DiscordChannelDeleted w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordChannelDeleted w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DiscordUpdateCategory w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateCategory
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordCategory w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_DiscordCategoryDeleted w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordCategoryDeleted w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DiscordUpdateGuild w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateGuild
                w3_x0
                w3_x1
                (Maybe.map migrate_AtChat_FileStatus_FileHash w3_x2)
                (SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) w3_x3)

        Evergreen.V59.AtChat.Protocol.Server_DiscordUpdateRole w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateRole
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_DiscordRole w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordUpdateGuildCustomEmojis w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_UpdateDiscordMembers w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_UpdateDiscordMembers w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_DiscordGuildMemberJoined w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordGuildMemberJoined w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5

        Evergreen.V59.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_LinkedDiscordUserStickersLoaded
                (SeqDict.map (\_ -> migrate_AtChat_Sticker_StickerData) w3_x0)

        Evergreen.V59.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_LinkedDiscordUserCustomEmojisLoaded
                (SeqDict.map (\_ -> migrate_AtChat_CustomEmoji_CustomEmojiData) w3_x0)

        Evergreen.V59.AtChat.Protocol.Server_VoiceChatChange w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_VoiceChatChange w3_x0

        Evergreen.V59.AtChat.Protocol.Server_Game w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_Game w3_x0 w3_x1 (migrate_AtChat_Game_LocalChange w3_x2)

        Evergreen.V59.AtChat.Protocol.Server_Drawing w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_Drawing
                w3_x0
                w3_x1
                (migrate_AtChat_Drawing_AnchorType w3_x2)
                (migrate_AtChat_Drawing_LocalChange w3_x3)

        Evergreen.V59.AtChat.Protocol.Server_SetMuteChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteChannel w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordChannel w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_SetMuteGuild w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteGuild w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetGuildOrder w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_SetGuildOrder w3_x0

        Evergreen.V59.AtChat.Protocol.Server_SetMuteDiscordGuild w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordGuild w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetMuteSlackWorkspace w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackWorkspace w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetMuteSlackChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackChannel w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackThread w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Protocol.Server_SetMuteDiscordDm w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteDiscordDm w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetMuteSlackDm w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackDm w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_SetMuteSlackDmThread w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Protocol.Server_DiscordAvatarsLoaded w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_DiscordAvatarsLoaded
                w3_x0
                (migrate_AtChat_UserSession_DiscordFrontendUser w3_x1)

        Evergreen.V59.AtChat.Protocol.Server_E2eeRequested w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_E2eeRequested w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_E2eeRequestCancelled w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_E2eeRequestCancelled w3_x0

        Evergreen.V59.AtChat.Protocol.Server_E2eeRequestDeclined w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_E2eeRequestDeclined w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_E2eeAccepted w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_E2eeAccepted w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SetPublicKey w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Protocol.Server_SetPublicKey w3_x0 w3_x1

        Evergreen.V59.AtChat.Protocol.Server_SendEncryptedMessage w3_x0 ->
            Evergreen.V64.AtChat.Protocol.Server_SendEncryptedMessage
                ((\w3_r1 ->
                    { senderId = w3_r1.senderId
                    , sender = migrate_AtChat_User_FrontendUser w3_r1.sender
                    , sentAt = w3_r1.sentAt
                    , id = w3_r1.id
                    , content = migrate_AtChat_Encryption_EncryptedData w3_r1.content
                    , threadRoute = migrate_AtChat_Message_ThreadRouteWithRepliedTo w3_r1.threadRoute
                    , fileHashes =
                        SeqSet.fromList
                            (List.map migrate_AtChat_FileStatus_FileHash (SeqSet.toList w3_r1.fileHashes))
                    , repliedToData = migrate_AtChat_Protocol_RepliedToData w3_r1.repliedToData
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.AtChat.Protocol.Server_SendEncryptedEditMessage w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 w3_x5 ->
            Evergreen.V64.AtChat.Protocol.Server_SendEncryptedEditMessage
                w3_x0
                w3_x1
                w3_x2
                w3_x3
                (SeqSet.fromList (List.map migrate_AtChat_FileStatus_FileHash (SeqSet.toList w3_x4)))
                (migrate_AtChat_Encryption_EncryptedData w3_x5)

        Evergreen.V59.AtChat.Protocol.Server_DisableE2ee w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Protocol.Server_DisableE2ee w3_x0 w3_x1 w3_x2


migrate_Code_Types_GitStep : Evergreen.V63.Code.Types.GitStep -> Evergreen.V64.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V63.Code.Types.GettingBase ->
            Evergreen.V64.Code.Types.GettingBase

        Evergreen.V63.Code.Types.SendingFile w3_x0 ->
            Evergreen.V64.Code.Types.SendingFile w3_x0

        Evergreen.V63.Code.Types.MakingTree ->
            Evergreen.V64.Code.Types.MakingTree

        Evergreen.V63.Code.Types.MakingCommit ->
            Evergreen.V64.Code.Types.MakingCommit

        Evergreen.V63.Code.Types.Pushing w3_x0 ->
            Evergreen.V64.Code.Types.Pushing w3_x0

        Evergreen.V63.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V64.Code.Types.MakingBranch w3_x0 w3_x1


migrate_WebViewer_Types_Style : Evergreen.V56.WebViewer.Types.Style -> Evergreen.V64.WebViewer.Types.Style
migrate_WebViewer_Types_Style old =
    case old of
        Evergreen.V56.WebViewer.Types.Plain ->
            Evergreen.V64.WebViewer.Types.Plain

        Evergreen.V56.WebViewer.Types.Bold ->
            Evergreen.V64.WebViewer.Types.Bold

        Evergreen.V56.WebViewer.Types.Italic ->
            Evergreen.V64.WebViewer.Types.Italic

        Evergreen.V56.WebViewer.Types.BoldItalic ->
            Evergreen.V64.WebViewer.Types.BoldItalic

        Evergreen.V56.WebViewer.Types.Code ->
            Evergreen.V64.WebViewer.Types.Code


migrate_Install_Types_Contents : Evergreen.V51.Install.Types.Contents -> Evergreen.V64.Install.Types.Contents
migrate_Install_Types_Contents old =
    case old of
        Evergreen.V51.Install.Types.EfiSystem ->
            Evergreen.V64.Install.Types.EfiSystem

        Evergreen.V51.Install.Types.Ntfs ->
            Evergreen.V64.Install.Types.Ntfs

        Evergreen.V51.Install.Types.BitLocker ->
            Evergreen.V64.Install.Types.BitLocker

        Evergreen.V51.Install.Types.Ext4 ->
            Evergreen.V64.Install.Types.Ext4

        Evergreen.V51.Install.Types.Btrfs ->
            Evergreen.V64.Install.Types.Btrfs

        Evergreen.V51.Install.Types.Fat ->
            Evergreen.V64.Install.Types.Fat

        Evergreen.V51.Install.Types.Swap ->
            Evergreen.V64.Install.Types.Swap

        Evergreen.V51.Install.Types.Luks ->
            Evergreen.V64.Install.Types.Luks

        Evergreen.V51.Install.Types.MicrosoftReserved ->
            Evergreen.V64.Install.Types.MicrosoftReserved

        Evergreen.V51.Install.Types.WindowsRecovery ->
            Evergreen.V64.Install.Types.WindowsRecovery

        Evergreen.V51.Install.Types.ElmOsData ->
            Evergreen.V64.Install.Types.ElmOsData

        Evergreen.V51.Install.Types.ElmOsTools ->
            Evergreen.V64.Install.Types.ElmOsTools

        Evergreen.V51.Install.Types.Empty ->
            Evergreen.V64.Install.Types.Empty

        Evergreen.V51.Install.Types.Other ->
            Evergreen.V64.Install.Types.Other


migrate_CodeEditor_Changes : Evergreen.V63.CodeEditor.Changes -> Evergreen.V64.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_TextInput_Click : Evergreen.V63.TextInput.Click -> Evergreen.V64.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_Sprite_Decoration : Evergreen.V63.Sprite.Decoration -> Evergreen.V64.Sprite.Decoration
migrate_Sprite_Decoration old =
    case old of
        Evergreen.V63.Sprite.Underline ->
            Evergreen.V64.Sprite.Underline

        Evergreen.V63.Sprite.Strikethrough ->
            Evergreen.V64.Sprite.Strikethrough


migrate_Sprite_Font : Evergreen.V63.Sprite.Font -> Evergreen.V64.Sprite.Font
migrate_Sprite_Font old =
    case old of
        Evergreen.V63.Sprite.Sans w3_x0 ->
            Evergreen.V64.Sprite.Sans (migrate_Sprite_Style w3_x0)

        Evergreen.V63.Sprite.Mono ->
            Evergreen.V64.Sprite.Mono


migrate_Sprite_Tile : Evergreen.V63.Sprite.Tile -> Evergreen.V64.Sprite.Tile
migrate_Sprite_Tile old =
    { left = old.left
    , top = old.top
    , width = old.width
    , height = old.height
    , edge = migrate_Sprite_TileEdge old.edge
    }


migrate_Sprite_UvSpace : Evergreen.V63.Sprite.UvSpace -> Evergreen.V64.Sprite.UvSpace
migrate_Sprite_UvSpace old =
    case old of
        Evergreen.V63.Sprite.AtlasPixels ->
            Evergreen.V64.Sprite.AtlasPixels

        Evergreen.V63.Sprite.InSprite w3_x0 ->
            Evergreen.V64.Sprite.InSprite w3_x0

        Evergreen.V63.Sprite.InChunk w3_x0 ->
            Evergreen.V64.Sprite.InChunk (migrate_Image_Chunk w3_x0)

        Evergreen.V63.Sprite.InEmoji w3_x0 ->
            Evergreen.V64.Sprite.InEmoji w3_x0

        Evergreen.V63.Sprite.InGlyph w3_x0 ->
            Evergreen.V64.Sprite.InGlyph w3_x0

        Evergreen.V63.Sprite.InVideo w3_x0 ->
            Evergreen.V64.Sprite.InVideo
                ((\w3_r1 ->
                    { video = migrate_VideoFile_FileId_FileId w3_r1.video
                    , time = Quantity.unsafe (Quantity.unwrap w3_r1.time)
                    }
                 )
                    w3_x0
                )

        Evergreen.V63.Sprite.InPlacedVideo w3_x0 ->
            Evergreen.V64.Sprite.InPlacedVideo w3_x0


migrate_Sprite_Vertex : Evergreen.V63.Sprite.Vertex -> Evergreen.V64.Sprite.Vertex
migrate_Sprite_Vertex old =
    { x = old.x
    , y = old.y
    , u = old.u
    , v = old.v
    }


migrate_TextInput_State : Evergreen.V63.TextInput.State -> Evergreen.V64.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_News_Types_Inline : Evergreen.V63.News.Types.Inline -> Evergreen.V64.News.Types.Inline
migrate_News_Types_Inline old =
    case old of
        Evergreen.V63.News.Types.Text w3_x0 ->
            Evergreen.V64.News.Types.Text w3_x0

        Evergreen.V63.News.Types.WikiLink w3_x0 ->
            Evergreen.V64.News.Types.WikiLink w3_x0

        Evergreen.V63.News.Types.ExternalLink w3_x0 ->
            Evergreen.V64.News.Types.ExternalLink w3_x0

        Evergreen.V63.News.Types.Toggle w3_x0 ->
            Evergreen.V64.News.Types.Toggle (migrate_News_Types_Emphasis w3_x0)


migrate_WebViewer_Picture : Evergreen.V63.WebViewer.Picture -> Evergreen.V64.WebViewer.Picture
migrate_WebViewer_Picture old =
    migrate_WebViewer_Picture_Picture old


migrate_YouTube_Api_Source : Evergreen.V63.YouTube.Api.Source -> Evergreen.V64.YouTube.Api.Source
migrate_YouTube_Api_Source old =
    case old of
        Evergreen.V63.YouTube.Api.OneFile w3_x0 ->
            Evergreen.V64.YouTube.Api.OneFile w3_x0

        Evergreen.V63.YouTube.Api.Segmented w3_x0 ->
            Evergreen.V64.YouTube.Api.Segmented w3_x0


migrate_AsciiCollab_Types_Cell : Evergreen.V59.AsciiCollab.Types.Cell -> Evergreen.V64.AsciiCollab.Types.Cell
migrate_AsciiCollab_Types_Cell old =
    case old of
        Evergreen.V59.AsciiCollab.Types.Cell w3_x0 ->
            Evergreen.V64.AsciiCollab.Types.Cell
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
    Evergreen.V59.AsciiCollab.Types.GridChangeData
    -> Evergreen.V64.AsciiCollab.Types.GridChangeData
migrate_AsciiCollab_Types_GridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    , userId = migrate_AsciiCollab_Types_UserId old.userId
    }


migrate_AtChat_Embed_EmbedImageData :
    Evergreen.V59.AtChat.Embed.EmbedImageData
    -> Evergreen.V64.AtChat.Embed.EmbedImageData
migrate_AtChat_Embed_EmbedImageData old =
    { url = old.url
    , imageSize = migrate_Coord_Coord old.imageSize
    , format = Maybe.map migrate_AtChat_Embed_EmbedImageFormat old.format
    }


migrate_AtChat_FileStatus_ContentType :
    Evergreen.V59.AtChat.FileStatus.ContentType
    -> Evergreen.V64.AtChat.FileStatus.ContentType
migrate_AtChat_FileStatus_ContentType old =
    case old of
        Evergreen.V59.AtChat.FileStatus.ContentType w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.ContentType w3_x0


migrate_AtChat_FileStatus_FileHash :
    Evergreen.V59.AtChat.FileStatus.FileHash
    -> Evergreen.V64.AtChat.FileStatus.FileHash
migrate_AtChat_FileStatus_FileHash old =
    case old of
        Evergreen.V59.AtChat.FileStatus.FileHash w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.FileHash w3_x0


migrate_AtChat_FileStatus_FileMetadata :
    Evergreen.V59.AtChat.FileStatus.FileMetadata
    -> Evergreen.V64.AtChat.FileStatus.FileMetadata
migrate_AtChat_FileStatus_FileMetadata old =
    case old of
        Evergreen.V59.AtChat.FileStatus.FileMetadata_Image w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.FileMetadata_Image (migrate_AtChat_FileStatus_ImageMetadata w3_x0)

        Evergreen.V59.AtChat.FileStatus.FileMetadata_Video w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.FileMetadata_Video (migrate_AtChat_FileStatus_VideoMetadata w3_x0)


migrate_AtChat_FileStatus_IsEncrypted :
    Evergreen.V59.AtChat.FileStatus.IsEncrypted
    -> Evergreen.V64.AtChat.FileStatus.IsEncrypted
migrate_AtChat_FileStatus_IsEncrypted old =
    case old of
        Evergreen.V59.AtChat.FileStatus.IsNotEncrypted ->
            Evergreen.V64.AtChat.FileStatus.IsNotEncrypted

        Evergreen.V59.AtChat.FileStatus.IsEncrypted w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.FileStatus.IsEncrypted
                (migrate_AtChat_FileStatus_AesPrivateKey w3_x0)
                (migrate_AtChat_FileStatus_EncryptedThumbnail w3_x1)


migrate_AtChat_FileStatus_PeerToPeerId :
    Evergreen.V59.AtChat.FileStatus.PeerToPeerId
    -> Evergreen.V64.AtChat.FileStatus.PeerToPeerId
migrate_AtChat_FileStatus_PeerToPeerId old =
    case old of
        Evergreen.V59.AtChat.FileStatus.PeerToPeerId w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.PeerToPeerId w3_x0


migrate_AtChat_Drawing_Drawing :
    (old_userId -> new_userId)
    -> Evergreen.V59.AtChat.Drawing.Drawing old_userId
    -> Evergreen.V64.AtChat.Drawing.Drawing new_userId
migrate_AtChat_Drawing_Drawing migrate_userId old =
    { finished = List.map (\w3_r2 -> { createdBy = migrate_userId w3_r2.createdBy, points = w3_r2.points }) old.finished
    , inProgress =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_userId w3_p1_k, migrate_AtChat_Drawing_Stroke w3_p1_v ))
                (SeqDict.toList old.inProgress)
            )
    , undone =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_userId w3_p1_k, List.map migrate_AtChat_Drawing_Stroke w3_p1_v ))
                (SeqDict.toList old.undone)
            )
    }


migrate_AtChat_MessageArray_MessageArray :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.MessageArray.MessageArray old_messageId old_userId old_channelId
    -> Evergreen.V64.AtChat.MessageArray.MessageArray new_messageId new_userId new_channelId
migrate_AtChat_MessageArray_MessageArray migrate_userId migrate_channelId old =
    case old of
        Evergreen.V59.AtChat.MessageArray.MessageArray w3_x0 ->
            Evergreen.V64.AtChat.MessageArray.MessageArray
                ((\w3_r1 ->
                    { start = w3_r1.start
                    , end = w3_r1.end
                    , runs = Array.map (migrate_AtChat_MessageArray_Run migrate_userId migrate_channelId) w3_r1.runs
                    }
                 )
                    w3_x0
                )


migrate_AtChat_DmChannel_E2eeStatus :
    Evergreen.V59.AtChat.DmChannel.E2eeStatus
    -> Evergreen.V64.AtChat.DmChannel.E2eeStatus
migrate_AtChat_DmChannel_E2eeStatus old =
    case old of
        Evergreen.V59.AtChat.DmChannel.E2eeDisabled w3_x0 ->
            Evergreen.V64.AtChat.DmChannel.E2eeDisabled w3_x0

        Evergreen.V59.AtChat.DmChannel.E2eeRequestedBy w3_x0 ->
            Evergreen.V64.AtChat.DmChannel.E2eeRequestedBy w3_x0

        Evergreen.V59.AtChat.DmChannel.E2eeDeclinedBy w3_x0 ->
            Evergreen.V64.AtChat.DmChannel.E2eeDeclinedBy w3_x0

        Evergreen.V59.AtChat.DmChannel.E2eeEnabled w3_x0 ->
            Evergreen.V64.AtChat.DmChannel.E2eeEnabled (migrate_AtChat_DmChannel_E2eeEnabledData w3_x0)


migrate_AtChat_Game_MatchData : Evergreen.V59.AtChat.Game.MatchData -> Evergreen.V64.AtChat.Game.MatchData
migrate_AtChat_Game_MatchData old =
    case old of
        Evergreen.V59.AtChat.Game.MatchData w3_x0 ->
            Evergreen.V64.AtChat.Game.MatchData
                ((\w3_r1 -> { data = migrate_AtChat_Game_FrontendGameData w3_r1.data, publicLink = w3_r1.publicLink })
                    w3_x0
                )

        Evergreen.V59.AtChat.Game.MatchNotLoaded w3_x0 ->
            Evergreen.V64.AtChat.Game.MatchNotLoaded (migrate_AtChat_Message_GameType w3_x0)


migrate_AtChat_Thread_FrontendThread :
    Evergreen.V59.AtChat.Thread.FrontendThread
    -> Evergreen.V64.AtChat.Thread.FrontendThread
migrate_AtChat_Thread_FrontendThread old =
    { messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    }


migrate_AtChat_LocalState_AdminData :
    Evergreen.V59.AtChat.LocalState.AdminData
    -> Evergreen.V64.AtChat.LocalState.AdminData
migrate_AtChat_LocalState_AdminData old =
    { users =
        migrate_AtChat_LocalState_AdminDataStatus
            (migrate_NonemptyDict_NonemptyDict identity migrate_AtChat_User_BackendUser)
            old.users
    , emailNotificationsEnabled = old.emailNotificationsEnabled
    , twoFactorAuthentication = old.twoFactorAuthentication
    , privateVapidKey = migrate_AtChat_LocalState_PrivateVapidKey old.privateVapidKey
    , openRouterKey = old.openRouterKey
    , notifyAdminsToken = old.notifyAdminsToken
    , notifyAdminsBotUserId = old.notifyAdminsBotUserId
    , postmarkKey = old.postmarkKey
    , dmChannels =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DmChannel))
            old.dmChannels
    , discordDmChannels =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordDmChannel))
            old.discordDmChannels
    , discordUsers =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordUserData_ForAdmin))
            old.discordUsers
    , discordGuilds =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordGuild))
            old.discordGuilds
    , slackWorkspaces =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackWorkspace))
            old.slackWorkspaces
    , slackDmChannels =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackDmChannel))
            old.slackDmChannels
    , guilds =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_Guild))
            old.guilds
    , deletedGuilds =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DeletedGuild))
            old.deletedGuilds
    , loadingDiscordChannels =
        SeqDict.map
            (\_ -> migrate_AtChat_LocalState_LoadingDiscordChannel identity)
            old.loadingDiscordChannels
    , signupsEnabled = old.signupsEnabled
    , discordLinkingEnabled = old.discordLinkingEnabled
    , discordLinkLimit = old.discordLinkLimit
    , slackLinkingEnabled = old.slackLinkingEnabled
    , slackLinkLimit = old.slackLinkLimit
    , logs = migrate_AtChat_Pagination_Pagination migrate_AtChat_LocalState_LogWithTime old.logs
    , connections =
        List.map
            (\( w3_t2_0, w3_t2_1 ) ->
                ( w3_t2_0, migrate_NonemptyDict_NonemptyDict identity migrate_AtChat_LocalState_ConnectionData w3_t2_1 )
            )
            old.connections
    , filesCount = old.filesCount
    , toBackendLogs = migrate_AtChat_LocalState_AdminDataStatus identity old.toBackendLogs
    , backendMsgLogs = migrate_AtChat_LocalState_AdminDataStatus identity old.backendMsgLogs
    , vulnerabilityChecks = old.vulnerabilityChecks
    , serverSecretRefreshedAt = migrate_AtChat_LocalState_ServerSecretStatus old.serverSecretRefreshedAt
    , lastBackup = Maybe.map migrate_AtChat_LocalState_LastBackup old.lastBackup
    , websocketCloseEvents =
        migrate_AtChat_LocalState_AdminDataStatus
            (Array.map migrate_AtChat_LocalState_WebsocketClosedEvent)
            old.websocketCloseEvents
    , orphanedFiles =
        migrate_AtChat_LocalState_AdminDataStatus
            (\w3_e1 ->
                SeqDict.fromList
                    (List.map
                        (\( w3_p2_k, w3_p2_v ) ->
                            ( migrate_AtChat_FileStatus_FileHash w3_p2_k
                            , migrate_AtChat_FileStatus_BackendFileData w3_p2_v
                            )
                        )
                        (SeqDict.toList w3_e1)
                    )
            )
            old.orphanedFiles
    , deleteOrphanedFiles = migrate_AtChat_LocalState_DeleteOrphanedFilesStatus old.deleteOrphanedFiles
    , sessions =
        migrate_AtChat_LocalState_AdminDataStatus
            (SeqDict.map (\_ -> migrate_AtChat_UserSession_UserSession))
            old.sessions
    , wordSpellingGameEnglish = migrate_AtChat_LocalState_WordSpellingGameStatus old.wordSpellingGameEnglish
    , wordSpellingGameSwedish = migrate_AtChat_LocalState_WordSpellingGameStatus old.wordSpellingGameSwedish
    , seqDictWorks = old.seqDictWorks
    }


migrate_AtChat_LocalState_DiscordCategory :
    Evergreen.V59.AtChat.LocalState.DiscordCategory
    -> Evergreen.V64.AtChat.LocalState.DiscordCategory
migrate_AtChat_LocalState_DiscordCategory old =
    { name = old.name
    , position = old.position
    }


migrate_AtChat_LocalState_DiscordFrontendChannel :
    Evergreen.V59.AtChat.LocalState.DiscordFrontendChannel
    -> Evergreen.V64.AtChat.LocalState.DiscordFrontendChannel
migrate_AtChat_LocalState_DiscordFrontendChannel old =
    { name = old.name
    , description = old.description
    , isForum = old.isForum
    , messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , threads = SeqDict.map (\_ -> migrate_AtChat_Thread_DiscordFrontendThread) old.threads
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    , permissionOverwrites = old.permissionOverwrites
    , position = old.position
    , parentId = old.parentId
    }


migrate_AtChat_LocalState_DiscordRole :
    Evergreen.V59.AtChat.LocalState.DiscordRole
    -> Evergreen.V64.AtChat.LocalState.DiscordRole
migrate_AtChat_LocalState_DiscordRole old =
    { name = old.name
    , description = old.description
    , permissions = old.permissions
    }


migrate_AtChat_Thread_LastTypedAt :
    (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.Thread.LastTypedAt old_channelId
    -> Evergreen.V64.AtChat.Thread.LastTypedAt new_channelId
migrate_AtChat_Thread_LastTypedAt migrate_channelId old =
    { channelId = migrate_channelId old.channelId
    , threadRoute = old.threadRoute
    , time = old.time
    }


migrate_AtChat_LocalState_FrontendChannel :
    Evergreen.V59.AtChat.LocalState.FrontendChannel
    -> Evergreen.V64.AtChat.LocalState.FrontendChannel
migrate_AtChat_LocalState_FrontendChannel old =
    { createdAt = old.createdAt
    , createdBy = old.createdBy
    , name = old.name
    , description = old.description
    , messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , isArchived = Maybe.map migrate_AtChat_LocalState_Archived old.isArchived
    , threads = SeqDict.map (\_ -> migrate_AtChat_Thread_FrontendThread) old.threads
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    , games = SeqDict.map (\_ -> migrate_AtChat_Game_MatchData) old.games
    }


migrate_AtChat_LocalState_GuildMember :
    Evergreen.V59.AtChat.LocalState.GuildMember
    -> Evergreen.V64.AtChat.LocalState.GuildMember
migrate_AtChat_LocalState_GuildMember old =
    { joinedAt = old.joinedAt
    , lastPostedAt = old.lastPostedAt
    }


migrate_AtChat_MembersAndOwner_MembersAndOwner :
    (old_userId -> new_userId)
    -> (old_a -> new_a)
    -> Evergreen.V59.AtChat.MembersAndOwner.MembersAndOwner old_userId old_a
    -> Evergreen.V59.AtChat.MembersAndOwner.MembersAndOwner new_userId new_a
migrate_AtChat_MembersAndOwner_MembersAndOwner migrate_userId migrate_a old =
    case old of
        Evergreen.V59.AtChat.MembersAndOwner.MembersAndOwner w3_x0 w3_x1 ->
            Evergreen.V59.AtChat.MembersAndOwner.MembersAndOwner
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_userId w3_p1_k, migrate_a w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )
                (migrate_userId w3_x1)


migrate_AtChat_Thread_SlackFrontendThread :
    Evergreen.V59.AtChat.Thread.SlackFrontendThread
    -> Evergreen.V64.AtChat.Thread.SlackFrontendThread
migrate_AtChat_Thread_SlackFrontendThread old =
    migrate_AtChat_Thread_FrontendGenericThread identity identity old


migrate_AtChat_LocalState_SlackFrontendChannel :
    Evergreen.V59.AtChat.LocalState.SlackFrontendChannel
    -> Evergreen.V64.AtChat.LocalState.SlackFrontendChannel
migrate_AtChat_LocalState_SlackFrontendChannel old =
    { name = old.name
    , isPrivate = old.isPrivate
    , messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , threads = SeqDict.map (\_ -> migrate_AtChat_Thread_SlackFrontendThread) old.threads
    }


migrate_AtChat_CustomEmoji_CustomEmojiData :
    Evergreen.V59.AtChat.CustomEmoji.CustomEmojiData
    -> Evergreen.V64.AtChat.CustomEmoji.CustomEmojiData
migrate_AtChat_CustomEmoji_CustomEmojiData old =
    { url = migrate_AtChat_CustomEmoji_CustomEmojiUrl old.url
    , name = migrate_AtChat_CustomEmoji_EmojiName old.name
    , isAnimated = old.isAnimated
    }


migrate_AtChat_LinkedAndOtherDiscordUsers_LinkedAndOtherDiscordUsers :
    Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers
    -> Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers
migrate_AtChat_LinkedAndOtherDiscordUsers_LinkedAndOtherDiscordUsers old =
    case old of
        Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers.LinkedAndOtherDiscordUsers
                (SeqDict.map (\_ -> migrate_AtChat_UserSession_DiscordFrontendUser) w3_x0)
                (SeqDict.map (\_ -> migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser) w3_x1)


migrate_AtChat_Sticker_StickerData :
    Evergreen.V59.AtChat.Sticker.StickerData
    -> Evergreen.V64.AtChat.Sticker.StickerData
migrate_AtChat_Sticker_StickerData old =
    { url = migrate_AtChat_Sticker_StickerUrl old.url
    , name = old.name
    , format = old.format
    }


migrate_AtChat_User_FrontendCurrentUser :
    Evergreen.V59.AtChat.User.FrontendCurrentUser
    -> Evergreen.V64.AtChat.User.FrontendCurrentUser
migrate_AtChat_User_FrontendCurrentUser old =
    { name = old.name
    , color = old.color
    , isAdmin = old.isAdmin
    , email = old.email
    , recentLoginEmails = old.recentLoginEmails
    , lastLogPageViewed = old.lastLogPageViewed
    , createdAt = old.createdAt
    , emailNotifications = migrate_AtChat_User_EmailNotifications old.emailNotifications
    , embedVisibility = migrate_AtChat_User_EmbedVisibility old.embedVisibility
    , deletedMessageVisibility = migrate_AtChat_User_DeletedMessageVisibility old.deletedMessageVisibility
    , lastEmailNotification = old.lastEmailNotification
    , lastViewedMessage = old.lastViewedMessage
    , lastViewedThreadMessage = old.lastViewedThreadMessage
    , lastDmViewed = migrate_AtChat_User_LastDmViewed old.lastDmViewed
    , lastChannelViewed = old.lastChannelViewed
    , lastDiscordChannelViewed = old.lastDiscordChannelViewed
    , lastSlackChannelViewed = old.lastSlackChannelViewed
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , notifyOnAllMessages = old.notifyOnAllMessages
    , discordNotifyOnAllMessages = old.discordNotifyOnAllMessages
    , slackNotifyOnAllMessages = old.slackNotifyOnAllMessages
    , directMentions = old.directMentions
    , discordDirectMentions = old.discordDirectMentions
    , slackDirectMentions = old.slackDirectMentions
    , lastPushNotification = old.lastPushNotification
    , linkDiscordAcknowledgementIsChecked = old.linkDiscordAcknowledgementIsChecked
    , linkSlackAcknowledgementIsChecked = old.linkSlackAcknowledgementIsChecked
    , domainWhitelist = SeqSet.fromList (List.map migrate_AtChat_RichText_Domain (SeqSet.toList old.domainWhitelist))
    , emojiConfig = old.emojiConfig
    , availableStickers = old.availableStickers
    , availableCustomEmojis = old.availableCustomEmojis
    , muteSettings = old.muteSettings
    , publicKey = old.publicKey
    , e2eeRisksAccepted = old.e2eeRisksAccepted
    , deleteAccountAt = old.deleteAccountAt
    , guildOrder = old.guildOrder
    }


migrate_AtChat_User_FrontendUser : Evergreen.V59.AtChat.User.FrontendUser -> Evergreen.V64.AtChat.User.FrontendUser
migrate_AtChat_User_FrontendUser old =
    { name = old.name
    , color = old.color
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , publicKey = old.publicKey
    }


migrate_AtChat_UserSession_SlackFrontendUser :
    Evergreen.V59.AtChat.UserSession.SlackFrontendUser
    -> Evergreen.V64.AtChat.UserSession.SlackFrontendUser
migrate_AtChat_UserSession_SlackFrontendUser old =
    { name = old.name
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , color = old.color
    , teamId = old.teamId
    }


migrate_AtChat_UserSession_UserSession :
    Evergreen.V59.AtChat.UserSession.UserSession
    -> Evergreen.V64.AtChat.UserSession.UserSession
migrate_AtChat_UserSession_UserSession old =
    { userId = old.userId
    , notificationMode = migrate_AtChat_UserSession_NotificationMode old.notificationMode
    , pushSubscription = migrate_AtChat_UserSession_PushSubscription old.pushSubscription
    , userAgent = old.userAgent
    , sessionIdHash = old.sessionIdHash
    , signedInAt = old.signedInAt
    , lastClientDisconnect = old.lastClientDisconnect
    , expandedUserOptions =
        SeqSet.fromList
            (List.map migrate_AtChat_UserSession_UserOptionSection (SeqSet.toList old.expandedUserOptions))
    , savedSheepGameQuestions =
        migrate_AtChat_IdArray_IdArray
            migrate_AtChat_UserSession_SheepGameQuestion
            old.savedSheepGameQuestions
    , lastViewedGuild = Maybe.map migrate_AtChat_UserSession_LastViewedGuild old.lastViewedGuild
    }


migrate_AtChat_UserSession_Viewing :
    Evergreen.V59.AtChat.UserSession.Viewing
    -> Evergreen.V64.AtChat.UserSession.Viewing
migrate_AtChat_UserSession_Viewing old =
    case old of
        Evergreen.V59.AtChat.UserSession.Viewing_Dm w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_Dm (migrate_AtChat_UserSession_Viewing_DmData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_DmThread w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_DmThread (migrate_AtChat_UserSession_Viewing_DmThreadData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_DiscordDm w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_DiscordDm (migrate_AtChat_UserSession_Viewing_DiscordDmData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_Channel w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_Channel (migrate_AtChat_UserSession_Viewing_ChannelData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_ChannelThread w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_ChannelThread
                (migrate_AtChat_UserSession_Viewing_ChannelThreadData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_DiscordChannel w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannel
                (migrate_AtChat_UserSession_Viewing_DiscordChannelData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_DiscordChannelThread w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannelThread
                (migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_SlackChannel w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_SlackChannel
                (migrate_AtChat_UserSession_Viewing_SlackChannelData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_SlackChannelThread w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_SlackChannelThread
                (migrate_AtChat_UserSession_Viewing_SlackChannelThreadData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_SlackDm w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_SlackDm (migrate_AtChat_UserSession_Viewing_SlackDmData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_SlackDmThread w3_x0 ->
            Evergreen.V64.AtChat.UserSession.Viewing_SlackDmThread
                (migrate_AtChat_UserSession_Viewing_SlackDmThreadData w3_x0)

        Evergreen.V59.AtChat.UserSession.Viewing_None ->
            Evergreen.V64.AtChat.UserSession.Viewing_None

        Evergreen.V59.AtChat.UserSession.Viewing_Overview ->
            Evergreen.V64.AtChat.UserSession.Viewing_Overview


migrate_AtChat_UserSession_NotificationMode :
    Evergreen.V59.AtChat.UserSession.NotificationMode
    -> Evergreen.V64.AtChat.UserSession.NotificationMode
migrate_AtChat_UserSession_NotificationMode old =
    case old of
        Evergreen.V59.AtChat.UserSession.NoNotifications ->
            Evergreen.V64.AtChat.UserSession.NoNotifications

        Evergreen.V59.AtChat.UserSession.NotifyWhenRunning ->
            Evergreen.V64.AtChat.UserSession.NotifyWhenRunning

        Evergreen.V59.AtChat.UserSession.PushNotifications ->
            Evergreen.V64.AtChat.UserSession.PushNotifications


migrate_AtChat_DmChannel_LoadedMessages :
    Evergreen.V59.AtChat.DmChannel.LoadedMessages
    -> Evergreen.V64.AtChat.DmChannel.LoadedMessages
migrate_AtChat_DmChannel_LoadedMessages old =
    { messages = SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity) old.messages
    , repliedToMatches = SeqDict.map (\_ -> migrate_AtChat_Game_LoadedMatch) old.repliedToMatches
    }


migrate_AtChat_Drawing_AnchorType : Evergreen.V59.AtChat.Drawing.AnchorType -> Evergreen.V64.AtChat.Drawing.AnchorType
migrate_AtChat_Drawing_AnchorType old =
    case old of
        Evergreen.V59.AtChat.Drawing.MessageAnchor w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Drawing.MessageAnchor w3_x0 (migrate_AtChat_Drawing_MessageAnchor w3_x1)

        Evergreen.V59.AtChat.Drawing.DateDividerAnchor w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Drawing.DateDividerAnchor w3_x0 w3_x1


migrate_AtChat_Drawing_LocalChange :
    Evergreen.V59.AtChat.Drawing.LocalChange
    -> Evergreen.V64.AtChat.Drawing.LocalChange
migrate_AtChat_Drawing_LocalChange old =
    case old of
        Evergreen.V59.AtChat.Drawing.StartStroke w3_x0 ->
            Evergreen.V64.AtChat.Drawing.StartStroke w3_x0

        Evergreen.V59.AtChat.Drawing.ContinueStroke w3_x0 ->
            Evergreen.V64.AtChat.Drawing.ContinueStroke w3_x0

        Evergreen.V59.AtChat.Drawing.EndStroke w3_x0 ->
            Evergreen.V64.AtChat.Drawing.EndStroke w3_x0

        Evergreen.V59.AtChat.Drawing.UndoStroke ->
            Evergreen.V64.AtChat.Drawing.UndoStroke

        Evergreen.V59.AtChat.Drawing.RedoStroke ->
            Evergreen.V64.AtChat.Drawing.RedoStroke


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_Game_LocalChange : Evergreen.V59.AtChat.Game.LocalChange -> Evergreen.V64.AtChat.Game.LocalChange
migrate_AtChat_Game_LocalChange old =
    case old of
        Evergreen.V59.AtChat.Game.CreatePublicLink w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Game.CreatePublicLink
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x1)

        Evergreen.V59.AtChat.Game.LoadMatch w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Game.LoadMatch
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_Game_LoadedMatch w3_x1)

        Evergreen.V59.AtChat.Game.LocalChange_Go w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Game.LocalChange_Go w3_x0 w3_x1

        Evergreen.V59.AtChat.Game.LocalChange_WordSpellingGame w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Game.LocalChange_WordSpellingGame
                w3_x0
                (migrate_AtChat_WordSpellingGame_LocalChange w3_x1)

        Evergreen.V59.AtChat.Game.LocalChange_SheepGame w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Game.LocalChange_SheepGame w3_x0 (migrate_AtChat_SheepGame_LocalChange w3_x1)


migrate_AtChat_IdArray_IdArray :
    (old_v -> new_v)
    -> Evergreen.V59.AtChat.IdArray.IdArray old_k old_v
    -> Evergreen.V59.AtChat.IdArray.IdArray new_k new_v
migrate_AtChat_IdArray_IdArray migrate_v old =
    case old of
        Evergreen.V59.AtChat.IdArray.IdArray w3_x0 ->
            Evergreen.V59.AtChat.IdArray.IdArray (Array.map migrate_v w3_x0)


migrate_AtChat_Message_Message :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.Message.Message old_messageId old_userId old_channelId
    -> Evergreen.V64.AtChat.Message.Message new_messageId new_userId new_channelId
migrate_AtChat_Message_Message migrate_userId migrate_channelId old =
    case old of
        Evergreen.V59.AtChat.Message.UserTextMessage w3_x0 ->
            Evergreen.V64.AtChat.Message.UserTextMessage
                (migrate_AtChat_Message_UserTextMessageData migrate_userId migrate_channelId w3_x0)

        Evergreen.V59.AtChat.Message.EncryptedUserTextMessage w3_x0 ->
            Evergreen.V64.AtChat.Message.EncryptedUserTextMessage
                (migrate_AtChat_Message_EncryptedUserTextMessageData migrate_userId w3_x0)

        Evergreen.V59.AtChat.Message.UserJoinedMessage w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Message.UserJoinedMessage
                w3_x0
                (migrate_userId w3_x1)
                (SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) w3_x2)
                (migrate_AtChat_Drawing_Drawing migrate_userId w3_x3)

        Evergreen.V59.AtChat.Message.DeletedMessage w3_x0 ->
            Evergreen.V64.AtChat.Message.DeletedMessage w3_x0

        Evergreen.V59.AtChat.Message.CallStarted w3_x0 ->
            Evergreen.V64.AtChat.Message.CallStarted (migrate_AtChat_Message_CallStartedData migrate_userId w3_x0)

        Evergreen.V59.AtChat.Message.GameStarted w3_x0 ->
            Evergreen.V64.AtChat.Message.GameStarted (migrate_AtChat_Message_GameStartedData migrate_userId w3_x0)


migrate_AtChat_Message_ThreadRouteWithRepliedTo :
    Evergreen.V59.AtChat.Message.ThreadRouteWithRepliedTo
    -> Evergreen.V64.AtChat.Message.ThreadRouteWithRepliedTo
migrate_AtChat_Message_ThreadRouteWithRepliedTo old =
    case old of
        Evergreen.V59.AtChat.Message.NoThreadWithRepliedTo w3_x0 ->
            Evergreen.V64.AtChat.Message.NoThreadWithRepliedTo (migrate_AtChat_Message_RepliedTo w3_x0)

        Evergreen.V59.AtChat.Message.ViewThreadWithRepliedTo w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Message.ViewThreadWithRepliedTo w3_x0 w3_x1


migrate_AtChat_Pages_Admin_AdminChange :
    Evergreen.V59.AtChat.Pages.Admin.AdminChange
    -> Evergreen.V64.AtChat.Pages.Admin.AdminChange
migrate_AtChat_Pages_Admin_AdminChange old =
    case old of
        Evergreen.V59.AtChat.Pages.Admin.ChangeUsers w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.ChangeUsers
                ((\w3_r1 ->
                    { time = w3_r1.time
                    , changedUsers = SeqDict.map (\_ -> migrate_AtChat_Pages_Admin_EditedBackendUser) w3_r1.changedUsers
                    , newUsers = Array.map migrate_AtChat_Pages_Admin_EditedBackendUser w3_r1.newUsers
                    , deletedUsers = w3_r1.deletedUsers
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LogPageChanged w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Pages.Admin.LogPageChanged
                w3_x0
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_LogWithTime)
                    w3_x1
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadUsers w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (migrate_NonemptyDict_NonemptyDict identity migrate_AtChat_User_BackendUser)
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadGuilds w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_Guild))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadDeletedGuilds w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadDeletedGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DeletedGuild))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadDmChannels w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DmChannel))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadDiscordGuilds w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadDiscordGuilds
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordGuild))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadDiscordDmChannels w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadDiscordDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordDmChannel))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadDiscordUsers w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadDiscordUsers
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordUserData_ForAdmin))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadSlackWorkspaces w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadSlackWorkspaces
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackWorkspace))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadSlackDmChannels w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadSlackDmChannels
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_SlackDmChannel))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadSessions w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadSessions
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_UserSession_UserSession))
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadWebsocketCloseEvents w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadWebsocketCloseEvents
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (Array.map migrate_AtChat_LocalState_WebsocketClosedEvent)
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadOrphanedFiles w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadOrphanedFiles
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        SeqDict.fromList
                            (List.map
                                (\( w3_p2_k, w3_p2_v ) ->
                                    ( migrate_AtChat_FileStatus_FileHash w3_p2_k
                                    , migrate_AtChat_FileStatus_BackendFileData w3_p2_v
                                    )
                                )
                                (SeqDict.toList w3_e1)
                            )
                    )
                    w3_x0
                )

        Evergreen.V59.AtChat.Pages.Admin.LoadToBackendLogs w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadToBackendLogs
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x0)

        Evergreen.V59.AtChat.Pages.Admin.LoadBackendMsgLogs w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.LoadBackendMsgLogs
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x0)

        Evergreen.V59.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetEmailNotificationsEnabled w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetSignupsEnabled w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetSignupsEnabled w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetDiscordLinkingEnabled w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetDiscordLinkLimit w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetSlackLinkingEnabled w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetSlackLinkLimit w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetPrivateVapidKey w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetPrivateVapidKey (migrate_AtChat_LocalState_PrivateVapidKey w3_x0)

        Evergreen.V59.AtChat.Pages.Admin.SetPublicVapidKey w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetPublicVapidKey w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetOpenRouterKey w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetOpenRouterKey w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetNotifyAdminsToken w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetNotifyAdminsBotUserId w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetNotifyAdminsBotUserId w3_x0

        Evergreen.V59.AtChat.Pages.Admin.SetPostmarkKey w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.SetPostmarkKey w3_x0

        Evergreen.V59.AtChat.Pages.Admin.DeleteDiscordDmChannel w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.DeleteDiscordDmChannel w3_x0

        Evergreen.V59.AtChat.Pages.Admin.DeleteDiscordGuild w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.DeleteDiscordGuild w3_x0

        Evergreen.V59.AtChat.Pages.Admin.DeleteSlackWorkspace w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.DeleteSlackWorkspace w3_x0

        Evergreen.V59.AtChat.Pages.Admin.DeleteSlackDmChannel w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.DeleteSlackDmChannel w3_x0

        Evergreen.V59.AtChat.Pages.Admin.DeleteGuild w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.DeleteGuild w3_x0

        Evergreen.V59.AtChat.Pages.Admin.RestoreGuild w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.RestoreGuild w3_x0

        Evergreen.V59.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.Pages.Admin.StartReloadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3

        Evergreen.V59.AtChat.Pages.Admin.StartReloadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Pages.Admin.StartReloadingDiscordDmChannel w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Pages.Admin.ReloadDiscordGuild w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Pages.Admin.ReloadDiscordGuild
                w3_x0
                w3_x1
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x2)

        Evergreen.V59.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Pages.Admin.DisconnectClient w3_x0 w3_x1

        Evergreen.V59.AtChat.Pages.Admin.DeleteSession w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.DeleteSession w3_x0

        Evergreen.V59.AtChat.Pages.Admin.RegenerateServerSecret w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.RegenerateServerSecret
                (migrate_AtChat_UserSession_ToBeFilledInByBackend identity w3_x0)

        Evergreen.V59.AtChat.Pages.Admin.DeleteOrphanedFiles w3_x0 ->
            Evergreen.V64.AtChat.Pages.Admin.DeleteOrphanedFiles
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (\w3_e1 ->
                        Result.mapError identity (Result.map (List.map migrate_AtChat_FileStatus_FileHash) w3_e1)
                    )
                    w3_x0
                )


migrate_AtChat_Protocol_ChannelDataToDecrypt :
    Evergreen.V59.AtChat.Protocol.ChannelDataToDecrypt
    -> Evergreen.V64.AtChat.Protocol.ChannelDataToDecrypt
migrate_AtChat_Protocol_ChannelDataToDecrypt old =
    { channel = SeqDict.map (\_ -> migrate_AtChat_Encryption_EncryptedData) old.channel
    , threads =
        SeqDict.map
            (\_ -> migrate_NonemptyDict_NonemptyDict identity migrate_AtChat_Encryption_EncryptedData)
            old.threads
    }


migrate_AtChat_Protocol_ChannelDataToEncrypt :
    Evergreen.V59.AtChat.Protocol.ChannelDataToEncrypt
    -> Evergreen.V64.AtChat.Protocol.ChannelDataToEncrypt
migrate_AtChat_Protocol_ChannelDataToEncrypt old =
    { channel = SeqDict.map (\_ -> migrate_AtChat_Message_MessageContent identity identity) old.channel
    , threads =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_MessageContent identity identity))
            old.threads
    }


migrate_AtChat_RichText_Domain : Evergreen.V59.AtChat.RichText.Domain -> Evergreen.V64.AtChat.RichText.Domain
migrate_AtChat_RichText_Domain old =
    case old of
        Evergreen.V59.AtChat.RichText.Domain w3_x0 ->
            Evergreen.V64.AtChat.RichText.Domain w3_x0


migrate_AtChat_SetViewing_SetViewing :
    Evergreen.V59.AtChat.SetViewing.SetViewing
    -> Evergreen.V64.AtChat.SetViewing.SetViewing
migrate_AtChat_SetViewing_SetViewing old =
    case old of
        Evergreen.V59.AtChat.SetViewing.ViewDm w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewDm
                (migrate_AtChat_UserSession_Viewing_DmData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x1)

        Evergreen.V59.AtChat.SetViewing.ViewDmThread w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewDmThread
                (migrate_AtChat_UserSession_Viewing_DmThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x1
                )

        Evergreen.V59.AtChat.SetViewing.ViewDiscordDm w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewDiscordDm
                (migrate_AtChat_UserSession_Viewing_DiscordDmData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x1
                )

        Evergreen.V59.AtChat.SetViewing.ViewChannel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewChannel
                (migrate_AtChat_UserSession_Viewing_ChannelData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_DmChannel_LoadedMessages w3_x1)

        Evergreen.V59.AtChat.SetViewing.ViewChannelThread w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewChannelThread
                (migrate_AtChat_UserSession_Viewing_ChannelThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x1
                )

        Evergreen.V59.AtChat.SetViewing.ViewDiscordChannel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewDiscordChannel
                (migrate_AtChat_UserSession_Viewing_DiscordChannelData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_UserSession_ViewDiscordGuildData w3_x1)

        Evergreen.V59.AtChat.SetViewing.ViewDiscordChannelThread w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewDiscordChannelThread
                (migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_UserSession_ViewDiscordGuildData w3_x1)

        Evergreen.V59.AtChat.SetViewing.ViewSlackChannel w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewSlackChannel
                (migrate_AtChat_UserSession_Viewing_SlackChannelData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x1
                )

        Evergreen.V59.AtChat.SetViewing.ViewSlackDm w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewSlackDm
                (migrate_AtChat_UserSession_Viewing_SlackDmData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x1
                )

        Evergreen.V59.AtChat.SetViewing.ViewSlackChannelThread w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewSlackChannelThread
                (migrate_AtChat_UserSession_Viewing_SlackChannelThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x1
                )

        Evergreen.V59.AtChat.SetViewing.ViewSlackDmThread w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SetViewing.ViewSlackDmThread
                (migrate_AtChat_UserSession_Viewing_SlackDmThreadData w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend
                    (SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
                    w3_x1
                )

        Evergreen.V59.AtChat.SetViewing.StopViewingChannel ->
            Evergreen.V64.AtChat.SetViewing.StopViewingChannel

        Evergreen.V59.AtChat.SetViewing.ViewOverview w3_x0 ->
            Evergreen.V64.AtChat.SetViewing.ViewOverview
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_UserSession_UnreadOverviewData w3_x0)


migrate_AtChat_User_DeletedMessageVisibility :
    Evergreen.V59.AtChat.User.DeletedMessageVisibility
    -> Evergreen.V64.AtChat.User.DeletedMessageVisibility
migrate_AtChat_User_DeletedMessageVisibility old =
    case old of
        Evergreen.V59.AtChat.User.ShowDeletedMessages ->
            Evergreen.V64.AtChat.User.ShowDeletedMessages

        Evergreen.V59.AtChat.User.HideDeletedMessages ->
            Evergreen.V64.AtChat.User.HideDeletedMessages


migrate_AtChat_User_EmailNotifications :
    Evergreen.V59.AtChat.User.EmailNotifications
    -> Evergreen.V64.AtChat.User.EmailNotifications
migrate_AtChat_User_EmailNotifications old =
    case old of
        Evergreen.V59.AtChat.User.NeverNotifyMe ->
            Evergreen.V64.AtChat.User.NeverNotifyMe

        Evergreen.V59.AtChat.User.NotifyMeWhenMentioned ->
            Evergreen.V64.AtChat.User.NotifyMeWhenMentioned


migrate_AtChat_User_EmbedVisibility :
    Evergreen.V59.AtChat.User.EmbedVisibility
    -> Evergreen.V64.AtChat.User.EmbedVisibility
migrate_AtChat_User_EmbedVisibility old =
    case old of
        Evergreen.V59.AtChat.User.ShowEmbeds ->
            Evergreen.V64.AtChat.User.ShowEmbeds

        Evergreen.V59.AtChat.User.HideEmbeds ->
            Evergreen.V64.AtChat.User.HideEmbeds


migrate_AtChat_User_NotificationLevel :
    Evergreen.V59.AtChat.User.NotificationLevel
    -> Evergreen.V64.AtChat.User.NotificationLevel
migrate_AtChat_User_NotificationLevel old =
    case old of
        Evergreen.V59.AtChat.User.NotifyOnEveryMessage ->
            Evergreen.V64.AtChat.User.NotifyOnEveryMessage

        Evergreen.V59.AtChat.User.NotifyOnMention ->
            Evergreen.V64.AtChat.User.NotifyOnMention


migrate_AtChat_UserSession_SheepGameQuestion :
    Evergreen.V59.AtChat.UserSession.SheepGameQuestion
    -> Evergreen.V64.AtChat.UserSession.SheepGameQuestion
migrate_AtChat_UserSession_SheepGameQuestion old =
    { text = old.text
    , attachedFiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_FileStatus w3_p1_v )
                )
                (SeqDict.toList old.attachedFiles)
            )
    }


migrate_AtChat_UserSession_ToBeFilledInByBackend :
    (old_a -> new_a)
    -> Evergreen.V59.AtChat.UserSession.ToBeFilledInByBackend old_a
    -> Evergreen.V64.AtChat.UserSession.ToBeFilledInByBackend new_a
migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_a old =
    case old of
        Evergreen.V59.AtChat.UserSession.EmptyPlaceholder ->
            Evergreen.V64.AtChat.UserSession.EmptyPlaceholder

        Evergreen.V59.AtChat.UserSession.FilledInByBackend w3_x0 ->
            Evergreen.V64.AtChat.UserSession.FilledInByBackend (migrate_a w3_x0)


migrate_AtChat_UserSession_UserOptionSection :
    Evergreen.V59.AtChat.UserSession.UserOptionSection
    -> Evergreen.V64.AtChat.UserSession.UserOptionSection
migrate_AtChat_UserSession_UserOptionSection old =
    case old of
        Evergreen.V59.AtChat.UserSession.UserOption_TwoFactorAuthentication ->
            Evergreen.V64.AtChat.UserSession.UserOption_TwoFactorAuthentication

        Evergreen.V59.AtChat.UserSession.UserOption_Settings ->
            Evergreen.V64.AtChat.UserSession.UserOption_Settings

        Evergreen.V59.AtChat.UserSession.UserOption_WhitelistedDomains ->
            Evergreen.V64.AtChat.UserSession.UserOption_WhitelistedDomains

        Evergreen.V59.AtChat.UserSession.UserOption_E2ee ->
            Evergreen.V64.AtChat.UserSession.UserOption_E2ee

        Evergreen.V59.AtChat.UserSession.UserOption_Discord ->
            Evergreen.V64.AtChat.UserSession.UserOption_Discord

        Evergreen.V59.AtChat.UserSession.UserOption_ConnectedDevices ->
            Evergreen.V64.AtChat.UserSession.UserOption_ConnectedDevices

        Evergreen.V59.AtChat.UserSession.UserOption_Debug ->
            Evergreen.V64.AtChat.UserSession.UserOption_Debug

        Evergreen.V59.AtChat.UserSession.UserOption_Privacy ->
            Evergreen.V64.AtChat.UserSession.UserOption_Privacy

        Evergreen.V59.AtChat.UserSession.UserOption_Slack ->
            Evergreen.V64.AtChat.UserSession.UserOption_Slack

        Evergreen.V59.AtChat.UserSession.UserOption_GuildOrder ->
            Evergreen.V64.AtChat.UserSession.UserOption_GuildOrder


migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser :
    Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers.DiscordFrontendCurrentUser
    -> Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers.DiscordFrontendCurrentUser
migrate_AtChat_LinkedAndOtherDiscordUsers_DiscordFrontendCurrentUser old =
    { name = old.name
    , color = old.color
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , email = old.email
    , needsAuthAgain = old.needsAuthAgain
    , linkedAt = old.linkedAt
    , isLoadingData = old.isLoadingData
    }


migrate_AtChat_LocalState_LastBackup :
    Evergreen.V59.AtChat.LocalState.LastBackup
    -> Evergreen.V64.AtChat.LocalState.LastBackup
migrate_AtChat_LocalState_LastBackup old =
    { createdAt = old.createdAt
    , contents = migrate_AtChat_LocalState_BackupContents old.contents
    }


migrate_AtChat_LocalState_LoadingDiscordChannel :
    (old_messages -> new_messages)
    -> Evergreen.V59.AtChat.LocalState.LoadingDiscordChannel old_messages
    -> Evergreen.V64.AtChat.LocalState.LoadingDiscordChannel new_messages
migrate_AtChat_LocalState_LoadingDiscordChannel migrate_messages old =
    case old of
        Evergreen.V59.AtChat.LocalState.LoadingDiscordDmChannel w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.LocalState.LoadingDiscordDmChannel
                w3_x0
                w3_x1
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x2)

        Evergreen.V59.AtChat.LocalState.LoadingDiscordGuildChannel w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.LocalState.LoadingDiscordGuildChannel
                w3_x0
                w3_x1
                w3_x2
                (migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages w3_x3)


migrate_AtChat_Message_CallRecordingFile :
    (old_userId -> new_userId)
    -> Evergreen.V59.AtChat.Message.CallRecordingFile old_userId
    -> Evergreen.V64.AtChat.Message.CallRecordingFile new_userId
migrate_AtChat_Message_CallRecordingFile migrate_userId old =
    { recordedBy = migrate_userId old.recordedBy
    , name = old.name
    , startedAt = old.startedAt
    , endedAt = old.endedAt
    , size = old.size
    , uploaded = old.uploaded
    }


migrate_AtChat_Message_CallRecordingZip :
    Evergreen.V59.AtChat.Message.CallRecordingZip
    -> Evergreen.V64.AtChat.Message.CallRecordingZip
migrate_AtChat_Message_CallRecordingZip old =
    { fileHash = migrate_AtChat_FileStatus_FileHash old.fileHash
    , size = old.size
    , fileCount = old.fileCount
    }


migrate_AtChat_Message_ChangeAttachments :
    Evergreen.V59.AtChat.Message.ChangeAttachments
    -> Evergreen.V64.AtChat.Message.ChangeAttachments
migrate_AtChat_Message_ChangeAttachments old =
    case old of
        Evergreen.V59.AtChat.Message.ChangeAttachments w3_x0 ->
            Evergreen.V64.AtChat.Message.ChangeAttachments
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) ->
                            ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_Attachment w3_p1_v )
                        )
                        (SeqDict.toList w3_x0)
                    )
                )

        Evergreen.V59.AtChat.Message.DoNotChangeAttachments ->
            Evergreen.V64.AtChat.Message.DoNotChangeAttachments


migrate_AtChat_Pages_Admin_InitAdminData :
    Evergreen.V59.AtChat.Pages.Admin.InitAdminData
    -> Evergreen.V64.AtChat.Pages.Admin.InitAdminData
migrate_AtChat_Pages_Admin_InitAdminData old =
    { emailNotificationsEnabled = old.emailNotificationsEnabled
    , twoFactorAuthentication = old.twoFactorAuthentication
    , privateVapidKey = migrate_AtChat_LocalState_PrivateVapidKey old.privateVapidKey
    , openRouterKey = old.openRouterKey
    , notifyAdminsToken = old.notifyAdminsToken
    , notifyAdminsBotUserId = old.notifyAdminsBotUserId
    , postmarkApiKey = old.postmarkApiKey
    , loadingDiscordChannels =
        SeqDict.map
            (\_ -> migrate_AtChat_LocalState_LoadingDiscordChannel identity)
            old.loadingDiscordChannels
    , signupsEnabled = old.signupsEnabled
    , discordLinkingEnabled = old.discordLinkingEnabled
    , discordLinkLimit = old.discordLinkLimit
    , slackLinkingEnabled = old.slackLinkingEnabled
    , slackLinkLimit = old.slackLinkLimit
    , logs = migrate_AtChat_Pagination_Pagination migrate_AtChat_LocalState_LogWithTime old.logs
    , connections =
        List.map
            (\( w3_t2_0, w3_t2_1 ) ->
                ( w3_t2_0, migrate_NonemptyDict_NonemptyDict identity migrate_AtChat_LocalState_ConnectionData w3_t2_1 )
            )
            old.connections
    , filesCount = old.filesCount
    , vulnerabilityChecks = old.vulnerabilityChecks
    , checkToFrontendValidation = migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid old.checkToFrontendValidation
    , serverSecretRegeneratedAt = old.serverSecretRegeneratedAt
    , lastBackup = Maybe.map migrate_AtChat_LocalState_LastBackup old.lastBackup
    , wordSpellingGameEnglish = migrate_AtChat_LocalState_WordSpellingGameStatus old.wordSpellingGameEnglish
    , wordSpellingGameSwedish = migrate_AtChat_LocalState_WordSpellingGameStatus old.wordSpellingGameSwedish
    , seqDictWorks = old.seqDictWorks
    }


migrate_AtChat_Protocol_RepliedToData :
    Evergreen.V59.AtChat.Protocol.RepliedToData
    -> Evergreen.V64.AtChat.Protocol.RepliedToData
migrate_AtChat_Protocol_RepliedToData old =
    case old of
        Evergreen.V59.AtChat.Protocol.NoReplyData ->
            Evergreen.V64.AtChat.Protocol.NoReplyData

        Evergreen.V59.AtChat.Protocol.RepliedToMessage w3_x0 ->
            Evergreen.V64.AtChat.Protocol.RepliedToMessage (migrate_AtChat_Message_Message identity identity w3_x0)

        Evergreen.V59.AtChat.Protocol.RepliedToThreadMessage w3_x0 ->
            Evergreen.V64.AtChat.Protocol.RepliedToThreadMessage
                (migrate_AtChat_Message_Message identity identity w3_x0)

        Evergreen.V59.AtChat.Protocol.RepliedToGame w3_x0 ->
            Evergreen.V64.AtChat.Protocol.RepliedToGame (migrate_AtChat_Game_LoadedMatch w3_x0)


migrate_AtChat_UserSession_DiscordFrontendUser :
    Evergreen.V59.AtChat.UserSession.DiscordFrontendUser
    -> Evergreen.V64.AtChat.UserSession.DiscordFrontendUser
migrate_AtChat_UserSession_DiscordFrontendUser old =
    { name = old.name
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , color = old.color
    }


migrate_Sprite_Style : Evergreen.V63.Sprite.Style -> Evergreen.V64.Sprite.Style
migrate_Sprite_Style old =
    case old of
        Evergreen.V63.Sprite.Regular ->
            Evergreen.V64.Sprite.Regular

        Evergreen.V63.Sprite.Bold ->
            Evergreen.V64.Sprite.Bold

        Evergreen.V63.Sprite.Italic ->
            Evergreen.V64.Sprite.Italic

        Evergreen.V63.Sprite.BoldItalic ->
            Evergreen.V64.Sprite.BoldItalic


migrate_Sprite_TileEdge : Evergreen.V63.Sprite.TileEdge -> Evergreen.V64.Sprite.TileEdge
migrate_Sprite_TileEdge old =
    case old of
        Evergreen.V63.Sprite.Repeat ->
            Evergreen.V64.Sprite.Repeat

        Evergreen.V63.Sprite.Clamp ->
            Evergreen.V64.Sprite.Clamp


migrate_News_Types_Emphasis : Evergreen.V63.News.Types.Emphasis -> Evergreen.V64.News.Types.Emphasis
migrate_News_Types_Emphasis old =
    case old of
        Evergreen.V63.News.Types.ToggleItalic ->
            Evergreen.V64.News.Types.ToggleItalic

        Evergreen.V63.News.Types.ToggleBold ->
            Evergreen.V64.News.Types.ToggleBold

        Evergreen.V63.News.Types.ToggleBoldItalic ->
            Evergreen.V64.News.Types.ToggleBoldItalic


migrate_AtChat_Embed_EmbedImageFormat :
    Evergreen.V59.AtChat.Embed.EmbedImageFormat
    -> Evergreen.V64.AtChat.Embed.EmbedImageFormat
migrate_AtChat_Embed_EmbedImageFormat old =
    case old of
        Evergreen.V59.AtChat.Embed.Png ->
            Evergreen.V64.AtChat.Embed.Png

        Evergreen.V59.AtChat.Embed.Jpeg ->
            Evergreen.V64.AtChat.Embed.Jpeg

        Evergreen.V59.AtChat.Embed.Gif ->
            Evergreen.V64.AtChat.Embed.Gif

        Evergreen.V59.AtChat.Embed.WebP ->
            Evergreen.V64.AtChat.Embed.WebP

        Evergreen.V59.AtChat.Embed.Pnm ->
            Evergreen.V64.AtChat.Embed.Pnm

        Evergreen.V59.AtChat.Embed.Tiff ->
            Evergreen.V64.AtChat.Embed.Tiff

        Evergreen.V59.AtChat.Embed.Tga ->
            Evergreen.V64.AtChat.Embed.Tga

        Evergreen.V59.AtChat.Embed.Dds ->
            Evergreen.V64.AtChat.Embed.Dds

        Evergreen.V59.AtChat.Embed.Bmp ->
            Evergreen.V64.AtChat.Embed.Bmp

        Evergreen.V59.AtChat.Embed.Ico ->
            Evergreen.V64.AtChat.Embed.Ico

        Evergreen.V59.AtChat.Embed.Hdr ->
            Evergreen.V64.AtChat.Embed.Hdr

        Evergreen.V59.AtChat.Embed.OpenExr ->
            Evergreen.V64.AtChat.Embed.OpenExr

        Evergreen.V59.AtChat.Embed.Farbfeld ->
            Evergreen.V64.AtChat.Embed.Farbfeld

        Evergreen.V59.AtChat.Embed.Avif ->
            Evergreen.V64.AtChat.Embed.Avif

        Evergreen.V59.AtChat.Embed.Qoi ->
            Evergreen.V64.AtChat.Embed.Qoi


migrate_AtChat_FileStatus_ImageMetadata :
    Evergreen.V59.AtChat.FileStatus.ImageMetadata
    -> Evergreen.V64.AtChat.FileStatus.ImageMetadata
migrate_AtChat_FileStatus_ImageMetadata old =
    { imageSize = migrate_Coord_Coord old.imageSize
    , orientation = Maybe.map migrate_AtChat_FileStatus_Orientation old.orientation
    , gpsLocation = Maybe.map migrate_AtChat_FileStatus_Location old.gpsLocation
    , cameraOwner = old.cameraOwner
    , exposureTime = Maybe.map migrate_AtChat_FileStatus_ExposureTime old.exposureTime
    , fNumber = old.fNumber
    , focalLength = old.focalLength
    , isoSpeedRating = old.isoSpeedRating
    , make = old.make
    , model = old.model
    , software = old.software
    , userComment = old.userComment
    }


migrate_AtChat_FileStatus_VideoMetadata :
    Evergreen.V59.AtChat.FileStatus.VideoMetadata
    -> Evergreen.V64.AtChat.FileStatus.VideoMetadata
migrate_AtChat_FileStatus_VideoMetadata old =
    { videoSize = migrate_Coord_Coord old.videoSize
    , createdAt = old.createdAt
    , orientation = migrate_AtChat_FileStatus_Orientation old.orientation
    , codec = old.codec
    , title = old.title
    , gpsLocation = Maybe.map migrate_AtChat_FileStatus_Location old.gpsLocation
    , duration = Maybe.map (\w3_e1 -> Quantity.unsafe (Quantity.unwrap w3_e1)) old.duration
    }


migrate_AtChat_FileStatus_AesPrivateKey :
    Evergreen.V59.AtChat.FileStatus.AesPrivateKey
    -> Evergreen.V64.AtChat.FileStatus.AesPrivateKey
migrate_AtChat_FileStatus_AesPrivateKey old =
    case old of
        Evergreen.V59.AtChat.FileStatus.AesPrivateKey w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.AesPrivateKey w3_x0


migrate_AtChat_FileStatus_EncryptedThumbnail :
    Evergreen.V59.AtChat.FileStatus.EncryptedThumbnail
    -> Evergreen.V64.AtChat.FileStatus.EncryptedThumbnail
migrate_AtChat_FileStatus_EncryptedThumbnail old =
    case old of
        Evergreen.V59.AtChat.FileStatus.NoEncryptedThumbnail ->
            Evergreen.V64.AtChat.FileStatus.NoEncryptedThumbnail

        Evergreen.V59.AtChat.FileStatus.HasEncryptedThumbnail ->
            Evergreen.V64.AtChat.FileStatus.HasEncryptedThumbnail


migrate_AtChat_Drawing_Stroke : Evergreen.V59.AtChat.Drawing.Stroke -> Evergreen.V64.AtChat.Drawing.Stroke
migrate_AtChat_Drawing_Stroke old =
    { points = old.points
    }


migrate_AtChat_MessageArray_Run :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.MessageArray.Run old_messageId old_userId old_channelId
    -> Evergreen.V64.AtChat.MessageArray.Run new_messageId new_userId new_channelId
migrate_AtChat_MessageArray_Run migrate_userId migrate_channelId old =
    { start = old.start
    , values = Array.map (migrate_AtChat_Message_Message migrate_userId migrate_channelId) old.values
    }


migrate_AtChat_DmChannel_E2eeEnabledData :
    Evergreen.V59.AtChat.DmChannel.E2eeEnabledData
    -> Evergreen.V64.AtChat.DmChannel.E2eeEnabledData
migrate_AtChat_DmChannel_E2eeEnabledData old =
    { enabledAt = old.enabledAt
    , requestedBy = old.requestedBy
    }


migrate_AtChat_Game_FrontendGameData :
    Evergreen.V59.AtChat.Game.FrontendGameData
    -> Evergreen.V64.AtChat.Game.FrontendGameData
migrate_AtChat_Game_FrontendGameData old =
    case old of
        Evergreen.V59.AtChat.Game.FrontendGameData_Go w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Game.FrontendGameData_Go w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.Game.FrontendGameData_WordSpellingGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Game.FrontendGameData_WordSpellingGame
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_WordSpellingGame_ActionWithTime w3_x1)
                (migrate_AtChat_WordSpellingGame_Shared w3_x2)

        Evergreen.V59.AtChat.Game.FrontendGameData_SheepGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Game.FrontendGameData_SheepGame
                (migrate_AtChat_SheepGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_SheepGame_ActionWithTime w3_x1)
                (migrate_AtChat_SheepGame_Shared w3_x2)


migrate_AtChat_Message_GameType : Evergreen.V59.AtChat.Message.GameType -> Evergreen.V64.AtChat.Message.GameType
migrate_AtChat_Message_GameType old =
    case old of
        Evergreen.V59.AtChat.Message.GameType_Go ->
            Evergreen.V64.AtChat.Message.GameType_Go

        Evergreen.V59.AtChat.Message.GameType_WordSpellingGame ->
            Evergreen.V64.AtChat.Message.GameType_WordSpellingGame

        Evergreen.V59.AtChat.Message.GameType_SheepGame ->
            Evergreen.V64.AtChat.Message.GameType_SheepGame


migrate_AtChat_FileStatus_BackendFileData :
    Evergreen.V59.AtChat.FileStatus.BackendFileData
    -> Evergreen.V64.AtChat.FileStatus.BackendFileData
migrate_AtChat_FileStatus_BackendFileData old =
    { fileSize = old.fileSize
    , imageSize = Maybe.map migrate_Coord_Coord old.imageSize
    }


migrate_AtChat_LocalState_AdminDataStatus :
    (old_a -> new_a)
    -> Evergreen.V59.AtChat.LocalState.AdminDataStatus old_a
    -> Evergreen.V64.AtChat.LocalState.AdminDataStatus new_a
migrate_AtChat_LocalState_AdminDataStatus migrate_a old =
    case old of
        Evergreen.V59.AtChat.LocalState.AdminDataNotLoaded ->
            Evergreen.V64.AtChat.LocalState.AdminDataNotLoaded

        Evergreen.V59.AtChat.LocalState.AdminDataLoading ->
            Evergreen.V64.AtChat.LocalState.AdminDataLoading

        Evergreen.V59.AtChat.LocalState.AdminDataLoaded w3_x0 ->
            Evergreen.V64.AtChat.LocalState.AdminDataLoaded (migrate_a w3_x0)


migrate_AtChat_LocalState_AdminData_DeletedGuild :
    Evergreen.V59.AtChat.LocalState.AdminData_DeletedGuild
    -> Evergreen.V64.AtChat.LocalState.AdminData_DeletedGuild
migrate_AtChat_LocalState_AdminData_DeletedGuild old =
    { name = old.name
    , owner = old.owner
    , memberCount = old.memberCount
    , deletedAt = old.deletedAt
    }


migrate_AtChat_LocalState_AdminData_DiscordDmChannel :
    Evergreen.V59.AtChat.LocalState.AdminData_DiscordDmChannel
    -> Evergreen.V64.AtChat.LocalState.AdminData_DiscordDmChannel
migrate_AtChat_LocalState_AdminData_DiscordDmChannel old =
    { members = old.members
    , messageCount = old.messageCount
    , firstMessage = Maybe.map (migrate_AtChat_Message_Message identity identity) old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_DiscordGuild :
    Evergreen.V59.AtChat.LocalState.AdminData_DiscordGuild
    -> Evergreen.V64.AtChat.LocalState.AdminData_DiscordGuild
migrate_AtChat_LocalState_AdminData_DiscordGuild old =
    { name = old.name
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_DiscordChannel) old.channels
    , membersAndOwner = old.membersAndOwner
    , roles = SeqDict.map (\_ -> migrate_AtChat_LocalState_DiscordRole) old.roles
    }


migrate_AtChat_LocalState_AdminData_DmChannel :
    Evergreen.V59.AtChat.LocalState.AdminData_DmChannel
    -> Evergreen.V64.AtChat.LocalState.AdminData_DmChannel
migrate_AtChat_LocalState_AdminData_DmChannel old =
    { messageCount = old.messageCount
    , threadCount = old.threadCount
    }


migrate_AtChat_LocalState_AdminData_Guild :
    Evergreen.V59.AtChat.LocalState.AdminData_Guild
    -> Evergreen.V64.AtChat.LocalState.AdminData_Guild
migrate_AtChat_LocalState_AdminData_Guild old =
    { name = old.name
    , channels = SeqDict.map (\_ -> migrate_AtChat_LocalState_AdminData_GuildChannel) old.channels
    , memberCount = old.memberCount
    , owner = old.owner
    }


migrate_AtChat_LocalState_AdminData_SlackDmChannel :
    Evergreen.V59.AtChat.LocalState.AdminData_SlackDmChannel
    -> Evergreen.V64.AtChat.LocalState.AdminData_SlackDmChannel
migrate_AtChat_LocalState_AdminData_SlackDmChannel old =
    { teamId = old.teamId
    , members = old.members
    , messageCount = old.messageCount
    , firstMessage = Maybe.map (migrate_AtChat_Message_Message identity identity) old.firstMessage
    }


migrate_AtChat_LocalState_AdminData_SlackWorkspace :
    Evergreen.V59.AtChat.LocalState.AdminData_SlackWorkspace
    -> Evergreen.V64.AtChat.LocalState.AdminData_SlackWorkspace
migrate_AtChat_LocalState_AdminData_SlackWorkspace old =
    { name = old.name
    , domain = old.domain
    , channels =
        SeqDict.map
            (\_ ->
                \w3_r2 ->
                    { name = w3_r2.name
                    , isPrivate = w3_r2.isPrivate
                    , linkedMembers = w3_r2.linkedMembers
                    , messageCount = w3_r2.messageCount
                    , firstMessage = Maybe.map (migrate_AtChat_Message_Message identity identity) w3_r2.firstMessage
                    }
            )
            old.channels
    , linkedUsers = old.linkedUsers
    , userCount = old.userCount
    }


migrate_AtChat_LocalState_ConnectionData :
    Evergreen.V59.AtChat.LocalState.ConnectionData
    -> Evergreen.V64.AtChat.LocalState.ConnectionData
migrate_AtChat_LocalState_ConnectionData old =
    { lastRequest = migrate_AtChat_LocalState_LastRequest old.lastRequest
    , call = migrate_AtChat_LocalState_CallStatus old.call
    , remoteCallData = old.remoteCallData
    , currentlyViewing = migrate_AtChat_UserSession_Viewing old.currentlyViewing
    , peerToPeerFiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_FileStatus_PeerToPeerId w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.peerToPeerFiles)
            )
    }


migrate_AtChat_LocalState_DeleteOrphanedFilesStatus :
    Evergreen.V59.AtChat.LocalState.DeleteOrphanedFilesStatus
    -> Evergreen.V64.AtChat.LocalState.DeleteOrphanedFilesStatus
migrate_AtChat_LocalState_DeleteOrphanedFilesStatus old =
    case old of
        Evergreen.V59.AtChat.LocalState.NotDeletingOrphanedFiles ->
            Evergreen.V64.AtChat.LocalState.NotDeletingOrphanedFiles

        Evergreen.V59.AtChat.LocalState.DeletingOrphanedFiles ->
            Evergreen.V64.AtChat.LocalState.DeletingOrphanedFiles

        Evergreen.V59.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0 ->
            Evergreen.V64.AtChat.LocalState.DeletingOrphanedFilesFailed w3_x0


migrate_AtChat_LocalState_DiscordUserData_ForAdmin :
    Evergreen.V59.AtChat.LocalState.DiscordUserData_ForAdmin
    -> Evergreen.V64.AtChat.LocalState.DiscordUserData_ForAdmin
migrate_AtChat_LocalState_DiscordUserData_ForAdmin old =
    case old of
        Evergreen.V59.AtChat.LocalState.BasicData_ForAdmin w3_x0 ->
            Evergreen.V64.AtChat.LocalState.BasicData_ForAdmin
                ((\w3_r1 -> { user = w3_r1.user, icon = Maybe.map migrate_AtChat_FileStatus_FileHash w3_r1.icon })
                    w3_x0
                )

        Evergreen.V59.AtChat.LocalState.FullData_ForAdmin w3_x0 ->
            Evergreen.V64.AtChat.LocalState.FullData_ForAdmin
                ((\w3_r1 ->
                    { user = w3_r1.user
                    , linkedTo = w3_r1.linkedTo
                    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash w3_r1.icon
                    , linkedAt = w3_r1.linkedAt
                    , isLoadingData = w3_r1.isLoadingData
                    , gateway = migrate_AtChat_LocalState_DiscordGatewayStatus w3_r1.gateway
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.AtChat.LocalState.NeedsAuthAgain_ForAdmin w3_x0 ->
            Evergreen.V64.AtChat.LocalState.NeedsAuthAgain_ForAdmin
                ((\w3_r1 ->
                    { user = w3_r1.user
                    , linkedTo = w3_r1.linkedTo
                    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash w3_r1.icon
                    , linkedAt = w3_r1.linkedAt
                    }
                 )
                    w3_x0
                )


migrate_AtChat_LocalState_LogWithTime :
    Evergreen.V59.AtChat.LocalState.LogWithTime
    -> Evergreen.V64.AtChat.LocalState.LogWithTime
migrate_AtChat_LocalState_LogWithTime old =
    { time = old.time
    , log = old.log
    }


migrate_AtChat_LocalState_PrivateVapidKey :
    Evergreen.V59.AtChat.LocalState.PrivateVapidKey
    -> Evergreen.V64.AtChat.LocalState.PrivateVapidKey
migrate_AtChat_LocalState_PrivateVapidKey old =
    case old of
        Evergreen.V59.AtChat.LocalState.PrivateVapidKey w3_x0 ->
            Evergreen.V64.AtChat.LocalState.PrivateVapidKey w3_x0


migrate_AtChat_LocalState_ServerSecretStatus :
    Evergreen.V59.AtChat.LocalState.ServerSecretStatus
    -> Evergreen.V64.AtChat.LocalState.ServerSecretStatus
migrate_AtChat_LocalState_ServerSecretStatus old =
    case old of
        Evergreen.V59.AtChat.LocalState.NotBeingRegenerated w3_x0 ->
            Evergreen.V64.AtChat.LocalState.NotBeingRegenerated w3_x0

        Evergreen.V59.AtChat.LocalState.BeingRegenerated ->
            Evergreen.V64.AtChat.LocalState.BeingRegenerated

        Evergreen.V59.AtChat.LocalState.RegenerationFailed w3_x0 ->
            Evergreen.V64.AtChat.LocalState.RegenerationFailed w3_x0


migrate_AtChat_LocalState_WebsocketClosedEvent :
    Evergreen.V59.AtChat.LocalState.WebsocketClosedEvent
    -> Evergreen.V64.AtChat.LocalState.WebsocketClosedEvent
migrate_AtChat_LocalState_WebsocketClosedEvent old =
    case old of
        Evergreen.V59.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.LocalState.WebsocketClosed_CloseAndReopenForUser w3_x0 w3_x1

        Evergreen.V59.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.LocalState.WebsocketClosed_UnlinkDiscordUser w3_x0 w3_x1

        Evergreen.V59.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.LocalState.WebsocketClosed_ClosedByBackendForUser w3_x0 w3_x1

        Evergreen.V59.AtChat.LocalState.WebsocketClosed_ListenCloseEvent w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.LocalState.WebsocketClosed_ListenCloseEvent w3_x0 w3_x1 w3_x2 w3_x3


migrate_AtChat_LocalState_WordSpellingGameStatus :
    Evergreen.V59.AtChat.LocalState.WordSpellingGameStatus
    -> Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus
migrate_AtChat_LocalState_WordSpellingGameStatus old =
    case old of
        Evergreen.V59.AtChat.LocalState.WordSpellingGameStatus_NotLoaded ->
            Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_NotLoaded

        Evergreen.V59.AtChat.LocalState.WordSpellingGameStatus_Loading ->
            Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_Loading

        Evergreen.V59.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0 ->
            Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_Error w3_x0

        Evergreen.V59.AtChat.LocalState.WordSpellingGameStatus_Loaded ->
            Evergreen.V64.AtChat.LocalState.WordSpellingGameStatus_Loaded


migrate_AtChat_Pagination_Pagination :
    (old_a -> new_a)
    -> Evergreen.V59.AtChat.Pagination.Pagination old_a
    -> Evergreen.V59.AtChat.Pagination.Pagination new_a
migrate_AtChat_Pagination_Pagination migrate_a old =
    { pages = SeqDict.map (\_ -> migrate_AtChat_Pagination_PageStatus migrate_a) old.pages
    , currentPage = old.currentPage
    , previousPage = old.previousPage
    , totalItems = old.totalItems
    }


migrate_AtChat_User_BackendUser : Evergreen.V59.AtChat.User.BackendUser -> Evergreen.V64.AtChat.User.BackendUser
migrate_AtChat_User_BackendUser old =
    { name = old.name
    , color = old.color
    , isAdmin = old.isAdmin
    , email = migrate_AtChat_User_BackendUserStatus old.email
    , recentLoginEmails = old.recentLoginEmails
    , lastLogPageViewed = old.lastLogPageViewed
    , createdAt = old.createdAt
    , emailNotifications = migrate_AtChat_User_EmailNotifications old.emailNotifications
    , embedVisibility = migrate_AtChat_User_EmbedVisibility old.embedVisibility
    , deletedMessageVisibility = migrate_AtChat_User_DeletedMessageVisibility old.deletedMessageVisibility
    , lastEmailNotification = old.lastEmailNotification
    , lastViewedMessage = old.lastViewedMessage
    , lastViewedThreadMessage = old.lastViewedThreadMessage
    , lastDmViewed = migrate_AtChat_User_LastDmViewed old.lastDmViewed
    , lastChannelViewed = old.lastChannelViewed
    , lastDiscordChannelViewed = old.lastDiscordChannelViewed
    , lastSlackChannelViewed = old.lastSlackChannelViewed
    , icon = Maybe.map migrate_AtChat_FileStatus_FileHash old.icon
    , notifyOnAllMessages = old.notifyOnAllMessages
    , discordNotifyOnAllMessages = old.discordNotifyOnAllMessages
    , slackNotifyOnAllMessages = old.slackNotifyOnAllMessages
    , directMentions = old.directMentions
    , discordDirectMentions = old.discordDirectMentions
    , slackDirectMentions = old.slackDirectMentions
    , lastPushNotification = old.lastPushNotification
    , linkDiscordAcknowledgementIsChecked = old.linkDiscordAcknowledgementIsChecked
    , linkSlackAcknowledgementIsChecked = old.linkSlackAcknowledgementIsChecked
    , domainWhitelist = SeqSet.fromList (List.map migrate_AtChat_RichText_Domain (SeqSet.toList old.domainWhitelist))
    , emojiConfig = old.emojiConfig
    , availableStickers = old.availableStickers
    , availableCustomEmojis = old.availableCustomEmojis
    , muteSettings = old.muteSettings
    , publicKey = old.publicKey
    , e2eeRisksAccepted = old.e2eeRisksAccepted
    , deleteAccountAt = old.deleteAccountAt
    , guildOrder = old.guildOrder
    }


migrate_NonemptyDict_NonemptyDict :
    (old_id -> new_id)
    -> (old_a -> new_a)
    -> Evergreen.V59.NonemptyDict.NonemptyDict old_id old_a
    -> Evergreen.V59.NonemptyDict.NonemptyDict new_id new_a
migrate_NonemptyDict_NonemptyDict migrate_id migrate_a old =
    case old of
        Evergreen.V59.NonemptyDict.NonemptyDict w3_x0 w3_x1 w3_x2 ->
            Evergreen.V59.NonemptyDict.NonemptyDict
                (migrate_id w3_x0)
                (migrate_a w3_x1)
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_a w3_p1_v ))
                        (SeqDict.toList w3_x2)
                    )
                )


migrate_AtChat_Thread_DiscordFrontendThread :
    Evergreen.V59.AtChat.Thread.DiscordFrontendThread
    -> Evergreen.V64.AtChat.Thread.DiscordFrontendThread
migrate_AtChat_Thread_DiscordFrontendThread old =
    { messages = migrate_AtChat_MessageArray_MessageArray identity identity old.messages
    , visibleMessages = old.visibleMessages
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing identity) old.dateDividerDrawings
    }


migrate_AtChat_LocalState_Archived :
    Evergreen.V59.AtChat.LocalState.Archived
    -> Evergreen.V64.AtChat.LocalState.Archived
migrate_AtChat_LocalState_Archived old =
    { archivedAt = old.archivedAt
    , archivedBy = old.archivedBy
    }


migrate_AtChat_Thread_FrontendGenericThread :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.Thread.FrontendGenericThread old_userId old_channelId
    -> Evergreen.V64.AtChat.Thread.FrontendGenericThread new_userId new_channelId
migrate_AtChat_Thread_FrontendGenericThread migrate_userId migrate_channelId old =
    { messages = migrate_AtChat_MessageArray_MessageArray migrate_userId migrate_channelId old.messages
    , visibleMessages = old.visibleMessages
    , dateDividerDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing migrate_userId) old.dateDividerDrawings
    }


migrate_AtChat_CustomEmoji_CustomEmojiUrl :
    Evergreen.V59.AtChat.CustomEmoji.CustomEmojiUrl
    -> Evergreen.V64.AtChat.CustomEmoji.CustomEmojiUrl
migrate_AtChat_CustomEmoji_CustomEmojiUrl old =
    case old of
        Evergreen.V59.AtChat.CustomEmoji.CustomEmojiInternal w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.CustomEmoji.CustomEmojiInternal
                (migrate_AtChat_FileStatus_FileHash w3_x0)
                (Maybe.map migrate_Coord_Coord w3_x1)

        Evergreen.V59.AtChat.CustomEmoji.CustomEmojiLoading ->
            Evergreen.V64.AtChat.CustomEmoji.CustomEmojiLoading


migrate_AtChat_CustomEmoji_EmojiName :
    Evergreen.V59.AtChat.CustomEmoji.EmojiName
    -> Evergreen.V64.AtChat.CustomEmoji.EmojiName
migrate_AtChat_CustomEmoji_EmojiName old =
    case old of
        Evergreen.V59.AtChat.CustomEmoji.EmojiName w3_x0 ->
            Evergreen.V64.AtChat.CustomEmoji.EmojiName w3_x0


migrate_AtChat_Sticker_StickerUrl : Evergreen.V59.AtChat.Sticker.StickerUrl -> Evergreen.V64.AtChat.Sticker.StickerUrl
migrate_AtChat_Sticker_StickerUrl old =
    case old of
        Evergreen.V59.AtChat.Sticker.StickerInternal w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Sticker.StickerInternal
                (migrate_AtChat_FileStatus_FileHash w3_x0)
                (Maybe.map migrate_Coord_Coord w3_x1)

        Evergreen.V59.AtChat.Sticker.DiscordStandardSticker w3_x0 ->
            Evergreen.V64.AtChat.Sticker.DiscordStandardSticker w3_x0

        Evergreen.V59.AtChat.Sticker.StickerLoading ->
            Evergreen.V64.AtChat.Sticker.StickerLoading


migrate_AtChat_User_LastDmViewed : Evergreen.V59.AtChat.User.LastDmViewed -> Evergreen.V64.AtChat.User.LastDmViewed
migrate_AtChat_User_LastDmViewed old =
    case old of
        Evergreen.V59.AtChat.User.DmChannelLastViewed w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.User.DmChannelLastViewed w3_x0 w3_x1

        Evergreen.V59.AtChat.User.DiscordDmChannelLastViewed w3_x0 ->
            Evergreen.V64.AtChat.User.DiscordDmChannelLastViewed w3_x0

        Evergreen.V59.AtChat.User.NoLastDmViewed ->
            Evergreen.V64.AtChat.User.NoLastDmViewed


migrate_AtChat_UserSession_LastViewedGuild :
    Evergreen.V59.AtChat.UserSession.LastViewedGuild
    -> Evergreen.V64.AtChat.UserSession.LastViewedGuild
migrate_AtChat_UserSession_LastViewedGuild old =
    case old of
        Evergreen.V59.AtChat.UserSession.LastViewedGuild w3_x0 ->
            Evergreen.V64.AtChat.UserSession.LastViewedGuild w3_x0

        Evergreen.V59.AtChat.UserSession.LastViewedDiscordGuild w3_x0 ->
            Evergreen.V64.AtChat.UserSession.LastViewedDiscordGuild w3_x0

        Evergreen.V59.AtChat.UserSession.LastViewedSlackWorkspace w3_x0 ->
            Evergreen.V64.AtChat.UserSession.LastViewedSlackWorkspace w3_x0


migrate_AtChat_UserSession_PushSubscription :
    Evergreen.V59.AtChat.UserSession.PushSubscription
    -> Evergreen.V64.AtChat.UserSession.PushSubscription
migrate_AtChat_UserSession_PushSubscription old =
    case old of
        Evergreen.V59.AtChat.UserSession.NotSubscribed ->
            Evergreen.V64.AtChat.UserSession.NotSubscribed

        Evergreen.V59.AtChat.UserSession.Subscribed w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.UserSession.Subscribed w3_x0 w3_x1

        Evergreen.V59.AtChat.UserSession.SubscriptionError w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.UserSession.SubscriptionError w3_x0 w3_x1

        Evergreen.V59.AtChat.UserSession.SubscriptionJsException w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.UserSession.SubscriptionJsException w3_x0 w3_x1


migrate_AtChat_UserSession_Viewing_ChannelData :
    Evergreen.V59.AtChat.UserSession.Viewing_ChannelData
    -> Evergreen.V64.AtChat.UserSession.Viewing_ChannelData
migrate_AtChat_UserSession_Viewing_ChannelData old =
    { id = old.id
    , channelHeaderTab = Maybe.map migrate_AtChat_UserSession_ChannelHeaderTab old.channelHeaderTab
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_ChannelThreadData :
    Evergreen.V59.AtChat.UserSession.Viewing_ChannelThreadData
    -> Evergreen.V64.AtChat.UserSession.Viewing_ChannelThreadData
migrate_AtChat_UserSession_Viewing_ChannelThreadData old =
    { id = old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DiscordChannelData :
    Evergreen.V59.AtChat.UserSession.Viewing_DiscordChannelData
    -> Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannelData
migrate_AtChat_UserSession_Viewing_DiscordChannelData old =
    { id = old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData :
    Evergreen.V59.AtChat.UserSession.Viewing_DiscordChannelThreadData
    -> Evergreen.V64.AtChat.UserSession.Viewing_DiscordChannelThreadData
migrate_AtChat_UserSession_Viewing_DiscordChannelThreadData old =
    { id = old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DiscordDmData :
    Evergreen.V59.AtChat.UserSession.Viewing_DiscordDmData
    -> Evergreen.V64.AtChat.UserSession.Viewing_DiscordDmData
migrate_AtChat_UserSession_Viewing_DiscordDmData old =
    { id = old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DmData :
    Evergreen.V59.AtChat.UserSession.Viewing_DmData
    -> Evergreen.V64.AtChat.UserSession.Viewing_DmData
migrate_AtChat_UserSession_Viewing_DmData old =
    { id = old.id
    , channelHeaderTab = Maybe.map migrate_AtChat_UserSession_ChannelHeaderTab old.channelHeaderTab
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_DmThreadData :
    Evergreen.V59.AtChat.UserSession.Viewing_DmThreadData
    -> Evergreen.V64.AtChat.UserSession.Viewing_DmThreadData
migrate_AtChat_UserSession_Viewing_DmThreadData old =
    { id = old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackChannelData :
    Evergreen.V59.AtChat.UserSession.Viewing_SlackChannelData
    -> Evergreen.V64.AtChat.UserSession.Viewing_SlackChannelData
migrate_AtChat_UserSession_Viewing_SlackChannelData old =
    { id = old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackChannelThreadData :
    Evergreen.V59.AtChat.UserSession.Viewing_SlackChannelThreadData
    -> Evergreen.V64.AtChat.UserSession.Viewing_SlackChannelThreadData
migrate_AtChat_UserSession_Viewing_SlackChannelThreadData old =
    { id = old.id
    , threadId = old.threadId
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackDmData :
    Evergreen.V59.AtChat.UserSession.Viewing_SlackDmData
    -> Evergreen.V64.AtChat.UserSession.Viewing_SlackDmData
migrate_AtChat_UserSession_Viewing_SlackDmData old =
    { id = old.id
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_UserSession_Viewing_SlackDmThreadData :
    Evergreen.V59.AtChat.UserSession.Viewing_SlackDmThreadData
    -> Evergreen.V64.AtChat.UserSession.Viewing_SlackDmThreadData
migrate_AtChat_UserSession_Viewing_SlackDmThreadData old =
    { id = old.id
    , threadId = old.threadId
    , previouslyLastViewedMessage =
        migrate_AtChat_UserSession_PreviouslyLastViewedMessage
            old.previouslyLastViewedMessage
    }


migrate_AtChat_Game_LoadedMatch : Evergreen.V59.AtChat.Game.LoadedMatch -> Evergreen.V64.AtChat.Game.LoadedMatch
migrate_AtChat_Game_LoadedMatch old =
    { gameData = migrate_AtChat_Game_BackendGameData old.gameData
    , publicLink = old.publicLink
    }


migrate_AtChat_Drawing_MessageAnchor :
    Evergreen.V59.AtChat.Drawing.MessageAnchor
    -> Evergreen.V64.AtChat.Drawing.MessageAnchor
migrate_AtChat_Drawing_MessageAnchor old =
    case old of
        Evergreen.V59.AtChat.Drawing.UserIconAnchor ->
            Evergreen.V64.AtChat.Drawing.UserIconAnchor

        Evergreen.V59.AtChat.Drawing.TimestampAnchor ->
            Evergreen.V64.AtChat.Drawing.TimestampAnchor

        Evergreen.V59.AtChat.Drawing.ImageAttachmentAnchor w3_x0 ->
            Evergreen.V64.AtChat.Drawing.ImageAttachmentAnchor (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.Drawing.EmbedImageAnchor w3_x0 ->
            Evergreen.V64.AtChat.Drawing.EmbedImageAnchor w3_x0

        Evergreen.V59.AtChat.Drawing.CardAnchor ->
            Evergreen.V64.AtChat.Drawing.CardAnchor


migrate_AtChat_SheepGame_LocalChange :
    Evergreen.V59.AtChat.SheepGame.LocalChange
    -> Evergreen.V64.AtChat.SheepGame.LocalChange
migrate_AtChat_SheepGame_LocalChange old =
    case old of
        Evergreen.V59.AtChat.SheepGame.StartMatch w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SheepGame.StartMatch w3_x0 (migrate_AtChat_SheepGame_ValidatedSetup w3_x1)

        Evergreen.V59.AtChat.SheepGame.Action w3_x0 ->
            Evergreen.V64.AtChat.SheepGame.Action (migrate_AtChat_SheepGame_ActionWithTime w3_x0)


migrate_AtChat_WordSpellingGame_LocalChange :
    Evergreen.V59.AtChat.WordSpellingGame.LocalChange
    -> Evergreen.V64.AtChat.WordSpellingGame.LocalChange
migrate_AtChat_WordSpellingGame_LocalChange old =
    case old of
        Evergreen.V59.AtChat.WordSpellingGame.StartMatch w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.WordSpellingGame.StartMatch
                w3_x0
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x1)

        Evergreen.V59.AtChat.WordSpellingGame.Action w3_x0 ->
            Evergreen.V64.AtChat.WordSpellingGame.Action (migrate_AtChat_WordSpellingGame_ActionWithTime w3_x0)


migrate_AtChat_Message_CallStartedData :
    (old_userId -> new_userId)
    -> Evergreen.V59.AtChat.Message.CallStartedData old_userId
    -> Evergreen.V64.AtChat.Message.CallStartedData new_userId
migrate_AtChat_Message_CallStartedData migrate_userId old =
    { startedAt = old.startedAt
    , endedAt = old.endedAt
    , startedBy = migrate_userId old.startedBy
    , joinedBy = SeqSet.fromList (List.map migrate_userId (SeqSet.toList old.joinedBy))
    , reactions = SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) old.reactions
    , timestampDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.timestampDrawings
    , cardDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.cardDrawings
    , recordings = Maybe.map (migrate_AtChat_Message_CallRecording migrate_userId) old.recordings
    }


migrate_AtChat_Message_EncryptedUserTextMessageData :
    (old_userId -> new_userId)
    -> Evergreen.V59.AtChat.Message.EncryptedUserTextMessageData old_messageId old_userId
    -> Evergreen.V64.AtChat.Message.EncryptedUserTextMessageData new_messageId new_userId
migrate_AtChat_Message_EncryptedUserTextMessageData migrate_userId old =
    { createdAt = old.createdAt
    , createdBy = migrate_userId old.createdBy
    , content = migrate_AtChat_Encryption_EncryptedData old.content
    , fileHashes = SeqSet.fromList (List.map migrate_AtChat_FileStatus_FileHash (SeqSet.toList old.fileHashes))
    , reactions = SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) old.reactions
    , editedAt = old.editedAt
    , repliedTo = migrate_AtChat_Message_RepliedTo old.repliedTo
    , drawings = Maybe.map (migrate_AtChat_Message_UserTextMessageDrawings migrate_userId) old.drawings
    }


migrate_AtChat_Message_GameStartedData :
    (old_userId -> new_userId)
    -> Evergreen.V59.AtChat.Message.GameStartedData old_userId
    -> Evergreen.V64.AtChat.Message.GameStartedData new_userId
migrate_AtChat_Message_GameStartedData migrate_userId old =
    { startedAt = old.startedAt
    , startedBy = migrate_userId old.startedBy
    , reactions = SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) old.reactions
    , gameType = migrate_AtChat_Message_GameType old.gameType
    , timestampDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.timestampDrawings
    , cardDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.cardDrawings
    }


migrate_AtChat_Message_UserTextMessageData :
    (old_userId -> new_userId)
    -> (old_channelId -> new_channelId)
    -> Evergreen.V59.AtChat.Message.UserTextMessageData old_messageId old_userId old_channelId
    -> Evergreen.V64.AtChat.Message.UserTextMessageData new_messageId new_userId new_channelId
migrate_AtChat_Message_UserTextMessageData migrate_userId migrate_channelId old =
    { createdAt = old.createdAt
    , createdBy = migrate_userId old.createdBy
    , content = migrate_AtChat_Message_MessageContent migrate_userId migrate_channelId old.content
    , reactions = SeqDict.map (\_ -> migrate_NonemptySet_NonemptySet migrate_userId) old.reactions
    , editedAt = old.editedAt
    , repliedTo = migrate_AtChat_Message_RepliedTo old.repliedTo
    , drawings = Maybe.map (migrate_AtChat_Message_UserTextMessageDrawings migrate_userId) old.drawings
    }


migrate_NonemptySet_NonemptySet :
    (old_a -> new_a)
    -> Evergreen.V59.NonemptySet.NonemptySet old_a
    -> Evergreen.V59.NonemptySet.NonemptySet new_a
migrate_NonemptySet_NonemptySet migrate_a old =
    case old of
        Evergreen.V59.NonemptySet.NonemptySet w3_x0 w3_x1 ->
            Evergreen.V59.NonemptySet.NonemptySet
                (migrate_a w3_x0)
                (SeqSet.fromList (List.map migrate_a (SeqSet.toList w3_x1)))


migrate_AtChat_Message_RepliedTo :
    Evergreen.V59.AtChat.Message.RepliedTo old_messageId
    -> Evergreen.V64.AtChat.Message.RepliedTo new_messageId
migrate_AtChat_Message_RepliedTo old =
    case old of
        Evergreen.V59.AtChat.Message.NoReply ->
            Evergreen.V64.AtChat.Message.NoReply

        Evergreen.V59.AtChat.Message.RepliedToMessage w3_x0 ->
            Evergreen.V64.AtChat.Message.RepliedToMessage (migrate_AtChat_Id_Id w3_x0)

        Evergreen.V59.AtChat.Message.RepliedToGame w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Message.RepliedToGame w3_x0 (migrate_AtChat_Message_RepliedToGame w3_x1)


migrate_AtChat_Pages_Admin_EditedBackendUser :
    Evergreen.V59.AtChat.Pages.Admin.EditedBackendUser
    -> Evergreen.V64.AtChat.Pages.Admin.EditedBackendUser
migrate_AtChat_Pages_Admin_EditedBackendUser old =
    { name = old.name
    , email = old.email
    , isAdmin = old.isAdmin
    , createdAt = old.createdAt
    , deleteAccountAt = old.deleteAccountAt
    }


migrate_AtChat_UserSession_UnreadOverviewData :
    Evergreen.V59.AtChat.UserSession.UnreadOverviewData
    -> Evergreen.V64.AtChat.UserSession.UnreadOverviewData
migrate_AtChat_UserSession_UnreadOverviewData old =
    { guildChannels =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.guildChannels
    , guildThreads =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.guildThreads
    , dmChannels =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.dmChannels
    , dmThreads = SeqDict.map (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity)) old.dmThreads
    , discordGuildChannels =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.discordGuildChannels
    , discordGuildThreads =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.discordGuildThreads
    , discordDmChannels =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.discordDmChannels
    , discordUsers = SeqDict.map (\_ -> migrate_AtChat_UserSession_DiscordFrontendUser) old.discordUsers
    , slackChannels =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.slackChannels
    , slackThreads =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.slackThreads
    , slackDmChannels =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.slackDmChannels
    , slackDmThreads =
        SeqDict.map
            (\_ -> SeqDict.map (\_ -> migrate_AtChat_Message_Message identity identity))
            old.slackDmThreads
    }


migrate_AtChat_UserSession_ViewDiscordGuildData :
    Evergreen.V59.AtChat.UserSession.ViewDiscordGuildData old_messageId
    -> Evergreen.V64.AtChat.UserSession.ViewDiscordGuildData new_messageId
migrate_AtChat_UserSession_ViewDiscordGuildData old =
    { messages =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Message_Message identity identity w3_p1_v )
                )
                (SeqDict.toList old.messages)
            )
    , newUsers = SeqDict.map (\_ -> migrate_AtChat_UserSession_DiscordFrontendUser) old.newUsers
    }


migrate_AtChat_FileStatus_FileStatus :
    Evergreen.V59.AtChat.FileStatus.FileStatus
    -> Evergreen.V64.AtChat.FileStatus.FileStatus
migrate_AtChat_FileStatus_FileStatus old =
    case old of
        Evergreen.V59.AtChat.FileStatus.FileUploading w3_x0 w3_x1 w3_x2 w3_x3 ->
            Evergreen.V64.AtChat.FileStatus.FileUploading
                w3_x0
                w3_x1
                (migrate_AtChat_FileStatus_ContentType w3_x2)
                (migrate_AtChat_FileStatus_IsEncrypted w3_x3)

        Evergreen.V59.AtChat.FileStatus.FileUploaded w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.FileUploaded (migrate_AtChat_FileStatus_FileData w3_x0)

        Evergreen.V59.AtChat.FileStatus.FilePeerToPeer w3_x0 ->
            Evergreen.V64.AtChat.FileStatus.FilePeerToPeer (migrate_AtChat_FileStatus_PeerToPeerFile w3_x0)

        Evergreen.V59.AtChat.FileStatus.FileError w3_x0 w3_x1 w3_x2 w3_x3 w3_x4 ->
            Evergreen.V64.AtChat.FileStatus.FileError
                w3_x0
                w3_x1
                (migrate_AtChat_FileStatus_ContentType w3_x2)
                w3_x3
                (migrate_AtChat_FileStatus_IsEncrypted w3_x4)


migrate_AtChat_LocalState_BackupContents :
    Evergreen.V59.AtChat.LocalState.BackupContents
    -> Evergreen.V64.AtChat.LocalState.BackupContents
migrate_AtChat_LocalState_BackupContents old =
    case old of
        Evergreen.V59.AtChat.LocalState.FullBackup ->
            Evergreen.V64.AtChat.LocalState.FullBackup

        Evergreen.V59.AtChat.LocalState.SubsetBackup ->
            Evergreen.V64.AtChat.LocalState.SubsetBackup


migrate_AtChat_LocalState_LoadingDiscordChannelStep :
    (old_messages -> new_messages)
    -> Evergreen.V59.AtChat.LocalState.LoadingDiscordChannelStep old_messages
    -> Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelStep new_messages
migrate_AtChat_LocalState_LoadingDiscordChannelStep migrate_messages old =
    case old of
        Evergreen.V59.AtChat.LocalState.LoadingDiscordChannelMessages ->
            Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelMessages

        Evergreen.V59.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0 ->
            Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelMessagesFailed w3_x0

        Evergreen.V59.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.LocalState.LoadingDiscordChannelAttachments w3_x0 (migrate_messages w3_x1)


migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid :
    Evergreen.V59.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
    -> Evergreen.V64.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid
migrate_AtChat_Pages_Admin_TypeThatIsAlwaysInvalid old =
    case old of
        Evergreen.V59.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid ->
            Evergreen.V64.AtChat.Pages.Admin.TypeThatIsAlwaysInvalid


migrate_AtChat_FileStatus_ExposureTime :
    Evergreen.V59.AtChat.FileStatus.ExposureTime
    -> Evergreen.V64.AtChat.FileStatus.ExposureTime
migrate_AtChat_FileStatus_ExposureTime old =
    { numerator = old.numerator
    , denominator = old.denominator
    }


migrate_AtChat_FileStatus_Location :
    Evergreen.V59.AtChat.FileStatus.Location
    -> Evergreen.V64.AtChat.FileStatus.Location
migrate_AtChat_FileStatus_Location old =
    { lat = old.lat
    , lon = old.lon
    }


migrate_AtChat_FileStatus_Orientation :
    Evergreen.V59.AtChat.FileStatus.Orientation
    -> Evergreen.V64.AtChat.FileStatus.Orientation
migrate_AtChat_FileStatus_Orientation old =
    case old of
        Evergreen.V59.AtChat.FileStatus.NoChange ->
            Evergreen.V64.AtChat.FileStatus.NoChange

        Evergreen.V59.AtChat.FileStatus.Rotation90 ->
            Evergreen.V64.AtChat.FileStatus.Rotation90

        Evergreen.V59.AtChat.FileStatus.Rotation180 ->
            Evergreen.V64.AtChat.FileStatus.Rotation180

        Evergreen.V59.AtChat.FileStatus.Rotation270 ->
            Evergreen.V64.AtChat.FileStatus.Rotation270

        Evergreen.V59.AtChat.FileStatus.Mirrored ->
            Evergreen.V64.AtChat.FileStatus.Mirrored

        Evergreen.V59.AtChat.FileStatus.MirroredRotation90 ->
            Evergreen.V64.AtChat.FileStatus.MirroredRotation90

        Evergreen.V59.AtChat.FileStatus.MirroredRotation180 ->
            Evergreen.V64.AtChat.FileStatus.MirroredRotation180

        Evergreen.V59.AtChat.FileStatus.MirroredRotation270 ->
            Evergreen.V64.AtChat.FileStatus.MirroredRotation270


migrate_AtChat_SheepGame_ActionWithTime :
    Evergreen.V59.AtChat.SheepGame.ActionWithTime
    -> Evergreen.V64.AtChat.SheepGame.ActionWithTime
migrate_AtChat_SheepGame_ActionWithTime old =
    { userId = old.userId
    , time = old.time
    , change = migrate_AtChat_SheepGame_Action old.change
    }


migrate_AtChat_SheepGame_Shared : Evergreen.V59.AtChat.SheepGame.Shared -> Evergreen.V64.AtChat.SheepGame.Shared
migrate_AtChat_SheepGame_Shared old =
    { phase = migrate_AtChat_SheepGame_Phase old.phase
    , answers =
        SeqDict.map
            (\_ -> migrate_AtChat_IdArray_IdArray (Maybe.map migrate_AtChat_SheepGame_ValidatedInput))
            old.answers
    , groups = old.groups
    , notes = SeqDict.map (\_ -> Maybe.map migrate_AtChat_SheepGame_ValidatedInput) old.notes
    , questionsRevealed = old.questionsRevealed
    }


migrate_AtChat_SheepGame_ValidatedSetup :
    Evergreen.V59.AtChat.SheepGame.ValidatedSetup
    -> Evergreen.V64.AtChat.SheepGame.ValidatedSetup
migrate_AtChat_SheepGame_ValidatedSetup old =
    { questions = migrate_Nonempty_Nonempty migrate_AtChat_SheepGame_ValidatedInput old.questions
    , createdBy = old.createdBy
    }


migrate_AtChat_WordSpellingGame_ActionWithTime :
    Evergreen.V59.AtChat.WordSpellingGame.ActionWithTime
    -> Evergreen.V64.AtChat.WordSpellingGame.ActionWithTime
migrate_AtChat_WordSpellingGame_ActionWithTime old =
    { userId = old.userId
    , time = old.time
    , change = migrate_AtChat_WordSpellingGame_Action old.change
    }


migrate_AtChat_WordSpellingGame_Shared :
    Evergreen.V59.AtChat.WordSpellingGame.Shared
    -> Evergreen.V64.AtChat.WordSpellingGame.Shared
migrate_AtChat_WordSpellingGame_Shared old =
    { board = SeqDict.map (\_ -> migrate_AtChat_WordSpellingGame_LetterOrWildcard) old.board
    , players = migrate_Nonempty_Nonempty migrate_AtChat_WordSpellingGame_Player old.players
    , turnCount = old.turnCount
    , passingStartedAt = old.passingStartedAt
    , lastPlacement = Maybe.map migrate_AtChat_WordSpellingGame_AnimatedPlacement old.lastPlacement
    , attemptsLeft = old.attemptsLeft
    , reactions =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_WordSpellingGame_ReactionTarget w3_p1_k
                    , migrate_AtChat_WordSpellingGame_Reactions w3_p1_v
                    )
                )
                (SeqDict.toList old.reactions)
            )
    }


migrate_AtChat_WordSpellingGame_ValidatedSetup :
    Evergreen.V59.AtChat.WordSpellingGame.ValidatedSetup
    -> Evergreen.V64.AtChat.WordSpellingGame.ValidatedSetup
migrate_AtChat_WordSpellingGame_ValidatedSetup old =
    { timeControls = old.timeControls
    , traySize = old.traySize
    , fullTrayBonus = old.fullTrayBonus
    , createdBy = old.createdBy
    , seed = old.seed
    , letters = migrate_NonemptyDict_NonemptyDict migrate_AtChat_WordSpellingGame_LetterOrWildcard identity old.letters
    , language = migrate_AtChat_WordSpellingGame_Language old.language
    , placeWordAttempts = old.placeWordAttempts
    }


migrate_AtChat_LocalState_AdminData_DiscordChannel :
    Evergreen.V59.AtChat.LocalState.AdminData_DiscordChannel
    -> Evergreen.V64.AtChat.LocalState.AdminData_DiscordChannel
migrate_AtChat_LocalState_AdminData_DiscordChannel old =
    { name = old.name
    , messageCount = old.messageCount
    , threadCount = old.threadCount
    , threadMessageCount = old.threadMessageCount
    , firstMessage = Maybe.map (migrate_AtChat_Message_Message identity identity) old.firstMessage
    , permissionOverwrites = old.permissionOverwrites
    }


migrate_AtChat_LocalState_AdminData_GuildChannel :
    Evergreen.V59.AtChat.LocalState.AdminData_GuildChannel
    -> Evergreen.V64.AtChat.LocalState.AdminData_GuildChannel
migrate_AtChat_LocalState_AdminData_GuildChannel old =
    { name = old.name
    , messageCount = old.messageCount
    }


migrate_AtChat_LocalState_CallStatus :
    Evergreen.V59.AtChat.LocalState.CallStatus
    -> Evergreen.V64.AtChat.LocalState.CallStatus
migrate_AtChat_LocalState_CallStatus old =
    case old of
        Evergreen.V59.AtChat.LocalState.NotInCall ->
            Evergreen.V64.AtChat.LocalState.NotInCall

        Evergreen.V59.AtChat.LocalState.ConnectedToCall w3_x0 ->
            Evergreen.V64.AtChat.LocalState.ConnectedToCall w3_x0


migrate_AtChat_LocalState_LastRequest :
    Evergreen.V59.AtChat.LocalState.LastRequest
    -> Evergreen.V64.AtChat.LocalState.LastRequest
migrate_AtChat_LocalState_LastRequest old =
    case old of
        Evergreen.V59.AtChat.LocalState.NoRequestsMade ->
            Evergreen.V64.AtChat.LocalState.NoRequestsMade

        Evergreen.V59.AtChat.LocalState.LastRequest w3_x0 ->
            Evergreen.V64.AtChat.LocalState.LastRequest w3_x0


migrate_AtChat_LocalState_DiscordGatewayStatus :
    Evergreen.V59.AtChat.LocalState.DiscordGatewayStatus
    -> Evergreen.V64.AtChat.LocalState.DiscordGatewayStatus
migrate_AtChat_LocalState_DiscordGatewayStatus old =
    { websocketIsOpen = old.websocketIsOpen
    , failedReconnectAttempts = old.failedReconnectAttempts
    }


migrate_AtChat_Pagination_PageStatus :
    (old_a -> new_a)
    -> Evergreen.V59.AtChat.Pagination.PageStatus old_a
    -> Evergreen.V59.AtChat.Pagination.PageStatus new_a
migrate_AtChat_Pagination_PageStatus migrate_a old =
    case old of
        Evergreen.V59.AtChat.Pagination.PageLoading ->
            Evergreen.V59.AtChat.Pagination.PageLoading

        Evergreen.V59.AtChat.Pagination.PageLoaded w3_x0 ->
            Evergreen.V59.AtChat.Pagination.PageLoaded (Array.map migrate_a w3_x0)


migrate_AtChat_User_BackendUserStatus :
    Evergreen.V59.AtChat.User.BackendUserStatus
    -> Evergreen.V64.AtChat.User.BackendUserStatus
migrate_AtChat_User_BackendUserStatus old =
    case old of
        Evergreen.V59.AtChat.User.DeletedUser ->
            Evergreen.V64.AtChat.User.DeletedUser

        Evergreen.V59.AtChat.User.UserHasEmail w3_x0 ->
            Evergreen.V64.AtChat.User.UserHasEmail w3_x0


migrate_AtChat_UserSession_ChannelHeaderTab :
    Evergreen.V59.AtChat.UserSession.ChannelHeaderTab
    -> Evergreen.V64.AtChat.UserSession.ChannelHeaderTab
migrate_AtChat_UserSession_ChannelHeaderTab old =
    case old of
        Evergreen.V59.AtChat.UserSession.ChannelHeaderTab_VoiceChat ->
            Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_VoiceChat

        Evergreen.V59.AtChat.UserSession.ChannelHeaderTab_Games w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_Games
                w3_x0
                (Maybe.map migrate_AtChat_Message_RepliedToGame w3_x1)

        Evergreen.V59.AtChat.UserSession.ChannelHeaderTab_ChannelDescription ->
            Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_ChannelDescription

        Evergreen.V59.AtChat.UserSession.ChannelHeaderTab_Draw ->
            Evergreen.V64.AtChat.UserSession.ChannelHeaderTab_Draw


migrate_AtChat_UserSession_PreviouslyLastViewedMessage :
    Evergreen.V59.AtChat.UserSession.PreviouslyLastViewedMessage old_messageId
    -> Evergreen.V64.AtChat.UserSession.PreviouslyLastViewedMessage new_messageId
migrate_AtChat_UserSession_PreviouslyLastViewedMessage old =
    case old of
        Evergreen.V59.AtChat.UserSession.DontCare ->
            Evergreen.V64.AtChat.UserSession.DontCare

        Evergreen.V59.AtChat.UserSession.PreviouslyLastViewedMessage w3_x0 ->
            Evergreen.V64.AtChat.UserSession.PreviouslyLastViewedMessage (migrate_AtChat_Id_Id w3_x0)


migrate_AtChat_Game_BackendGameData :
    Evergreen.V59.AtChat.Game.BackendGameData
    -> Evergreen.V64.AtChat.Game.BackendGameData
migrate_AtChat_Game_BackendGameData old =
    case old of
        Evergreen.V59.AtChat.Game.GameData_Go w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Game.GameData_Go w3_x0 w3_x1

        Evergreen.V59.AtChat.Game.GameData_WordSpellingGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Game.GameData_WordSpellingGame
                (migrate_AtChat_WordSpellingGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_WordSpellingGame_ActionWithTime w3_x1)
                (migrate_AtChat_WordSpellingGame_Shared w3_x2)

        Evergreen.V59.AtChat.Game.GameData_SheepGame w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.Game.GameData_SheepGame
                (migrate_AtChat_SheepGame_ValidatedSetup w3_x0)
                (Array.map migrate_AtChat_SheepGame_ActionWithTime w3_x1)
                (migrate_AtChat_SheepGame_Shared w3_x2)


migrate_AtChat_Message_CallRecording :
    (old_userId -> new_userId)
    -> Evergreen.V59.AtChat.Message.CallRecording old_userId
    -> Evergreen.V64.AtChat.Message.CallRecording new_userId
migrate_AtChat_Message_CallRecording migrate_userId old =
    { startedAt = old.startedAt
    , participants = migrate_NonemptySet_NonemptySet migrate_userId old.participants
    , files = List.map (migrate_AtChat_Message_CallRecordingFile migrate_userId) old.files
    , finishedUploading = SeqSet.fromList (List.map migrate_userId (SeqSet.toList old.finishedUploading))
    , zip = Maybe.map migrate_AtChat_Message_CallRecordingZip old.zip
    }


migrate_AtChat_Message_UserTextMessageDrawings :
    (old_userId -> new_userId)
    -> Evergreen.V59.AtChat.Message.UserTextMessageDrawings old_userId
    -> Evergreen.V64.AtChat.Message.UserTextMessageDrawings new_userId
migrate_AtChat_Message_UserTextMessageDrawings migrate_userId old =
    { timestampDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.timestampDrawings
    , userIconDrawings = migrate_AtChat_Drawing_Drawing migrate_userId old.userIconDrawings
    , imageAttachmentDrawings =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_Drawing_Drawing migrate_userId w3_p1_v )
                )
                (SeqDict.toList old.imageAttachmentDrawings)
            )
    , embedDrawings = SeqDict.map (\_ -> migrate_AtChat_Drawing_Drawing migrate_userId) old.embedDrawings
    }


migrate_AtChat_Message_RepliedToGame :
    Evergreen.V59.AtChat.Message.RepliedToGame
    -> Evergreen.V64.AtChat.Message.RepliedToGame
migrate_AtChat_Message_RepliedToGame old =
    case old of
        Evergreen.V59.AtChat.Message.RepliedTo_WordSpellingGameMove w3_x0 ->
            Evergreen.V64.AtChat.Message.RepliedTo_WordSpellingGameMove w3_x0

        Evergreen.V59.AtChat.Message.RepliedTo_SheepGameAnswer w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.Message.RepliedTo_SheepGameAnswer w3_x0 w3_x1

        Evergreen.V59.AtChat.Message.RepliedTo_SheepGameNotes w3_x0 ->
            Evergreen.V64.AtChat.Message.RepliedTo_SheepGameNotes w3_x0


migrate_AtChat_SheepGame_Action : Evergreen.V59.AtChat.SheepGame.Action -> Evergreen.V64.AtChat.SheepGame.Action
migrate_AtChat_SheepGame_Action old =
    case old of
        Evergreen.V59.AtChat.SheepGame.SubmittedAnswer w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SheepGame.SubmittedAnswer
                w3_x0
                (Maybe.map migrate_AtChat_SheepGame_ValidatedInput w3_x1)

        Evergreen.V59.AtChat.SheepGame.LockedAnswers ->
            Evergreen.V64.AtChat.SheepGame.LockedAnswers

        Evergreen.V59.AtChat.SheepGame.UnlockedAnswers ->
            Evergreen.V64.AtChat.SheepGame.UnlockedAnswers

        Evergreen.V59.AtChat.SheepGame.ChangedGroup w3_x0 w3_x1 w3_x2 ->
            Evergreen.V64.AtChat.SheepGame.ChangedGroup w3_x0 w3_x1 w3_x2

        Evergreen.V59.AtChat.SheepGame.ChangedNotes w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SheepGame.ChangedNotes w3_x0 (Maybe.map migrate_AtChat_SheepGame_ValidatedInput w3_x1)

        Evergreen.V59.AtChat.SheepGame.FinishedGrouping ->
            Evergreen.V64.AtChat.SheepGame.FinishedGrouping

        Evergreen.V59.AtChat.SheepGame.ChangedQuestionsRevealed w3_x0 ->
            Evergreen.V64.AtChat.SheepGame.ChangedQuestionsRevealed w3_x0

        Evergreen.V59.AtChat.SheepGame.AddedReaction w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SheepGame.AddedReaction (migrate_AtChat_SheepGame_ReactionTarget w3_x0) w3_x1

        Evergreen.V59.AtChat.SheepGame.RemovedReaction w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SheepGame.RemovedReaction (migrate_AtChat_SheepGame_ReactionTarget w3_x0) w3_x1


migrate_AtChat_SheepGame_Phase : Evergreen.V59.AtChat.SheepGame.Phase -> Evergreen.V64.AtChat.SheepGame.Phase
migrate_AtChat_SheepGame_Phase old =
    case old of
        Evergreen.V59.AtChat.SheepGame.Answering ->
            Evergreen.V64.AtChat.SheepGame.Answering

        Evergreen.V59.AtChat.SheepGame.Grouping ->
            Evergreen.V64.AtChat.SheepGame.Grouping

        Evergreen.V59.AtChat.SheepGame.Revealing ->
            Evergreen.V64.AtChat.SheepGame.Revealing


migrate_AtChat_SheepGame_ValidatedInput :
    Evergreen.V59.AtChat.SheepGame.ValidatedInput
    -> Evergreen.V64.AtChat.SheepGame.ValidatedInput
migrate_AtChat_SheepGame_ValidatedInput old =
    { text = migrate_Nonempty_Nonempty (migrate_AtChat_RichText_RichText identity identity) old.text
    , attachedFiles =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_Id_Id w3_p1_k, migrate_AtChat_FileStatus_FileData w3_p1_v ))
                (SeqDict.toList old.attachedFiles)
            )
    , reactions = migrate_AtChat_SheepGame_Reactions old.reactions
    }


migrate_AtChat_WordSpellingGame_Action :
    Evergreen.V59.AtChat.WordSpellingGame.Action
    -> Evergreen.V64.AtChat.WordSpellingGame.Action
migrate_AtChat_WordSpellingGame_Action old =
    case old of
        Evergreen.V59.AtChat.WordSpellingGame.PlaceWord w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.WordSpellingGame.PlaceWord
                (migrate_AtChat_WordSpellingGame_PlacedWord w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid w3_x1)

        Evergreen.V59.AtChat.WordSpellingGame.ReplaceTrayOrPass ->
            Evergreen.V64.AtChat.WordSpellingGame.ReplaceTrayOrPass

        Evergreen.V59.AtChat.WordSpellingGame.JoinGame ->
            Evergreen.V64.AtChat.WordSpellingGame.JoinGame

        Evergreen.V59.AtChat.WordSpellingGame.Premove w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.WordSpellingGame.Premove
                (migrate_AtChat_WordSpellingGame_PlacedWord w3_x0)
                (migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid w3_x1)

        Evergreen.V59.AtChat.WordSpellingGame.CancelPremove ->
            Evergreen.V64.AtChat.WordSpellingGame.CancelPremove

        Evergreen.V59.AtChat.WordSpellingGame.AddedReaction w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.WordSpellingGame.AddedReaction
                (migrate_AtChat_WordSpellingGame_ReactionTarget w3_x0)
                w3_x1

        Evergreen.V59.AtChat.WordSpellingGame.RemovedReaction w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.WordSpellingGame.RemovedReaction
                (migrate_AtChat_WordSpellingGame_ReactionTarget w3_x0)
                w3_x1


migrate_AtChat_WordSpellingGame_AnimatedPlacement :
    Evergreen.V59.AtChat.WordSpellingGame.AnimatedPlacement
    -> Evergreen.V64.AtChat.WordSpellingGame.AnimatedPlacement
migrate_AtChat_WordSpellingGame_AnimatedPlacement old =
    { startTime = old.startTime
    , cells =
        List.map
            (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_WordSpellingGame_LetterOrWildcard w3_t2_1 ))
            old.cells
    , isValid = migrate_AtChat_UserSession_ToBeFilledInByBackend migrate_AtChat_WordSpellingGame_IsValid old.isValid
    }


migrate_AtChat_WordSpellingGame_LetterOrWildcard :
    Evergreen.V59.AtChat.WordSpellingGame.LetterOrWildcard
    -> Evergreen.V64.AtChat.WordSpellingGame.LetterOrWildcard
migrate_AtChat_WordSpellingGame_LetterOrWildcard old =
    case old of
        Evergreen.V59.AtChat.WordSpellingGame.Letter w3_x0 ->
            Evergreen.V64.AtChat.WordSpellingGame.Letter (migrate_AtChat_WordSpellingGame_Letter w3_x0)

        Evergreen.V59.AtChat.WordSpellingGame.Wildcard ->
            Evergreen.V64.AtChat.WordSpellingGame.Wildcard


migrate_AtChat_WordSpellingGame_Player :
    Evergreen.V59.AtChat.WordSpellingGame.Player
    -> Evergreen.V64.AtChat.WordSpellingGame.Player
migrate_AtChat_WordSpellingGame_Player old =
    { userId = old.userId
    , tray = migrate_AtChat_IdArray_IdArray migrate_AtChat_WordSpellingGame_LetterOrWildcard old.tray
    , score = old.score
    , premove =
        Maybe.map
            (\( w3_t2_0, w3_t2_1, w3_t2_2 ) ->
                ( migrate_AtChat_WordSpellingGame_PlacedWord w3_t2_0
                , migrate_AtChat_WordSpellingGame_PlacementResult w3_t2_1
                , migrate_AtChat_WordSpellingGame_IsValid w3_t2_2
                )
            )
            old.premove
    }


migrate_AtChat_WordSpellingGame_ReactionTarget :
    Evergreen.V59.AtChat.WordSpellingGame.ReactionTarget
    -> Evergreen.V64.AtChat.WordSpellingGame.ReactionTarget
migrate_AtChat_WordSpellingGame_ReactionTarget old =
    case old of
        Evergreen.V59.AtChat.WordSpellingGame.MoveReaction w3_x0 ->
            Evergreen.V64.AtChat.WordSpellingGame.MoveReaction w3_x0


migrate_AtChat_WordSpellingGame_Reactions :
    Evergreen.V59.AtChat.WordSpellingGame.Reactions
    -> Evergreen.V64.AtChat.WordSpellingGame.Reactions
migrate_AtChat_WordSpellingGame_Reactions old =
    old


migrate_AtChat_WordSpellingGame_Language :
    Evergreen.V59.AtChat.WordSpellingGame.Language
    -> Evergreen.V64.AtChat.WordSpellingGame.Language
migrate_AtChat_WordSpellingGame_Language old =
    case old of
        Evergreen.V59.AtChat.WordSpellingGame.English ->
            Evergreen.V64.AtChat.WordSpellingGame.English

        Evergreen.V59.AtChat.WordSpellingGame.Swedish ->
            Evergreen.V64.AtChat.WordSpellingGame.Swedish


migrate_AtChat_SheepGame_ReactionTarget :
    Evergreen.V59.AtChat.SheepGame.ReactionTarget
    -> Evergreen.V64.AtChat.SheepGame.ReactionTarget
migrate_AtChat_SheepGame_ReactionTarget old =
    case old of
        Evergreen.V59.AtChat.SheepGame.AnswerReaction w3_x0 w3_x1 ->
            Evergreen.V64.AtChat.SheepGame.AnswerReaction w3_x0 w3_x1

        Evergreen.V59.AtChat.SheepGame.NotesReaction w3_x0 ->
            Evergreen.V64.AtChat.SheepGame.NotesReaction w3_x0


migrate_AtChat_SheepGame_Reactions :
    Evergreen.V59.AtChat.SheepGame.Reactions
    -> Evergreen.V64.AtChat.SheepGame.Reactions
migrate_AtChat_SheepGame_Reactions old =
    old


migrate_AtChat_WordSpellingGame_IsValid :
    Evergreen.V59.AtChat.WordSpellingGame.IsValid
    -> Evergreen.V64.AtChat.WordSpellingGame.IsValid
migrate_AtChat_WordSpellingGame_IsValid old =
    case old of
        Evergreen.V59.AtChat.WordSpellingGame.IsValid w3_x0 ->
            Evergreen.V64.AtChat.WordSpellingGame.IsValid w3_x0

        Evergreen.V59.AtChat.WordSpellingGame.IsNotValid ->
            Evergreen.V64.AtChat.WordSpellingGame.IsNotValid


migrate_AtChat_WordSpellingGame_PlacedWord :
    Evergreen.V59.AtChat.WordSpellingGame.PlacedWord
    -> Evergreen.V64.AtChat.WordSpellingGame.PlacedWord
migrate_AtChat_WordSpellingGame_PlacedWord old =
    { start = old.start
    , isVertical = old.isVertical
    , letters = migrate_Nonempty_Nonempty migrate_AtChat_WordSpellingGame_LetterOrWildcard old.letters
    }


migrate_AtChat_WordSpellingGame_Letter :
    Evergreen.V59.AtChat.WordSpellingGame.Letter
    -> Evergreen.V64.AtChat.WordSpellingGame.Letter
migrate_AtChat_WordSpellingGame_Letter old =
    case old of
        Evergreen.V59.AtChat.WordSpellingGame.LetterChar w3_x0 ->
            Evergreen.V64.AtChat.WordSpellingGame.LetterChar w3_x0


migrate_AtChat_WordSpellingGame_PlacementResult :
    Evergreen.V59.AtChat.WordSpellingGame.PlacementResult
    -> Evergreen.V64.AtChat.WordSpellingGame.PlacementResult
migrate_AtChat_WordSpellingGame_PlacementResult old =
    { words =
        List.map
            (\w3_r2 ->
                { letters = List.map migrate_AtChat_WordSpellingGame_LetterOrWildcard w3_r2.letters
                , placedCount = w3_r2.placedCount
                }
            )
            old.words
    , score = old.score
    , placedCells =
        List.map
            (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_AtChat_WordSpellingGame_LetterOrWildcard w3_t2_1 ))
            old.placedCells
    }
