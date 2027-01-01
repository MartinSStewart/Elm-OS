module Evergreen.Migrate.V69 exposing (migrate_WebViewer_Picture, model)

{-| How a Model saved by version 68 becomes one of version 69 (changed: AsciiCollab.Types.UiId, AtChat.Types.UiId, Blogs.Types.UiId, Bluesky.Types.UiId, Calculator.Types.UiId, Calendar.Types.UiId, Chess.Types.UiId, Code.Types.UiId, Editor.Types.UiId, Elmboy.GameBoy, Email.Types.UiId, GameBoy.Types.UiId, Git.Types.UiId, GoGame.Types.UiId, HackerNews.Types.UiId, Install.Types.UiId, MediaViewer.Types.UiId, MidiViewer.Model, MidiViewer.Types.UiId, ModelViewer.Types.UiId, Music.Types.UiId, Network.Types.UiId, News.Types.UiId, Paint.Types.UiId, Reddit.Api.Screen, Reddit.Model, Reddit.Types.UiId, Replay.Types.UiId, Spreadsheet.Types.UiId, Syncthing.Types.UiId, SystemInfo.Types.UiId, TicTacToe.Types.UiId, UiId.UiId, VectorEditor.Types.UiId, Weather.Types.UiId, WebViewer.Types.UiId, Wikipedia.Types.UiId, WorldMap.Types.UiId, YouTube.Types.UiId; new: MidiViewer.SongList, Reddit.Loading, Reddit.Messages.ChatLogin, Reddit.Messages.ChatMessage, Reddit.Messages.EventId, Reddit.Messages.MessageId, Reddit.Messages.PrivateMessage, Reddit.Messages.Room, Reddit.Messages.RoomId, Reddit.Messages.UserId, Reddit.OlderMessages; gone: About.Types.UiId, MidiViewer.Browser).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V69.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 69 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V60.AppList, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V63.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V63.AudioFile, Evergreen.V63.Blogs.PostId, Evergreen.V64.Bluesky, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V63.Chess.UserId, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.Display, Evergreen.V53.Drawing, Evergreen.V63.Effect, Evergreen.V66.ElmSyntax, Evergreen.V63.Email.Imap, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V57.GameBoy.Catalogue, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V68.GoGame.Bot, Evergreen.V68.GoGame.Rules, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V68.Inspect, Evergreen.V68.Interpreter.Machine, Evergreen.V68.Interpreter.Program, Evergreen.V68.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V68.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V67.MediaViewer, Evergreen.V64.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V57.ModelViewer, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V68.MsgHistory, Evergreen.V63.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V29.Network.Ipv4, Evergreen.V29.Network.Wpa2Password, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V64.Paint.ColorSpace, Evergreen.V56.PictureInfo, Evergreen.V63.Reddit.CommentId, Evergreen.V63.Reddit.PostId, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V64.SavedPictures, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V64.Streamed, Evergreen.V68.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V67.Ui, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V64.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V64.WebViewer.Picture, Evergreen.V56.Wikipedia.Api, Evergreen.V64.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V61.Xm, Evergreen.V63.YouTube.Bilibili, Evergreen.V62.YouTube.Subtitles.
A function of version 69 can still be called as `Evergreen.V69.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V56.Elmboy
import Evergreen.V59.AtChat.Encryption
import Evergreen.V64.AsciiCollab.LocalGrid
import Evergreen.V64.AsciiCollab.Types
import Evergreen.V64.Blogs
import Evergreen.V64.Blogs.Types
import Evergreen.V64.Bluesky.Types
import Evergreen.V64.Calculator
import Evergreen.V64.Calculator.Types
import Evergreen.V64.Calendar.Types
import Evergreen.V64.Chess.Types
import Evergreen.V64.Code.Types
import Evergreen.V64.Coord
import Evergreen.V64.Email
import Evergreen.V64.Email.Types
import Evergreen.V64.Git.Types
import Evergreen.V64.HackerNews
import Evergreen.V64.HackerNews.Types
import Evergreen.V64.MediaViewer.Types
import Evergreen.V64.MidiViewer
import Evergreen.V64.MidiViewer.Types
import Evergreen.V64.ModelViewer.Types
import Evergreen.V64.Music.Types
import Evergreen.V64.Network
import Evergreen.V64.Network.Types
import Evergreen.V64.News.Types
import Evergreen.V64.Paint
import Evergreen.V64.Paint.Types
import Evergreen.V64.Reddit
import Evergreen.V64.Reddit.Api
import Evergreen.V64.Reddit.Types
import Evergreen.V64.Spreadsheet.Types
import Evergreen.V64.TicTacToe.Types
import Evergreen.V64.VectorEditor.Types
import Evergreen.V64.Weather.Types
import Evergreen.V64.WebViewer
import Evergreen.V64.WebViewer.Types
import Evergreen.V64.Wikipedia
import Evergreen.V64.Wikipedia.Types
import Evergreen.V64.WorldMap.Types
import Evergreen.V65.Install
import Evergreen.V65.Install.Types
import Evergreen.V66.AsciiCollab
import Evergreen.V66.Code
import Evergreen.V66.GameBoy
import Evergreen.V66.GameBoy.Types
import Evergreen.V66.Replay.Types
import Evergreen.V66.YouTube
import Evergreen.V66.YouTube.Api
import Evergreen.V66.YouTube.Player
import Evergreen.V66.YouTube.Types
import Evergreen.V66.YouTube.Vimeo
import Evergreen.V67.AtChat
import Evergreen.V67.AtChat.Types
import Evergreen.V67.Ui
import Evergreen.V68.Editor
import Evergreen.V68.Editor.Types
import Evergreen.V68.FilePicker
import Evergreen.V68.GoGame
import Evergreen.V68.GoGame.Types
import Evergreen.V68.Main
import Evergreen.V68.PictureZoom
import Evergreen.V68.Replay
import Evergreen.V68.Replay.Stepper
import Evergreen.V68.Syncthing.Types
import Evergreen.V68.SystemInfo.Types
import Evergreen.V68.UiId
import Evergreen.V68.Workers
import Evergreen.V69.AsciiCollab
import Evergreen.V69.AsciiCollab.LocalGrid
import Evergreen.V69.AsciiCollab.Types
import Evergreen.V69.AtChat
import Evergreen.V69.AtChat.Types
import Evergreen.V69.Blogs
import Evergreen.V69.Blogs.Types
import Evergreen.V69.Bluesky.Types
import Evergreen.V69.Calculator
import Evergreen.V69.Calculator.Types
import Evergreen.V69.Calendar.Types
import Evergreen.V69.Chess.Types
import Evergreen.V69.Code
import Evergreen.V69.Code.Types
import Evergreen.V69.Editor
import Evergreen.V69.Editor.Types
import Evergreen.V69.Elmboy
import Evergreen.V69.Email
import Evergreen.V69.Email.Types
import Evergreen.V69.FilePicker
import Evergreen.V69.GameBoy
import Evergreen.V69.GameBoy.Types
import Evergreen.V69.Git.Types
import Evergreen.V69.GoGame
import Evergreen.V69.GoGame.Types
import Evergreen.V69.HackerNews
import Evergreen.V69.HackerNews.Types
import Evergreen.V69.Install
import Evergreen.V69.Install.Types
import Evergreen.V69.Main
import Evergreen.V69.MediaViewer.Types
import Evergreen.V69.MidiViewer
import Evergreen.V69.MidiViewer.Types
import Evergreen.V69.ModelViewer.Types
import Evergreen.V69.Music.Types
import Evergreen.V69.Network
import Evergreen.V69.Network.Types
import Evergreen.V69.News.Types
import Evergreen.V69.Paint
import Evergreen.V69.Paint.Types
import Evergreen.V69.PictureZoom
import Evergreen.V69.Reddit
import Evergreen.V69.Reddit.Api
import Evergreen.V69.Reddit.Types
import Evergreen.V69.Replay
import Evergreen.V69.Replay.Stepper
import Evergreen.V69.Replay.Types
import Evergreen.V69.Spreadsheet.Types
import Evergreen.V69.Syncthing.Types
import Evergreen.V69.SystemInfo.Types
import Evergreen.V69.TicTacToe.Types
import Evergreen.V69.UiId
import Evergreen.V69.VectorEditor.Types
import Evergreen.V69.Weather.Types
import Evergreen.V69.WebViewer
import Evergreen.V69.WebViewer.Types
import Evergreen.V69.Wikipedia
import Evergreen.V69.Wikipedia.Types
import Evergreen.V69.Workers
import Evergreen.V69.WorldMap.Types
import Evergreen.V69.YouTube
import Evergreen.V69.YouTube.Api
import Evergreen.V69.YouTube.Player
import Evergreen.V69.YouTube.Types
import Evergreen.V69.YouTube.Vimeo
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V68.Main.Model -> Evergreen.V69.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V68.Main.Model -> Evergreen.V69.Main.Model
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
    , network = migrate_Network_Network old.network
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
    , news = migrate_News_Types_NewsState old.news
    , hackerNews = migrate_HackerNews_Model old.hackerNews
    , email = migrate_Email_Model old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = migrate_AsciiCollab_Model old.asciiCollab
    , calculator = migrate_Calculator_Model old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = old.vectorEditor
    , editor = migrate_Editor_Model old.editor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = migrate_Code_Model old.code
    , upgradingTo = old.upgradingTo
    , reflashNeeded = old.reflashNeeded
    , notifications = old.notifications
    , uiState = migrate_Ui_Model migrate_UiId_UiId old.uiState
    , showUiBorders = old.showUiBorders
    , uiSourceMap = old.uiSourceMap
    , mediaViewer = old.mediaViewer
    , install = migrate_Install_Model old.install
    , git = migrate_Git_Types_Model old.git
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
    , blogs = migrate_Blogs_Model old.blogs
    , reddit = migrate_Reddit_Model old.reddit
    , gameBoy = migrate_GameBoy_Model old.gameBoy
    , worldMap = old.worldMap
    , wikipedia = migrate_Wikipedia_Model old.wikipedia
    , music = old.music
    , spreadsheet = old.spreadsheet
    , syncthing = old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = old.msgHistory
    , calendar = old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    , goGame = migrate_GoGame_Model old.goGame
    }


migrate_AsciiCollab_Model : Evergreen.V66.AsciiCollab.Model -> Evergreen.V69.AsciiCollab.Model
migrate_AsciiCollab_Model old =
    { connection = migrate_AsciiCollab_Connection old.connection
    , clientId = old.clientId
    , sessionCookie = old.sessionCookie
    , nextSeq = old.nextSeq
    , unacked = old.unacked
    , state = migrate_AsciiCollab_State old.state
    , cursor = migrate_AsciiCollab_TextCursor old.cursor
    , viewPoint = old.viewPoint
    , zoom = old.zoom
    , tool = migrate_AsciiCollab_Types_Tool old.tool
    , leftButton = Maybe.map migrate_AsciiCollab_Press old.leftButton
    , middleButton = Maybe.map migrate_AsciiCollab_Press old.middleButton
    , lastLeftUp = old.lastLeftUp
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


migrate_AtChat_Model : Evergreen.V67.AtChat.Model -> Evergreen.V69.AtChat.Model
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
    , showingSidebar = old.showingSidebar
    , lastTypingSent = old.lastTypingSent
    , search = old.search
    , privateKeyDraft = old.privateKeyDraft
    , privateKey = old.privateKey
    , privateKeyError = old.privateKeyError
    , dmKeys = old.dmKeys
    , decrypted = SeqDict.map (\_ -> migrate_AtChat_Decrypted) old.decrypted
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
    , callVideos =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_CallVideoId w3_p1_k, w3_p1_v ))
                (SeqDict.toList old.callVideos)
            )
    , callVideoCounter = old.callVideoCounter
    , bigCallVideo = old.bigCallVideo
    , microphone = migrate_AtChat_MicrophoneState old.microphone
    }


migrate_Blogs_Model : Evergreen.V64.Blogs.Model -> Evergreen.V69.Blogs.Model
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


migrate_Calculator_Model : Evergreen.V64.Calculator.Model -> Evergreen.V69.Calculator.Model
migrate_Calculator_Model old =
    { entry = migrate_Calculator_Entry old.entry
    , pending = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Calculator_Types_Operator w3_t2_1 )) old.pending
    , repeat = Maybe.map (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Calculator_Types_Operator w3_t2_0, w3_t2_1 )) old.repeat
    }


migrate_Code_Model : Evergreen.V66.Code.Model -> Evergreen.V69.Code.Model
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
    , histories = old.histories
    , shared = old.shared
    , confirmUndo = old.confirmUndo
    }


migrate_Editor_Model : Evergreen.V68.Editor.Model -> Evergreen.V69.Editor.Model
migrate_Editor_Model old =
    { preview = old.preview
    , formatting = migrate_Editor_Types_Formatting old.formatting
    , files = List.map migrate_Editor_Types_TextFile old.files
    , file = Maybe.map migrate_Editor_Types_FileName old.file
    , savedText = old.savedText
    , list = old.list
    , question = Maybe.map migrate_Editor_Question old.question
    , deleting = Maybe.map migrate_Editor_Types_FileName old.deleting
    }


migrate_Email_Model : Evergreen.V64.Email.Model -> Evergreen.V69.Email.Model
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


migrate_FilePicker_Model : Evergreen.V68.FilePicker.Model -> Evergreen.V69.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_GameBoy_Model : Evergreen.V66.GameBoy.Model -> Evergreen.V69.GameBoy.Model
migrate_GameBoy_Model old =
    { address = old.address
    , games = List.map migrate_GameBoy_Game old.games
    , playing = Maybe.map migrate_GameBoy_Playing old.playing
    , brightness = old.brightness
    , contrast = old.contrast
    , catalogue = migrate_GameBoy_Catalogue old.catalogue
    , slot = migrate_GameBoy_Types_Slot old.slot
    , search = migrate_GameBoy_Search old.search
    , shownCount = old.shownCount
    , pictures = SeqDict.map (\_ -> migrate_GameBoy_PictureEntry) old.pictures
    , download = Maybe.map migrate_GameBoy_Download old.download
    , requestCount = old.requestCount
    , notice = migrate_GameBoy_Notice old.notice
    , removing = old.removing
    }


migrate_Git_Types_Model : Evergreen.V64.Git.Types.Model -> Evergreen.V69.Git.Types.Model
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


migrate_GoGame_Model : Evergreen.V68.GoGame.Model -> Evergreen.V69.GoGame.Model
migrate_GoGame_Model old =
    { level = old.level
    , side = old.side
    , handicap = old.handicap
    , rules = old.rules
    , game = Maybe.map migrate_GoGame_Game old.game
    , jobCount = old.jobCount
    }


migrate_HackerNews_Model : Evergreen.V64.HackerNews.Model -> Evergreen.V69.HackerNews.Model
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


migrate_Install_Model : Evergreen.V65.Install.Model -> Evergreen.V69.Install.Model
migrate_Install_Model old =
    { disks = Maybe.map (List.map migrate_Install_Types_Disk) old.disks
    , chosen = Maybe.map migrate_Install_Choice old.chosen
    , keepData = old.keepData
    , confirming = old.confirming
    , status = Maybe.map migrate_Install_Types_Status old.status
    }


migrate_Main_PowerAction : Evergreen.V68.Main.PowerAction -> Evergreen.V69.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V68.Main.PowerOff ->
            Evergreen.V69.Main.PowerOff

        Evergreen.V68.Main.Restart ->
            Evergreen.V69.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V68.Main.ScreenCapture -> Evergreen.V69.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V68.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V69.Main.PrintScreenHeld w3_x0

        Evergreen.V68.Main.Recording w3_x0 ->
            Evergreen.V69.Main.Recording w3_x0


migrate_MidiViewer_Model : Evergreen.V64.MidiViewer.Model -> Evergreen.V69.MidiViewer.Model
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
    , songList = Maybe.map (\w3_r2 -> { problem = w3_r2.problem }) old.browser
    }


migrate_Network_Network : Evergreen.V64.Network.Network -> Evergreen.V69.Network.Network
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


migrate_News_Types_NewsState : Evergreen.V64.News.Types.NewsState -> Evergreen.V69.News.Types.NewsState
migrate_News_Types_NewsState old =
    case old of
        Evergreen.V64.News.Types.NewsNotRequested ->
            Evergreen.V69.News.Types.NewsNotRequested

        Evergreen.V64.News.Types.LoadingNews w3_x0 ->
            Evergreen.V69.News.Types.LoadingNews (Maybe.map (List.map migrate_News_Types_Day) w3_x0)

        Evergreen.V64.News.Types.LoadedNews w3_x0 ->
            Evergreen.V69.News.Types.LoadedNews (List.map migrate_News_Types_Day w3_x0)

        Evergreen.V64.News.Types.NewsFailed w3_x0 ->
            Evergreen.V69.News.Types.NewsFailed w3_x0


migrate_Paint_Model : Evergreen.V64.Paint.Model -> Evergreen.V69.Paint.Model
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


migrate_PictureZoom_Model : Evergreen.V68.PictureZoom.Model -> Evergreen.V69.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Reddit_Model : Evergreen.V64.Reddit.Model -> Evergreen.V69.Reddit.Model
migrate_Reddit_Model old =
    { cookie = old.cookie
    , name = old.name
    , visit = migrate_Reddit_Visit old.visit
    , back = List.map migrate_Reddit_Visit old.back
    , pictures = SeqDict.map (\_ -> migrate_Reddit_PictureEntry) old.pictures
    , counter = old.counter
    , revealed = old.revealed
    , loginProblem = old.loginProblem
    , oldMessages = SeqDict.empty
    , oldLoading = Evergreen.V69.Reddit.NotLoading
    , chatLogin = Nothing
    , chats = SeqDict.empty
    , chatLoading = Evergreen.V69.Reddit.NotLoading
    , older = Nothing
    }


migrate_Replay_Model : Evergreen.V68.Replay.Model -> Evergreen.V69.Replay.Model
migrate_Replay_Model old =
    { isShown = old.isShown
    , selected = old.selected
    , start = migrate_Replay_Types_Start old.start
    , places = List.map migrate_Replay_Types_Place old.places
    , wanted = old.wanted
    , showRoutine = old.showRoutine
    , showList = old.showList
    , picked = Maybe.map migrate_Replay_Types_Spot old.picked
    , hovered = Maybe.map migrate_Replay_Types_Spot old.hovered
    , expanded = old.expanded
    , stepper = migrate_Replay_Stepper_Stepper old.stepper
    }


migrate_SystemInfo_Types_FrameTiming :
    Evergreen.V68.SystemInfo.Types.FrameTiming
    -> Evergreen.V69.SystemInfo.Types.FrameTiming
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
    Evergreen.V68.SystemInfo.Types.RendererInfo
    -> Evergreen.V69.SystemInfo.Types.RendererInfo
migrate_SystemInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_SystemInfo_Types_Sleeps : Evergreen.V68.SystemInfo.Types.Sleeps -> Evergreen.V69.SystemInfo.Types.Sleeps
migrate_SystemInfo_Types_Sleeps old =
    { reports = List.map migrate_SystemInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_SystemInfo_Types_SystemStats :
    Evergreen.V68.SystemInfo.Types.SystemStats
    -> Evergreen.V69.SystemInfo.Types.SystemStats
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


migrate_UiId_App : Evergreen.V68.UiId.App -> Evergreen.V69.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V68.UiId.AboutApp ->
            Evergreen.V69.UiId.AboutApp

        Evergreen.V68.UiId.NewsApp ->
            Evergreen.V69.UiId.NewsApp

        Evergreen.V68.UiId.HackerNewsApp ->
            Evergreen.V69.UiId.HackerNewsApp

        Evergreen.V68.UiId.EmailApp ->
            Evergreen.V69.UiId.EmailApp

        Evergreen.V68.UiId.WebViewerApp ->
            Evergreen.V69.UiId.WebViewerApp

        Evergreen.V68.UiId.AsciiCollabApp ->
            Evergreen.V69.UiId.AsciiCollabApp

        Evergreen.V68.UiId.CalculatorApp ->
            Evergreen.V69.UiId.CalculatorApp

        Evergreen.V68.UiId.TicTacToeApp ->
            Evergreen.V69.UiId.TicTacToeApp

        Evergreen.V68.UiId.PaintApp ->
            Evergreen.V69.UiId.PaintApp

        Evergreen.V68.UiId.VectorEditorApp ->
            Evergreen.V69.UiId.VectorEditorApp

        Evergreen.V68.UiId.EditorApp ->
            Evergreen.V69.UiId.EditorApp

        Evergreen.V68.UiId.CodeApp ->
            Evergreen.V69.UiId.CodeApp

        Evergreen.V68.UiId.MediaViewerApp ->
            Evergreen.V69.UiId.MediaViewerApp

        Evergreen.V68.UiId.InstallApp ->
            Evergreen.V69.UiId.InstallApp

        Evergreen.V68.UiId.GitApp ->
            Evergreen.V69.UiId.GitApp

        Evergreen.V68.UiId.ModelViewerApp ->
            Evergreen.V69.UiId.ModelViewerApp

        Evergreen.V68.UiId.MidiViewerApp ->
            Evergreen.V69.UiId.MidiViewerApp

        Evergreen.V68.UiId.SystemInfoApp ->
            Evergreen.V69.UiId.SystemInfoApp

        Evergreen.V68.UiId.NetworkApp ->
            Evergreen.V69.UiId.NetworkApp

        Evergreen.V68.UiId.WeatherApp ->
            Evergreen.V69.UiId.WeatherApp

        Evergreen.V68.UiId.ChessApp ->
            Evergreen.V69.UiId.ChessApp

        Evergreen.V68.UiId.BlueskyApp ->
            Evergreen.V69.UiId.BlueskyApp

        Evergreen.V68.UiId.BlogsApp ->
            Evergreen.V69.UiId.BlogsApp

        Evergreen.V68.UiId.RedditApp ->
            Evergreen.V69.UiId.RedditApp

        Evergreen.V68.UiId.GameBoyApp ->
            Evergreen.V69.UiId.GameBoyApp

        Evergreen.V68.UiId.WorldMapApp ->
            Evergreen.V69.UiId.WorldMapApp

        Evergreen.V68.UiId.WikipediaApp ->
            Evergreen.V69.UiId.WikipediaApp

        Evergreen.V68.UiId.MusicApp ->
            Evergreen.V69.UiId.MusicApp

        Evergreen.V68.UiId.SpreadsheetApp ->
            Evergreen.V69.UiId.SpreadsheetApp

        Evergreen.V68.UiId.SyncthingApp ->
            Evergreen.V69.UiId.SyncthingApp

        Evergreen.V68.UiId.AtChatApp ->
            Evergreen.V69.UiId.AtChatApp

        Evergreen.V68.UiId.CalendarApp ->
            Evergreen.V69.UiId.CalendarApp

        Evergreen.V68.UiId.YouTubeApp ->
            Evergreen.V69.UiId.YouTubeApp

        Evergreen.V68.UiId.GoGameApp ->
            Evergreen.V69.UiId.GoGameApp


migrate_UiId_UiId : Evergreen.V68.UiId.UiId -> Evergreen.V69.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V68.UiId.SystemInfo w3_x0 ->
            Evergreen.V69.UiId.SystemInfo (migrate_SystemInfo_Types_UiId w3_x0)

        Evergreen.V68.UiId.About w3_x0 ->
            Evergreen.V69.UiId.PowerOffButton

        Evergreen.V68.UiId.Editor w3_x0 ->
            Evergreen.V69.UiId.Editor (migrate_Editor_Types_UiId w3_x0)

        Evergreen.V68.UiId.Weather w3_x0 ->
            Evergreen.V69.UiId.Weather (migrate_Weather_Types_UiId w3_x0)

        Evergreen.V68.UiId.PowerOffButton ->
            Evergreen.V69.UiId.PowerOffButton

        Evergreen.V68.UiId.RestartButton ->
            Evergreen.V69.UiId.RestartButton

        Evergreen.V68.UiId.ConfirmPowerButton ->
            Evergreen.V69.UiId.ConfirmPowerButton

        Evergreen.V68.UiId.CancelPowerButton ->
            Evergreen.V69.UiId.CancelPowerButton

        Evergreen.V68.UiId.RetryJobButton w3_x0 ->
            Evergreen.V69.UiId.RetryJobButton w3_x0

        Evergreen.V68.UiId.StopJobButton w3_x0 ->
            Evergreen.V69.UiId.StopJobButton w3_x0

        Evergreen.V68.UiId.NotificationButton w3_x0 ->
            Evergreen.V69.UiId.NotificationButton w3_x0

        Evergreen.V68.UiId.BrightnessDownButton ->
            Evergreen.V69.UiId.BrightnessDownButton

        Evergreen.V68.UiId.BrightnessUpButton ->
            Evergreen.V69.UiId.BrightnessUpButton

        Evergreen.V68.UiId.VolumeDownButton ->
            Evergreen.V69.UiId.VolumeDownButton

        Evergreen.V68.UiId.VolumeUpButton ->
            Evergreen.V69.UiId.VolumeUpButton

        Evergreen.V68.UiId.MuteButton ->
            Evergreen.V69.UiId.MuteButton

        Evergreen.V68.UiId.TestSoundButton ->
            Evergreen.V69.UiId.TestSoundButton

        Evergreen.V68.UiId.OlderSoundDriverButton ->
            Evergreen.V69.UiId.OlderSoundDriverButton

        Evergreen.V68.UiId.Network w3_x0 ->
            Evergreen.V69.UiId.Network (migrate_Network_Types_UiId w3_x0)

        Evergreen.V68.UiId.Calculator w3_x0 ->
            Evergreen.V69.UiId.Calculator (migrate_Calculator_Types_UiId w3_x0)

        Evergreen.V68.UiId.TicTacToe w3_x0 ->
            Evergreen.V69.UiId.TicTacToe (migrate_TicTacToe_Types_UiId w3_x0)

        Evergreen.V68.UiId.Paint w3_x0 ->
            Evergreen.V69.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V68.UiId.Code w3_x0 ->
            Evergreen.V69.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V68.UiId.News w3_x0 ->
            Evergreen.V69.UiId.News (migrate_News_Types_UiId w3_x0)

        Evergreen.V68.UiId.HackerNews w3_x0 ->
            Evergreen.V69.UiId.HackerNews (migrate_HackerNews_Types_UiId w3_x0)

        Evergreen.V68.UiId.AsciiCollab w3_x0 ->
            Evergreen.V69.UiId.AsciiCollab (migrate_AsciiCollab_Types_UiId w3_x0)

        Evergreen.V68.UiId.Email w3_x0 ->
            Evergreen.V69.UiId.Email (migrate_Email_Types_UiId w3_x0)

        Evergreen.V68.UiId.WebViewer w3_x0 ->
            Evergreen.V69.UiId.WebViewer (migrate_WebViewer_Types_UiId w3_x0)

        Evergreen.V68.UiId.MediaViewer w3_x0 ->
            Evergreen.V69.UiId.MediaViewer (migrate_MediaViewer_Types_UiId w3_x0)

        Evergreen.V68.UiId.Install w3_x0 ->
            Evergreen.V69.UiId.Install (migrate_Install_Types_UiId w3_x0)

        Evergreen.V68.UiId.Git w3_x0 ->
            Evergreen.V69.UiId.Git (migrate_Git_Types_UiId w3_x0)

        Evergreen.V68.UiId.ModelViewer w3_x0 ->
            Evergreen.V69.UiId.ModelViewer (migrate_ModelViewer_Types_UiId w3_x0)

        Evergreen.V68.UiId.MidiViewer w3_x0 ->
            Evergreen.V69.UiId.MidiViewer (migrate_MidiViewer_Types_UiId w3_x0)

        Evergreen.V68.UiId.VectorEditor w3_x0 ->
            Evergreen.V69.UiId.VectorEditor (migrate_VectorEditor_Types_UiId w3_x0)

        Evergreen.V68.UiId.Chess w3_x0 ->
            Evergreen.V69.UiId.Chess (migrate_Chess_Types_UiId w3_x0)

        Evergreen.V68.UiId.Bluesky w3_x0 ->
            Evergreen.V69.UiId.Bluesky (migrate_Bluesky_Types_UiId w3_x0)

        Evergreen.V68.UiId.Blogs w3_x0 ->
            Evergreen.V69.UiId.Blogs (migrate_Blogs_Types_UiId w3_x0)

        Evergreen.V68.UiId.Reddit w3_x0 ->
            Evergreen.V69.UiId.Reddit (migrate_Reddit_Types_UiId w3_x0)

        Evergreen.V68.UiId.GameBoy w3_x0 ->
            Evergreen.V69.UiId.GameBoy (migrate_GameBoy_Types_UiId w3_x0)

        Evergreen.V68.UiId.WorldMap w3_x0 ->
            Evergreen.V69.UiId.WorldMap (migrate_WorldMap_Types_UiId w3_x0)

        Evergreen.V68.UiId.Wikipedia w3_x0 ->
            Evergreen.V69.UiId.Wikipedia (migrate_Wikipedia_Types_UiId w3_x0)

        Evergreen.V68.UiId.Music w3_x0 ->
            Evergreen.V69.UiId.Music (migrate_Music_Types_UiId w3_x0)

        Evergreen.V68.UiId.Spreadsheet w3_x0 ->
            Evergreen.V69.UiId.Spreadsheet (migrate_Spreadsheet_Types_UiId w3_x0)

        Evergreen.V68.UiId.Syncthing w3_x0 ->
            Evergreen.V69.UiId.Syncthing (migrate_Syncthing_Types_UiId w3_x0)

        Evergreen.V68.UiId.AtChat w3_x0 ->
            Evergreen.V69.UiId.AtChat (migrate_AtChat_Types_UiId w3_x0)

        Evergreen.V68.UiId.Replay w3_x0 ->
            Evergreen.V69.UiId.Replay (migrate_Replay_Types_UiId w3_x0)

        Evergreen.V68.UiId.Calendar w3_x0 ->
            Evergreen.V69.UiId.Calendar (migrate_Calendar_Types_UiId w3_x0)

        Evergreen.V68.UiId.SaveablePicture w3_x0 ->
            Evergreen.V69.UiId.SaveablePicture w3_x0

        Evergreen.V68.UiId.SavePictureButton w3_x0 ->
            Evergreen.V69.UiId.SavePictureButton w3_x0

        Evergreen.V68.UiId.PictureZoomOverlay ->
            Evergreen.V69.UiId.PictureZoomOverlay

        Evergreen.V68.UiId.FilePicker w3_x0 ->
            Evergreen.V69.UiId.FilePicker w3_x0

        Evergreen.V68.UiId.YouTube w3_x0 ->
            Evergreen.V69.UiId.YouTube (migrate_YouTube_Types_UiId w3_x0)

        Evergreen.V68.UiId.GoGame w3_x0 ->
            Evergreen.V69.UiId.GoGame (migrate_GoGame_Types_UiId w3_x0)

        Evergreen.V68.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V69.UiId.UiSourceMapLine w3_x0

        Evergreen.V68.UiId.Lazy w3_x0 ->
            Evergreen.V69.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V68.UiId.AppListOverlay ->
            Evergreen.V69.UiId.AppListOverlay

        Evergreen.V68.UiId.AppListStart w3_x0 ->
            Evergreen.V69.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V68.UiId.AppListPanel ->
            Evergreen.V69.UiId.AppListPanel

        Evergreen.V68.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V69.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V68.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V69.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V68.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V69.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V68.UiId.AppListChooseKey ->
            Evergreen.V69.UiId.AppListChooseKey

        Evergreen.V68.UiId.AppListText ->
            Evergreen.V69.UiId.AppListText


migrate_WebViewer_Model : Evergreen.V64.WebViewer.Model -> Evergreen.V69.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V64.Wikipedia.Model -> Evergreen.V69.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_Workers_Job : Evergreen.V68.Workers.Job -> Evergreen.V69.Workers.Job
migrate_Workers_Job old =
    case old of
        Evergreen.V68.Workers.SelfTest w3_x0 ->
            Evergreen.V69.Workers.SelfTest w3_x0

        Evergreen.V68.Workers.TypeCheck w3_x0 ->
            Evergreen.V69.Workers.TypeCheck w3_x0

        Evergreen.V68.Workers.TypeCheckDeclarations w3_x0 ->
            Evergreen.V69.Workers.TypeCheckDeclarations w3_x0

        Evergreen.V68.Workers.TypeCheckRules w3_x0 ->
            Evergreen.V69.Workers.TypeCheckRules w3_x0

        Evergreen.V68.Workers.DecodePicture w3_x0 w3_x1 ->
            Evergreen.V69.Workers.DecodePicture w3_x0 w3_x1

        Evergreen.V68.Workers.StudyPicture w3_x0 ->
            Evergreen.V69.Workers.StudyPicture w3_x0

        Evergreen.V68.Workers.SyncthingList w3_x0 ->
            Evergreen.V69.Workers.SyncthingList w3_x0

        Evergreen.V68.Workers.SyncthingRead w3_x0 w3_x1 ->
            Evergreen.V69.Workers.SyncthingRead (migrate_Syncthing_Types_Kind w3_x0) w3_x1

        Evergreen.V68.Workers.UnlockPicture w3_x0 w3_x1 w3_x2 ->
            Evergreen.V69.Workers.UnlockPicture w3_x0 w3_x1 w3_x2

        Evergreen.V68.Workers.ShieldFile w3_x0 w3_x1 ->
            Evergreen.V69.Workers.ShieldFile w3_x0 w3_x1

        Evergreen.V68.Workers.WorkOutChessMove w3_x0 ->
            Evergreen.V69.Workers.WorkOutChessMove w3_x0

        Evergreen.V68.Workers.WorkOutGoMove w3_x0 ->
            Evergreen.V69.Workers.WorkOutGoMove w3_x0


migrate_YouTube_Model : Evergreen.V66.YouTube.Model -> Evergreen.V69.YouTube.Model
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
    , showsOptions = old.showsOptions
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = old.showsSubtitles
    , subtitles = migrate_YouTube_Subtitles old.subtitles
    , pictures =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( migrate_YouTube_Types_VideoId w3_p1_k, migrate_YouTube_PictureEntry w3_p1_v )
                )
                (SeqDict.toList old.pictures)
            )
    , counter = old.counter
    }


migrate_AsciiCollab_Connection : Evergreen.V66.AsciiCollab.Connection -> Evergreen.V69.AsciiCollab.Connection
migrate_AsciiCollab_Connection old =
    case old of
        Evergreen.V66.AsciiCollab.Disconnected w3_x0 ->
            Evergreen.V69.AsciiCollab.Disconnected w3_x0

        Evergreen.V66.AsciiCollab.WaitingForId ->
            Evergreen.V69.AsciiCollab.WaitingForId

        Evergreen.V66.AsciiCollab.Connecting ->
            Evergreen.V69.AsciiCollab.Connecting

        Evergreen.V66.AsciiCollab.Connected ->
            Evergreen.V69.AsciiCollab.Connected

        Evergreen.V66.AsciiCollab.Outdated w3_x0 ->
            Evergreen.V69.AsciiCollab.Outdated w3_x0


migrate_AsciiCollab_Hovered : Evergreen.V66.AsciiCollab.Hovered -> Evergreen.V69.AsciiCollab.Hovered
migrate_AsciiCollab_Hovered old =
    case old of
        Evergreen.V66.AsciiCollab.HoveringNothing ->
            Evergreen.V69.AsciiCollab.HoveringNothing

        Evergreen.V66.AsciiCollab.HoveringGrid w3_x0 ->
            Evergreen.V69.AsciiCollab.HoveringGrid w3_x0

        Evergreen.V66.AsciiCollab.HoveringUser w3_x0 ->
            Evergreen.V69.AsciiCollab.HoveringUser (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AsciiCollab_NotifyMe : Evergreen.V66.AsciiCollab.NotifyMe -> Evergreen.V69.AsciiCollab.NotifyMe
migrate_AsciiCollab_NotifyMe old =
    case old of
        Evergreen.V66.AsciiCollab.NotShown ->
            Evergreen.V69.AsciiCollab.NotShown

        Evergreen.V66.AsciiCollab.Form w3_x0 ->
            Evergreen.V69.AsciiCollab.Form
                ((\w3_r1 ->
                    { status = migrate_AsciiCollab_SubmitStatus w3_r1.status
                    , email = w3_r1.email
                    , frequency = Maybe.map migrate_AsciiCollab_Types_Frequency w3_r1.frequency
                    }
                 )
                    w3_x0
                )

        Evergreen.V66.AsciiCollab.Confirmed ->
            Evergreen.V69.AsciiCollab.Confirmed

        Evergreen.V66.AsciiCollab.SubmitFailed ->
            Evergreen.V69.AsciiCollab.SubmitFailed


migrate_AsciiCollab_Press : Evergreen.V66.AsciiCollab.Press -> Evergreen.V69.AsciiCollab.Press
migrate_AsciiCollab_Press old =
    { start = old.start
    , startCharacter = migrate_Coord_Coord old.startCharacter
    , current = old.current
    }


migrate_AsciiCollab_State : Evergreen.V66.AsciiCollab.State -> Evergreen.V69.AsciiCollab.State
migrate_AsciiCollab_State old =
    case old of
        Evergreen.V66.AsciiCollab.NotLoaded ->
            Evergreen.V69.AsciiCollab.NotLoaded

        Evergreen.V66.AsciiCollab.Loaded w3_x0 ->
            Evergreen.V69.AsciiCollab.Loaded (migrate_AsciiCollab_LocalGrid_LocalModel w3_x0)


migrate_AsciiCollab_TextCursor : Evergreen.V66.AsciiCollab.TextCursor -> Evergreen.V69.AsciiCollab.TextCursor
migrate_AsciiCollab_TextCursor old =
    { position = migrate_Coord_Coord old.position
    , startingColumn = old.startingColumn
    , size = migrate_Coord_Coord old.size
    }


migrate_AsciiCollab_Types_LocalChange :
    Evergreen.V64.AsciiCollab.Types.LocalChange
    -> Evergreen.V69.AsciiCollab.Types.LocalChange
migrate_AsciiCollab_Types_LocalChange old =
    case old of
        Evergreen.V64.AsciiCollab.Types.LocalGridChange w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.LocalGridChange (migrate_AsciiCollab_Types_LocalGridChangeData w3_x0)

        Evergreen.V64.AsciiCollab.Types.LocalUndo ->
            Evergreen.V69.AsciiCollab.Types.LocalUndo

        Evergreen.V64.AsciiCollab.Types.LocalRedo ->
            Evergreen.V69.AsciiCollab.Types.LocalRedo

        Evergreen.V64.AsciiCollab.Types.LocalAddUndo ->
            Evergreen.V69.AsciiCollab.Types.LocalAddUndo

        Evergreen.V64.AsciiCollab.Types.LocalHideUser w3_x0 w3_x1 ->
            Evergreen.V69.AsciiCollab.Types.LocalHideUser
                (migrate_AsciiCollab_Types_UserId w3_x0)
                (migrate_Coord_Coord w3_x1)

        Evergreen.V64.AsciiCollab.Types.LocalUnhideUser w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.LocalUnhideUser (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V64.AsciiCollab.Types.LocalToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.LocalToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AsciiCollab_Types_Tool : Evergreen.V64.AsciiCollab.Types.Tool -> Evergreen.V69.AsciiCollab.Types.Tool
migrate_AsciiCollab_Types_Tool old =
    case old of
        Evergreen.V64.AsciiCollab.Types.DragTool ->
            Evergreen.V69.AsciiCollab.Types.DragTool

        Evergreen.V64.AsciiCollab.Types.SelectTool ->
            Evergreen.V69.AsciiCollab.Types.SelectTool

        Evergreen.V64.AsciiCollab.Types.HighlightTool ->
            Evergreen.V69.AsciiCollab.Types.HighlightTool


migrate_AsciiCollab_Types_UserId : Evergreen.V64.AsciiCollab.Types.UserId -> Evergreen.V69.AsciiCollab.Types.UserId
migrate_AsciiCollab_Types_UserId old =
    case old of
        Evergreen.V64.AsciiCollab.Types.UserId w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.UserId w3_x0


migrate_Coord_Coord : Evergreen.V64.Coord.Coord old_units -> Evergreen.V64.Coord.Coord new_units
migrate_Coord_Coord old =
    (\( w3_t1_0, w3_t1_1 ) -> ( Quantity.unsafe (Quantity.unwrap w3_t1_0), Quantity.unsafe (Quantity.unwrap w3_t1_1) ))
        old


migrate_AtChat_CallVideoId : Evergreen.V67.AtChat.CallVideoId -> Evergreen.V69.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V67.AtChat.Connection -> Evergreen.V69.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V67.AtChat.Disconnected w3_x0 ->
            Evergreen.V69.AtChat.Disconnected w3_x0

        Evergreen.V67.AtChat.WaitingForId ->
            Evergreen.V69.AtChat.WaitingForId

        Evergreen.V67.AtChat.Connecting ->
            Evergreen.V69.AtChat.Connecting

        Evergreen.V67.AtChat.Connected ->
            Evergreen.V69.AtChat.Connected

        Evergreen.V67.AtChat.Outdated w3_x0 ->
            Evergreen.V69.AtChat.Outdated w3_x0


migrate_AtChat_Decrypted : Evergreen.V67.AtChat.Decrypted -> Evergreen.V69.AtChat.Decrypted
migrate_AtChat_Decrypted old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Encryption_EncryptedData w3_p1_k, Maybe.map migrate_AtChat_Content w3_p1_v )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_MicrophoneState : Evergreen.V67.AtChat.MicrophoneState -> Evergreen.V69.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V67.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V69.AtChat.MicrophoneOff w3_x0

        Evergreen.V67.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V69.AtChat.MicrophoneOn w3_x0


migrate_AtChat_PictureState : Evergreen.V67.AtChat.PictureState -> Evergreen.V69.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V67.AtChat.PictureLoading ->
            Evergreen.V69.AtChat.PictureLoading

        Evergreen.V67.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V69.AtChat.PictureLoaded w3_x0

        Evergreen.V67.AtChat.PictureFailed ->
            Evergreen.V69.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V67.AtChat.State -> Evergreen.V69.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V67.AtChat.CheckingLogin ->
            Evergreen.V69.AtChat.CheckingLogin

        Evergreen.V67.AtChat.LoginForm w3_x0 ->
            Evergreen.V69.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V67.AtChat.LoggedIn w3_x0 ->
            Evergreen.V69.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_Blogs_Blog : Evergreen.V64.Blogs.Blog -> Evergreen.V69.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = migrate_Blogs_Types_Source old.source
    }


migrate_Blogs_BlogState : Evergreen.V64.Blogs.BlogState -> Evergreen.V69.Blogs.BlogState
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


migrate_Blogs_Page : Evergreen.V64.Blogs.Page -> Evergreen.V69.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V64.Blogs.BlogsPage ->
            Evergreen.V69.Blogs.BlogsPage

        Evergreen.V64.Blogs.SearchPage ->
            Evergreen.V69.Blogs.SearchPage

        Evergreen.V64.Blogs.PostsPage ->
            Evergreen.V69.Blogs.PostsPage

        Evergreen.V64.Blogs.PostPage ->
            Evergreen.V69.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V64.Blogs.PostState -> Evergreen.V69.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = migrate_Blogs_Types_Source old.source
    , key = old.key
    , post = Maybe.map migrate_Blogs_Types_Post old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Blogs_SearchState : Evergreen.V64.Blogs.SearchState -> Evergreen.V69.Blogs.SearchState
migrate_Blogs_SearchState old =
    { number = old.number
    , query = old.query
    , substack = migrate_Blogs_SearchPart old.substack
    , medium = migrate_Blogs_SearchPart old.medium
    }


migrate_Calculator_Entry : Evergreen.V64.Calculator.Entry -> Evergreen.V69.Calculator.Entry
migrate_Calculator_Entry old =
    case old of
        Evergreen.V64.Calculator.Typed w3_x0 ->
            Evergreen.V69.Calculator.Typed w3_x0

        Evergreen.V64.Calculator.Shown w3_x0 ->
            Evergreen.V69.Calculator.Shown w3_x0

        Evergreen.V64.Calculator.Error ->
            Evergreen.V69.Calculator.Error


migrate_Calculator_Types_Operator : Evergreen.V64.Calculator.Types.Operator -> Evergreen.V69.Calculator.Types.Operator
migrate_Calculator_Types_Operator old =
    case old of
        Evergreen.V64.Calculator.Types.Add ->
            Evergreen.V69.Calculator.Types.Add

        Evergreen.V64.Calculator.Types.Subtract ->
            Evergreen.V69.Calculator.Types.Subtract

        Evergreen.V64.Calculator.Types.Multiply ->
            Evergreen.V69.Calculator.Types.Multiply

        Evergreen.V64.Calculator.Types.Divide ->
            Evergreen.V69.Calculator.Types.Divide


migrate_Code_Types_Actions : Evergreen.V64.Code.Types.Actions -> Evergreen.V69.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V64.Code.Types.BuildStatus -> Evergreen.V69.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V64.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V69.Code.Types.BuildRunning w3_x0

        Evergreen.V64.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V69.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V64.Code.Types.Built w3_x0 ->
            Evergreen.V69.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V64.Code.Types.Git -> Evergreen.V69.Code.Types.Git
migrate_Code_Types_Git old =
    { status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Head : Evergreen.V64.Code.Types.Head -> Evergreen.V69.Code.Types.Head
migrate_Code_Types_Head old =
    { commit = old.commit
    , branch = old.branch
    , files = old.files
    }


migrate_Code_Types_Place : Evergreen.V64.Code.Types.Place -> Evergreen.V69.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_Stash : Evergreen.V64.Code.Types.Stash -> Evergreen.V69.Code.Types.Stash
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


migrate_Code_Types_UsageList : Evergreen.V64.Code.Types.UsageList -> Evergreen.V69.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_Editor_Question : Evergreen.V68.Editor.Question -> Evergreen.V69.Editor.Question
migrate_Editor_Question old =
    case old of
        Evergreen.V68.Editor.SaveChanges w3_x0 ->
            Evergreen.V69.Editor.SaveChanges (migrate_Editor_Replacement w3_x0)

        Evergreen.V68.Editor.ReplaceFile w3_x0 w3_x1 ->
            Evergreen.V69.Editor.ReplaceFile
                (migrate_Editor_Types_FileName w3_x0)
                (Maybe.map migrate_Editor_Replacement w3_x1)

        Evergreen.V68.Editor.NameWanted w3_x0 ->
            Evergreen.V69.Editor.NameWanted (Maybe.map migrate_Editor_Replacement w3_x0)


migrate_Editor_Types_FileName : Evergreen.V68.Editor.Types.FileName -> Evergreen.V69.Editor.Types.FileName
migrate_Editor_Types_FileName old =
    case old of
        Evergreen.V68.Editor.Types.FileName w3_x0 ->
            Evergreen.V69.Editor.Types.FileName w3_x0


migrate_Editor_Types_Formatting : Evergreen.V68.Editor.Types.Formatting -> Evergreen.V69.Editor.Types.Formatting
migrate_Editor_Types_Formatting old =
    case old of
        Evergreen.V68.Editor.Types.Plain ->
            Evergreen.V69.Editor.Types.Plain

        Evergreen.V68.Editor.Types.Rich ->
            Evergreen.V69.Editor.Types.Rich


migrate_Editor_Types_TextFile : Evergreen.V68.Editor.Types.TextFile -> Evergreen.V69.Editor.Types.TextFile
migrate_Editor_Types_TextFile old =
    { name = migrate_Editor_Types_FileName old.name
    , text = old.text
    }


migrate_Email_Account : Evergreen.V64.Email.Account -> Evergreen.V69.Email.Account
migrate_Email_Account old =
    { server = old.server
    , address = old.address
    , password = old.password
    }


migrate_Email_Message : Evergreen.V64.Email.Message -> Evergreen.V69.Email.Message
migrate_Email_Message old =
    { blocks = List.map migrate_WebViewer_Types_Block old.blocks
    , pictures = old.pictures
    , attachments = old.attachments
    }


migrate_Email_Page : Evergreen.V64.Email.Page -> Evergreen.V69.Email.Page
migrate_Email_Page old =
    case old of
        Evergreen.V64.Email.InboxPage ->
            Evergreen.V69.Email.InboxPage

        Evergreen.V64.Email.MessagePage w3_x0 ->
            Evergreen.V69.Email.MessagePage w3_x0


migrate_Email_Session : Evergreen.V64.Email.Session -> Evergreen.V69.Email.Session
migrate_Email_Session old =
    { id = old.id
    , job = migrate_Email_Job old.job
    , stage = migrate_Email_Stage old.stage
    , buffer = old.buffer
    , exists = old.exists
    , results = old.results
    , startedAt = old.startedAt
    }


migrate_Email_Summary : Evergreen.V64.Email.Summary -> Evergreen.V69.Email.Summary
migrate_Email_Summary old =
    { uid = old.uid
    , from = old.from
    , subject = old.subject
    , date = old.date
    , seen = old.seen
    }


migrate_GameBoy_Catalogue : Evergreen.V66.GameBoy.Catalogue -> Evergreen.V69.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V66.GameBoy.NotLoaded ->
            Evergreen.V69.GameBoy.NotLoaded

        Evergreen.V66.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V69.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V66.GameBoy.Loaded w3_x0 ->
            Evergreen.V69.GameBoy.Loaded w3_x0

        Evergreen.V66.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V69.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V66.GameBoy.Download -> Evergreen.V69.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V66.GameBoy.Game -> Evergreen.V69.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    , saveStates =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_GameBoy_Types_Slot w3_p1_k, migrate_GameBoy_SaveState w3_p1_v ))
                (SeqDict.toList old.saveStates)
            )
    }


migrate_GameBoy_Notice : Evergreen.V66.GameBoy.Notice -> Evergreen.V69.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V66.GameBoy.NoNotice ->
            Evergreen.V69.GameBoy.NoNotice

        Evergreen.V66.GameBoy.Problem w3_x0 ->
            Evergreen.V69.GameBoy.Problem w3_x0

        Evergreen.V66.GameBoy.Downloaded w3_x0 ->
            Evergreen.V69.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V66.GameBoy.PictureEntry -> Evergreen.V69.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V66.GameBoy.Playing -> Evergreen.V69.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen = Maybe.map migrate_GameBoy_Picture old.screen
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    , stateNotice = migrate_GameBoy_StateNotice old.stateNotice
    }


migrate_GameBoy_Search : Evergreen.V66.GameBoy.Search -> Evergreen.V69.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_GameBoy_Types_Slot : Evergreen.V66.GameBoy.Types.Slot -> Evergreen.V69.GameBoy.Types.Slot
migrate_GameBoy_Types_Slot old =
    case old of
        Evergreen.V66.GameBoy.Types.Slot1 ->
            Evergreen.V69.GameBoy.Types.Slot1

        Evergreen.V66.GameBoy.Types.Slot2 ->
            Evergreen.V69.GameBoy.Types.Slot2

        Evergreen.V66.GameBoy.Types.Slot3 ->
            Evergreen.V69.GameBoy.Types.Slot3

        Evergreen.V66.GameBoy.Types.Slot4 ->
            Evergreen.V69.GameBoy.Types.Slot4


migrate_Git_Types_Checkout : Evergreen.V64.Git.Types.Checkout -> Evergreen.V69.Git.Types.Checkout
migrate_Git_Types_Checkout old =
    { sha = old.sha
    , generation = old.generation
    , todo = old.todo
    , waiting = old.waiting
    , files = old.files
    , error = old.error
    , forStash = old.forStash
    }


migrate_Git_Types_Commit : Evergreen.V64.Git.Types.Commit -> Evergreen.V69.Git.Types.Commit
migrate_Git_Types_Commit old =
    { sha = old.sha
    , parents = old.parents
    , subject = old.subject
    , description = old.description
    , author = old.author
    , time = old.time
    }


migrate_Git_Types_Detail : Evergreen.V64.Git.Types.Detail -> Evergreen.V69.Git.Types.Detail
migrate_Git_Types_Detail old =
    case old of
        Evergreen.V64.Git.Types.DetailLoading ->
            Evergreen.V69.Git.Types.DetailLoading

        Evergreen.V64.Git.Types.DetailFailed w3_x0 ->
            Evergreen.V69.Git.Types.DetailFailed w3_x0

        Evergreen.V64.Git.Types.DetailFiles w3_x0 ->
            Evergreen.V69.Git.Types.DetailFiles (List.map migrate_Git_Types_FileChange w3_x0)


migrate_Git_Types_Head : Evergreen.V64.Git.Types.Head -> Evergreen.V69.Git.Types.Head
migrate_Git_Types_Head old =
    { name = old.name
    , sha = old.sha
    }


migrate_GoGame_Game : Evergreen.V68.GoGame.Game -> Evergreen.V69.GoGame.Game
migrate_GoGame_Game old =
    { level = old.level
    , side = old.side
    , handicap = old.handicap
    , rules = old.rules
    , seed = old.seed
    , moves = old.moves
    , position = old.position
    , thinking = Maybe.map migrate_GoGame_Thinking old.thinking
    , hint = old.hint
    , estimate = old.estimate
    , refused = old.refused
    , phase = migrate_GoGame_Phase old.phase
    , confirmResign = old.confirmResign
    , browsing = old.browsing
    , sounds = old.sounds
    }


migrate_HackerNews_CommentsState : Evergreen.V64.HackerNews.CommentsState -> Evergreen.V69.HackerNews.CommentsState
migrate_HackerNews_CommentsState old =
    case old of
        Evergreen.V64.HackerNews.CommentsLoading ->
            Evergreen.V69.HackerNews.CommentsLoading

        Evergreen.V64.HackerNews.CommentsLoaded w3_x0 ->
            Evergreen.V69.HackerNews.CommentsLoaded (migrate_HackerNews_PostPage w3_x0)

        Evergreen.V64.HackerNews.CommentsLoadFailed w3_x0 ->
            Evergreen.V69.HackerNews.CommentsLoadFailed w3_x0


migrate_HackerNews_HackerNewsState :
    Evergreen.V64.HackerNews.HackerNewsState
    -> Evergreen.V69.HackerNews.HackerNewsState
migrate_HackerNews_HackerNewsState old =
    case old of
        Evergreen.V64.HackerNews.NotLoading ->
            Evergreen.V69.HackerNews.NotLoading

        Evergreen.V64.HackerNews.Loading w3_x0 ->
            Evergreen.V69.HackerNews.Loading (Maybe.map (List.map migrate_HackerNews_Types_Post) w3_x0)

        Evergreen.V64.HackerNews.Loaded w3_x0 ->
            Evergreen.V69.HackerNews.Loaded (List.map migrate_HackerNews_Types_Post w3_x0)

        Evergreen.V64.HackerNews.LoadFailed w3_x0 w3_x1 ->
            Evergreen.V69.HackerNews.LoadFailed w3_x0 (List.map migrate_HackerNews_Types_Post w3_x1)


migrate_HackerNews_MorePosts : Evergreen.V64.HackerNews.MorePosts -> Evergreen.V69.HackerNews.MorePosts
migrate_HackerNews_MorePosts old =
    { pages = old.pages
    , state = migrate_HackerNews_MorePostsState old.state
    }


migrate_HackerNews_Page : Evergreen.V64.HackerNews.Page -> Evergreen.V69.HackerNews.Page
migrate_HackerNews_Page old =
    case old of
        Evergreen.V64.HackerNews.PostsPage ->
            Evergreen.V69.HackerNews.PostsPage

        Evergreen.V64.HackerNews.CommentsPage w3_x0 w3_x1 ->
            Evergreen.V69.HackerNews.CommentsPage (migrate_HackerNews_Types_PostId w3_x0) w3_x1


migrate_HackerNews_Types_PostId : Evergreen.V64.HackerNews.Types.PostId -> Evergreen.V69.HackerNews.Types.PostId
migrate_HackerNews_Types_PostId old =
    case old of
        Evergreen.V64.HackerNews.Types.PostId w3_x0 ->
            Evergreen.V69.HackerNews.Types.PostId w3_x0


migrate_Install_Choice : Evergreen.V65.Install.Choice -> Evergreen.V69.Install.Choice
migrate_Install_Choice old =
    case old of
        Evergreen.V65.Install.InstallOn w3_x0 w3_x1 ->
            Evergreen.V69.Install.InstallOn w3_x0 (migrate_Install_Types_Target w3_x1)

        Evergreen.V65.Install.UpdateOn w3_x0 ->
            Evergreen.V69.Install.UpdateOn w3_x0


migrate_Install_Types_Disk : Evergreen.V65.Install.Types.Disk -> Evergreen.V69.Install.Types.Disk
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


migrate_Install_Types_Status : Evergreen.V65.Install.Types.Status -> Evergreen.V69.Install.Types.Status
migrate_Install_Types_Status old =
    case old of
        Evergreen.V65.Install.Types.Running w3_x0 ->
            Evergreen.V69.Install.Types.Running w3_x0

        Evergreen.V65.Install.Types.Failed w3_x0 ->
            Evergreen.V69.Install.Types.Failed w3_x0

        Evergreen.V65.Install.Types.Installed w3_x0 ->
            Evergreen.V69.Install.Types.Installed w3_x0


migrate_MidiViewer_HeldNote : Evergreen.V64.MidiViewer.HeldNote -> Evergreen.V69.MidiViewer.HeldNote
migrate_MidiViewer_HeldNote old =
    { device = old.device
    , channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    }


migrate_MidiViewer_PlayedNote : Evergreen.V64.MidiViewer.PlayedNote -> Evergreen.V69.MidiViewer.PlayedNote
migrate_MidiViewer_PlayedNote old =
    { channel = old.channel
    , note = old.note
    , velocity = old.velocity
    , start = old.start
    , end = old.end
    }


migrate_MidiViewer_Song : Evergreen.V64.MidiViewer.Song -> Evergreen.V69.MidiViewer.Song
migrate_MidiViewer_Song old =
    { name = old.name
    , song = old.song
    , position = old.position
    , playingSince = old.playingSince
    , tempoPercent = old.tempoPercent
    , startPoint = old.startPoint
    }


migrate_MidiViewer_Types_Device : Evergreen.V64.MidiViewer.Types.Device -> Evergreen.V69.MidiViewer.Types.Device
migrate_MidiViewer_Types_Device old =
    { id = old.id
    , name = old.name
    }


migrate_Network_WifiDevice : Evergreen.V64.Network.WifiDevice -> Evergreen.V69.Network.WifiDevice
migrate_Network_WifiDevice old =
    case old of
        Evergreen.V64.Network.Unknown ->
            Evergreen.V69.Network.Unknown

        Evergreen.V64.Network.NoCard ->
            Evergreen.V69.Network.NoCard

        Evergreen.V64.Network.Card w3_x0 ->
            Evergreen.V69.Network.Card w3_x0


migrate_Network_WifiNetwork : Evergreen.V64.Network.WifiNetwork -> Evergreen.V69.Network.WifiNetwork
migrate_Network_WifiNetwork old =
    { ssid = migrate_Network_Types_Ssid old.ssid
    , signal = old.signal
    , security = migrate_Network_WifiSecurity old.security
    }


migrate_Network_WifiStatus : Evergreen.V64.Network.WifiStatus -> Evergreen.V69.Network.WifiStatus
migrate_Network_WifiStatus old =
    { state = migrate_Network_WifiState old.state
    , ssid = migrate_Network_Types_Ssid old.ssid
    , ip = old.ip
    , error = old.error
    }


migrate_Network_WiredLink : Evergreen.V64.Network.WiredLink -> Evergreen.V69.Network.WiredLink
migrate_Network_WiredLink old =
    { name = old.name
    , state = migrate_Network_WiredState old.state
    , ip = old.ip
    }


migrate_Network_Types_Ssid : Evergreen.V64.Network.Types.Ssid -> Evergreen.V69.Network.Types.Ssid
migrate_Network_Types_Ssid old =
    case old of
        Evergreen.V64.Network.Types.Ssid w3_x0 ->
            Evergreen.V69.Network.Types.Ssid w3_x0


migrate_News_Types_Day : Evergreen.V64.News.Types.Day -> Evergreen.V69.News.Types.Day
migrate_News_Types_Day old =
    { date = old.date
    , topics = List.map migrate_News_Types_Topic old.topics
    }


migrate_Paint_Canvas : Evergreen.V64.Paint.Canvas -> Evergreen.V69.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V64.Paint.Saved -> Evergreen.V69.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V64.Paint.Stroke -> Evergreen.V69.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V64.Paint.Types.Space -> Evergreen.V69.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V64.Paint.Types.Rgb ->
            Evergreen.V69.Paint.Types.Rgb

        Evergreen.V64.Paint.Types.Hsl ->
            Evergreen.V69.Paint.Types.Hsl

        Evergreen.V64.Paint.Types.Hsv ->
            Evergreen.V69.Paint.Types.Hsv

        Evergreen.V64.Paint.Types.Lab ->
            Evergreen.V69.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V64.Paint.Types.Tool -> Evergreen.V69.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V64.Paint.Types.Pen ->
            Evergreen.V69.Paint.Types.Pen

        Evergreen.V64.Paint.Types.Fill ->
            Evergreen.V69.Paint.Types.Fill


migrate_PictureZoom_Zoom : Evergreen.V68.PictureZoom.Zoom -> Evergreen.V69.PictureZoom.Zoom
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


migrate_Reddit_PictureEntry : Evergreen.V64.Reddit.PictureEntry -> Evergreen.V69.Reddit.PictureEntry
migrate_Reddit_PictureEntry old =
    { number = old.number
    , state = migrate_Reddit_PictureState old.state
    }


migrate_Reddit_Visit : Evergreen.V64.Reddit.Visit -> Evergreen.V69.Reddit.Visit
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


migrate_Replay_Stepper_Stepper : Evergreen.V68.Replay.Stepper.Stepper -> Evergreen.V69.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V69.Replay.Stepper.empty


migrate_Replay_Types_Place : Evergreen.V66.Replay.Types.Place -> Evergreen.V69.Replay.Types.Place
migrate_Replay_Types_Place old =
    case old of
        Evergreen.V66.Replay.Types.CallAt w3_x0 ->
            Evergreen.V69.Replay.Types.CallAt (migrate_Replay_Types_Key w3_x0)

        Evergreen.V66.Replay.Types.InnerCall w3_x0 w3_x1 ->
            Evergreen.V69.Replay.Types.InnerCall (migrate_Replay_Types_Key w3_x0) w3_x1


migrate_Replay_Types_Spot : Evergreen.V66.Replay.Types.Spot -> Evergreen.V69.Replay.Types.Spot
migrate_Replay_Types_Spot old =
    case old of
        Evergreen.V66.Replay.Types.ValueAt w3_x0 ->
            Evergreen.V69.Replay.Types.ValueAt (migrate_Replay_Types_Key w3_x0)

        Evergreen.V66.Replay.Types.FunctionAt w3_x0 w3_x1 ->
            Evergreen.V69.Replay.Types.FunctionAt (migrate_Replay_Types_Key w3_x0) (migrate_Replay_Types_Key w3_x1)


migrate_Replay_Types_Start : Evergreen.V66.Replay.Types.Start -> Evergreen.V69.Replay.Types.Start
migrate_Replay_Types_Start old =
    case old of
        Evergreen.V66.Replay.Types.AtRoot w3_x0 ->
            Evergreen.V69.Replay.Types.AtRoot (migrate_Replay_Types_Root w3_x0)

        Evergreen.V66.Replay.Types.AtFoundCall w3_x0 ->
            Evergreen.V69.Replay.Types.AtFoundCall w3_x0


migrate_SystemInfo_Types_SleepReport :
    Evergreen.V68.SystemInfo.Types.SleepReport
    -> Evergreen.V69.SystemInfo.Types.SleepReport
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


migrate_AsciiCollab_Types_UiId : Evergreen.V64.AsciiCollab.Types.UiId -> Evergreen.V69.AsciiCollab.Types.UiId
migrate_AsciiCollab_Types_UiId old =
    case old of
        Evergreen.V64.AsciiCollab.Types.AppFrame ->
            Evergreen.V69.AsciiCollab.Types.GridArea

        Evergreen.V64.AsciiCollab.Types.GridArea ->
            Evergreen.V69.AsciiCollab.Types.GridArea

        Evergreen.V64.AsciiCollab.Types.ZoomButton w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.ZoomButton w3_x0

        Evergreen.V64.AsciiCollab.Types.ToolButton w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.ToolButton (migrate_AsciiCollab_Types_Tool w3_x0)

        Evergreen.V64.AsciiCollab.Types.UndoButton ->
            Evergreen.V69.AsciiCollab.Types.UndoButton

        Evergreen.V64.AsciiCollab.Types.RedoButton ->
            Evergreen.V69.AsciiCollab.Types.RedoButton

        Evergreen.V64.AsciiCollab.Types.CopyButton ->
            Evergreen.V69.AsciiCollab.Types.CopyButton

        Evergreen.V64.AsciiCollab.Types.CutButton ->
            Evergreen.V69.AsciiCollab.Types.CutButton

        Evergreen.V64.AsciiCollab.Types.YouTag ->
            Evergreen.V69.AsciiCollab.Types.YouTag

        Evergreen.V64.AsciiCollab.Types.UnhideButton w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.UnhideButton (migrate_AsciiCollab_Types_UserId w3_x0)

        Evergreen.V64.AsciiCollab.Types.HideButton w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.HideButton
                ((\w3_r1 ->
                    { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, at = migrate_Coord_Coord w3_r1.at }
                 )
                    w3_x0
                )

        Evergreen.V64.AsciiCollab.Types.NotifyBackdrop ->
            Evergreen.V69.AsciiCollab.Types.NotifyBackdrop

        Evergreen.V64.AsciiCollab.Types.NotifyForm ->
            Evergreen.V69.AsciiCollab.Types.NotifyForm

        Evergreen.V64.AsciiCollab.Types.EmailInput ->
            Evergreen.V69.AsciiCollab.Types.EmailInput

        Evergreen.V64.AsciiCollab.Types.FrequencyButton w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.FrequencyButton (migrate_AsciiCollab_Types_Frequency w3_x0)

        Evergreen.V64.AsciiCollab.Types.SubmitButton ->
            Evergreen.V69.AsciiCollab.Types.SubmitButton

        Evergreen.V64.AsciiCollab.Types.CancelButton ->
            Evergreen.V69.AsciiCollab.Types.CancelButton


migrate_AtChat_Types_UiId : Evergreen.V67.AtChat.Types.UiId -> Evergreen.V69.AtChat.Types.UiId
migrate_AtChat_Types_UiId old =
    case old of
        Evergreen.V67.AtChat.Types.AppFrame ->
            Evergreen.V69.AtChat.Types.EmailInput

        Evergreen.V67.AtChat.Types.EmailInput ->
            Evergreen.V69.AtChat.Types.EmailInput

        Evergreen.V67.AtChat.Types.CodeInput ->
            Evergreen.V69.AtChat.Types.CodeInput

        Evergreen.V67.AtChat.Types.NameInput ->
            Evergreen.V69.AtChat.Types.NameInput

        Evergreen.V67.AtChat.Types.SubmitButton ->
            Evergreen.V69.AtChat.Types.SubmitButton

        Evergreen.V67.AtChat.Types.StartOverButton ->
            Evergreen.V69.AtChat.Types.StartOverButton

        Evergreen.V67.AtChat.Types.ChannelButton w3_x0 w3_x1 ->
            Evergreen.V69.AtChat.Types.ChannelButton w3_x0 w3_x1

        Evergreen.V67.AtChat.Types.DmButton w3_x0 ->
            Evergreen.V69.AtChat.Types.DmButton w3_x0

        Evergreen.V67.AtChat.Types.BackButton ->
            Evergreen.V69.AtChat.Types.BackButton

        Evergreen.V67.AtChat.Types.OlderMessagesButton ->
            Evergreen.V69.AtChat.Types.OlderMessagesButton

        Evergreen.V67.AtChat.Types.MessageInput ->
            Evergreen.V69.AtChat.Types.MessageInput

        Evergreen.V67.AtChat.Types.SendButton ->
            Evergreen.V69.AtChat.Types.SendButton

        Evergreen.V67.AtChat.Types.CancelButton ->
            Evergreen.V69.AtChat.Types.CancelButton

        Evergreen.V67.AtChat.Types.SidebarViewport ->
            Evergreen.V69.AtChat.Types.SidebarViewport

        Evergreen.V67.AtChat.Types.MessagesViewport ->
            Evergreen.V69.AtChat.Types.MessagesViewport

        Evergreen.V67.AtChat.Types.MessageLink w3_x0 ->
            Evergreen.V69.AtChat.Types.MessageLink w3_x0

        Evergreen.V67.AtChat.Types.MessageHover w3_x0 ->
            Evergreen.V69.AtChat.Types.MessageHover w3_x0

        Evergreen.V67.AtChat.Types.ReplyButton w3_x0 ->
            Evergreen.V69.AtChat.Types.ReplyButton w3_x0

        Evergreen.V67.AtChat.Types.ThreadButton w3_x0 ->
            Evergreen.V69.AtChat.Types.ThreadButton w3_x0

        Evergreen.V67.AtChat.Types.EditButton w3_x0 ->
            Evergreen.V69.AtChat.Types.EditButton w3_x0

        Evergreen.V67.AtChat.Types.DeleteButton w3_x0 ->
            Evergreen.V69.AtChat.Types.DeleteButton w3_x0

        Evergreen.V67.AtChat.Types.QuickReaction w3_x0 w3_x1 ->
            Evergreen.V69.AtChat.Types.QuickReaction w3_x0 w3_x1

        Evergreen.V67.AtChat.Types.ReactionButton w3_x0 w3_x1 ->
            Evergreen.V69.AtChat.Types.ReactionButton w3_x0 w3_x1

        Evergreen.V67.AtChat.Types.PictureButton w3_x0 w3_x1 ->
            Evergreen.V69.AtChat.Types.PictureButton w3_x0 w3_x1

        Evergreen.V67.AtChat.Types.SearchInput ->
            Evergreen.V69.AtChat.Types.SearchInput

        Evergreen.V67.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2 ->
            Evergreen.V69.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2

        Evergreen.V67.AtChat.Types.DmThreadListButton w3_x0 w3_x1 ->
            Evergreen.V69.AtChat.Types.DmThreadListButton w3_x0 w3_x1

        Evergreen.V67.AtChat.Types.PrivateKeyInput ->
            Evergreen.V69.AtChat.Types.PrivateKeyInput

        Evergreen.V67.AtChat.Types.PrivateKeyButton ->
            Evergreen.V69.AtChat.Types.PrivateKeyButton

        Evergreen.V67.AtChat.Types.AcceptE2eeButton ->
            Evergreen.V69.AtChat.Types.AcceptE2eeButton

        Evergreen.V67.AtChat.Types.DeclineE2eeButton ->
            Evergreen.V69.AtChat.Types.DeclineE2eeButton

        Evergreen.V67.AtChat.Types.CancelE2eeButton ->
            Evergreen.V69.AtChat.Types.CancelE2eeButton

        Evergreen.V67.AtChat.Types.RequestE2eeButton ->
            Evergreen.V69.AtChat.Types.RequestE2eeButton

        Evergreen.V67.AtChat.Types.AttachButton ->
            Evergreen.V69.AtChat.Types.AttachButton

        Evergreen.V67.AtChat.Types.RemoveAttachmentButton w3_x0 ->
            Evergreen.V69.AtChat.Types.RemoveAttachmentButton w3_x0

        Evergreen.V67.AtChat.Types.CallButton ->
            Evergreen.V69.AtChat.Types.CallButton

        Evergreen.V67.AtChat.Types.MicrophoneButton ->
            Evergreen.V69.AtChat.Types.MicrophoneButton

        Evergreen.V67.AtChat.Types.CallVideoButton w3_x0 ->
            Evergreen.V69.AtChat.Types.CallVideoButton w3_x0

        Evergreen.V67.AtChat.Types.EditInput ->
            Evergreen.V69.AtChat.Types.EditInput

        Evergreen.V67.AtChat.Types.SaveEditButton ->
            Evergreen.V69.AtChat.Types.SaveEditButton

        Evergreen.V67.AtChat.Types.CancelEditButton ->
            Evergreen.V69.AtChat.Types.CancelEditButton

        Evergreen.V67.AtChat.Types.JumpButton w3_x0 w3_x1 ->
            Evergreen.V69.AtChat.Types.JumpButton w3_x0 w3_x1

        Evergreen.V67.AtChat.Types.AuthorButton w3_x0 ->
            Evergreen.V69.AtChat.Types.AuthorButton w3_x0

        Evergreen.V67.AtChat.Types.CopyButton w3_x0 ->
            Evergreen.V69.AtChat.Types.CopyButton w3_x0

        Evergreen.V67.AtChat.Types.UnreadButton w3_x0 ->
            Evergreen.V69.AtChat.Types.UnreadButton w3_x0

        Evergreen.V67.AtChat.Types.SuggestionButton w3_x0 ->
            Evergreen.V69.AtChat.Types.SuggestionButton w3_x0

        Evergreen.V67.AtChat.Types.NewMessagesButton ->
            Evergreen.V69.AtChat.Types.NewMessagesButton


migrate_Blogs_Types_UiId : Evergreen.V64.Blogs.Types.UiId -> Evergreen.V69.Blogs.Types.UiId
migrate_Blogs_Types_UiId old =
    case old of
        Evergreen.V64.Blogs.Types.AppFrame ->
            Evergreen.V69.Blogs.Types.AddressInput

        Evergreen.V64.Blogs.Types.AddressInput ->
            Evergreen.V69.Blogs.Types.AddressInput

        Evergreen.V64.Blogs.Types.GoButton ->
            Evergreen.V69.Blogs.Types.GoButton

        Evergreen.V64.Blogs.Types.BlogsButton ->
            Evergreen.V69.Blogs.Types.BlogsButton

        Evergreen.V64.Blogs.Types.PostsButton ->
            Evergreen.V69.Blogs.Types.PostsButton

        Evergreen.V64.Blogs.Types.RefreshButton ->
            Evergreen.V69.Blogs.Types.RefreshButton

        Evergreen.V64.Blogs.Types.MorePostsButton ->
            Evergreen.V69.Blogs.Types.MorePostsButton

        Evergreen.V64.Blogs.Types.SavedBlogButton w3_x0 ->
            Evergreen.V69.Blogs.Types.SavedBlogButton w3_x0

        Evergreen.V64.Blogs.Types.RemoveBlogButton w3_x0 ->
            Evergreen.V69.Blogs.Types.RemoveBlogButton w3_x0

        Evergreen.V64.Blogs.Types.SavedFavoriteButton w3_x0 ->
            Evergreen.V69.Blogs.Types.SavedFavoriteButton w3_x0

        Evergreen.V64.Blogs.Types.FavoriteButton w3_x0 ->
            Evergreen.V69.Blogs.Types.FavoriteButton w3_x0

        Evergreen.V64.Blogs.Types.UnfavoriteButton w3_x0 ->
            Evergreen.V69.Blogs.Types.UnfavoriteButton w3_x0

        Evergreen.V64.Blogs.Types.ShownFavoriteButton ->
            Evergreen.V69.Blogs.Types.ShownFavoriteButton

        Evergreen.V64.Blogs.Types.FoundButton w3_x0 w3_x1 ->
            Evergreen.V69.Blogs.Types.FoundButton (migrate_Blogs_Types_Site w3_x0) w3_x1

        Evergreen.V64.Blogs.Types.FoundFavoriteButton w3_x0 w3_x1 ->
            Evergreen.V69.Blogs.Types.FoundFavoriteButton (migrate_Blogs_Types_Site w3_x0) w3_x1

        Evergreen.V64.Blogs.Types.SearchButton ->
            Evergreen.V69.Blogs.Types.SearchButton

        Evergreen.V64.Blogs.Types.PostButton w3_x0 ->
            Evergreen.V69.Blogs.Types.PostButton w3_x0

        Evergreen.V64.Blogs.Types.CommentToggle w3_x0 ->
            Evergreen.V69.Blogs.Types.CommentToggle w3_x0

        Evergreen.V64.Blogs.Types.Link ->
            Evergreen.V69.Blogs.Types.Link

        Evergreen.V64.Blogs.Types.BlogsViewport ->
            Evergreen.V69.Blogs.Types.BlogsViewport

        Evergreen.V64.Blogs.Types.SearchViewport w3_x0 ->
            Evergreen.V69.Blogs.Types.SearchViewport w3_x0

        Evergreen.V64.Blogs.Types.PostsViewport w3_x0 ->
            Evergreen.V69.Blogs.Types.PostsViewport w3_x0

        Evergreen.V64.Blogs.Types.PostViewport w3_x0 ->
            Evergreen.V69.Blogs.Types.PostViewport w3_x0


migrate_Bluesky_Types_UiId : Evergreen.V64.Bluesky.Types.UiId -> Evergreen.V69.Bluesky.Types.UiId
migrate_Bluesky_Types_UiId old =
    case old of
        Evergreen.V64.Bluesky.Types.AppFrame ->
            Evergreen.V69.Bluesky.Types.HandleInput

        Evergreen.V64.Bluesky.Types.HandleInput ->
            Evergreen.V69.Bluesky.Types.HandleInput

        Evergreen.V64.Bluesky.Types.GoButton ->
            Evergreen.V69.Bluesky.Types.GoButton

        Evergreen.V64.Bluesky.Types.BackButton ->
            Evergreen.V69.Bluesky.Types.BackButton

        Evergreen.V64.Bluesky.Types.ForwardButton ->
            Evergreen.V69.Bluesky.Types.ForwardButton

        Evergreen.V64.Bluesky.Types.HideRepostsButton ->
            Evergreen.V69.Bluesky.Types.HideRepostsButton

        Evergreen.V64.Bluesky.Types.PopularButton ->
            Evergreen.V69.Bluesky.Types.PopularButton

        Evergreen.V64.Bluesky.Types.RefreshButton ->
            Evergreen.V69.Bluesky.Types.RefreshButton

        Evergreen.V64.Bluesky.Types.MoreButton ->
            Evergreen.V69.Bluesky.Types.MoreButton

        Evergreen.V64.Bluesky.Types.PostsViewport w3_x0 ->
            Evergreen.V69.Bluesky.Types.PostsViewport w3_x0

        Evergreen.V64.Bluesky.Types.AuthorButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.AuthorButton w3_x0

        Evergreen.V64.Bluesky.Types.ThreadButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.ThreadButton w3_x0

        Evergreen.V64.Bluesky.Types.QuoteButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.QuoteButton w3_x0

        Evergreen.V64.Bluesky.Types.OptionsButton ->
            Evergreen.V69.Bluesky.Types.OptionsButton

        Evergreen.V64.Bluesky.Types.OptionsViewport ->
            Evergreen.V69.Bluesky.Types.OptionsViewport

        Evergreen.V64.Bluesky.Types.AllowAdultButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.AllowAdultButton w3_x0

        Evergreen.V64.Bluesky.Types.ShowAccountButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.ShowAccountButton w3_x0

        Evergreen.V64.Bluesky.Types.ShowQuotedButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.ShowQuotedButton w3_x0

        Evergreen.V64.Bluesky.Types.ProfileAllowAdultButton ->
            Evergreen.V69.Bluesky.Types.ProfileAllowAdultButton

        Evergreen.V64.Bluesky.Types.ProfileShowButton ->
            Evergreen.V69.Bluesky.Types.ProfileShowButton

        Evergreen.V64.Bluesky.Types.RemoveAdultButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.RemoveAdultButton w3_x0

        Evergreen.V64.Bluesky.Types.RemoveShownButton w3_x0 ->
            Evergreen.V69.Bluesky.Types.RemoveShownButton w3_x0

        Evergreen.V64.Bluesky.Types.PostLink ->
            Evergreen.V69.Bluesky.Types.PostLink


migrate_Calculator_Types_UiId : Evergreen.V64.Calculator.Types.UiId -> Evergreen.V69.Calculator.Types.UiId
migrate_Calculator_Types_UiId old =
    case old of
        Evergreen.V64.Calculator.Types.KeyButton w3_x0 ->
            Evergreen.V69.Calculator.Types.KeyButton (migrate_Calculator_Types_Key w3_x0)

        Evergreen.V64.Calculator.Types.AppFrame ->
            Evergreen.V69.Calculator.Types.KeyButton Evergreen.V69.Calculator.Types.Point



{- AppFrame is gone in version 69 -}


migrate_Calendar_Types_UiId : Evergreen.V64.Calendar.Types.UiId -> Evergreen.V69.Calendar.Types.UiId
migrate_Calendar_Types_UiId old =
    case old of
        Evergreen.V64.Calendar.Types.AppFrame ->
            Evergreen.V69.Calendar.Types.PreviousMonthButton

        Evergreen.V64.Calendar.Types.PreviousMonthButton ->
            Evergreen.V69.Calendar.Types.PreviousMonthButton

        Evergreen.V64.Calendar.Types.NextMonthButton ->
            Evergreen.V69.Calendar.Types.NextMonthButton

        Evergreen.V64.Calendar.Types.TodayButton ->
            Evergreen.V69.Calendar.Types.TodayButton

        Evergreen.V64.Calendar.Types.DayButton w3_x0 ->
            Evergreen.V69.Calendar.Types.DayButton w3_x0

        Evergreen.V64.Calendar.Types.EventInput ->
            Evergreen.V69.Calendar.Types.EventInput

        Evergreen.V64.Calendar.Types.AddEventButton ->
            Evergreen.V69.Calendar.Types.AddEventButton

        Evergreen.V64.Calendar.Types.DeleteEventButton w3_x0 ->
            Evergreen.V69.Calendar.Types.DeleteEventButton w3_x0

        Evergreen.V64.Calendar.Types.EventsViewport ->
            Evergreen.V69.Calendar.Types.EventsViewport

        Evergreen.V64.Calendar.Types.LinkInput ->
            Evergreen.V69.Calendar.Types.LinkInput

        Evergreen.V64.Calendar.Types.AddLinkButton ->
            Evergreen.V69.Calendar.Types.AddLinkButton

        Evergreen.V64.Calendar.Types.RemoveLinkButton w3_x0 ->
            Evergreen.V69.Calendar.Types.RemoveLinkButton w3_x0

        Evergreen.V64.Calendar.Types.LinksViewport ->
            Evergreen.V69.Calendar.Types.LinksViewport


migrate_Chess_Types_UiId : Evergreen.V64.Chess.Types.UiId -> Evergreen.V69.Chess.Types.UiId
migrate_Chess_Types_UiId old =
    case old of
        Evergreen.V64.Chess.Types.AppFrame ->
            Evergreen.V69.Chess.Types.TokenBox

        Evergreen.V64.Chess.Types.TokenBox ->
            Evergreen.V69.Chess.Types.TokenBox

        Evergreen.V64.Chess.Types.LogIn ->
            Evergreen.V69.Chess.Types.LogIn

        Evergreen.V64.Chess.Types.LogOut ->
            Evergreen.V69.Chess.Types.LogOut

        Evergreen.V64.Chess.Types.ChooseTime w3_x0 ->
            Evergreen.V69.Chess.Types.ChooseTime w3_x0

        Evergreen.V64.Chess.Types.ToggleRated ->
            Evergreen.V69.Chess.Types.ToggleRated

        Evergreen.V64.Chess.Types.FindOpponent ->
            Evergreen.V69.Chess.Types.FindOpponent

        Evergreen.V64.Chess.Types.ChallengeBox ->
            Evergreen.V69.Chess.Types.ChallengeBox

        Evergreen.V64.Chess.Types.SendChallenge ->
            Evergreen.V69.Chess.Types.SendChallenge

        Evergreen.V64.Chess.Types.CancelWaiting ->
            Evergreen.V69.Chess.Types.CancelWaiting

        Evergreen.V64.Chess.Types.AcceptChallenge w3_x0 ->
            Evergreen.V69.Chess.Types.AcceptChallenge w3_x0

        Evergreen.V64.Chess.Types.DeclineChallenge w3_x0 ->
            Evergreen.V69.Chess.Types.DeclineChallenge w3_x0

        Evergreen.V64.Chess.Types.OpenGame w3_x0 ->
            Evergreen.V69.Chess.Types.OpenGame w3_x0

        Evergreen.V64.Chess.Types.Square w3_x0 ->
            Evergreen.V69.Chess.Types.Square w3_x0

        Evergreen.V64.Chess.Types.SquareCopy w3_x0 w3_x1 ->
            Evergreen.V69.Chess.Types.SquareCopy w3_x0 w3_x1

        Evergreen.V64.Chess.Types.Promote w3_x0 ->
            Evergreen.V69.Chess.Types.Promote w3_x0

        Evergreen.V64.Chess.Types.CancelPromotion ->
            Evergreen.V69.Chess.Types.CancelPromotion

        Evergreen.V64.Chess.Types.ShowMove w3_x0 ->
            Evergreen.V69.Chess.Types.ShowMove w3_x0

        Evergreen.V64.Chess.Types.MovesViewport ->
            Evergreen.V69.Chess.Types.MovesViewport

        Evergreen.V64.Chess.Types.Resign ->
            Evergreen.V69.Chess.Types.Resign

        Evergreen.V64.Chess.Types.CancelResign ->
            Evergreen.V69.Chess.Types.CancelResign

        Evergreen.V64.Chess.Types.Abort ->
            Evergreen.V69.Chess.Types.Abort

        Evergreen.V64.Chess.Types.OfferDraw ->
            Evergreen.V69.Chess.Types.OfferDraw

        Evergreen.V64.Chess.Types.DeclineDraw ->
            Evergreen.V69.Chess.Types.DeclineDraw

        Evergreen.V64.Chess.Types.AcceptTakeback ->
            Evergreen.V69.Chess.Types.AcceptTakeback

        Evergreen.V64.Chess.Types.DeclineTakeback ->
            Evergreen.V69.Chess.Types.DeclineTakeback

        Evergreen.V64.Chess.Types.ClaimWin ->
            Evergreen.V69.Chess.Types.ClaimWin

        Evergreen.V64.Chess.Types.BackToLobby ->
            Evergreen.V69.Chess.Types.BackToLobby

        Evergreen.V64.Chess.Types.Computer w3_x0 ->
            Evergreen.V69.Chess.Types.Computer (migrate_Chess_Types_ComputerId w3_x0)


migrate_Code_Types_UiId : Evergreen.V64.Code.Types.UiId -> Evergreen.V69.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V64.Code.Types.AppFrame ->
            Evergreen.V69.Code.Types.AroundText

        Evergreen.V64.Code.Types.Input ->
            Evergreen.V69.Code.Types.Input

        Evergreen.V64.Code.Types.ModulesViewport ->
            Evergreen.V69.Code.Types.ModulesViewport

        Evergreen.V64.Code.Types.ModulesButton ->
            Evergreen.V69.Code.Types.ModulesButton

        Evergreen.V64.Code.Types.ModulesPanel ->
            Evergreen.V69.Code.Types.ModulesPanel

        Evergreen.V64.Code.Types.ModuleSearchInput ->
            Evergreen.V69.Code.Types.ModuleSearchInput

        Evergreen.V64.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V69.Code.Types.ModuleButton w3_x0

        Evergreen.V64.Code.Types.SaveButton ->
            Evergreen.V69.Code.Types.SaveButton

        Evergreen.V64.Code.Types.RevertButton ->
            Evergreen.V69.Code.Types.RevertButton

        Evergreen.V64.Code.Types.BuildButton ->
            Evergreen.V69.Code.Types.BuildButton

        Evergreen.V64.Code.Types.DeployedButton ->
            Evergreen.V69.Code.Types.DeployedButton

        Evergreen.V64.Code.Types.ErrorsCloseButton ->
            Evergreen.V69.Code.Types.ErrorsCloseButton

        Evergreen.V64.Code.Types.ErrorsViewport ->
            Evergreen.V69.Code.Types.ErrorsViewport

        Evergreen.V64.Code.Types.CommitButton ->
            Evergreen.V69.Code.Types.CommitButton

        Evergreen.V64.Code.Types.CommitCloseButton ->
            Evergreen.V69.Code.Types.CommitCloseButton

        Evergreen.V64.Code.Types.CommitViewport ->
            Evergreen.V69.Code.Types.CommitViewport

        Evergreen.V64.Code.Types.TokenInput ->
            Evergreen.V69.Code.Types.TokenInput

        Evergreen.V64.Code.Types.MessageInput ->
            Evergreen.V69.Code.Types.MessageInput

        Evergreen.V64.Code.Types.PushButton ->
            Evergreen.V69.Code.Types.PushButton

        Evergreen.V64.Code.Types.FindInput ->
            Evergreen.V69.Code.Types.FindInput

        Evergreen.V64.Code.Types.MatchCaseCheckbox ->
            Evergreen.V69.Code.Types.MatchCaseCheckbox

        Evergreen.V64.Code.Types.WholeWordCheckbox ->
            Evergreen.V69.Code.Types.WholeWordCheckbox

        Evergreen.V64.Code.Types.ReplaceInput ->
            Evergreen.V69.Code.Types.ReplaceInput

        Evergreen.V64.Code.Types.FindPreviousButton ->
            Evergreen.V69.Code.Types.FindPreviousButton

        Evergreen.V64.Code.Types.FindNextButton ->
            Evergreen.V69.Code.Types.FindNextButton

        Evergreen.V64.Code.Types.ReplaceButton ->
            Evergreen.V69.Code.Types.ReplaceButton

        Evergreen.V64.Code.Types.ReplaceAllButton ->
            Evergreen.V69.Code.Types.ReplaceAllButton

        Evergreen.V64.Code.Types.FindCloseButton ->
            Evergreen.V69.Code.Types.FindCloseButton

        Evergreen.V64.Code.Types.UsagesViewport ->
            Evergreen.V69.Code.Types.UsagesViewport

        Evergreen.V64.Code.Types.UsageButton w3_x0 ->
            Evergreen.V69.Code.Types.UsageButton w3_x0

        Evergreen.V64.Code.Types.UsagesCloseButton ->
            Evergreen.V69.Code.Types.UsagesCloseButton

        Evergreen.V64.Code.Types.ProblemsViewport ->
            Evergreen.V69.Code.Types.ProblemsViewport

        Evergreen.V64.Code.Types.NextProblem ->
            Evergreen.V69.Code.Types.NextProblem

        Evergreen.V64.Code.Types.FixButton ->
            Evergreen.V69.Code.Types.FixButton

        Evergreen.V64.Code.Types.ActionButton w3_x0 ->
            Evergreen.V69.Code.Types.ActionButton w3_x0

        Evergreen.V64.Code.Types.MoveTargetInput ->
            Evergreen.V69.Code.Types.MoveTargetInput

        Evergreen.V64.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V69.Code.Types.MoveTargetButton w3_x0

        Evergreen.V64.Code.Types.RenameInput ->
            Evergreen.V69.Code.Types.RenameInput

        Evergreen.V64.Code.Types.MigrationTypeInput ->
            Evergreen.V69.Code.Types.MigrationTypeInput

        Evergreen.V64.Code.Types.NewAppButton ->
            Evergreen.V69.Code.Types.NewAppButton

        Evergreen.V64.Code.Types.NewAppViewport ->
            Evergreen.V69.Code.Types.NewAppViewport

        Evergreen.V64.Code.Types.NewAppInput ->
            Evergreen.V69.Code.Types.NewAppInput

        Evergreen.V64.Code.Types.NewAppCreateButton ->
            Evergreen.V69.Code.Types.NewAppCreateButton

        Evergreen.V64.Code.Types.NewAppCloseButton ->
            Evergreen.V69.Code.Types.NewAppCloseButton


migrate_Editor_Types_UiId : Evergreen.V68.Editor.Types.UiId -> Evergreen.V69.Editor.Types.UiId
migrate_Editor_Types_UiId old =
    case old of
        Evergreen.V68.Editor.Types.Input ->
            Evergreen.V69.Editor.Types.Input

        Evergreen.V68.Editor.Types.AppFrame ->
            Evergreen.V69.Editor.Types.AroundText

        Evergreen.V68.Editor.Types.FormattingButton w3_x0 ->
            Evergreen.V69.Editor.Types.FormattingButton (migrate_Editor_Types_Formatting w3_x0)

        Evergreen.V68.Editor.Types.PreviewButton ->
            Evergreen.V69.Editor.Types.PreviewButton

        Evergreen.V68.Editor.Types.Preview ->
            Evergreen.V69.Editor.Types.Preview

        Evergreen.V68.Editor.Types.PreviewText ->
            Evergreen.V69.Editor.Types.PreviewText

        Evergreen.V68.Editor.Types.NameInput ->
            Evergreen.V69.Editor.Types.NameInput

        Evergreen.V68.Editor.Types.SaveButton ->
            Evergreen.V69.Editor.Types.SaveButton

        Evergreen.V68.Editor.Types.LoadButton ->
            Evergreen.V69.Editor.Types.LoadButton

        Evergreen.V68.Editor.Types.NewButton ->
            Evergreen.V69.Editor.Types.NewButton

        Evergreen.V68.Editor.Types.FilesViewport ->
            Evergreen.V69.Editor.Types.FilesViewport

        Evergreen.V68.Editor.Types.FileButton w3_x0 ->
            Evergreen.V69.Editor.Types.FileButton (migrate_Editor_Types_FileName w3_x0)

        Evergreen.V68.Editor.Types.DeleteButton w3_x0 ->
            Evergreen.V69.Editor.Types.DeleteButton (migrate_Editor_Types_FileName w3_x0)

        Evergreen.V68.Editor.Types.SaveChangesButton ->
            Evergreen.V69.Editor.Types.SaveChangesButton

        Evergreen.V68.Editor.Types.DiscardButton ->
            Evergreen.V69.Editor.Types.DiscardButton

        Evergreen.V68.Editor.Types.ReplaceButton ->
            Evergreen.V69.Editor.Types.ReplaceButton

        Evergreen.V68.Editor.Types.CancelButton ->
            Evergreen.V69.Editor.Types.CancelButton


migrate_Email_Types_UiId : Evergreen.V64.Email.Types.UiId -> Evergreen.V69.Email.Types.UiId
migrate_Email_Types_UiId old =
    case old of
        Evergreen.V64.Email.Types.AppFrame ->
            Evergreen.V69.Email.Types.LinkButton

        Evergreen.V64.Email.Types.InputField w3_x0 ->
            Evergreen.V69.Email.Types.InputField (migrate_Email_Types_Field w3_x0)

        Evergreen.V64.Email.Types.LinkButton ->
            Evergreen.V69.Email.Types.LinkButton

        Evergreen.V64.Email.Types.RefreshButton ->
            Evergreen.V69.Email.Types.RefreshButton

        Evergreen.V64.Email.Types.SignOutButton ->
            Evergreen.V69.Email.Types.SignOutButton

        Evergreen.V64.Email.Types.BackButton ->
            Evergreen.V69.Email.Types.BackButton

        Evergreen.V64.Email.Types.MessageButton w3_x0 ->
            Evergreen.V69.Email.Types.MessageButton w3_x0

        Evergreen.V64.Email.Types.OlderMessagesButton ->
            Evergreen.V69.Email.Types.OlderMessagesButton

        Evergreen.V64.Email.Types.NewerButton ->
            Evergreen.V69.Email.Types.NewerButton

        Evergreen.V64.Email.Types.OlderButton ->
            Evergreen.V69.Email.Types.OlderButton

        Evergreen.V64.Email.Types.ListViewport ->
            Evergreen.V69.Email.Types.ListViewport

        Evergreen.V64.Email.Types.MessageViewport w3_x0 ->
            Evergreen.V69.Email.Types.MessageViewport w3_x0

        Evergreen.V64.Email.Types.MessageLink ->
            Evergreen.V69.Email.Types.MessageLink


migrate_GameBoy_Types_UiId : Evergreen.V66.GameBoy.Types.UiId -> Evergreen.V69.GameBoy.Types.UiId
migrate_GameBoy_Types_UiId old =
    case old of
        Evergreen.V66.GameBoy.Types.AddressInput ->
            Evergreen.V69.GameBoy.Types.AddressInput

        Evergreen.V66.GameBoy.Types.DownloadAddressButton ->
            Evergreen.V69.GameBoy.Types.DownloadAddressButton

        Evergreen.V66.GameBoy.Types.PlayButton w3_x0 ->
            Evergreen.V69.GameBoy.Types.PlayButton w3_x0

        Evergreen.V66.GameBoy.Types.RemoveButton w3_x0 ->
            Evergreen.V69.GameBoy.Types.RemoveButton w3_x0

        Evergreen.V66.GameBoy.Types.DownloadButton w3_x0 ->
            Evergreen.V69.GameBoy.Types.DownloadButton w3_x0

        Evergreen.V66.GameBoy.Types.ReloadListButton ->
            Evergreen.V69.GameBoy.Types.ReloadListButton

        Evergreen.V66.GameBoy.Types.TitleInput ->
            Evergreen.V69.GameBoy.Types.TitleInput

        Evergreen.V66.GameBoy.Types.AuthorInput ->
            Evergreen.V69.GameBoy.Types.AuthorInput

        Evergreen.V66.GameBoy.Types.ClearSearchButton ->
            Evergreen.V69.GameBoy.Types.ClearSearchButton

        Evergreen.V66.GameBoy.Types.MoreButton ->
            Evergreen.V69.GameBoy.Types.MoreButton

        Evergreen.V66.GameBoy.Types.AuthorLink ->
            Evergreen.V69.GameBoy.Types.AuthorLink

        Evergreen.V66.GameBoy.Types.GamesViewport ->
            Evergreen.V69.GameBoy.Types.GamesViewport

        Evergreen.V66.GameBoy.Types.AppFrame ->
            Evergreen.V69.GameBoy.Types.AddressInput

        Evergreen.V66.GameBoy.Types.GamesButton ->
            Evergreen.V69.GameBoy.Types.GamesButton

        Evergreen.V66.GameBoy.Types.PauseButton ->
            Evergreen.V69.GameBoy.Types.PauseButton

        Evergreen.V66.GameBoy.Types.StartOverButton ->
            Evergreen.V69.GameBoy.Types.StartOverButton

        Evergreen.V66.GameBoy.Types.SlotButton w3_x0 ->
            Evergreen.V69.GameBoy.Types.SlotButton (migrate_GameBoy_Types_Slot w3_x0)

        Evergreen.V66.GameBoy.Types.SaveStateButton ->
            Evergreen.V69.GameBoy.Types.SaveStateButton

        Evergreen.V66.GameBoy.Types.LoadStateButton ->
            Evergreen.V69.GameBoy.Types.LoadStateButton

        Evergreen.V66.GameBoy.Types.Slider w3_x0 ->
            Evergreen.V69.GameBoy.Types.Slider (migrate_GameBoy_Types_Slider w3_x0)

        Evergreen.V66.GameBoy.Types.Link ->
            Evergreen.V69.GameBoy.Types.Link


migrate_Git_Types_UiId : Evergreen.V64.Git.Types.UiId -> Evergreen.V69.Git.Types.UiId
migrate_Git_Types_UiId old =
    case old of
        Evergreen.V64.Git.Types.AppFrame ->
            Evergreen.V69.Git.Types.RefreshButton

        Evergreen.V64.Git.Types.RefreshButton ->
            Evergreen.V69.Git.Types.RefreshButton

        Evergreen.V64.Git.Types.PullButton ->
            Evergreen.V69.Git.Types.PullButton

        Evergreen.V64.Git.Types.ListViewport ->
            Evergreen.V69.Git.Types.ListViewport

        Evergreen.V64.Git.Types.RowButton w3_x0 ->
            Evergreen.V69.Git.Types.RowButton w3_x0

        Evergreen.V64.Git.Types.CheckoutButton w3_x0 ->
            Evergreen.V69.Git.Types.CheckoutButton w3_x0

        Evergreen.V64.Git.Types.ApplyStashButton w3_x0 ->
            Evergreen.V69.Git.Types.ApplyStashButton w3_x0

        Evergreen.V64.Git.Types.DropStashButton w3_x0 ->
            Evergreen.V69.Git.Types.DropStashButton w3_x0

        Evergreen.V64.Git.Types.DetailViewport ->
            Evergreen.V69.Git.Types.DetailViewport

        Evergreen.V64.Git.Types.OlderButton ->
            Evergreen.V69.Git.Types.OlderButton


migrate_GoGame_Types_UiId : Evergreen.V68.GoGame.Types.UiId -> Evergreen.V69.GoGame.Types.UiId
migrate_GoGame_Types_UiId old =
    case old of
        Evergreen.V68.GoGame.Types.AppFrame ->
            Evergreen.V69.GoGame.Types.StartGame

        Evergreen.V68.GoGame.Types.Intersection w3_x0 ->
            Evergreen.V69.GoGame.Types.Intersection w3_x0

        Evergreen.V68.GoGame.Types.ChooseLevel w3_x0 ->
            Evergreen.V69.GoGame.Types.ChooseLevel w3_x0

        Evergreen.V68.GoGame.Types.ChooseSide w3_x0 ->
            Evergreen.V69.GoGame.Types.ChooseSide w3_x0

        Evergreen.V68.GoGame.Types.ChooseRules w3_x0 ->
            Evergreen.V69.GoGame.Types.ChooseRules w3_x0

        Evergreen.V68.GoGame.Types.ChooseHandicap w3_x0 ->
            Evergreen.V69.GoGame.Types.ChooseHandicap w3_x0

        Evergreen.V68.GoGame.Types.StartGame ->
            Evergreen.V69.GoGame.Types.StartGame

        Evergreen.V68.GoGame.Types.PassTurn ->
            Evergreen.V69.GoGame.Types.PassTurn

        Evergreen.V68.GoGame.Types.TakeBack ->
            Evergreen.V69.GoGame.Types.TakeBack

        Evergreen.V68.GoGame.Types.Hint ->
            Evergreen.V69.GoGame.Types.Hint

        Evergreen.V68.GoGame.Types.Estimate ->
            Evergreen.V69.GoGame.Types.Estimate

        Evergreen.V68.GoGame.Types.Resign ->
            Evergreen.V69.GoGame.Types.Resign

        Evergreen.V68.GoGame.Types.CancelResign ->
            Evergreen.V69.GoGame.Types.CancelResign

        Evergreen.V68.GoGame.Types.PlayOn ->
            Evergreen.V69.GoGame.Types.PlayOn

        Evergreen.V68.GoGame.Types.NewGame ->
            Evergreen.V69.GoGame.Types.NewGame

        Evergreen.V68.GoGame.Types.Earlier ->
            Evergreen.V69.GoGame.Types.Earlier

        Evergreen.V68.GoGame.Types.Later ->
            Evergreen.V69.GoGame.Types.Later

        Evergreen.V68.GoGame.Types.Present ->
            Evergreen.V69.GoGame.Types.Present


migrate_HackerNews_Types_UiId : Evergreen.V64.HackerNews.Types.UiId -> Evergreen.V69.HackerNews.Types.UiId
migrate_HackerNews_Types_UiId old =
    case old of
        Evergreen.V64.HackerNews.Types.AppFrame ->
            Evergreen.V69.HackerNews.Types.PostsViewport

        Evergreen.V64.HackerNews.Types.PostButton w3_x0 ->
            Evergreen.V69.HackerNews.Types.PostButton (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V64.HackerNews.Types.PostsViewport ->
            Evergreen.V69.HackerNews.Types.PostsViewport

        Evergreen.V64.HackerNews.Types.CommentsViewport w3_x0 ->
            Evergreen.V69.HackerNews.Types.CommentsViewport (migrate_HackerNews_Types_PostId w3_x0)

        Evergreen.V64.HackerNews.Types.BackButton ->
            Evergreen.V69.HackerNews.Types.BackButton

        Evergreen.V64.HackerNews.Types.RefreshButton ->
            Evergreen.V69.HackerNews.Types.RefreshButton

        Evergreen.V64.HackerNews.Types.MorePostsButton ->
            Evergreen.V69.HackerNews.Types.MorePostsButton

        Evergreen.V64.HackerNews.Types.CommentToggle w3_x0 ->
            Evergreen.V69.HackerNews.Types.CommentToggle w3_x0

        Evergreen.V64.HackerNews.Types.CommentLink ->
            Evergreen.V69.HackerNews.Types.CommentLink


migrate_Install_Types_UiId : Evergreen.V65.Install.Types.UiId -> Evergreen.V69.Install.Types.UiId
migrate_Install_Types_UiId old =
    case old of
        Evergreen.V65.Install.Types.AppFrame ->
            Evergreen.V69.Install.Types.RefreshButton

        Evergreen.V65.Install.Types.RefreshButton ->
            Evergreen.V69.Install.Types.RefreshButton

        Evergreen.V65.Install.Types.RegionButton w3_x0 w3_x1 ->
            Evergreen.V69.Install.Types.RegionButton w3_x0 w3_x1

        Evergreen.V65.Install.Types.WholeDiskButton w3_x0 ->
            Evergreen.V69.Install.Types.WholeDiskButton w3_x0

        Evergreen.V65.Install.Types.UpdateButton w3_x0 ->
            Evergreen.V69.Install.Types.UpdateButton w3_x0

        Evergreen.V65.Install.Types.KeepDataButton ->
            Evergreen.V69.Install.Types.KeepDataButton

        Evergreen.V65.Install.Types.InstallButton ->
            Evergreen.V69.Install.Types.InstallButton

        Evergreen.V65.Install.Types.ConfirmButton ->
            Evergreen.V69.Install.Types.ConfirmButton

        Evergreen.V65.Install.Types.CancelButton ->
            Evergreen.V69.Install.Types.CancelButton

        Evergreen.V65.Install.Types.DoneButton ->
            Evergreen.V69.Install.Types.DoneButton

        Evergreen.V65.Install.Types.RestartButton ->
            Evergreen.V69.Install.Types.RestartButton

        Evergreen.V65.Install.Types.ListViewport ->
            Evergreen.V69.Install.Types.ListViewport


migrate_MediaViewer_Types_UiId : Evergreen.V64.MediaViewer.Types.UiId -> Evergreen.V69.MediaViewer.Types.UiId
migrate_MediaViewer_Types_UiId old =
    case old of
        Evergreen.V64.MediaViewer.Types.AppFrame ->
            Evergreen.V69.MediaViewer.Types.PreviewList

        Evergreen.V64.MediaViewer.Types.PreviewList ->
            Evergreen.V69.MediaViewer.Types.PreviewList

        Evergreen.V64.MediaViewer.Types.Preview w3_x0 ->
            Evergreen.V69.MediaViewer.Types.Preview w3_x0

        Evergreen.V64.MediaViewer.Types.ImageArea ->
            Evergreen.V69.MediaViewer.Types.ImageArea

        Evergreen.V64.MediaViewer.Types.ZoomInButton ->
            Evergreen.V69.MediaViewer.Types.ZoomInButton

        Evergreen.V64.MediaViewer.Types.ZoomOutButton ->
            Evergreen.V69.MediaViewer.Types.ZoomOutButton

        Evergreen.V64.MediaViewer.Types.ActualSizeButton ->
            Evergreen.V69.MediaViewer.Types.ActualSizeButton

        Evergreen.V64.MediaViewer.Types.FitButton ->
            Evergreen.V69.MediaViewer.Types.FitButton

        Evergreen.V64.MediaViewer.Types.DeleteButton ->
            Evergreen.V69.MediaViewer.Types.DeleteButton

        Evergreen.V64.MediaViewer.Types.PlayButton ->
            Evergreen.V69.MediaViewer.Types.PlayButton

        Evergreen.V64.MediaViewer.Types.SeekBar ->
            Evergreen.V69.MediaViewer.Types.SeekBar

        Evergreen.V64.MediaViewer.Types.DetailsViewport ->
            Evergreen.V69.MediaViewer.Types.DetailsViewport

        Evergreen.V64.MediaViewer.Types.MapButton ->
            Evergreen.V69.MediaViewer.Types.MapButton

        Evergreen.V64.MediaViewer.Types.AddVideoButton ->
            Evergreen.V69.MediaViewer.Types.AddVideoButton

        Evergreen.V64.MediaViewer.Types.AddressInput ->
            Evergreen.V69.MediaViewer.Types.AddressInput

        Evergreen.V64.MediaViewer.Types.AddButton ->
            Evergreen.V69.MediaViewer.Types.AddButton

        Evergreen.V64.MediaViewer.Types.FilmButton w3_x0 ->
            Evergreen.V69.MediaViewer.Types.FilmButton w3_x0


migrate_MidiViewer_Types_UiId : Evergreen.V64.MidiViewer.Types.UiId -> Evergreen.V69.MidiViewer.Types.UiId
migrate_MidiViewer_Types_UiId old =
    case old of
        Evergreen.V64.MidiViewer.Types.AppFrame ->
            Evergreen.V69.MidiViewer.Types.ClearButton

        Evergreen.V64.MidiViewer.Types.ClearButton ->
            Evergreen.V69.MidiViewer.Types.ClearButton

        Evergreen.V64.MidiViewer.Types.PlayButton ->
            Evergreen.V69.MidiViewer.Types.PlayButton

        Evergreen.V64.MidiViewer.Types.ToStartButton ->
            Evergreen.V69.MidiViewer.Types.ToStartButton

        Evergreen.V64.MidiViewer.Types.SetStartButton ->
            Evergreen.V69.MidiViewer.Types.SetStartButton

        Evergreen.V64.MidiViewer.Types.BackButton ->
            Evergreen.V69.MidiViewer.Types.BackButton

        Evergreen.V64.MidiViewer.Types.ForwardButton ->
            Evergreen.V69.MidiViewer.Types.ForwardButton

        Evergreen.V64.MidiViewer.Types.MuteButton ->
            Evergreen.V69.MidiViewer.Types.MuteButton

        Evergreen.V64.MidiViewer.Types.OpenFileButton ->
            Evergreen.V69.MidiViewer.Types.ClearButton

        Evergreen.V64.MidiViewer.Types.UpButton ->
            Evergreen.V69.MidiViewer.Types.ClearButton

        Evergreen.V64.MidiViewer.Types.CancelButton ->
            Evergreen.V69.MidiViewer.Types.CancelButton

        Evergreen.V64.MidiViewer.Types.FileEntry w3_x0 ->
            Evergreen.V69.MidiViewer.Types.ClearButton

        Evergreen.V64.MidiViewer.Types.BuiltInSong w3_x0 ->
            Evergreen.V69.MidiViewer.Types.BuiltInSong w3_x0

        Evergreen.V64.MidiViewer.Types.FilesViewport ->
            Evergreen.V69.MidiViewer.Types.ClearButton

        Evergreen.V64.MidiViewer.Types.RollArea ->
            Evergreen.V69.MidiViewer.Types.RollArea

        Evergreen.V64.MidiViewer.Types.TempoInput ->
            Evergreen.V69.MidiViewer.Types.TempoInput

        Evergreen.V64.MidiViewer.Types.DelayInput ->
            Evergreen.V69.MidiViewer.Types.DelayInput

        Evergreen.V64.MidiViewer.Types.SeekBar ->
            Evergreen.V69.MidiViewer.Types.SeekBar


migrate_ModelViewer_Types_UiId : Evergreen.V64.ModelViewer.Types.UiId -> Evergreen.V69.ModelViewer.Types.UiId
migrate_ModelViewer_Types_UiId old =
    case old of
        Evergreen.V64.ModelViewer.Types.AppFrame ->
            Evergreen.V69.ModelViewer.Types.ListViewport

        Evergreen.V64.ModelViewer.Types.ListViewport ->
            Evergreen.V69.ModelViewer.Types.ListViewport

        Evergreen.V64.ModelViewer.Types.Row w3_x0 ->
            Evergreen.V69.ModelViewer.Types.Row w3_x0

        Evergreen.V64.ModelViewer.Types.Choice w3_x0 w3_x1 ->
            Evergreen.V69.ModelViewer.Types.Choice w3_x0 w3_x1

        Evergreen.V64.ModelViewer.Types.EditInput ->
            Evergreen.V69.ModelViewer.Types.EditInput

        Evergreen.V64.ModelViewer.Types.CloseAllButton ->
            Evergreen.V69.ModelViewer.Types.CloseAllButton

        Evergreen.V64.ModelViewer.Types.SaveButton ->
            Evergreen.V69.ModelViewer.Types.SaveButton

        Evergreen.V64.ModelViewer.Types.CancelButton ->
            Evergreen.V69.ModelViewer.Types.CancelButton


migrate_Music_Types_UiId : Evergreen.V64.Music.Types.UiId -> Evergreen.V69.Music.Types.UiId
migrate_Music_Types_UiId old =
    case old of
        Evergreen.V64.Music.Types.AppFrame ->
            Evergreen.V69.Music.Types.LibraryButton

        Evergreen.V64.Music.Types.LibraryButton ->
            Evergreen.V69.Music.Types.LibraryButton

        Evergreen.V64.Music.Types.FindButton ->
            Evergreen.V69.Music.Types.FindButton

        Evergreen.V64.Music.Types.AddressInput ->
            Evergreen.V69.Music.Types.AddressInput

        Evergreen.V64.Music.Types.AddButton ->
            Evergreen.V69.Music.Types.AddButton

        Evergreen.V64.Music.Types.PreviousButton ->
            Evergreen.V69.Music.Types.PreviousButton

        Evergreen.V64.Music.Types.PlayButton ->
            Evergreen.V69.Music.Types.PlayButton

        Evergreen.V64.Music.Types.NextButton ->
            Evergreen.V69.Music.Types.NextButton

        Evergreen.V64.Music.Types.SeekBar ->
            Evergreen.V69.Music.Types.SeekBar

        Evergreen.V64.Music.Types.LibraryViewport ->
            Evergreen.V69.Music.Types.LibraryViewport

        Evergreen.V64.Music.Types.SongButton w3_x0 ->
            Evergreen.V69.Music.Types.SongButton w3_x0

        Evergreen.V64.Music.Types.RemoveButton w3_x0 ->
            Evergreen.V69.Music.Types.RemoveButton w3_x0

        Evergreen.V64.Music.Types.SearchInput ->
            Evergreen.V69.Music.Types.SearchInput

        Evergreen.V64.Music.Types.SearchButton ->
            Evergreen.V69.Music.Types.SearchButton

        Evergreen.V64.Music.Types.BackButton ->
            Evergreen.V69.Music.Types.BackButton

        Evergreen.V64.Music.Types.FindViewport ->
            Evergreen.V69.Music.Types.FindViewport

        Evergreen.V64.Music.Types.AlbumButton w3_x0 ->
            Evergreen.V69.Music.Types.AlbumButton w3_x0

        Evergreen.V64.Music.Types.TrackButton w3_x0 ->
            Evergreen.V69.Music.Types.TrackButton w3_x0

        Evergreen.V64.Music.Types.AddAllButton ->
            Evergreen.V69.Music.Types.AddAllButton


migrate_Network_Types_UiId : Evergreen.V64.Network.Types.UiId -> Evergreen.V69.Network.Types.UiId
migrate_Network_Types_UiId old =
    case old of
        Evergreen.V64.Network.Types.AppFrame ->
            Evergreen.V69.Network.Types.RefreshButton

        Evergreen.V64.Network.Types.RefreshButton ->
            Evergreen.V69.Network.Types.RefreshButton

        Evergreen.V64.Network.Types.NetworkButton w3_x0 ->
            Evergreen.V69.Network.Types.NetworkButton (migrate_Network_Types_Ssid w3_x0)

        Evergreen.V64.Network.Types.PasswordInput ->
            Evergreen.V69.Network.Types.PasswordInput

        Evergreen.V64.Network.Types.ShowPasswordButton ->
            Evergreen.V69.Network.Types.ShowPasswordButton

        Evergreen.V64.Network.Types.ConnectButton ->
            Evergreen.V69.Network.Types.ConnectButton

        Evergreen.V64.Network.Types.DisconnectButton ->
            Evergreen.V69.Network.Types.DisconnectButton

        Evergreen.V64.Network.Types.ForgetButton ->
            Evergreen.V69.Network.Types.ForgetButton

        Evergreen.V64.Network.Types.NetworkListViewport ->
            Evergreen.V69.Network.Types.NetworkListViewport


migrate_News_Types_UiId : Evergreen.V64.News.Types.UiId -> Evergreen.V69.News.Types.UiId
migrate_News_Types_UiId old =
    case old of
        Evergreen.V64.News.Types.AppFrame ->
            Evergreen.V69.News.Types.Viewport

        Evergreen.V64.News.Types.Viewport ->
            Evergreen.V69.News.Types.Viewport


migrate_Paint_Types_UiId : Evergreen.V64.Paint.Types.UiId -> Evergreen.V69.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V64.Paint.Types.AppFrame ->
            Evergreen.V69.Paint.Types.ClearButton

        Evergreen.V64.Paint.Types.ClearButton ->
            Evergreen.V69.Paint.Types.ClearButton

        Evergreen.V64.Paint.Types.UndoButton ->
            Evergreen.V69.Paint.Types.UndoButton

        Evergreen.V64.Paint.Types.RedoButton ->
            Evergreen.V69.Paint.Types.RedoButton

        Evergreen.V64.Paint.Types.Canvas ->
            Evergreen.V69.Paint.Types.Canvas

        Evergreen.V64.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V69.Paint.Types.ColorButton w3_x0

        Evergreen.V64.Paint.Types.TransparentButton ->
            Evergreen.V69.Paint.Types.TransparentButton

        Evergreen.V64.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V69.Paint.Types.BrushButton w3_x0

        Evergreen.V64.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V69.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V64.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V69.Paint.Types.SizeButton w3_x0 w3_x1

        Evergreen.V64.Paint.Types.SaveButton ->
            Evergreen.V69.Paint.Types.SaveButton

        Evergreen.V64.Paint.Types.NameInput ->
            Evergreen.V69.Paint.Types.NameInput

        Evergreen.V64.Paint.Types.LoadButton ->
            Evergreen.V69.Paint.Types.LoadButton

        Evergreen.V64.Paint.Types.PicturesViewport ->
            Evergreen.V69.Paint.Types.PicturesViewport

        Evergreen.V64.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V69.Paint.Types.SavedButton w3_x0

        Evergreen.V64.Paint.Types.RevertButton w3_x0 ->
            Evergreen.V69.Paint.Types.RevertButton w3_x0

        Evergreen.V64.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V69.Paint.Types.DeleteButton w3_x0

        Evergreen.V64.Paint.Types.UsagesViewport ->
            Evergreen.V69.Paint.Types.UsagesViewport

        Evergreen.V64.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V69.Paint.Types.UsageButton w3_x0

        Evergreen.V64.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V69.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V64.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V69.Paint.Types.ColorSlider w3_x0

        Evergreen.V64.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V69.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V64.Paint.Types.PickButton ->
            Evergreen.V69.Paint.Types.PickButton

        Evergreen.V64.Paint.Types.ZoomOutButton ->
            Evergreen.V69.Paint.Types.ZoomOutButton

        Evergreen.V64.Paint.Types.ZoomInButton ->
            Evergreen.V69.Paint.Types.ZoomInButton

        Evergreen.V64.Paint.Types.ActualSizeButton ->
            Evergreen.V69.Paint.Types.ActualSizeButton

        Evergreen.V64.Paint.Types.FitButton ->
            Evergreen.V69.Paint.Types.FitButton


migrate_Reddit_Types_UiId : Evergreen.V64.Reddit.Types.UiId -> Evergreen.V69.Reddit.Types.UiId
migrate_Reddit_Types_UiId old =
    case old of
        Evergreen.V64.Reddit.Types.AppFrame ->
            Evergreen.V69.Reddit.Types.CookieInput

        Evergreen.V64.Reddit.Types.CookieInput ->
            Evergreen.V69.Reddit.Types.CookieInput

        Evergreen.V64.Reddit.Types.LoginButton ->
            Evergreen.V69.Reddit.Types.LoginButton

        Evergreen.V64.Reddit.Types.UsbButton ->
            Evergreen.V69.Reddit.Types.CookieInput

        Evergreen.V64.Reddit.Types.LogoutButton ->
            Evergreen.V69.Reddit.Types.LogoutButton

        Evergreen.V64.Reddit.Types.SubredditInput ->
            Evergreen.V69.Reddit.Types.SubredditInput

        Evergreen.V64.Reddit.Types.GoButton ->
            Evergreen.V69.Reddit.Types.GoButton

        Evergreen.V64.Reddit.Types.BackButton ->
            Evergreen.V69.Reddit.Types.BackButton

        Evergreen.V64.Reddit.Types.HomeButton ->
            Evergreen.V69.Reddit.Types.HomeButton

        Evergreen.V64.Reddit.Types.PopularButton ->
            Evergreen.V69.Reddit.Types.PopularButton

        Evergreen.V64.Reddit.Types.RefreshButton ->
            Evergreen.V69.Reddit.Types.RefreshButton

        Evergreen.V64.Reddit.Types.HotButton ->
            Evergreen.V69.Reddit.Types.HotButton

        Evergreen.V64.Reddit.Types.NewButton ->
            Evergreen.V69.Reddit.Types.NewButton

        Evergreen.V64.Reddit.Types.TopButton ->
            Evergreen.V69.Reddit.Types.TopButton

        Evergreen.V64.Reddit.Types.MoreButton ->
            Evergreen.V69.Reddit.Types.MoreButton

        Evergreen.V64.Reddit.Types.PostsViewport w3_x0 ->
            Evergreen.V69.Reddit.Types.PostsViewport w3_x0

        Evergreen.V64.Reddit.Types.TitleButton w3_x0 ->
            Evergreen.V69.Reddit.Types.TitleButton w3_x0

        Evergreen.V64.Reddit.Types.CommentsButton w3_x0 ->
            Evergreen.V69.Reddit.Types.CommentsButton w3_x0

        Evergreen.V64.Reddit.Types.SubredditButton w3_x0 ->
            Evergreen.V69.Reddit.Types.SubredditButton w3_x0

        Evergreen.V64.Reddit.Types.RevealButton w3_x0 ->
            Evergreen.V69.Reddit.Types.RevealButton w3_x0

        Evergreen.V64.Reddit.Types.CommentButton w3_x0 ->
            Evergreen.V69.Reddit.Types.CommentButton w3_x0

        Evergreen.V64.Reddit.Types.RepliesButton w3_x0 ->
            Evergreen.V69.Reddit.Types.RepliesButton w3_x0

        Evergreen.V64.Reddit.Types.PostLink ->
            Evergreen.V69.Reddit.Types.PostLink


migrate_Replay_Types_UiId : Evergreen.V66.Replay.Types.UiId -> Evergreen.V69.Replay.Types.UiId
migrate_Replay_Types_UiId old =
    case old of
        Evergreen.V66.Replay.Types.AppFrame ->
            Evergreen.V69.Replay.Types.ModulesTab

        Evergreen.V66.Replay.Types.ModulesTab ->
            Evergreen.V69.Replay.Types.ModulesTab

        Evergreen.V66.Replay.Types.MsgsTab ->
            Evergreen.V69.Replay.Types.MsgsTab

        Evergreen.V66.Replay.Types.MsgsViewport ->
            Evergreen.V69.Replay.Types.MsgsViewport

        Evergreen.V66.Replay.Types.MsgButton w3_x0 ->
            Evergreen.V69.Replay.Types.MsgButton w3_x0

        Evergreen.V66.Replay.Types.ShowRoutineCheckbox ->
            Evergreen.V69.Replay.Types.ShowRoutineCheckbox

        Evergreen.V66.Replay.Types.RecordButton ->
            Evergreen.V69.Replay.Types.RecordButton

        Evergreen.V66.Replay.Types.BackToEditingButton ->
            Evergreen.V69.Replay.Types.BackToEditingButton

        Evergreen.V66.Replay.Types.EditFunctionButton ->
            Evergreen.V69.Replay.Types.EditFunctionButton

        Evergreen.V66.Replay.Types.StartButton w3_x0 ->
            Evergreen.V69.Replay.Types.StartButton (migrate_Replay_Types_Start w3_x0)

        Evergreen.V66.Replay.Types.FoundCallsButton ->
            Evergreen.V69.Replay.Types.FoundCallsButton

        Evergreen.V66.Replay.Types.FoundCallsViewport ->
            Evergreen.V69.Replay.Types.FoundCallsViewport

        Evergreen.V66.Replay.Types.FoundCallButton w3_x0 w3_x1 ->
            Evergreen.V69.Replay.Types.FoundCallButton w3_x0 w3_x1

        Evergreen.V66.Replay.Types.LevelButton w3_x0 ->
            Evergreen.V69.Replay.Types.LevelButton w3_x0

        Evergreen.V66.Replay.Types.CodeViewport ->
            Evergreen.V69.Replay.Types.CodeViewport

        Evergreen.V66.Replay.Types.StackViewport ->
            Evergreen.V69.Replay.Types.StackViewport

        Evergreen.V66.Replay.Types.SpotButton w3_x0 ->
            Evergreen.V69.Replay.Types.SpotButton (migrate_Replay_Types_Spot w3_x0)

        Evergreen.V66.Replay.Types.PlaceButton w3_x0 ->
            Evergreen.V69.Replay.Types.PlaceButton (migrate_Replay_Types_Place w3_x0)

        Evergreen.V66.Replay.Types.ValuesViewport ->
            Evergreen.V69.Replay.Types.ValuesViewport

        Evergreen.V66.Replay.Types.ValueButton w3_x0 ->
            Evergreen.V69.Replay.Types.ValueButton w3_x0


migrate_Spreadsheet_Types_UiId : Evergreen.V64.Spreadsheet.Types.UiId -> Evergreen.V69.Spreadsheet.Types.UiId
migrate_Spreadsheet_Types_UiId old =
    case old of
        Evergreen.V64.Spreadsheet.Types.AppFrame ->
            Evergreen.V69.Spreadsheet.Types.FormulaBar

        Evergreen.V64.Spreadsheet.Types.FormulaBar ->
            Evergreen.V69.Spreadsheet.Types.FormulaBar

        Evergreen.V64.Spreadsheet.Types.Cell w3_x0 ->
            Evergreen.V69.Spreadsheet.Types.Cell w3_x0

        Evergreen.V64.Spreadsheet.Types.Rows ->
            Evergreen.V69.Spreadsheet.Types.Rows


migrate_Syncthing_Types_UiId : Evergreen.V68.Syncthing.Types.UiId -> Evergreen.V69.Syncthing.Types.UiId
migrate_Syncthing_Types_UiId old =
    case old of
        Evergreen.V68.Syncthing.Types.AppFrame ->
            Evergreen.V69.Syncthing.Types.AddressInput

        Evergreen.V68.Syncthing.Types.AddressInput ->
            Evergreen.V69.Syncthing.Types.AddressInput

        Evergreen.V68.Syncthing.Types.ConnectButton ->
            Evergreen.V69.Syncthing.Types.ConnectButton

        Evergreen.V68.Syncthing.Types.NearbyButton w3_x0 ->
            Evergreen.V69.Syncthing.Types.NearbyButton w3_x0

        Evergreen.V68.Syncthing.Types.RemoveDeviceButton w3_x0 ->
            Evergreen.V69.Syncthing.Types.RemoveDeviceButton w3_x0

        Evergreen.V68.Syncthing.Types.SyncButton w3_x0 ->
            Evergreen.V69.Syncthing.Types.SyncButton w3_x0

        Evergreen.V68.Syncthing.Types.PauseButton w3_x0 ->
            Evergreen.V69.Syncthing.Types.PauseButton w3_x0

        Evergreen.V68.Syncthing.Types.RemoveFolderButton w3_x0 ->
            Evergreen.V69.Syncthing.Types.RemoveFolderButton w3_x0

        Evergreen.V68.Syncthing.Types.ConfirmRemoveButton w3_x0 ->
            Evergreen.V69.Syncthing.Types.ConfirmRemoveButton w3_x0

        Evergreen.V68.Syncthing.Types.CancelRemoveButton ->
            Evergreen.V69.Syncthing.Types.CancelRemoveButton

        Evergreen.V68.Syncthing.Types.FilesButton w3_x0 ->
            Evergreen.V69.Syncthing.Types.FilesButton w3_x0

        Evergreen.V68.Syncthing.Types.OpenButton w3_x0 w3_x1 ->
            Evergreen.V69.Syncthing.Types.OpenButton w3_x0 w3_x1

        Evergreen.V68.Syncthing.Types.FetchButton w3_x0 w3_x1 ->
            Evergreen.V69.Syncthing.Types.FetchButton w3_x0 w3_x1

        Evergreen.V68.Syncthing.Types.SearchInput ->
            Evergreen.V69.Syncthing.Types.SearchInput

        Evergreen.V68.Syncthing.Types.Viewport ->
            Evergreen.V69.Syncthing.Types.Viewport


migrate_SystemInfo_Types_UiId : Evergreen.V68.SystemInfo.Types.UiId -> Evergreen.V69.SystemInfo.Types.UiId
migrate_SystemInfo_Types_UiId old =
    case old of
        Evergreen.V68.SystemInfo.Types.AppFrame ->
            Evergreen.V69.SystemInfo.Types.RowsViewport

        Evergreen.V68.SystemInfo.Types.RowsViewport ->
            Evergreen.V69.SystemInfo.Types.RowsViewport


migrate_TicTacToe_Types_UiId : Evergreen.V64.TicTacToe.Types.UiId -> Evergreen.V69.TicTacToe.Types.UiId
migrate_TicTacToe_Types_UiId old =
    case old of
        Evergreen.V64.TicTacToe.Types.Square w3_x0 ->
            Evergreen.V69.TicTacToe.Types.Square w3_x0

        Evergreen.V64.TicTacToe.Types.NewGameButton ->
            Evergreen.V69.TicTacToe.Types.NewGameButton

        Evergreen.V64.TicTacToe.Types.AppFrame ->
            Evergreen.V69.TicTacToe.Types.NewGameButton


migrate_UiId_LazyKey : Evergreen.V68.UiId.LazyKey -> Evergreen.V69.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V68.UiId.Restored ->
            Evergreen.V69.UiId.Restored


migrate_VectorEditor_Types_UiId : Evergreen.V64.VectorEditor.Types.UiId -> Evergreen.V69.VectorEditor.Types.UiId
migrate_VectorEditor_Types_UiId old =
    case old of
        Evergreen.V64.VectorEditor.Types.AppFrame ->
            Evergreen.V69.VectorEditor.Types.Canvas

        Evergreen.V64.VectorEditor.Types.Canvas ->
            Evergreen.V69.VectorEditor.Types.Canvas

        Evergreen.V64.VectorEditor.Types.UndoButton ->
            Evergreen.V69.VectorEditor.Types.UndoButton

        Evergreen.V64.VectorEditor.Types.RedoButton ->
            Evergreen.V69.VectorEditor.Types.RedoButton

        Evergreen.V64.VectorEditor.Types.AddLayerButton ->
            Evergreen.V69.VectorEditor.Types.AddLayerButton

        Evergreen.V64.VectorEditor.Types.DuplicateButton ->
            Evergreen.V69.VectorEditor.Types.DuplicateButton

        Evergreen.V64.VectorEditor.Types.MirrorButton ->
            Evergreen.V69.VectorEditor.Types.MirrorButton

        Evergreen.V64.VectorEditor.Types.LayersViewport ->
            Evergreen.V69.VectorEditor.Types.LayersViewport

        Evergreen.V64.VectorEditor.Types.IconSizeButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.IconSizeButton w3_x0

        Evergreen.V64.VectorEditor.Types.LayerButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.LayerButton w3_x0

        Evergreen.V64.VectorEditor.Types.MoveLayerUpButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.MoveLayerUpButton w3_x0

        Evergreen.V64.VectorEditor.Types.MoveLayerDownButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.MoveLayerDownButton w3_x0

        Evergreen.V64.VectorEditor.Types.RemoveLayerButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.RemoveLayerButton w3_x0

        Evergreen.V64.VectorEditor.Types.ColorButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.ColorButton w3_x0

        Evergreen.V64.VectorEditor.Types.SaveButton ->
            Evergreen.V69.VectorEditor.Types.SaveButton

        Evergreen.V64.VectorEditor.Types.NameInput ->
            Evergreen.V69.VectorEditor.Types.NameInput

        Evergreen.V64.VectorEditor.Types.LoadButton ->
            Evergreen.V69.VectorEditor.Types.LoadButton

        Evergreen.V64.VectorEditor.Types.SavedViewport ->
            Evergreen.V69.VectorEditor.Types.SavedViewport

        Evergreen.V64.VectorEditor.Types.SavedButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.SavedButton w3_x0

        Evergreen.V64.VectorEditor.Types.DeleteSavedButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.DeleteSavedButton w3_x0

        Evergreen.V64.VectorEditor.Types.RevertButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.RevertButton w3_x0

        Evergreen.V64.VectorEditor.Types.UsagesViewport ->
            Evergreen.V69.VectorEditor.Types.UsagesViewport

        Evergreen.V64.VectorEditor.Types.UsageButton w3_x0 ->
            Evergreen.V69.VectorEditor.Types.UsageButton w3_x0


migrate_Weather_Types_UiId : Evergreen.V64.Weather.Types.UiId -> Evergreen.V69.Weather.Types.UiId
migrate_Weather_Types_UiId old =
    case old of
        Evergreen.V64.Weather.Types.AppFrame ->
            Evergreen.V69.Weather.Types.RefreshButton

        Evergreen.V64.Weather.Types.RefreshButton ->
            Evergreen.V69.Weather.Types.RefreshButton


migrate_WebViewer_Types_UiId : Evergreen.V64.WebViewer.Types.UiId -> Evergreen.V69.WebViewer.Types.UiId
migrate_WebViewer_Types_UiId old =
    case old of
        Evergreen.V64.WebViewer.Types.AppFrame ->
            Evergreen.V69.WebViewer.Types.UrlInput

        Evergreen.V64.WebViewer.Types.UrlInput ->
            Evergreen.V69.WebViewer.Types.UrlInput

        Evergreen.V64.WebViewer.Types.GoButton ->
            Evergreen.V69.WebViewer.Types.GoButton

        Evergreen.V64.WebViewer.Types.BackButton ->
            Evergreen.V69.WebViewer.Types.BackButton

        Evergreen.V64.WebViewer.Types.ForwardButton ->
            Evergreen.V69.WebViewer.Types.ForwardButton

        Evergreen.V64.WebViewer.Types.ReloadButton ->
            Evergreen.V69.WebViewer.Types.ReloadButton

        Evergreen.V64.WebViewer.Types.ArticleModeButton ->
            Evergreen.V69.WebViewer.Types.ArticleModeButton

        Evergreen.V64.WebViewer.Types.TextModeButton ->
            Evergreen.V69.WebViewer.Types.TextModeButton

        Evergreen.V64.WebViewer.Types.HtmlModeButton ->
            Evergreen.V69.WebViewer.Types.HtmlModeButton

        Evergreen.V64.WebViewer.Types.PlayButton ->
            Evergreen.V69.WebViewer.Types.PlayButton

        Evergreen.V64.WebViewer.Types.SeekBar ->
            Evergreen.V69.WebViewer.Types.SeekBar

        Evergreen.V64.WebViewer.Types.TextViewport w3_x0 ->
            Evergreen.V69.WebViewer.Types.TextViewport w3_x0

        Evergreen.V64.WebViewer.Types.HtmlViewport w3_x0 ->
            Evergreen.V69.WebViewer.Types.HtmlViewport w3_x0

        Evergreen.V64.WebViewer.Types.PageLink ->
            Evergreen.V69.WebViewer.Types.PageLink


migrate_Wikipedia_Types_UiId : Evergreen.V64.Wikipedia.Types.UiId -> Evergreen.V69.Wikipedia.Types.UiId
migrate_Wikipedia_Types_UiId old =
    case old of
        Evergreen.V64.Wikipedia.Types.AppFrame ->
            Evergreen.V69.Wikipedia.Types.SearchInput

        Evergreen.V64.Wikipedia.Types.SearchInput ->
            Evergreen.V69.Wikipedia.Types.SearchInput

        Evergreen.V64.Wikipedia.Types.SearchButton ->
            Evergreen.V69.Wikipedia.Types.SearchButton

        Evergreen.V64.Wikipedia.Types.BackButton ->
            Evergreen.V69.Wikipedia.Types.BackButton

        Evergreen.V64.Wikipedia.Types.ForwardButton ->
            Evergreen.V69.Wikipedia.Types.ForwardButton

        Evergreen.V64.Wikipedia.Types.RandomButton ->
            Evergreen.V69.Wikipedia.Types.RandomButton

        Evergreen.V64.Wikipedia.Types.ResultButton w3_x0 ->
            Evergreen.V69.Wikipedia.Types.ResultButton w3_x0

        Evergreen.V64.Wikipedia.Types.Link ->
            Evergreen.V69.Wikipedia.Types.Link

        Evergreen.V64.Wikipedia.Types.PageViewport w3_x0 ->
            Evergreen.V69.Wikipedia.Types.PageViewport w3_x0


migrate_WorldMap_Types_UiId : Evergreen.V64.WorldMap.Types.UiId -> Evergreen.V69.WorldMap.Types.UiId
migrate_WorldMap_Types_UiId old =
    case old of
        Evergreen.V64.WorldMap.Types.AppFrame ->
            Evergreen.V69.WorldMap.Types.SearchInput

        Evergreen.V64.WorldMap.Types.SearchInput ->
            Evergreen.V69.WorldMap.Types.SearchInput

        Evergreen.V64.WorldMap.Types.SearchButton ->
            Evergreen.V69.WorldMap.Types.SearchButton

        Evergreen.V64.WorldMap.Types.ZoomInButton ->
            Evergreen.V69.WorldMap.Types.ZoomInButton

        Evergreen.V64.WorldMap.Types.ZoomOutButton ->
            Evergreen.V69.WorldMap.Types.ZoomOutButton

        Evergreen.V64.WorldMap.Types.Canvas ->
            Evergreen.V69.WorldMap.Types.Canvas

        Evergreen.V64.WorldMap.Types.ResultButton w3_x0 ->
            Evergreen.V69.WorldMap.Types.ResultButton w3_x0

        Evergreen.V64.WorldMap.Types.ResultsCloseButton ->
            Evergreen.V69.WorldMap.Types.ResultsCloseButton


migrate_YouTube_Types_UiId : Evergreen.V66.YouTube.Types.UiId -> Evergreen.V69.YouTube.Types.UiId
migrate_YouTube_Types_UiId old =
    case old of
        Evergreen.V66.YouTube.Types.AppFrame ->
            Evergreen.V69.YouTube.Types.SearchInput

        Evergreen.V66.YouTube.Types.SearchInput ->
            Evergreen.V69.YouTube.Types.SearchInput

        Evergreen.V66.YouTube.Types.SearchButton ->
            Evergreen.V69.YouTube.Types.SearchButton

        Evergreen.V66.YouTube.Types.SearchBilibiliButton ->
            Evergreen.V69.YouTube.Types.SearchBilibiliButton

        Evergreen.V66.YouTube.Types.BackButton ->
            Evergreen.V69.YouTube.Types.BackButton

        Evergreen.V66.YouTube.Types.ForwardButton ->
            Evergreen.V69.YouTube.Types.ForwardButton

        Evergreen.V66.YouTube.Types.SubscriptionsButton ->
            Evergreen.V69.YouTube.Types.SubscriptionsButton

        Evergreen.V66.YouTube.Types.HistoryButton ->
            Evergreen.V69.YouTube.Types.HistoryButton

        Evergreen.V66.YouTube.Types.BilibiliButton ->
            Evergreen.V69.YouTube.Types.BilibiliButton

        Evergreen.V66.YouTube.Types.VimeoButton ->
            Evergreen.V69.YouTube.Types.VimeoButton

        Evergreen.V66.YouTube.Types.RefreshButton ->
            Evergreen.V69.YouTube.Types.RefreshButton

        Evergreen.V66.YouTube.Types.MoreButton ->
            Evergreen.V69.YouTube.Types.MoreButton

        Evergreen.V66.YouTube.Types.PageViewport w3_x0 ->
            Evergreen.V69.YouTube.Types.PageViewport w3_x0

        Evergreen.V66.YouTube.Types.RelatedViewport ->
            Evergreen.V69.YouTube.Types.RelatedViewport

        Evergreen.V66.YouTube.Types.ItemButton w3_x0 ->
            Evergreen.V69.YouTube.Types.ItemButton w3_x0

        Evergreen.V66.YouTube.Types.ItemChannelButton w3_x0 ->
            Evergreen.V69.YouTube.Types.ItemChannelButton w3_x0

        Evergreen.V66.YouTube.Types.ChannelButton w3_x0 ->
            Evergreen.V69.YouTube.Types.ChannelButton (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V66.YouTube.Types.SubscribeButton ->
            Evergreen.V69.YouTube.Types.SubscribeButton

        Evergreen.V66.YouTube.Types.ClearHistoryButton ->
            Evergreen.V69.YouTube.Types.ClearHistoryButton

        Evergreen.V66.YouTube.Types.FilterButton w3_x0 ->
            Evergreen.V69.YouTube.Types.FilterButton (migrate_YouTube_Types_Filter w3_x0)

        Evergreen.V66.YouTube.Types.HideChannelButton w3_x0 ->
            Evergreen.V69.YouTube.Types.HideChannelButton w3_x0

        Evergreen.V66.YouTube.Types.UnhideChannelButton w3_x0 ->
            Evergreen.V69.YouTube.Types.UnhideChannelButton (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V66.YouTube.Types.OptionsButton ->
            Evergreen.V69.YouTube.Types.OptionsButton

        Evergreen.V66.YouTube.Types.OptionsViewport ->
            Evergreen.V69.YouTube.Types.OptionsViewport

        Evergreen.V66.YouTube.Types.Picture ->
            Evergreen.V69.YouTube.Types.Picture

        Evergreen.V66.YouTube.Types.PlayButton ->
            Evergreen.V69.YouTube.Types.PlayButton

        Evergreen.V66.YouTube.Types.SeekBar ->
            Evergreen.V69.YouTube.Types.SeekBar

        Evergreen.V66.YouTube.Types.MuteButton ->
            Evergreen.V69.YouTube.Types.MuteButton

        Evergreen.V66.YouTube.Types.VolumeSlider ->
            Evergreen.V69.YouTube.Types.VolumeSlider

        Evergreen.V66.YouTube.Types.WideButton ->
            Evergreen.V69.YouTube.Types.WideButton

        Evergreen.V66.YouTube.Types.SubtitlesButton ->
            Evergreen.V69.YouTube.Types.SubtitlesButton

        Evergreen.V66.YouTube.Types.QualityButton w3_x0 ->
            Evergreen.V69.YouTube.Types.QualityButton w3_x0

        Evergreen.V66.YouTube.Types.TryAgainButton ->
            Evergreen.V69.YouTube.Types.TryAgainButton

        Evergreen.V66.YouTube.Types.TextLink ->
            Evergreen.V69.YouTube.Types.TextLink


migrate_WebViewer_Mode : Evergreen.V64.WebViewer.Mode -> Evergreen.V69.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V64.WebViewer.ArticleMode ->
            Evergreen.V69.WebViewer.ArticleMode

        Evergreen.V64.WebViewer.TextMode ->
            Evergreen.V69.WebViewer.TextMode

        Evergreen.V64.WebViewer.HtmlMode ->
            Evergreen.V69.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V64.WebViewer.Page -> Evergreen.V69.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V64.WebViewer.NoPage ->
            Evergreen.V69.WebViewer.NoPage

        Evergreen.V64.WebViewer.Loading w3_x0 ->
            Evergreen.V69.WebViewer.Loading w3_x0

        Evergreen.V64.WebViewer.Loaded w3_x0 ->
            Evergreen.V69.WebViewer.Loaded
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

        Evergreen.V64.WebViewer.SoundPage w3_x0 ->
            Evergreen.V69.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V64.WebViewer.Failed w3_x0 ->
            Evergreen.V69.WebViewer.Failed w3_x0

        Evergreen.V64.WebViewer.Forgotten w3_x0 ->
            Evergreen.V69.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V64.WebViewer.Visit -> Evergreen.V69.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V64.Wikipedia.Page -> Evergreen.V69.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_Syncthing_Types_Kind : Evergreen.V68.Syncthing.Types.Kind -> Evergreen.V69.Syncthing.Types.Kind
migrate_Syncthing_Types_Kind old =
    case old of
        Evergreen.V68.Syncthing.Types.Song ->
            Evergreen.V69.Syncthing.Types.Song

        Evergreen.V68.Syncthing.Types.Video ->
            Evergreen.V69.Syncthing.Types.Video

        Evergreen.V68.Syncthing.Types.Picture ->
            Evergreen.V69.Syncthing.Types.Picture

        Evergreen.V68.Syncthing.Types.Game ->
            Evergreen.V69.Syncthing.Types.Game

        Evergreen.V68.Syncthing.Types.Text ->
            Evergreen.V69.Syncthing.Types.Text


migrate_YouTube_PictureEntry : Evergreen.V66.YouTube.PictureEntry -> Evergreen.V69.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Subtitles : Evergreen.V66.YouTube.Subtitles -> Evergreen.V69.YouTube.Subtitles
migrate_YouTube_Subtitles old =
    case old of
        Evergreen.V66.YouTube.NotAsked ->
            Evergreen.V69.YouTube.NotAsked

        Evergreen.V66.YouTube.WaitingForSubtitles w3_x0 ->
            Evergreen.V69.YouTube.WaitingForSubtitles w3_x0

        Evergreen.V66.YouTube.GotSubtitles w3_x0 ->
            Evergreen.V69.YouTube.GotSubtitles w3_x0

        Evergreen.V66.YouTube.SubtitlesFailed w3_x0 ->
            Evergreen.V69.YouTube.SubtitlesFailed w3_x0


migrate_YouTube_Visit : Evergreen.V66.YouTube.Visit -> Evergreen.V69.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = Maybe.map migrate_YouTube_Api_Channel old.channel
    , items = List.map migrate_YouTube_Api_Item old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V66.YouTube.Watched -> Evergreen.V69.YouTube.Watched
migrate_YouTube_Watched old =
    { video = migrate_YouTube_Api_Video old.video
    , position = old.position
    }


migrate_YouTube_Api_Channel : Evergreen.V66.YouTube.Api.Channel -> Evergreen.V69.YouTube.Api.Channel
migrate_YouTube_Api_Channel old =
    { id = migrate_YouTube_Types_ChannelId old.id
    , name = old.name
    , about = old.about
    }


migrate_YouTube_Api_Video : Evergreen.V66.YouTube.Api.Video -> Evergreen.V69.YouTube.Api.Video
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


migrate_YouTube_Player_Player : Evergreen.V66.YouTube.Player.Player -> Evergreen.V69.YouTube.Player.Player
migrate_YouTube_Player_Player old =
    case old of
        Evergreen.V66.YouTube.Player.Player w3_x0 ->
            Evergreen.V69.YouTube.Player.Player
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


migrate_YouTube_Types_ChannelId : Evergreen.V66.YouTube.Types.ChannelId -> Evergreen.V69.YouTube.Types.ChannelId
migrate_YouTube_Types_ChannelId old =
    case old of
        Evergreen.V66.YouTube.Types.YouTubeChannel w3_x0 ->
            Evergreen.V69.YouTube.Types.YouTubeChannel w3_x0

        Evergreen.V66.YouTube.Types.VimeoChannel w3_x0 ->
            Evergreen.V69.YouTube.Types.VimeoChannel w3_x0


migrate_YouTube_Types_Filter : Evergreen.V66.YouTube.Types.Filter -> Evergreen.V69.YouTube.Types.Filter
migrate_YouTube_Types_Filter old =
    case old of
        Evergreen.V66.YouTube.Types.AllVideos ->
            Evergreen.V69.YouTube.Types.AllVideos

        Evergreen.V66.YouTube.Types.NormalVideos ->
            Evergreen.V69.YouTube.Types.NormalVideos

        Evergreen.V66.YouTube.Types.ShortVideos ->
            Evergreen.V69.YouTube.Types.ShortVideos


migrate_YouTube_Types_VideoId : Evergreen.V66.YouTube.Types.VideoId -> Evergreen.V69.YouTube.Types.VideoId
migrate_YouTube_Types_VideoId old =
    case old of
        Evergreen.V66.YouTube.Types.YouTubeVideo w3_x0 ->
            Evergreen.V69.YouTube.Types.YouTubeVideo w3_x0

        Evergreen.V66.YouTube.Types.VimeoVideo w3_x0 ->
            Evergreen.V69.YouTube.Types.VimeoVideo w3_x0

        Evergreen.V66.YouTube.Types.BilibiliVideo w3_x0 ->
            Evergreen.V69.YouTube.Types.BilibiliVideo w3_x0


migrate_AsciiCollab_SubmitStatus : Evergreen.V66.AsciiCollab.SubmitStatus -> Evergreen.V69.AsciiCollab.SubmitStatus
migrate_AsciiCollab_SubmitStatus old =
    case old of
        Evergreen.V66.AsciiCollab.Editing ->
            Evergreen.V69.AsciiCollab.Editing

        Evergreen.V66.AsciiCollab.EditingWithError ->
            Evergreen.V69.AsciiCollab.EditingWithError

        Evergreen.V66.AsciiCollab.SendingToBackend ->
            Evergreen.V69.AsciiCollab.SendingToBackend

        Evergreen.V66.AsciiCollab.WaitingOnConfirmation ->
            Evergreen.V69.AsciiCollab.WaitingOnConfirmation


migrate_AsciiCollab_Types_Frequency :
    Evergreen.V64.AsciiCollab.Types.Frequency
    -> Evergreen.V69.AsciiCollab.Types.Frequency
migrate_AsciiCollab_Types_Frequency old =
    case old of
        Evergreen.V64.AsciiCollab.Types.Every3Hours ->
            Evergreen.V69.AsciiCollab.Types.Every3Hours

        Evergreen.V64.AsciiCollab.Types.Every12Hours ->
            Evergreen.V69.AsciiCollab.Types.Every12Hours

        Evergreen.V64.AsciiCollab.Types.Daily ->
            Evergreen.V69.AsciiCollab.Types.Daily

        Evergreen.V64.AsciiCollab.Types.Weekly ->
            Evergreen.V69.AsciiCollab.Types.Weekly

        Evergreen.V64.AsciiCollab.Types.Monthly ->
            Evergreen.V69.AsciiCollab.Types.Monthly


migrate_AsciiCollab_LocalGrid_LocalModel :
    Evergreen.V64.AsciiCollab.LocalGrid.LocalModel
    -> Evergreen.V69.AsciiCollab.LocalGrid.LocalModel
migrate_AsciiCollab_LocalGrid_LocalModel old =
    { localMsgs = List.map migrate_AsciiCollab_Types_Change old.localMsgs
    , localModel = migrate_AsciiCollab_LocalGrid_LocalGrid old.localModel
    , model = migrate_AsciiCollab_LocalGrid_LocalGrid old.model
    }


migrate_AsciiCollab_Types_LocalGridChangeData :
    Evergreen.V64.AsciiCollab.Types.LocalGridChangeData
    -> Evergreen.V69.AsciiCollab.Types.LocalGridChangeData
migrate_AsciiCollab_Types_LocalGridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    }


migrate_AtChat_CallVideoSource : Evergreen.V67.AtChat.CallVideoSource -> Evergreen.V69.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V67.AtChat.Camera ->
            Evergreen.V69.AtChat.Camera

        Evergreen.V67.AtChat.Screen ->
            Evergreen.V69.AtChat.Screen


migrate_AtChat_Content : Evergreen.V67.AtChat.Content -> Evergreen.V69.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_LoggedInData : Evergreen.V67.AtChat.LoggedInData -> Evergreen.V69.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = old.local
    , selected = old.selected
    , thread = old.thread
    , composers =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) -> ( migrate_AtChat_ConversationId w3_p1_k, migrate_AtChat_Composer w3_p1_v ))
                (SeqDict.toList old.composers)
            )
    , confirmingDelete = old.confirmingDelete
    , highlighted = old.highlighted
    , revealed = old.revealed
    , scrolledUp = old.scrolledUp
    , newBelow = old.newBelow
    , mention = Maybe.map migrate_AtChat_Mention old.mention
    , calls = SeqDict.map (\_ -> migrate_AtChat_CallPeers) old.calls
    }


migrate_AtChat_LoginStep : Evergreen.V67.AtChat.LoginStep -> Evergreen.V69.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V67.AtChat.EnterEmail w3_x0 ->
            Evergreen.V69.AtChat.EnterEmail w3_x0

        Evergreen.V67.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V69.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V67.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V69.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V67.AtChat.EnterName w3_x0 ->
            Evergreen.V69.AtChat.EnterName w3_x0


migrate_Blogs_Types_Source : Evergreen.V64.Blogs.Types.Source -> Evergreen.V69.Blogs.Types.Source
migrate_Blogs_Types_Source old =
    case old of
        Evergreen.V64.Blogs.Types.Substack w3_x0 ->
            Evergreen.V69.Blogs.Types.Substack w3_x0

        Evergreen.V64.Blogs.Types.Feed w3_x0 ->
            Evergreen.V69.Blogs.Types.Feed w3_x0


migrate_Blogs_ListState : Evergreen.V64.Blogs.ListState -> Evergreen.V69.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V64.Blogs.ListLoading ->
            Evergreen.V69.Blogs.ListLoading

        Evergreen.V64.Blogs.ListLoaded ->
            Evergreen.V69.Blogs.ListLoaded

        Evergreen.V64.Blogs.ListFailed w3_x0 ->
            Evergreen.V69.Blogs.ListFailed w3_x0


migrate_Blogs_Types_Post : Evergreen.V64.Blogs.Types.Post -> Evergreen.V69.Blogs.Types.Post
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


migrate_Blogs_BodyState : Evergreen.V64.Blogs.BodyState -> Evergreen.V69.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V64.Blogs.BodyLoading ->
            Evergreen.V69.Blogs.BodyLoading

        Evergreen.V64.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V69.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V64.Blogs.BodyFailed w3_x0 ->
            Evergreen.V69.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V64.Blogs.CommentsState -> Evergreen.V69.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V64.Blogs.CommentsLoading ->
            Evergreen.V69.Blogs.CommentsLoading

        Evergreen.V64.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V69.Blogs.CommentsLoaded (List.map migrate_Blogs_Types_Comment w3_x0)

        Evergreen.V64.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V69.Blogs.CommentsUnavailable w3_x0


migrate_Blogs_SearchPart : Evergreen.V64.Blogs.SearchPart -> Evergreen.V69.Blogs.SearchPart
migrate_Blogs_SearchPart old =
    case old of
        Evergreen.V64.Blogs.SearchLoading ->
            Evergreen.V69.Blogs.SearchLoading

        Evergreen.V64.Blogs.SearchLoaded w3_x0 ->
            Evergreen.V69.Blogs.SearchLoaded (List.map migrate_Blogs_Types_Found w3_x0)

        Evergreen.V64.Blogs.SearchFailed w3_x0 ->
            Evergreen.V69.Blogs.SearchFailed w3_x0


migrate_Code_Types_ActionsStep : Evergreen.V64.Code.Types.ActionsStep -> Evergreen.V69.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V64.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V69.Code.Types.ChoosingAction w3_x0

        Evergreen.V64.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V69.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V64.Code.Types.Renaming ->
            Evergreen.V69.Code.Types.Renaming

        Evergreen.V64.Code.Types.WritingMigration w3_x0 w3_x1 ->
            Evergreen.V69.Code.Types.WritingMigration w3_x0 w3_x1

        Evergreen.V64.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V69.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V64.Code.Types.GitStatus -> Evergreen.V69.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V64.Code.Types.GitIdle ->
            Evergreen.V69.Code.Types.GitIdle

        Evergreen.V64.Code.Types.GitWorking w3_x0 ->
            Evergreen.V69.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V64.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V69.Code.Types.GitPushed w3_x0 w3_x1

        Evergreen.V64.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V69.Code.Types.GitFailed w3_x0 w3_x1


migrate_Editor_Replacement : Evergreen.V68.Editor.Replacement -> Evergreen.V69.Editor.Replacement
migrate_Editor_Replacement old =
    case old of
        Evergreen.V68.Editor.EmptyText ->
            Evergreen.V69.Editor.EmptyText

        Evergreen.V68.Editor.SavedText w3_x0 ->
            Evergreen.V69.Editor.SavedText (migrate_Editor_Types_FileName w3_x0)

        Evergreen.V68.Editor.OtherText w3_x0 ->
            Evergreen.V69.Editor.OtherText w3_x0


migrate_WebViewer_Types_Block : Evergreen.V64.WebViewer.Types.Block -> Evergreen.V69.WebViewer.Types.Block
migrate_WebViewer_Types_Block old =
    case old of
        Evergreen.V64.WebViewer.Types.TextBlock w3_x0 ->
            Evergreen.V69.WebViewer.Types.TextBlock
                ((\w3_r1 ->
                    { kind = migrate_WebViewer_Types_Kind w3_r1.kind
                    , spaceBefore = w3_r1.spaceBefore
                    , spans = List.map migrate_WebViewer_Types_Span w3_r1.spans
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.WebViewer.Types.ImageBlock w3_x0 ->
            Evergreen.V69.WebViewer.Types.ImageBlock w3_x0


migrate_Email_Job : Evergreen.V64.Email.Job -> Evergreen.V69.Email.Job
migrate_Email_Job old =
    case old of
        Evergreen.V64.Email.ListInbox ->
            Evergreen.V69.Email.ListInbox

        Evergreen.V64.Email.ListOlder ->
            Evergreen.V69.Email.ListOlder

        Evergreen.V64.Email.ReadMessage w3_x0 ->
            Evergreen.V69.Email.ReadMessage w3_x0


migrate_Email_Stage : Evergreen.V64.Email.Stage -> Evergreen.V69.Email.Stage
migrate_Email_Stage old =
    case old of
        Evergreen.V64.Email.Connecting ->
            Evergreen.V69.Email.Connecting

        Evergreen.V64.Email.WaitingForGreeting ->
            Evergreen.V69.Email.WaitingForGreeting

        Evergreen.V64.Email.LoggingIn ->
            Evergreen.V69.Email.LoggingIn

        Evergreen.V64.Email.Selecting ->
            Evergreen.V69.Email.Selecting

        Evergreen.V64.Email.Fetching ->
            Evergreen.V69.Email.Fetching


migrate_GameBoy_Machine : Evergreen.V66.GameBoy.Machine -> Evergreen.V69.GameBoy.Machine
migrate_GameBoy_Machine old =
    migrate_Elmboy_GameBoy old


migrate_GameBoy_SaveState : Evergreen.V66.GameBoy.SaveState -> Evergreen.V69.GameBoy.SaveState
migrate_GameBoy_SaveState old =
    { machine = migrate_GameBoy_Machine old.machine
    , screen = Maybe.map migrate_Elmboy_GameBoyScreen old.screen
    }


migrate_GameBoy_PictureState : Evergreen.V66.GameBoy.PictureState -> Evergreen.V69.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V66.GameBoy.PictureLoading ->
            Evergreen.V69.GameBoy.PictureLoading

        Evergreen.V66.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V69.GameBoy.PictureLoaded w3_x0

        Evergreen.V66.GameBoy.PictureFailed ->
            Evergreen.V69.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V66.GameBoy.Picture -> Evergreen.V69.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = migrate_Elmboy_GameBoyScreen old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V66.GameBoy.SoundChunk -> Evergreen.V69.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = old.source
    }


migrate_GameBoy_StateNotice : Evergreen.V66.GameBoy.StateNotice -> Evergreen.V69.GameBoy.StateNotice
migrate_GameBoy_StateNotice old =
    case old of
        Evergreen.V66.GameBoy.NoStateNotice ->
            Evergreen.V69.GameBoy.NoStateNotice

        Evergreen.V66.GameBoy.StateSaved w3_x0 ->
            Evergreen.V69.GameBoy.StateSaved (migrate_GameBoy_Types_Slot w3_x0)

        Evergreen.V66.GameBoy.StateLoaded w3_x0 ->
            Evergreen.V69.GameBoy.StateLoaded (migrate_GameBoy_Types_Slot w3_x0)

        Evergreen.V66.GameBoy.SlotEmpty w3_x0 ->
            Evergreen.V69.GameBoy.SlotEmpty (migrate_GameBoy_Types_Slot w3_x0)


migrate_Git_Types_FileChange : Evergreen.V64.Git.Types.FileChange -> Evergreen.V69.Git.Types.FileChange
migrate_Git_Types_FileChange old =
    { filename = old.filename
    , status = old.status
    , patch = old.patch
    }


migrate_GoGame_Phase : Evergreen.V68.GoGame.Phase -> Evergreen.V69.GoGame.Phase
migrate_GoGame_Phase old =
    case old of
        Evergreen.V68.GoGame.Playing ->
            Evergreen.V69.GoGame.Playing

        Evergreen.V68.GoGame.Counting ->
            Evergreen.V69.GoGame.Counting

        Evergreen.V68.GoGame.Counted w3_x0 ->
            Evergreen.V69.GoGame.Counted (migrate_GoGame_Judgement w3_x0)

        Evergreen.V68.GoGame.Resigned ->
            Evergreen.V69.GoGame.Resigned


migrate_GoGame_Thinking : Evergreen.V68.GoGame.Thinking -> Evergreen.V69.GoGame.Thinking
migrate_GoGame_Thinking old =
    { id = migrate_GoGame_Types_JobId old.id
    , purpose = migrate_GoGame_Purpose old.purpose
    }


migrate_HackerNews_PostPage : Evergreen.V64.HackerNews.PostPage -> Evergreen.V69.HackerNews.PostPage
migrate_HackerNews_PostPage old =
    { post = Maybe.map migrate_HackerNews_Types_Post old.post
    , text = List.map migrate_HackerNews_Types_Span old.text
    , comments = List.map migrate_HackerNews_Types_Comment old.comments
    }


migrate_HackerNews_Types_Post : Evergreen.V64.HackerNews.Types.Post -> Evergreen.V69.HackerNews.Types.Post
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


migrate_HackerNews_MorePostsState : Evergreen.V64.HackerNews.MorePostsState -> Evergreen.V69.HackerNews.MorePostsState
migrate_HackerNews_MorePostsState old =
    case old of
        Evergreen.V64.HackerNews.MoreNotLoading ->
            Evergreen.V69.HackerNews.MoreNotLoading

        Evergreen.V64.HackerNews.MoreLoading ->
            Evergreen.V69.HackerNews.MoreLoading

        Evergreen.V64.HackerNews.MoreFailed w3_x0 ->
            Evergreen.V69.HackerNews.MoreFailed w3_x0


migrate_Install_Types_Target : Evergreen.V65.Install.Types.Target -> Evergreen.V69.Install.Types.Target
migrate_Install_Types_Target old =
    case old of
        Evergreen.V65.Install.Types.FreeSpace w3_x0 ->
            Evergreen.V69.Install.Types.FreeSpace w3_x0

        Evergreen.V65.Install.Types.InPartition w3_x0 ->
            Evergreen.V69.Install.Types.InPartition w3_x0

        Evergreen.V65.Install.Types.WholeDisk ->
            Evergreen.V69.Install.Types.WholeDisk


migrate_Install_Types_Region : Evergreen.V65.Install.Types.Region -> Evergreen.V69.Install.Types.Region
migrate_Install_Types_Region old =
    { start = old.start
    , bytes = old.bytes
    , partition = Maybe.map migrate_Install_Types_Partition old.partition
    }


migrate_Install_Types_Table : Evergreen.V65.Install.Types.Table -> Evergreen.V69.Install.Types.Table
migrate_Install_Types_Table old =
    case old of
        Evergreen.V65.Install.Types.Gpt ->
            Evergreen.V69.Install.Types.Gpt

        Evergreen.V65.Install.Types.Mbr ->
            Evergreen.V69.Install.Types.Mbr

        Evergreen.V65.Install.Types.NoTable ->
            Evergreen.V69.Install.Types.NoTable


migrate_Network_WifiSecurity : Evergreen.V64.Network.WifiSecurity -> Evergreen.V69.Network.WifiSecurity
migrate_Network_WifiSecurity old =
    case old of
        Evergreen.V64.Network.Open ->
            Evergreen.V69.Network.Open

        Evergreen.V64.Network.Wpa ->
            Evergreen.V69.Network.Wpa

        Evergreen.V64.Network.Enterprise ->
            Evergreen.V69.Network.Enterprise

        Evergreen.V64.Network.Wep ->
            Evergreen.V69.Network.Wep

        Evergreen.V64.Network.Wpa3 ->
            Evergreen.V69.Network.Wpa3


migrate_Network_WifiState : Evergreen.V64.Network.WifiState -> Evergreen.V69.Network.WifiState
migrate_Network_WifiState old =
    case old of
        Evergreen.V64.Network.Idle ->
            Evergreen.V69.Network.Idle

        Evergreen.V64.Network.DisconnectedByUser ->
            Evergreen.V69.Network.DisconnectedByUser

        Evergreen.V64.Network.Connecting ->
            Evergreen.V69.Network.Connecting

        Evergreen.V64.Network.Dhcp ->
            Evergreen.V69.Network.Dhcp

        Evergreen.V64.Network.Connected ->
            Evergreen.V69.Network.Connected

        Evergreen.V64.Network.Failed ->
            Evergreen.V69.Network.Failed


migrate_Network_WiredState : Evergreen.V64.Network.WiredState -> Evergreen.V69.Network.WiredState
migrate_Network_WiredState old =
    case old of
        Evergreen.V64.Network.WiredNoCable ->
            Evergreen.V69.Network.WiredNoCable

        Evergreen.V64.Network.WiredDhcp ->
            Evergreen.V69.Network.WiredDhcp

        Evergreen.V64.Network.WiredConnected ->
            Evergreen.V69.Network.WiredConnected

        Evergreen.V64.Network.WiredFailed ->
            Evergreen.V69.Network.WiredFailed


migrate_News_Types_Topic : Evergreen.V64.News.Types.Topic -> Evergreen.V69.News.Types.Topic
migrate_News_Types_Topic old =
    { heading = old.heading
    , items = List.map migrate_News_Types_Item old.items
    }


migrate_PictureZoom_Leaving : Evergreen.V68.PictureZoom.Leaving -> Evergreen.V69.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V68.PictureZoom.Placement -> Evergreen.V69.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V68.PictureZoom.State -> Evergreen.V69.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V68.PictureZoom.Fetching w3_x0 ->
            Evergreen.V69.PictureZoom.Fetching w3_x0

        Evergreen.V68.PictureZoom.Decoding w3_x0 ->
            Evergreen.V69.PictureZoom.Decoding w3_x0

        Evergreen.V68.PictureZoom.Shown w3_x0 ->
            Evergreen.V69.PictureZoom.Shown w3_x0

        Evergreen.V68.PictureZoom.Failed ->
            Evergreen.V69.PictureZoom.Failed


migrate_Reddit_PictureState : Evergreen.V64.Reddit.PictureState -> Evergreen.V69.Reddit.PictureState
migrate_Reddit_PictureState old =
    case old of
        Evergreen.V64.Reddit.PictureLoading ->
            Evergreen.V69.Reddit.PictureLoading

        Evergreen.V64.Reddit.PictureLoaded w3_x0 ->
            Evergreen.V69.Reddit.PictureLoaded w3_x0

        Evergreen.V64.Reddit.PictureFailed ->
            Evergreen.V69.Reddit.PictureFailed


migrate_Reddit_Waiting : Evergreen.V64.Reddit.Waiting -> Evergreen.V69.Reddit.Waiting
migrate_Reddit_Waiting old =
    case old of
        Evergreen.V64.Reddit.NotWaiting ->
            Evergreen.V69.Reddit.NotWaiting

        Evergreen.V64.Reddit.WaitingForPosts w3_x0 ->
            Evergreen.V69.Reddit.WaitingForPosts w3_x0

        Evergreen.V64.Reddit.WaitingForMore w3_x0 ->
            Evergreen.V69.Reddit.WaitingForMore w3_x0


migrate_Reddit_Api_CommentRow : Evergreen.V64.Reddit.Api.CommentRow -> Evergreen.V69.Reddit.Api.CommentRow
migrate_Reddit_Api_CommentRow old =
    case old of
        Evergreen.V64.Reddit.Api.CommentRow w3_x0 ->
            Evergreen.V69.Reddit.Api.CommentRow (migrate_Reddit_Api_Comment w3_x0)

        Evergreen.V64.Reddit.Api.MoreReplies w3_x0 ->
            Evergreen.V69.Reddit.Api.MoreReplies w3_x0


migrate_Reddit_Api_Post : Evergreen.V64.Reddit.Api.Post -> Evergreen.V69.Reddit.Api.Post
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


migrate_Reddit_Api_Screen : Evergreen.V64.Reddit.Api.Screen -> Evergreen.V69.Reddit.Api.Screen
migrate_Reddit_Api_Screen old =
    case old of
        Evergreen.V64.Reddit.Api.ListingScreen w3_x0 w3_x1 ->
            Evergreen.V69.Reddit.Api.ListingScreen (migrate_Reddit_Api_Listing w3_x0) (migrate_Reddit_Api_Sort w3_x1)

        Evergreen.V64.Reddit.Api.ThreadScreen w3_x0 ->
            Evergreen.V69.Reddit.Api.ThreadScreen w3_x0


migrate_Replay_Types_Key : Evergreen.V66.Replay.Types.Key -> Evergreen.V69.Replay.Types.Key
migrate_Replay_Types_Key old =
    old


migrate_Replay_Types_Root : Evergreen.V66.Replay.Types.Root -> Evergreen.V69.Replay.Types.Root
migrate_Replay_Types_Root old =
    case old of
        Evergreen.V66.Replay.Types.UpdateRoot ->
            Evergreen.V69.Replay.Types.UpdateRoot

        Evergreen.V66.Replay.Types.DrawRoot w3_x0 ->
            Evergreen.V69.Replay.Types.DrawRoot w3_x0


migrate_Blogs_Types_Site : Evergreen.V64.Blogs.Types.Site -> Evergreen.V69.Blogs.Types.Site
migrate_Blogs_Types_Site old =
    case old of
        Evergreen.V64.Blogs.Types.SubstackSite ->
            Evergreen.V69.Blogs.Types.SubstackSite

        Evergreen.V64.Blogs.Types.MediumSite ->
            Evergreen.V69.Blogs.Types.MediumSite


migrate_Calculator_Types_Key : Evergreen.V64.Calculator.Types.Key -> Evergreen.V69.Calculator.Types.Key
migrate_Calculator_Types_Key old =
    case old of
        Evergreen.V64.Calculator.Types.Digit w3_x0 ->
            Evergreen.V69.Calculator.Types.Digit w3_x0

        Evergreen.V64.Calculator.Types.Point ->
            Evergreen.V69.Calculator.Types.Point

        Evergreen.V64.Calculator.Types.Operator w3_x0 ->
            Evergreen.V69.Calculator.Types.Operator (migrate_Calculator_Types_Operator w3_x0)

        Evergreen.V64.Calculator.Types.Equals ->
            Evergreen.V69.Calculator.Types.Equals

        Evergreen.V64.Calculator.Types.Negate ->
            Evergreen.V69.Calculator.Types.Negate

        Evergreen.V64.Calculator.Types.Backspace ->
            Evergreen.V69.Calculator.Types.Backspace

        Evergreen.V64.Calculator.Types.Clear ->
            Evergreen.V69.Calculator.Types.Clear


migrate_Chess_Types_ComputerId : Evergreen.V64.Chess.Types.ComputerId -> Evergreen.V69.Chess.Types.ComputerId
migrate_Chess_Types_ComputerId old =
    case old of
        Evergreen.V64.Chess.Types.SetUp ->
            Evergreen.V69.Chess.Types.SetUp

        Evergreen.V64.Chess.Types.ChooseLevel w3_x0 ->
            Evergreen.V69.Chess.Types.ChooseLevel w3_x0

        Evergreen.V64.Chess.Types.ChooseSide w3_x0 ->
            Evergreen.V69.Chess.Types.ChooseSide w3_x0

        Evergreen.V64.Chess.Types.MinutesBox ->
            Evergreen.V69.Chess.Types.MinutesBox

        Evergreen.V64.Chess.Types.IncrementBox ->
            Evergreen.V69.Chess.Types.IncrementBox

        Evergreen.V64.Chess.Types.ToggleWraps ->
            Evergreen.V69.Chess.Types.ToggleWraps

        Evergreen.V64.Chess.Types.StartGame ->
            Evergreen.V69.Chess.Types.StartGame

        Evergreen.V64.Chess.Types.ResignGame ->
            Evergreen.V69.Chess.Types.ResignGame

        Evergreen.V64.Chess.Types.CancelResignGame ->
            Evergreen.V69.Chess.Types.CancelResignGame

        Evergreen.V64.Chess.Types.TakeBack ->
            Evergreen.V69.Chess.Types.TakeBack

        Evergreen.V64.Chess.Types.NewGame ->
            Evergreen.V69.Chess.Types.NewGame

        Evergreen.V64.Chess.Types.LeaveGame ->
            Evergreen.V69.Chess.Types.LeaveGame


migrate_Email_Types_Field : Evergreen.V64.Email.Types.Field -> Evergreen.V69.Email.Types.Field
migrate_Email_Types_Field old =
    case old of
        Evergreen.V64.Email.Types.AddressField ->
            Evergreen.V69.Email.Types.AddressField

        Evergreen.V64.Email.Types.PasswordField ->
            Evergreen.V69.Email.Types.PasswordField

        Evergreen.V64.Email.Types.ServerField ->
            Evergreen.V69.Email.Types.ServerField


migrate_GameBoy_Types_Slider : Evergreen.V66.GameBoy.Types.Slider -> Evergreen.V69.GameBoy.Types.Slider
migrate_GameBoy_Types_Slider old =
    case old of
        Evergreen.V66.GameBoy.Types.Brightness ->
            Evergreen.V69.GameBoy.Types.Brightness

        Evergreen.V66.GameBoy.Types.Contrast ->
            Evergreen.V69.GameBoy.Types.Contrast


migrate_WebViewer_PageImage : Evergreen.V64.WebViewer.PageImage -> Evergreen.V69.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V64.WebViewer.Sound -> Evergreen.V69.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V64.Wikipedia.Address -> Evergreen.V69.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V64.Wikipedia.Home ->
            Evergreen.V69.Wikipedia.Home

        Evergreen.V64.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V69.Wikipedia.SearchFor w3_x0

        Evergreen.V64.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V69.Wikipedia.ArticleAt w3_x0

        Evergreen.V64.Wikipedia.RandomArticle ->
            Evergreen.V69.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V64.Wikipedia.PageState -> Evergreen.V69.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V64.Wikipedia.Loading ->
            Evergreen.V69.Wikipedia.Loading

        Evergreen.V64.Wikipedia.Results w3_x0 ->
            Evergreen.V69.Wikipedia.Results w3_x0

        Evergreen.V64.Wikipedia.Article w3_x0 ->
            Evergreen.V69.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = List.map migrate_WebViewer_Types_Block w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V64.Wikipedia.Failed w3_x0 ->
            Evergreen.V69.Wikipedia.Failed w3_x0

        Evergreen.V64.Wikipedia.Forgotten ->
            Evergreen.V69.Wikipedia.Forgotten


migrate_YouTube_PictureState : Evergreen.V66.YouTube.PictureState -> Evergreen.V69.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V66.YouTube.PictureLoading ->
            Evergreen.V69.YouTube.PictureLoading

        Evergreen.V66.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V69.YouTube.PictureLoaded w3_x0

        Evergreen.V66.YouTube.PictureFailed ->
            Evergreen.V69.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V66.YouTube.Page -> Evergreen.V69.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V66.YouTube.SubscriptionsPage ->
            Evergreen.V69.YouTube.SubscriptionsPage

        Evergreen.V66.YouTube.HistoryPage ->
            Evergreen.V69.YouTube.HistoryPage

        Evergreen.V66.YouTube.ResultsPage w3_x0 ->
            Evergreen.V69.YouTube.ResultsPage w3_x0

        Evergreen.V66.YouTube.BilibiliResultsPage w3_x0 ->
            Evergreen.V69.YouTube.BilibiliResultsPage w3_x0

        Evergreen.V66.YouTube.BilibiliPage ->
            Evergreen.V69.YouTube.BilibiliPage

        Evergreen.V66.YouTube.ChannelPage w3_x0 ->
            Evergreen.V69.YouTube.ChannelPage (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V66.YouTube.WatchPage w3_x0 ->
            Evergreen.V69.YouTube.WatchPage (migrate_YouTube_Api_Video w3_x0)


migrate_YouTube_Waiting : Evergreen.V66.YouTube.Waiting -> Evergreen.V69.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V66.YouTube.NotWaiting ->
            Evergreen.V69.YouTube.NotWaiting

        Evergreen.V66.YouTube.WaitingForList w3_x0 ->
            Evergreen.V69.YouTube.WaitingForList w3_x0

        Evergreen.V66.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V69.YouTube.WaitingForMore w3_x0


migrate_YouTube_Api_Item : Evergreen.V66.YouTube.Api.Item -> Evergreen.V69.YouTube.Api.Item
migrate_YouTube_Api_Item old =
    case old of
        Evergreen.V66.YouTube.Api.VideoItem w3_x0 ->
            Evergreen.V69.YouTube.Api.VideoItem (migrate_YouTube_Api_Video w3_x0)

        Evergreen.V66.YouTube.Api.ChannelItem w3_x0 ->
            Evergreen.V69.YouTube.Api.ChannelItem (migrate_YouTube_Api_Channel w3_x0)


migrate_YouTube_Api_Age : Evergreen.V66.YouTube.Api.Age -> Evergreen.V69.YouTube.Api.Age
migrate_YouTube_Api_Age old =
    case old of
        Evergreen.V66.YouTube.Api.Ago w3_x0 ->
            Evergreen.V69.YouTube.Api.Ago w3_x0

        Evergreen.V66.YouTube.Api.At w3_x0 ->
            Evergreen.V69.YouTube.Api.At w3_x0


migrate_YouTube_Api_Info : Evergreen.V66.YouTube.Api.Info -> Evergreen.V69.YouTube.Api.Info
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


migrate_YouTube_Player_Asking : Evergreen.V66.YouTube.Player.Asking -> Evergreen.V69.YouTube.Player.Asking
migrate_YouTube_Player_Asking old =
    case old of
        Evergreen.V66.YouTube.Player.AskedNothing ->
            Evergreen.V69.YouTube.Player.AskedNothing

        Evergreen.V66.YouTube.Player.HasVimeoConfig w3_x0 ->
            Evergreen.V69.YouTube.Player.HasVimeoConfig (migrate_YouTube_Vimeo_Config w3_x0)

        Evergreen.V66.YouTube.Player.HasBilibiliVisitor w3_x0 ->
            Evergreen.V69.YouTube.Player.HasBilibiliVisitor w3_x0

        Evergreen.V66.YouTube.Player.HasBilibiliDetails w3_x0 ->
            Evergreen.V69.YouTube.Player.HasBilibiliDetails w3_x0


migrate_YouTube_Player_Stage : Evergreen.V66.YouTube.Player.Stage -> Evergreen.V69.YouTube.Player.Stage
migrate_YouTube_Player_Stage old =
    case old of
        Evergreen.V66.YouTube.Player.Starting w3_x0 ->
            Evergreen.V69.YouTube.Player.Starting w3_x0

        Evergreen.V66.YouTube.Player.Started w3_x0 ->
            Evergreen.V69.YouTube.Player.Started w3_x0


migrate_YouTube_Player_Wanted : Evergreen.V66.YouTube.Player.Wanted -> Evergreen.V69.YouTube.Player.Wanted
migrate_YouTube_Player_Wanted old =
    case old of
        Evergreen.V66.YouTube.Player.InfoWanted ->
            Evergreen.V69.YouTube.Player.InfoWanted

        Evergreen.V66.YouTube.Player.StartWanted w3_x0 ->
            Evergreen.V69.YouTube.Player.StartWanted w3_x0

        Evergreen.V66.YouTube.Player.PieceWanted w3_x0 w3_x1 ->
            Evergreen.V69.YouTube.Player.PieceWanted w3_x0 w3_x1


migrate_AsciiCollab_LocalGrid_LocalGrid :
    Evergreen.V64.AsciiCollab.LocalGrid.LocalGrid
    -> Evergreen.V69.AsciiCollab.LocalGrid.LocalGrid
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


migrate_AsciiCollab_Types_Change : Evergreen.V64.AsciiCollab.Types.Change -> Evergreen.V69.AsciiCollab.Types.Change
migrate_AsciiCollab_Types_Change old =
    case old of
        Evergreen.V64.AsciiCollab.Types.LocalChange w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.LocalChange (migrate_AsciiCollab_Types_LocalChange w3_x0)

        Evergreen.V64.AsciiCollab.Types.ServerChange w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.ServerChange (migrate_AsciiCollab_Types_ServerChange w3_x0)

        Evergreen.V64.AsciiCollab.Types.ClientChange w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.ClientChange (migrate_AsciiCollab_Types_ClientChange w3_x0)


migrate_AsciiCollab_Types_Ascii : Evergreen.V64.AsciiCollab.Types.Ascii -> Evergreen.V69.AsciiCollab.Types.Ascii
migrate_AsciiCollab_Types_Ascii old =
    case old of
        Evergreen.V64.AsciiCollab.Types.Ascii w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.Ascii w3_x0


migrate_AsciiCollab_Types_Nonempty :
    (old_a -> new_a)
    -> Evergreen.V64.AsciiCollab.Types.Nonempty old_a
    -> Evergreen.V69.AsciiCollab.Types.Nonempty new_a
migrate_AsciiCollab_Types_Nonempty migrate_a old =
    case old of
        Evergreen.V64.AsciiCollab.Types.Nonempty w3_x0 w3_x1 ->
            Evergreen.V69.AsciiCollab.Types.Nonempty (migrate_a w3_x0) (List.map migrate_a w3_x1)


migrate_AtChat_CallPeers : Evergreen.V67.AtChat.CallPeers -> Evergreen.V69.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_AtChat_Composer : Evergreen.V67.AtChat.Composer -> Evergreen.V69.AtChat.Composer
migrate_AtChat_Composer old =
    { draft = old.draft
    , replyTo = old.replyTo
    , editing = Maybe.map migrate_AtChat_Edit old.editing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    }


migrate_AtChat_ConversationId : Evergreen.V67.AtChat.ConversationId -> Evergreen.V69.AtChat.ConversationId
migrate_AtChat_ConversationId old =
    old


migrate_AtChat_Mention : Evergreen.V67.AtChat.Mention -> Evergreen.V69.AtChat.Mention
migrate_AtChat_Mention old =
    { box = migrate_AtChat_Types_UiId old.box
    , at = old.at
    , trigger = old.trigger
    , query = old.query
    , chosen = old.chosen
    }


migrate_Blogs_Content : Evergreen.V64.Blogs.Content -> Evergreen.V69.Blogs.Content
migrate_Blogs_Content old =
    { blocks = List.map migrate_WebViewer_Types_Block old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Blogs_Types_Comment : Evergreen.V64.Blogs.Types.Comment -> Evergreen.V69.Blogs.Types.Comment
migrate_Blogs_Types_Comment old =
    case old of
        Evergreen.V64.Blogs.Types.Comment w3_x0 ->
            Evergreen.V69.Blogs.Types.Comment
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


migrate_Blogs_Types_Found : Evergreen.V64.Blogs.Types.Found -> Evergreen.V69.Blogs.Types.Found
migrate_Blogs_Types_Found old =
    { title = old.title
    , source = migrate_Blogs_Types_Source old.source
    , about = old.about
    }


migrate_Code_Types_GitWork : Evergreen.V64.Code.Types.GitWork -> Evergreen.V69.Code.Types.GitWork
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


migrate_WebViewer_Types_Kind : Evergreen.V64.WebViewer.Types.Kind -> Evergreen.V69.WebViewer.Types.Kind
migrate_WebViewer_Types_Kind old =
    case old of
        Evergreen.V64.WebViewer.Types.Paragraph ->
            Evergreen.V69.WebViewer.Types.Paragraph

        Evergreen.V64.WebViewer.Types.BigHeading ->
            Evergreen.V69.WebViewer.Types.BigHeading

        Evergreen.V64.WebViewer.Types.Heading ->
            Evergreen.V69.WebViewer.Types.Heading

        Evergreen.V64.WebViewer.Types.Preformatted ->
            Evergreen.V69.WebViewer.Types.Preformatted


migrate_WebViewer_Types_Span : Evergreen.V64.WebViewer.Types.Span -> Evergreen.V69.WebViewer.Types.Span
migrate_WebViewer_Types_Span old =
    { text = old.text
    , style = migrate_WebViewer_Types_Style old.style
    , link = old.link
    }


migrate_Elmboy_GameBoy : Evergreen.V56.Elmboy.GameBoy -> Evergreen.V69.Elmboy.GameBoy
migrate_Elmboy_GameBoy old =
    { cpu = migrate_Elmboy_CPU old.cpu
    , ppu = migrate_Elmboy_PPU old.ppu
    , timer = migrate_Elmboy_Timer old.timer
    , apu = migrate_Elmboy_APU old.apu
    , workRamBank0 = migrate_Elmboy_RAM old.workRamBank0
    , workRamBank1 = migrate_Elmboy_RAM old.workRamBank1
    , hram = migrate_Elmboy_RAM old.hram
    , bootRomDisabled = old.bootRomDisabled
    , cartridge = migrate_Elmboy_Cartridge old.cartridge
    , joypad = migrate_Elmboy_Joypad old.joypad
    , lastInstructionCycles = old.lastInstructionCycles
    , unappliedCycles = 0
    , cyclesToNextEvent = 0
    }


migrate_Elmboy_GameBoyScreen : Evergreen.V56.Elmboy.GameBoyScreen -> Evergreen.V69.Elmboy.GameBoyScreen
migrate_Elmboy_GameBoyScreen old =
    case old of
        Evergreen.V56.Elmboy.GameBoyScreen w3_x0 w3_x1 w3_x2 ->
            Evergreen.V69.Elmboy.GameBoyScreen w3_x0 w3_x1 w3_x2


migrate_GoGame_Judgement : Evergreen.V68.GoGame.Judgement -> Evergreen.V69.GoGame.Judgement
migrate_GoGame_Judgement old =
    { dead = old.dead
    , open = old.open
    }


migrate_GoGame_Purpose : Evergreen.V68.GoGame.Purpose -> Evergreen.V69.GoGame.Purpose
migrate_GoGame_Purpose old =
    case old of
        Evergreen.V68.GoGame.ForMove ->
            Evergreen.V69.GoGame.ForMove

        Evergreen.V68.GoGame.ForHint ->
            Evergreen.V69.GoGame.ForHint

        Evergreen.V68.GoGame.ForEstimate ->
            Evergreen.V69.GoGame.ForEstimate

        Evergreen.V68.GoGame.ForCount ->
            Evergreen.V69.GoGame.ForCount


migrate_GoGame_Types_JobId : Evergreen.V68.GoGame.Types.JobId -> Evergreen.V69.GoGame.Types.JobId
migrate_GoGame_Types_JobId old =
    case old of
        Evergreen.V68.GoGame.Types.JobId w3_x0 ->
            Evergreen.V69.GoGame.Types.JobId w3_x0


migrate_HackerNews_Types_Comment : Evergreen.V64.HackerNews.Types.Comment -> Evergreen.V69.HackerNews.Types.Comment
migrate_HackerNews_Types_Comment old =
    case old of
        Evergreen.V64.HackerNews.Types.Comment w3_x0 ->
            Evergreen.V69.HackerNews.Types.Comment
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


migrate_HackerNews_Types_Span : Evergreen.V64.HackerNews.Types.Span -> Evergreen.V69.HackerNews.Types.Span
migrate_HackerNews_Types_Span old =
    { text = old.text
    , link = old.link
    , isItalic = old.isItalic
    }


migrate_Install_Types_Partition : Evergreen.V65.Install.Types.Partition -> Evergreen.V69.Install.Types.Partition
migrate_Install_Types_Partition old =
    { number = old.number
    , name = old.name
    , contents = migrate_Install_Types_Contents old.contents
    }


migrate_News_Types_Item : Evergreen.V64.News.Types.Item -> Evergreen.V69.News.Types.Item
migrate_News_Types_Item old =
    case old of
        Evergreen.V64.News.Types.Item w3_x0 ->
            Evergreen.V69.News.Types.Item
                ((\w3_r1 ->
                    { content = List.map migrate_News_Types_Inline w3_r1.content
                    , children = List.map migrate_News_Types_Item w3_r1.children
                    }
                 )
                    w3_x0
                )


migrate_Reddit_Api_Comment : Evergreen.V64.Reddit.Api.Comment -> Evergreen.V69.Reddit.Api.Comment
migrate_Reddit_Api_Comment old =
    { id = old.id
    , author = old.author
    , score = old.score
    , created = old.created
    , depth = old.depth
    , pinned = old.pinned
    , body = List.map migrate_WebViewer_Types_Block old.body
    }


migrate_Reddit_Api_Picture : Evergreen.V64.Reddit.Api.Picture -> Evergreen.V69.Reddit.Api.Picture
migrate_Reddit_Api_Picture old =
    { url = old.url
    , width = old.width
    , height = old.height
    }


migrate_Reddit_Api_Listing : Evergreen.V64.Reddit.Api.Listing -> Evergreen.V69.Reddit.Api.Listing
migrate_Reddit_Api_Listing old =
    case old of
        Evergreen.V64.Reddit.Api.Home ->
            Evergreen.V69.Reddit.Api.Home

        Evergreen.V64.Reddit.Api.Popular ->
            Evergreen.V69.Reddit.Api.Popular

        Evergreen.V64.Reddit.Api.Subreddit w3_x0 ->
            Evergreen.V69.Reddit.Api.Subreddit w3_x0


migrate_Reddit_Api_Sort : Evergreen.V64.Reddit.Api.Sort -> Evergreen.V69.Reddit.Api.Sort
migrate_Reddit_Api_Sort old =
    case old of
        Evergreen.V64.Reddit.Api.Hot ->
            Evergreen.V69.Reddit.Api.Hot

        Evergreen.V64.Reddit.Api.New ->
            Evergreen.V69.Reddit.Api.New

        Evergreen.V64.Reddit.Api.Top ->
            Evergreen.V69.Reddit.Api.Top


migrate_WebViewer_ImageState : Evergreen.V64.WebViewer.ImageState -> Evergreen.V69.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V64.WebViewer.ImageLoading ->
            Evergreen.V69.WebViewer.ImageLoading

        Evergreen.V64.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V69.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V64.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V69.WebViewer.ImageFailed w3_x0


migrate_YouTube_Api_Format : Evergreen.V66.YouTube.Api.Format -> Evergreen.V69.YouTube.Api.Format
migrate_YouTube_Api_Format old =
    { lines = old.lines
    , framesPerSecond = old.framesPerSecond
    , source = migrate_YouTube_Api_Source old.source
    }


migrate_YouTube_Vimeo_Config : Evergreen.V66.YouTube.Vimeo.Config -> Evergreen.V69.YouTube.Vimeo.Config
migrate_YouTube_Vimeo_Config old =
    { title = old.title
    , channel = old.channel
    , channelId = Maybe.map migrate_YouTube_Types_ChannelId old.channelId
    , thumbnail = old.thumbnail
    , seconds = old.seconds
    , playlist = old.playlist
    }


migrate_AsciiCollab_Types_Bounds :
    Evergreen.V64.AsciiCollab.Types.Bounds old_unit
    -> Evergreen.V69.AsciiCollab.Types.Bounds new_unit
migrate_AsciiCollab_Types_Bounds old =
    case old of
        Evergreen.V64.AsciiCollab.Types.Bounds w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.Bounds
                ((\w3_r1 -> { min = migrate_Coord_Coord w3_r1.min, max = migrate_Coord_Coord w3_r1.max }) w3_x0)


migrate_AsciiCollab_Types_Grid : Evergreen.V64.AsciiCollab.Types.Grid -> Evergreen.V69.AsciiCollab.Types.Grid
migrate_AsciiCollab_Types_Grid old =
    case old of
        Evergreen.V64.AsciiCollab.Types.Grid w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.Grid (Dict.map (\_ -> migrate_AsciiCollab_Types_Cell) w3_x0)


migrate_AsciiCollab_Types_ClientChange :
    Evergreen.V64.AsciiCollab.Types.ClientChange
    -> Evergreen.V69.AsciiCollab.Types.ClientChange
migrate_AsciiCollab_Types_ClientChange old =
    case old of
        Evergreen.V64.AsciiCollab.Types.ViewBoundsChange w3_x0 w3_x1 ->
            Evergreen.V69.AsciiCollab.Types.ViewBoundsChange
                (migrate_AsciiCollab_Types_Bounds w3_x0)
                (List.map
                    (\( w3_t2_0, w3_t2_1 ) -> ( migrate_Coord_Coord w3_t2_0, migrate_AsciiCollab_Types_Cell w3_t2_1 ))
                    w3_x1
                )


migrate_AsciiCollab_Types_ServerChange :
    Evergreen.V64.AsciiCollab.Types.ServerChange
    -> Evergreen.V69.AsciiCollab.Types.ServerChange
migrate_AsciiCollab_Types_ServerChange old =
    case old of
        Evergreen.V64.AsciiCollab.Types.ServerGridChange w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.ServerGridChange (migrate_AsciiCollab_Types_GridChangeData w3_x0)

        Evergreen.V64.AsciiCollab.Types.ServerUndoPoint w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.ServerUndoPoint
                ((\w3_r1 -> { userId = migrate_AsciiCollab_Types_UserId w3_r1.userId, undoPoints = w3_r1.undoPoints })
                    w3_x0
                )

        Evergreen.V64.AsciiCollab.Types.ServerToggleUserVisibilityForAll w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.ServerToggleUserVisibilityForAll (migrate_AsciiCollab_Types_UserId w3_x0)


migrate_AtChat_Attachment : Evergreen.V67.AtChat.Attachment -> Evergreen.V69.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_Edit : Evergreen.V67.AtChat.Edit -> Evergreen.V69.AtChat.Edit
migrate_AtChat_Edit old =
    { number = old.number
    , text = old.text
    }


migrate_Code_Types_GitStep : Evergreen.V64.Code.Types.GitStep -> Evergreen.V69.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V64.Code.Types.GettingBase ->
            Evergreen.V69.Code.Types.GettingBase

        Evergreen.V64.Code.Types.SendingFile w3_x0 ->
            Evergreen.V69.Code.Types.SendingFile w3_x0

        Evergreen.V64.Code.Types.MakingTree ->
            Evergreen.V69.Code.Types.MakingTree

        Evergreen.V64.Code.Types.MakingCommit ->
            Evergreen.V69.Code.Types.MakingCommit

        Evergreen.V64.Code.Types.Pushing w3_x0 ->
            Evergreen.V69.Code.Types.Pushing w3_x0

        Evergreen.V64.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V69.Code.Types.MakingBranch w3_x0 w3_x1


migrate_WebViewer_Types_Style : Evergreen.V64.WebViewer.Types.Style -> Evergreen.V69.WebViewer.Types.Style
migrate_WebViewer_Types_Style old =
    case old of
        Evergreen.V64.WebViewer.Types.Plain ->
            Evergreen.V69.WebViewer.Types.Plain

        Evergreen.V64.WebViewer.Types.Bold ->
            Evergreen.V69.WebViewer.Types.Bold

        Evergreen.V64.WebViewer.Types.Italic ->
            Evergreen.V69.WebViewer.Types.Italic

        Evergreen.V64.WebViewer.Types.BoldItalic ->
            Evergreen.V69.WebViewer.Types.BoldItalic

        Evergreen.V64.WebViewer.Types.Code ->
            Evergreen.V69.WebViewer.Types.Code


migrate_Elmboy_APU : Evergreen.V56.Elmboy.APU -> Evergreen.V69.Elmboy.APU
migrate_Elmboy_APU old =
    { channel1 = migrate_Elmboy_PulseChannel old.channel1
    , channel2 = migrate_Elmboy_PulseChannel old.channel2
    , channel3 = migrate_Elmboy_WaveChannel old.channel3
    , channel4 = migrate_Elmboy_NoiseChannel old.channel4
    , sampleBuffer = old.sampleBuffer
    , cycleAccumulator = old.cycleAccumulator
    , frameSequencerCounter = old.frameSequencerCounter
    , frameSequence = old.frameSequence
    , enabled = old.enabled
    , powerOn = old.powerOn
    , leftVolume = old.leftVolume
    , rightVolume = old.rightVolume
    , vinLeftEnable = old.vinLeftEnable
    , vinRightEnable = old.vinRightEnable
    , enabledChannels = old.enabledChannels
    }


migrate_Elmboy_CPU : Evergreen.V56.Elmboy.CPU -> Evergreen.V69.Elmboy.CPU
migrate_Elmboy_CPU old =
    { af = old.af
    , bc = old.bc
    , de = old.de
    , hl = old.hl
    , pc = old.pc
    , sp = old.sp
    , halted = old.halted
    , interruptFlag = old.interruptFlag
    , interruptEnable = old.interruptEnable
    , interruptMasterEnable = old.interruptMasterEnable
    }


migrate_Elmboy_Cartridge : Evergreen.V56.Elmboy.Cartridge -> Evergreen.V69.Elmboy.Cartridge
migrate_Elmboy_Cartridge old =
    { bytes = old.bytes
    , ram = migrate_Elmboy_RAM old.ram
    , selectedRomBank = old.selectedRomBank
    , selectedRamBank = old.selectedRamBank
    , ramEnabled = old.ramEnabled
    , mbc1BankingMode = migrate_Elmboy_MBC1BankingMode old.mbc1BankingMode
    , memoryBankController = migrate_Elmboy_MemoryBankController old.memoryBankController
    }


migrate_Elmboy_Joypad : Evergreen.V56.Elmboy.Joypad -> Evergreen.V69.Elmboy.Joypad
migrate_Elmboy_Joypad old =
    { selectDirectionKeys = old.selectDirectionKeys
    , selectButtonKeys = old.selectButtonKeys
    , upPressed = old.upPressed
    , downPressed = old.downPressed
    , leftPressed = old.leftPressed
    , rightPressed = old.rightPressed
    , aPressed = old.aPressed
    , bPressed = old.bPressed
    , startPressed = old.startPressed
    , selectPressed = old.selectPressed
    , triggeredInterrupt = old.triggeredInterrupt
    }


migrate_Elmboy_PPU : Evergreen.V56.Elmboy.PPU -> Evergreen.V69.Elmboy.PPU
migrate_Elmboy_PPU old =
    { mode = migrate_Elmboy_Mode old.mode
    , vram = migrate_Elmboy_RAM old.vram
    , line = old.line
    , lineCompare = old.lineCompare
    , scrollX = old.scrollX
    , scrollY = old.scrollY
    , windowX = old.windowX
    , windowY = old.windowY
    , lcdc = old.lcdc
    , sprites = Array.map migrate_Elmboy_Sprite old.sprites
    , screen = migrate_Elmboy_GameBoyScreen old.screen
    , lastCompleteFrame = Maybe.map migrate_Elmboy_GameBoyScreen old.lastCompleteFrame
    , cyclesSinceLastCompleteFrame = old.cyclesSinceLastCompleteFrame
    , backgroundPalette = old.backgroundPalette
    , objectPalette0 = old.objectPalette0
    , objectPalette1 = old.objectPalette1
    , triggeredInterrupt = migrate_Elmboy_PPUInterrupt old.triggeredInterrupt
    , lcdStatus = old.lcdStatus
    , omitFrame = old.omitFrame
    }


migrate_Elmboy_RAM : Evergreen.V56.Elmboy.RAM -> Evergreen.V69.Elmboy.RAM
migrate_Elmboy_RAM old =
    case old of
        Evergreen.V56.Elmboy.RAM w3_x0 ->
            Evergreen.V69.Elmboy.RAM w3_x0


migrate_Elmboy_Timer : Evergreen.V56.Elmboy.Timer -> Evergreen.V69.Elmboy.Timer
migrate_Elmboy_Timer old =
    { divider = old.divider
    , tac = old.tac
    , tima = old.tima
    , tma = old.tma
    , triggeredInterrupt = old.triggeredInterrupt
    }


migrate_Install_Types_Contents : Evergreen.V65.Install.Types.Contents -> Evergreen.V69.Install.Types.Contents
migrate_Install_Types_Contents old =
    case old of
        Evergreen.V65.Install.Types.EfiSystem ->
            Evergreen.V69.Install.Types.EfiSystem

        Evergreen.V65.Install.Types.Ntfs ->
            Evergreen.V69.Install.Types.Ntfs

        Evergreen.V65.Install.Types.BitLocker ->
            Evergreen.V69.Install.Types.BitLocker

        Evergreen.V65.Install.Types.Ext4 ->
            Evergreen.V69.Install.Types.Ext4

        Evergreen.V65.Install.Types.Btrfs ->
            Evergreen.V69.Install.Types.Btrfs

        Evergreen.V65.Install.Types.Fat ->
            Evergreen.V69.Install.Types.Fat

        Evergreen.V65.Install.Types.Swap ->
            Evergreen.V69.Install.Types.Swap

        Evergreen.V65.Install.Types.Luks ->
            Evergreen.V69.Install.Types.Luks

        Evergreen.V65.Install.Types.MicrosoftReserved ->
            Evergreen.V69.Install.Types.MicrosoftReserved

        Evergreen.V65.Install.Types.WindowsRecovery ->
            Evergreen.V69.Install.Types.WindowsRecovery

        Evergreen.V65.Install.Types.ElmOsData ->
            Evergreen.V69.Install.Types.ElmOsData

        Evergreen.V65.Install.Types.ElmOsTools ->
            Evergreen.V69.Install.Types.ElmOsTools

        Evergreen.V65.Install.Types.Empty ->
            Evergreen.V69.Install.Types.Empty

        Evergreen.V65.Install.Types.Other ->
            Evergreen.V69.Install.Types.Other


migrate_News_Types_Inline : Evergreen.V64.News.Types.Inline -> Evergreen.V69.News.Types.Inline
migrate_News_Types_Inline old =
    case old of
        Evergreen.V64.News.Types.Text w3_x0 ->
            Evergreen.V69.News.Types.Text w3_x0

        Evergreen.V64.News.Types.WikiLink w3_x0 ->
            Evergreen.V69.News.Types.WikiLink w3_x0

        Evergreen.V64.News.Types.ExternalLink w3_x0 ->
            Evergreen.V69.News.Types.ExternalLink w3_x0

        Evergreen.V64.News.Types.Toggle w3_x0 ->
            Evergreen.V69.News.Types.Toggle (migrate_News_Types_Emphasis w3_x0)


migrate_WebViewer_Picture : Evergreen.V64.WebViewer.Picture -> Evergreen.V69.WebViewer.Picture
migrate_WebViewer_Picture old =
    old


migrate_YouTube_Api_Source : Evergreen.V66.YouTube.Api.Source -> Evergreen.V69.YouTube.Api.Source
migrate_YouTube_Api_Source old =
    case old of
        Evergreen.V66.YouTube.Api.OneFile w3_x0 ->
            Evergreen.V69.YouTube.Api.OneFile w3_x0

        Evergreen.V66.YouTube.Api.Segmented w3_x0 ->
            Evergreen.V69.YouTube.Api.Segmented w3_x0


migrate_AsciiCollab_Types_Cell : Evergreen.V64.AsciiCollab.Types.Cell -> Evergreen.V69.AsciiCollab.Types.Cell
migrate_AsciiCollab_Types_Cell old =
    case old of
        Evergreen.V64.AsciiCollab.Types.Cell w3_x0 ->
            Evergreen.V69.AsciiCollab.Types.Cell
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
    Evergreen.V64.AsciiCollab.Types.GridChangeData
    -> Evergreen.V69.AsciiCollab.Types.GridChangeData
migrate_AsciiCollab_Types_GridChangeData old =
    { cellPosition = migrate_Coord_Coord old.cellPosition
    , localPosition = old.localPosition
    , change = migrate_AsciiCollab_Types_Nonempty migrate_AsciiCollab_Types_Ascii old.change
    , userId = migrate_AsciiCollab_Types_UserId old.userId
    }


migrate_AtChat_UploadState : Evergreen.V67.AtChat.UploadState -> Evergreen.V69.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V67.AtChat.Encrypting ->
            Evergreen.V69.AtChat.Encrypting

        Evergreen.V67.AtChat.Uploading ->
            Evergreen.V69.AtChat.Uploading

        Evergreen.V67.AtChat.Uploaded w3_x0 ->
            Evergreen.V69.AtChat.Uploaded w3_x0

        Evergreen.V67.AtChat.UploadFailed w3_x0 ->
            Evergreen.V69.AtChat.UploadFailed w3_x0


migrate_Elmboy_NoiseChannel : Evergreen.V56.Elmboy.NoiseChannel -> Evergreen.V69.Elmboy.NoiseChannel
migrate_Elmboy_NoiseChannel old =
    { bits = old.bits
    , width = migrate_Elmboy_WidthMode old.width
    , clockShift = old.clockShift
    , divisor = old.divisor
    , timerCounter = old.timerCounter
    , enabled = old.enabled
    , volume = old.volume
    , lastShiftRegisterOutput = old.lastShiftRegisterOutput
    , envelopeStartingVolume = old.envelopeStartingVolume
    , envelopeAdd = old.envelopeAdd
    , envelopePeriod = old.envelopePeriod
    , envelopeCounter = old.envelopeCounter
    , lengthCounter = old.lengthCounter
    , lengthEnabled = old.lengthEnabled
    }


migrate_Elmboy_PulseChannel : Evergreen.V56.Elmboy.PulseChannel -> Evergreen.V69.Elmboy.PulseChannel
migrate_Elmboy_PulseChannel old =
    { dutyCycle = migrate_Elmboy_DutyCycle old.dutyCycle
    , wavePosition = old.wavePosition
    , volume = old.volume
    , enabled = old.enabled
    , frequency = old.frequency
    , timerValue = old.timerValue
    , sweepPeriod = old.sweepPeriod
    , sweepNegate = old.sweepNegate
    , sweepShift = old.sweepShift
    , sweepShadowFrequency = old.sweepShadowFrequency
    , sweepCounter = old.sweepCounter
    , sweepEnabled = old.sweepEnabled
    , envelopeStartingVolume = old.envelopeStartingVolume
    , envelopeAdd = old.envelopeAdd
    , envelopePeriod = old.envelopePeriod
    , envelopeCounter = old.envelopeCounter
    , lengthCounter = old.lengthCounter
    , lengthEnabled = old.lengthEnabled
    }


migrate_Elmboy_WaveChannel : Evergreen.V56.Elmboy.WaveChannel -> Evergreen.V69.Elmboy.WaveChannel
migrate_Elmboy_WaveChannel old =
    { waveRam = migrate_Elmboy_RAM old.waveRam
    , frequency = old.frequency
    , wavePosition = old.wavePosition
    , timerValue = old.timerValue
    , dacPower = old.dacPower
    , enabled = old.enabled
    , volume = old.volume
    , lengthCounter = old.lengthCounter
    , lengthEnabled = old.lengthEnabled
    }


migrate_Elmboy_MBC1BankingMode : Evergreen.V56.Elmboy.MBC1BankingMode -> Evergreen.V69.Elmboy.MBC1BankingMode
migrate_Elmboy_MBC1BankingMode old =
    case old of
        Evergreen.V56.Elmboy.ROMBanking ->
            Evergreen.V69.Elmboy.ROMBanking

        Evergreen.V56.Elmboy.RAMBanking ->
            Evergreen.V69.Elmboy.RAMBanking


migrate_Elmboy_MemoryBankController :
    Evergreen.V56.Elmboy.MemoryBankController
    -> Evergreen.V69.Elmboy.MemoryBankController
migrate_Elmboy_MemoryBankController old =
    case old of
        Evergreen.V56.Elmboy.ROM ->
            Evergreen.V69.Elmboy.ROM

        Evergreen.V56.Elmboy.MBC1 ->
            Evergreen.V69.Elmboy.MBC1

        Evergreen.V56.Elmboy.MBC3 ->
            Evergreen.V69.Elmboy.MBC3

        Evergreen.V56.Elmboy.MBC5 ->
            Evergreen.V69.Elmboy.MBC5


migrate_Elmboy_Mode : Evergreen.V56.Elmboy.Mode -> Evergreen.V69.Elmboy.Mode
migrate_Elmboy_Mode old =
    case old of
        Evergreen.V56.Elmboy.OamSearch ->
            Evergreen.V69.Elmboy.OamSearch

        Evergreen.V56.Elmboy.PixelTransfer ->
            Evergreen.V69.Elmboy.PixelTransfer

        Evergreen.V56.Elmboy.HBlank ->
            Evergreen.V69.Elmboy.HBlank

        Evergreen.V56.Elmboy.VBlank ->
            Evergreen.V69.Elmboy.VBlank


migrate_Elmboy_PPUInterrupt : Evergreen.V56.Elmboy.PPUInterrupt -> Evergreen.V69.Elmboy.PPUInterrupt
migrate_Elmboy_PPUInterrupt old =
    case old of
        Evergreen.V56.Elmboy.VBlankInterrupt ->
            Evergreen.V69.Elmboy.VBlankInterrupt

        Evergreen.V56.Elmboy.HBlankInterrupt ->
            Evergreen.V69.Elmboy.HBlankInterrupt

        Evergreen.V56.Elmboy.LineCompareInterrupt ->
            Evergreen.V69.Elmboy.LineCompareInterrupt

        Evergreen.V56.Elmboy.OamInterrupt ->
            Evergreen.V69.Elmboy.OamInterrupt

        Evergreen.V56.Elmboy.NoInterrupt ->
            Evergreen.V69.Elmboy.NoInterrupt


migrate_Elmboy_Sprite : Evergreen.V56.Elmboy.Sprite -> Evergreen.V69.Elmboy.Sprite
migrate_Elmboy_Sprite old =
    { y = old.y
    , x = old.x
    , tileId = old.tileId
    , flags = old.flags
    }


migrate_News_Types_Emphasis : Evergreen.V64.News.Types.Emphasis -> Evergreen.V69.News.Types.Emphasis
migrate_News_Types_Emphasis old =
    case old of
        Evergreen.V64.News.Types.ToggleItalic ->
            Evergreen.V69.News.Types.ToggleItalic

        Evergreen.V64.News.Types.ToggleBold ->
            Evergreen.V69.News.Types.ToggleBold

        Evergreen.V64.News.Types.ToggleBoldItalic ->
            Evergreen.V69.News.Types.ToggleBoldItalic


migrate_Elmboy_WidthMode : Evergreen.V56.Elmboy.WidthMode -> Evergreen.V69.Elmboy.WidthMode
migrate_Elmboy_WidthMode old =
    case old of
        Evergreen.V56.Elmboy.FifteenBit ->
            Evergreen.V69.Elmboy.FifteenBit

        Evergreen.V56.Elmboy.SevenBit ->
            Evergreen.V69.Elmboy.SevenBit


migrate_Elmboy_DutyCycle : Evergreen.V56.Elmboy.DutyCycle -> Evergreen.V69.Elmboy.DutyCycle
migrate_Elmboy_DutyCycle old =
    case old of
        Evergreen.V56.Elmboy.DutyZero ->
            Evergreen.V69.Elmboy.DutyZero

        Evergreen.V56.Elmboy.DutyOne ->
            Evergreen.V69.Elmboy.DutyOne

        Evergreen.V56.Elmboy.DutyTwo ->
            Evergreen.V69.Elmboy.DutyTwo

        Evergreen.V56.Elmboy.DutyThree ->
            Evergreen.V69.Elmboy.DutyThree
