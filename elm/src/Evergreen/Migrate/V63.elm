module Evergreen.Migrate.V63 exposing (migrate_Ui_ScreenRecording, migrate_WebViewer_Picture, model)

{-| How a Model saved by version 62 becomes one of version 63 (changed: AtChat.LoggedInData, AtChat.Types.UiId, Audio.SourceData, AudioFile.AudioFile, Blogs.Types.Post, Bluesky.Api.Author, Bluesky.Api.Post, Bluesky.Api.Quote, Bluesky.Api.Screen, Bluesky.Model, Bluesky.Types.UiId, Calendar.Link, Calendar.Types.UiId, Chess.Api.Account, Chess.Api.Challenge, Chess.Api.GameFull, Chess.Api.GameSummary, Chess.Api.Player, Chess.Computer.Thinking, Chess.Connection, Chess.Game, Chess.History.Browsing, Chess.Types.UiId, Code.Types.GitStatus, Code.Types.GitStep, Code.Types.GitWork, Code.Types.Head, Code.Types.Stash, Email.Imap.Fetched, Email.Job, Email.Model, Email.Page, Email.Session, Email.Summary, Email.Types.UiId, GameBoy.Model, GameBoy.Types.Slider, GameBoy.Types.UiId, Git.Types.Checkout, Git.Types.Commit, Git.Types.Head, Git.Types.Model, Git.Types.UiId, Main.Model, MediaViewer.Model, Music.Model, Music.Playback, Music.Song, Music.Types.UiId, Paint.Model, Reddit.Api.Comment, Reddit.Api.CommentRow, Reddit.Api.Post, Reddit.Model, Reddit.Visit, Sprite.Tile, Sprite.UvSpace, Syncthing.Connection, Syncthing.Device, Syncthing.Download, Syncthing.Entry, Syncthing.Folder, Syncthing.Identity, Syncthing.Model, Syncthing.Opening, Syncthing.Types.UiId, UiId.UiId, VideoFile.VideoFile, YouTube.Api.Channel, YouTube.Api.Format, YouTube.Api.Info, YouTube.Api.Video, YouTube.Model, YouTube.Page, YouTube.Player.Player, YouTube.Types.UiId; new: Audio.SourceId.SourceId, Blogs.PostId.PostId, Bluesky.Did.Did, Bluesky.PostUri.PostUri, Calendar.LinkId.LinkId, Chess.Computer.JobId, Chess.GameId.GameId, Chess.UserId.UserId, Code.StashId.StashId, Effect.TlsId, Email.Uid.Uid, Git.CommitHash.CommitHash, Music.SongId.SongId, Reddit.CommentId.CommentId, Reddit.PostId.PostId, Sprite.TileEdge, Syncthing.DeviceId.DeviceId, Syncthing.FolderId.FolderId, Syncthing.Protocol.RequestId, VideoFile.FileId.FileId, YouTube.Api.Source, YouTube.Bilibili.Details, YouTube.ChannelId.ChannelId, YouTube.Player.Asking, YouTube.VideoId.VideoId, YouTube.Vimeo.Config).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V63.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 63 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V29.About.Types, Evergreen.V60.AppList, Evergreen.V59.AsciiCollab, Evergreen.V59.AsciiCollab.Cursor, Evergreen.V59.AsciiCollab.LocalGrid, Evergreen.V59.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V59.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V59.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V59.AtChat.DmChannel, Evergreen.V59.AtChat.DmChannelId, Evergreen.V59.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V59.AtChat.Embed, Evergreen.V59.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V59.AtChat.FileStatus, Evergreen.V59.AtChat.Game, Evergreen.V59.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V59.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V59.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V59.AtChat.LocalState, Evergreen.V59.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V59.AtChat.Message, Evergreen.V59.AtChat.MessageArray, Evergreen.V59.AtChat.MuteSettings, Evergreen.V59.AtChat.Pages.Admin, Evergreen.V59.AtChat.Pagination, Evergreen.V59.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V59.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V59.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V59.AtChat.SetViewing, Evergreen.V59.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V59.AtChat.Sticker, Evergreen.V59.AtChat.TextEditor, Evergreen.V59.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V59.AtChat.ToBackendLog, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V59.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V59.AtChat.UserSession, Evergreen.V59.AtChat.VisibleMessages, Evergreen.V59.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V59.Button, Evergreen.V57.Calculator, Evergreen.V51.Calculator.Types, Evergreen.V61.Calendar.ICal, Evergreen.V61.Calendar.Zone, Evergreen.V59.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V60.Code.Undo, Evergreen.V60.CodeEditor.Declarations, Evergreen.V60.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V59.Coord, Evergreen.V29.Data.Map, Evergreen.V61.DebugInfo.Types, Evergreen.V59.Display, Evergreen.V53.Drawing, Evergreen.V51.Editor.Types, Evergreen.V29.ElmSyntax, Evergreen.V56.Elmboy, Evergreen.V56.Emoji, Evergreen.V61.FilePicker.Types, Evergreen.V57.GameBoy.Catalogue, Evergreen.V59.Generated.PackageSources, Evergreen.V56.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V57.Image, Evergreen.V60.Inspect, Evergreen.V57.Install, Evergreen.V51.Install.Types, Evergreen.V60.Interpreter.Machine, Evergreen.V60.Interpreter.Program, Evergreen.V62.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V60.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V59.MediaViewer.Types, Evergreen.V58.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V56.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V56.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V61.MsgHistory, Evergreen.V56.Music.Archive, Evergreen.V56.Network, Evergreen.V29.Network.Ipv4, Evergreen.V56.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V58.Paint.ColorSpace, Evergreen.V60.Paint.Types, Evergreen.V56.PictureInfo, Evergreen.V56.Reddit.Types, Evergreen.V61.Replay.Types, Evergreen.V60.Rules.Ast, Evergreen.V62.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V60.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V62.Rules.Run, Evergreen.V57.SavedPictures, Evergreen.V56.Scroll, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V56.Spreadsheet.Types, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V56.Syncthing.Protobuf, Evergreen.V57.TicTacToe, Evergreen.V51.TicTacToe.Types, Evergreen.V62.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V62.TypeCheck.Run, Evergreen.V62.TypeCheck.Saved, Evergreen.V54.Units, Evergreen.V60.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V60.VectorEditor.Types, Evergreen.V61.Vorbis, Evergreen.V51.Weather.Types, Evergreen.V57.WebViewer.Picture, Evergreen.V56.WebViewer.Types, Evergreen.V56.Wikipedia.Api, Evergreen.V56.Wikipedia.Types, Evergreen.V62.Workers, Evergreen.V59.WorldMap, Evergreen.V59.WorldMap.Api, Evergreen.V59.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V62.YouTube.Subtitles.
A function of version 63 can still be called as `Evergreen.V63.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Dict
import Evergreen.V29.Email.Imap
import Evergreen.V52.NonemptyArray
import Evergreen.V56.Bluesky.Api
import Evergreen.V56.Effect
import Evergreen.V56.Email
import Evergreen.V56.Email.Types
import Evergreen.V56.HackerNews
import Evergreen.V56.Music.Types
import Evergreen.V56.News.Types
import Evergreen.V56.Reddit.Api
import Evergreen.V56.Syncthing
import Evergreen.V56.Syncthing.Protocol
import Evergreen.V56.Syncthing.Types
import Evergreen.V57.Blogs.Types
import Evergreen.V57.GameBoy.Types
import Evergreen.V57.ImageCache
import Evergreen.V57.Reddit
import Evergreen.V58.Bluesky
import Evergreen.V58.Bluesky.Types
import Evergreen.V59.Chess
import Evergreen.V59.Chess.Api
import Evergreen.V59.Chess.Computer
import Evergreen.V59.Chess.History
import Evergreen.V59.Chess.Types
import Evergreen.V59.Git.Types
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V59.TextInputMultiline
import Evergreen.V59.VideoStream
import Evergreen.V60.Code
import Evergreen.V60.Code.Types
import Evergreen.V60.CodeEditor
import Evergreen.V60.Paint
import Evergreen.V60.Ui
import Evergreen.V61.Audio
import Evergreen.V61.AudioFile
import Evergreen.V61.Blogs
import Evergreen.V61.Calendar
import Evergreen.V61.Calendar.Types
import Evergreen.V61.GameBoy
import Evergreen.V61.MediaViewer
import Evergreen.V61.MediaViewer.Videos
import Evergreen.V61.Music
import Evergreen.V61.Replay
import Evergreen.V61.Replay.Stepper
import Evergreen.V61.Streamed
import Evergreen.V61.VideoFile
import Evergreen.V61.Weather
import Evergreen.V61.WebViewer
import Evergreen.V61.Wikipedia
import Evergreen.V61.YouTube.Api
import Evergreen.V61.YouTube.Player
import Evergreen.V62.AtChat
import Evergreen.V62.AtChat.Types
import Evergreen.V62.FilePicker
import Evergreen.V62.Main
import Evergreen.V62.PictureZoom
import Evergreen.V62.UiId
import Evergreen.V62.YouTube
import Evergreen.V62.YouTube.Types
import Evergreen.V63.AtChat
import Evergreen.V63.AtChat.Types
import Evergreen.V63.Audio
import Evergreen.V63.Audio.SourceId
import Evergreen.V63.AudioFile
import Evergreen.V63.Blogs
import Evergreen.V63.Blogs.PostId
import Evergreen.V63.Blogs.Types
import Evergreen.V63.Bluesky
import Evergreen.V63.Bluesky.Api
import Evergreen.V63.Bluesky.Did
import Evergreen.V63.Bluesky.PostUri
import Evergreen.V63.Bluesky.Types
import Evergreen.V63.Calendar
import Evergreen.V63.Calendar.LinkId
import Evergreen.V63.Calendar.Types
import Evergreen.V63.Chess
import Evergreen.V63.Chess.Api
import Evergreen.V63.Chess.Computer
import Evergreen.V63.Chess.GameId
import Evergreen.V63.Chess.History
import Evergreen.V63.Chess.Types
import Evergreen.V63.Chess.UserId
import Evergreen.V63.Code
import Evergreen.V63.Code.StashId
import Evergreen.V63.Code.Types
import Evergreen.V63.CodeEditor
import Evergreen.V63.Effect
import Evergreen.V63.Email
import Evergreen.V63.Email.Imap
import Evergreen.V63.Email.Types
import Evergreen.V63.Email.Uid
import Evergreen.V63.FilePicker
import Evergreen.V63.GameBoy
import Evergreen.V63.GameBoy.Types
import Evergreen.V63.Git.CommitHash
import Evergreen.V63.Git.Types
import Evergreen.V63.HackerNews
import Evergreen.V63.ImageCache
import Evergreen.V63.Main
import Evergreen.V63.MediaViewer
import Evergreen.V63.MediaViewer.Videos
import Evergreen.V63.Music
import Evergreen.V63.Music.SongId
import Evergreen.V63.Music.Types
import Evergreen.V63.News.Types
import Evergreen.V63.Paint
import Evergreen.V63.PictureZoom
import Evergreen.V63.Reddit
import Evergreen.V63.Reddit.Api
import Evergreen.V63.Reddit.CommentId
import Evergreen.V63.Reddit.PostId
import Evergreen.V63.Replay
import Evergreen.V63.Replay.Stepper
import Evergreen.V63.Sprite
import Evergreen.V63.Streamed
import Evergreen.V63.Syncthing
import Evergreen.V63.Syncthing.DeviceId
import Evergreen.V63.Syncthing.FolderId
import Evergreen.V63.Syncthing.Protocol
import Evergreen.V63.Syncthing.Types
import Evergreen.V63.TextInput
import Evergreen.V63.TextInputMultiline
import Evergreen.V63.Ui
import Evergreen.V63.UiId
import Evergreen.V63.VideoFile
import Evergreen.V63.VideoFile.FileId
import Evergreen.V63.VideoStream
import Evergreen.V63.Weather
import Evergreen.V63.WebViewer
import Evergreen.V63.Wikipedia
import Evergreen.V63.YouTube
import Evergreen.V63.YouTube.Api
import Evergreen.V63.YouTube.ChannelId
import Evergreen.V63.YouTube.Player
import Evergreen.V63.YouTube.Types
import Evergreen.V63.YouTube.VideoId
import Interned
import LargeData
import Quantity
import SeqDict exposing (SeqDict)
import SeqSet


model : Evergreen.V62.Main.Model -> Evergreen.V63.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V62.Main.Model -> Evergreen.V63.Main.Model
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
    , imageCache = migrate_ImageCache_ImageCache old.imageCache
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
    , network = old.network
    , weather = migrate_Weather_WeatherState old.weather
    , lastSnapshot = old.lastSnapshot
    , time = old.time
    , utcOffsetMinutes = old.utcOffsetMinutes
    , timeZone = old.timeZone
    , geoUrl = old.geoUrl
    , weatherUrl = old.weatherUrl
    , system = old.system
    , sleeps = old.sleeps
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , appVolumes = SeqDict.empty

    {- appVolumes is new in version 63 -}
    , news = migrate_News_Types_NewsState old.news
    , hackerNews = migrate_HackerNews_Model old.hackerNews
    , email = migrate_Email_Model old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = old.vectorEditor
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
    , install = old.install
    , git = migrate_Git_Types_Model old.git
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
    , media = List.map migrate_MediaViewer_Item old.media
    , savedPictures = old.savedPictures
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
    , worldMap = old.worldMap
    , wikipedia = migrate_Wikipedia_Model old.wikipedia
    , music = migrate_Music_Model old.music
    , spreadsheet = old.spreadsheet
    , syncthing = migrate_Syncthing_Model old.syncthing
    , atChat = migrate_AtChat_Model old.atChat
    , replay = migrate_Replay_Model old.replay
    , msgHistory = old.msgHistory
    , calendar = migrate_Calendar_Model old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    }


migrate_AtChat_Model : Evergreen.V62.AtChat.Model -> Evergreen.V63.AtChat.Model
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
    , callSound =
        List.map
            (\w3_r2 -> { startAt = w3_r2.startAt, source = migrate_Audio_Source w3_r2.source })
            old.callSound
    }


migrate_Blogs_Model : Evergreen.V61.Blogs.Model -> Evergreen.V63.Blogs.Model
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


migrate_Bluesky_Model : Evergreen.V58.Bluesky.Model -> Evergreen.V63.Bluesky.Model
migrate_Bluesky_Model old =
    { visit = migrate_Bluesky_Visit old.visit
    , back = List.map migrate_Bluesky_Visit old.back
    , forward = List.map migrate_Bluesky_Visit old.forward
    , pictures = SeqDict.map (\_ -> migrate_Bluesky_PictureEntry) old.pictures
    , counter = old.counter
    , adultAllowed = SeqDict.empty
    , signedOutShown = SeqDict.empty
    , showOptions = old.showOptions
    , hideReposts = old.hideReposts
    }


migrate_Calendar_Model : Evergreen.V61.Calendar.Model -> Evergreen.V63.Calendar.Model
migrate_Calendar_Model old =
    { selected = old.selected
    , events = old.events
    , typedEvent = old.typedEvent
    , links = List.map migrate_Calendar_Link old.links
    , nextLinkId = old.nextLinkId
    , typedLink = old.typedLink
    , linkProblem = old.linkProblem
    , reminded = old.reminded
    , remindersChecked = old.remindersChecked
    , fetched = old.fetched
    }


migrate_Chess_Model : Evergreen.V59.Chess.Model -> Evergreen.V63.Chess.Model
migrate_Chess_Model old =
    { token = old.token
    , tokenTyped = old.tokenTyped
    , account = Maybe.map migrate_Chess_Api_Account old.account
    , loggingIn = old.loggingIn
    , challengeName = old.challengeName
    , timeControl = old.timeControl
    , rated = old.rated
    , games = List.map migrate_Chess_Api_GameSummary old.games
    , challenges = List.map migrate_Chess_Api_Challenge old.challenges
    , events = Maybe.map migrate_Chess_Connection old.events
    , waiting = Maybe.map migrate_Chess_Waiting old.waiting
    , expecting = old.expecting
    , game = Maybe.map migrate_Chess_Game old.game
    , computer = migrate_Chess_Computer_Model old.computer
    , drag = old.drag
    , browsing = Maybe.map migrate_Chess_History_Browsing old.browsing
    , error = old.error
    , connectionCount = old.connectionCount
    , retryAt = old.retryAt
    }


migrate_Code_Model : Evergreen.V60.Code.Model -> Evergreen.V63.Code.Model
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


migrate_Email_Model : Evergreen.V56.Email.Model -> Evergreen.V63.Email.Model
migrate_Email_Model old =
    { account = Maybe.map migrate_Email_Account old.account
    , inbox = List.map migrate_Email_Summary old.inbox
    , total = old.total
    , read = SeqDict.empty

    {- was Dict.Dict Int Evergreen.V56.Email.Message, is SeqDict.SeqDict Email.Uid.Uid Email.Message -}
    , page = migrate_Email_Page old.page
    , session = Maybe.map migrate_Email_Session old.session
    , sessionCount = old.sessionCount
    , listDue = old.listDue
    , error = old.error
    }


migrate_FilePicker_Model : Evergreen.V62.FilePicker.Model -> Evergreen.V63.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_GameBoy_Model : Evergreen.V61.GameBoy.Model -> Evergreen.V63.GameBoy.Model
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


migrate_Git_Types_Model : Evergreen.V59.Git.Types.Model -> Evergreen.V63.Git.Types.Model
migrate_Git_Types_Model old =
    { generation = old.generation
    , waiting = old.waiting
    , heads = List.map migrate_Git_Types_Head old.heads
    , commits =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( Evergreen.V63.Git.CommitHash.CommitHash w3_p1_k, migrate_Git_Types_Commit w3_p1_v )
                )
                (SeqDict.toList old.commits)
            )
    , error = old.error
    , selected = Nothing
    , details =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( Evergreen.V63.Git.CommitHash.CommitHash w3_p1_k, migrate_Git_Types_Detail w3_p1_v )
                )
                (SeqDict.toList old.details)
            )
    , baseCommit = Evergreen.V63.Git.CommitHash.CommitHash old.baseCommit

    {- was String, is Git.CommitHash.CommitHash -}
    , bases = old.bases
    , baseGeneration = old.baseGeneration
    , baseWaiting = old.baseWaiting
    , asked = old.asked
    , checkout = Maybe.map migrate_Git_Types_Checkout old.checkout
    }


migrate_HackerNews_Model : Evergreen.V56.HackerNews.Model -> Evergreen.V63.HackerNews.Model
migrate_HackerNews_Model old =
    { data = migrate_HackerNews_HackerNewsState old.data
    , morePosts = migrate_HackerNews_MorePosts old.morePosts
    , page = migrate_HackerNews_Page old.page
    , comments =
        SeqDict.map
            (\_ -> \w3_r2 -> { opened = w3_r2.opened, state = migrate_HackerNews_CommentsState w3_r2.state })
            old.comments
    , openCount = old.openCount
    }


migrate_ImageCache_ImageCache : Evergreen.V57.ImageCache.ImageCache -> Evergreen.V63.ImageCache.ImageCache
migrate_ImageCache_ImageCache old =
    Evergreen.V63.ImageCache.empty


migrate_Main_PowerAction : Evergreen.V62.Main.PowerAction -> Evergreen.V63.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V62.Main.PowerOff ->
            Evergreen.V63.Main.PowerOff

        Evergreen.V62.Main.Restart ->
            Evergreen.V63.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V62.Main.ScreenCapture -> Evergreen.V63.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V62.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V63.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V62.Main.Recording w3_x0 ->
            Evergreen.V63.Main.Recording
                ((\w3_r1 -> { display = w3_r1.display, recording = migrate_Ui_ScreenRecording w3_r1.recording }) w3_x0)


migrate_MediaViewer_Item : Evergreen.V61.MediaViewer.Item -> Evergreen.V63.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V61.MediaViewer.Recording w3_x0 ->
            Evergreen.V63.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V61.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V63.MediaViewer.SavedPicture w3_x0

        Evergreen.V61.MediaViewer.Video w3_x0 ->
            Evergreen.V63.MediaViewer.Video (migrate_MediaViewer_Videos_Video w3_x0)


migrate_MediaViewer_Model : Evergreen.V61.MediaViewer.Model -> Evergreen.V63.MediaViewer.Model
migrate_MediaViewer_Model old =
    { selected = old.selected
    , zoom = old.zoom
    , offset = old.offset
    , isFit = old.isFit
    , dragging = old.dragging
    , deleting = old.deleting
    , position = old.position
    , playingSince = old.playingSince
    , leftOff = SeqDict.empty
    , videos = migrate_MediaViewer_Videos_Model old.videos
    }


migrate_Music_Model : Evergreen.V61.Music.Model -> Evergreen.V63.Music.Model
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
    , removing = Nothing
    }


migrate_News_Types_NewsState : Evergreen.V56.News.Types.NewsState -> Evergreen.V63.News.Types.NewsState
migrate_News_Types_NewsState old =
    case old of
        Evergreen.V56.News.Types.NewsNotRequested ->
            Evergreen.V63.News.Types.NewsNotRequested

        Evergreen.V56.News.Types.LoadingNews w3_x0 ->
            Evergreen.V63.News.Types.LoadingNews (Maybe.map (List.map migrate_News_Types_Day) w3_x0)

        Evergreen.V56.News.Types.LoadedNews w3_x0 ->
            Evergreen.V63.News.Types.LoadedNews (List.map migrate_News_Types_Day w3_x0)

        Evergreen.V56.News.Types.NewsFailed w3_x0 ->
            Evergreen.V63.News.Types.NewsFailed (migrate_Effect_HttpError w3_x0)


migrate_Paint_Model : Evergreen.V60.Paint.Model -> Evergreen.V63.Paint.Model
migrate_Paint_Model old =
    { canvas = migrate_Paint_Canvas old.canvas
    , color = old.color
    , space = old.space
    , channels = old.channels
    , pickingColor = old.pickingColor
    , brush = old.brush
    , tool = old.tool
    , undoable = List.map migrate_Paint_Canvas old.undoable
    , redoable = List.map migrate_Paint_Canvas old.redoable
    , saved = List.map migrate_Paint_Saved old.saved
    , picking = old.picking
    , deleting = old.deleting
    , pixels = old.pixels
    , stroke = Maybe.map migrate_Paint_Stroke old.stroke
    , lastPoint = Nothing

    {- lastPoint is new in version 63 -}
    , zoom = old.zoom
    , offset = old.offset
    , panning = old.panning
    }


migrate_PictureZoom_Model : Evergreen.V62.PictureZoom.Model -> Evergreen.V63.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Reddit_Model : Evergreen.V57.Reddit.Model -> Evergreen.V63.Reddit.Model
migrate_Reddit_Model old =
    { cookie = old.cookie
    , name = old.name
    , visit = migrate_Reddit_Visit old.visit
    , back = List.map migrate_Reddit_Visit old.back
    , pictures = SeqDict.map (\_ -> migrate_Reddit_PictureEntry) old.pictures
    , counter = old.counter
    , revealed = SeqSet.empty
    , readingUsb = old.readingUsb
    , loginProblem = old.loginProblem
    }


migrate_Replay_Model : Evergreen.V61.Replay.Model -> Evergreen.V63.Replay.Model
migrate_Replay_Model old =
    { isShown = old.isShown
    , selected = old.selected
    , start = old.start
    , places = old.places
    , wanted = old.wanted
    , showRoutine = old.showRoutine
    , showList = old.showList
    , expanded = old.expanded
    , openLines = old.openLines
    , stepper = migrate_Replay_Stepper_Stepper old.stepper
    }


migrate_Syncthing_Model : Evergreen.V56.Syncthing.Model -> Evergreen.V63.Syncthing.Model
migrate_Syncthing_Model old =
    { identity = Maybe.map migrate_Syncthing_Identity old.identity
    , devices = SeqDict.empty
    , folders = SeqDict.empty
    , nearby = SeqDict.empty
    , address = old.address
    , trying = Maybe.map migrate_Syncthing_Opening old.trying
    , download = Maybe.map migrate_Syncthing_Download old.download
    , count = old.count
    , tickedAt = old.tickedAt
    , diskLow = old.diskLow
    , listed = Nothing
    , error = old.error
    }


migrate_Ui_LazyCache : Evergreen.V60.Ui.LazyCache old_id -> Evergreen.V63.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V63.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V60.Ui.Model old_id -> Evergreen.V63.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Source : Evergreen.V60.Ui.Source -> Evergreen.V63.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V62.UiId.App -> Evergreen.V63.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V62.UiId.AboutApp ->
            Evergreen.V63.UiId.AboutApp

        Evergreen.V62.UiId.NewsApp ->
            Evergreen.V63.UiId.NewsApp

        Evergreen.V62.UiId.HackerNewsApp ->
            Evergreen.V63.UiId.HackerNewsApp

        Evergreen.V62.UiId.EmailApp ->
            Evergreen.V63.UiId.EmailApp

        Evergreen.V62.UiId.WebViewerApp ->
            Evergreen.V63.UiId.WebViewerApp

        Evergreen.V62.UiId.AsciiCollabApp ->
            Evergreen.V63.UiId.AsciiCollabApp

        Evergreen.V62.UiId.CalculatorApp ->
            Evergreen.V63.UiId.CalculatorApp

        Evergreen.V62.UiId.TicTacToeApp ->
            Evergreen.V63.UiId.TicTacToeApp

        Evergreen.V62.UiId.PaintApp ->
            Evergreen.V63.UiId.PaintApp

        Evergreen.V62.UiId.VectorEditorApp ->
            Evergreen.V63.UiId.VectorEditorApp

        Evergreen.V62.UiId.EditorApp ->
            Evergreen.V63.UiId.EditorApp

        Evergreen.V62.UiId.CodeApp ->
            Evergreen.V63.UiId.CodeApp

        Evergreen.V62.UiId.MediaViewerApp ->
            Evergreen.V63.UiId.MediaViewerApp

        Evergreen.V62.UiId.InstallApp ->
            Evergreen.V63.UiId.InstallApp

        Evergreen.V62.UiId.GitApp ->
            Evergreen.V63.UiId.GitApp

        Evergreen.V62.UiId.ModelViewerApp ->
            Evergreen.V63.UiId.ModelViewerApp

        Evergreen.V62.UiId.MidiViewerApp ->
            Evergreen.V63.UiId.MidiViewerApp

        Evergreen.V62.UiId.DebugApp ->
            Evergreen.V63.UiId.DebugApp

        Evergreen.V62.UiId.NetworkApp ->
            Evergreen.V63.UiId.NetworkApp

        Evergreen.V62.UiId.WeatherApp ->
            Evergreen.V63.UiId.WeatherApp

        Evergreen.V62.UiId.ChessApp ->
            Evergreen.V63.UiId.ChessApp

        Evergreen.V62.UiId.BlueskyApp ->
            Evergreen.V63.UiId.BlueskyApp

        Evergreen.V62.UiId.BlogsApp ->
            Evergreen.V63.UiId.BlogsApp

        Evergreen.V62.UiId.RedditApp ->
            Evergreen.V63.UiId.RedditApp

        Evergreen.V62.UiId.GameBoyApp ->
            Evergreen.V63.UiId.GameBoyApp

        Evergreen.V62.UiId.WorldMapApp ->
            Evergreen.V63.UiId.WorldMapApp

        Evergreen.V62.UiId.WikipediaApp ->
            Evergreen.V63.UiId.WikipediaApp

        Evergreen.V62.UiId.MusicApp ->
            Evergreen.V63.UiId.MusicApp

        Evergreen.V62.UiId.SpreadsheetApp ->
            Evergreen.V63.UiId.SpreadsheetApp

        Evergreen.V62.UiId.SyncthingApp ->
            Evergreen.V63.UiId.SyncthingApp

        Evergreen.V62.UiId.AtChatApp ->
            Evergreen.V63.UiId.AtChatApp

        Evergreen.V62.UiId.CalendarApp ->
            Evergreen.V63.UiId.CalendarApp

        Evergreen.V62.UiId.YouTubeApp ->
            Evergreen.V63.UiId.YouTubeApp


migrate_UiId_UiId : Evergreen.V62.UiId.UiId -> Evergreen.V63.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V62.UiId.DebugInfo w3_x0 ->
            Evergreen.V63.UiId.DebugInfo w3_x0

        Evergreen.V62.UiId.Editor w3_x0 ->
            Evergreen.V63.UiId.Editor w3_x0

        Evergreen.V62.UiId.Weather w3_x0 ->
            Evergreen.V63.UiId.Weather w3_x0

        Evergreen.V62.UiId.PowerOffButton ->
            Evergreen.V63.UiId.PowerOffButton

        Evergreen.V62.UiId.RestartButton ->
            Evergreen.V63.UiId.RestartButton

        Evergreen.V62.UiId.ConfirmPowerButton ->
            Evergreen.V63.UiId.ConfirmPowerButton

        Evergreen.V62.UiId.CancelPowerButton ->
            Evergreen.V63.UiId.CancelPowerButton

        Evergreen.V62.UiId.RetryJobButton w3_x0 ->
            Evergreen.V63.UiId.RetryJobButton w3_x0

        Evergreen.V62.UiId.StopJobButton w3_x0 ->
            Evergreen.V63.UiId.StopJobButton w3_x0

        Evergreen.V62.UiId.NotificationButton w3_x0 ->
            Evergreen.V63.UiId.NotificationButton w3_x0

        Evergreen.V62.UiId.BrightnessDownButton ->
            Evergreen.V63.UiId.BrightnessDownButton

        Evergreen.V62.UiId.BrightnessUpButton ->
            Evergreen.V63.UiId.BrightnessUpButton

        Evergreen.V62.UiId.VolumeDownButton ->
            Evergreen.V63.UiId.VolumeDownButton

        Evergreen.V62.UiId.VolumeUpButton ->
            Evergreen.V63.UiId.VolumeUpButton

        Evergreen.V62.UiId.MuteButton ->
            Evergreen.V63.UiId.MuteButton

        Evergreen.V62.UiId.TestSoundButton ->
            Evergreen.V63.UiId.TestSoundButton

        Evergreen.V62.UiId.Network w3_x0 ->
            Evergreen.V63.UiId.Network w3_x0

        Evergreen.V62.UiId.Calculator w3_x0 ->
            Evergreen.V63.UiId.Calculator w3_x0

        Evergreen.V62.UiId.TicTacToe w3_x0 ->
            Evergreen.V63.UiId.TicTacToe w3_x0

        Evergreen.V62.UiId.Paint w3_x0 ->
            Evergreen.V63.UiId.Paint w3_x0

        Evergreen.V62.UiId.Code w3_x0 ->
            Evergreen.V63.UiId.Code (migrate_Code_Types_UiId w3_x0)

        Evergreen.V62.UiId.News w3_x0 ->
            Evergreen.V63.UiId.News (migrate_News_Types_UiId w3_x0)

        Evergreen.V62.UiId.HackerNews w3_x0 ->
            Evergreen.V63.UiId.HackerNews w3_x0

        Evergreen.V62.UiId.AsciiCollab w3_x0 ->
            Evergreen.V63.UiId.AsciiCollab w3_x0

        Evergreen.V62.UiId.Email w3_x0 ->
            Evergreen.V63.UiId.Email (migrate_Email_Types_UiId w3_x0)

        Evergreen.V62.UiId.WebViewer w3_x0 ->
            Evergreen.V63.UiId.WebViewer w3_x0

        Evergreen.V62.UiId.MediaViewer w3_x0 ->
            Evergreen.V63.UiId.MediaViewer w3_x0

        Evergreen.V62.UiId.Install w3_x0 ->
            Evergreen.V63.UiId.Install w3_x0

        Evergreen.V62.UiId.Git w3_x0 ->
            Evergreen.V63.UiId.Git (migrate_Git_Types_UiId w3_x0)

        Evergreen.V62.UiId.ModelViewer w3_x0 ->
            Evergreen.V63.UiId.ModelViewer w3_x0

        Evergreen.V62.UiId.MidiViewer w3_x0 ->
            Evergreen.V63.UiId.MidiViewer w3_x0

        Evergreen.V62.UiId.VectorEditor w3_x0 ->
            Evergreen.V63.UiId.VectorEditor w3_x0

        Evergreen.V62.UiId.Chess w3_x0 ->
            Evergreen.V63.UiId.Chess (migrate_Chess_Types_UiId w3_x0)

        Evergreen.V62.UiId.Bluesky w3_x0 ->
            Evergreen.V63.UiId.Bluesky (migrate_Bluesky_Types_UiId w3_x0)

        Evergreen.V62.UiId.Blogs w3_x0 ->
            Evergreen.V63.UiId.Blogs (migrate_Blogs_Types_UiId w3_x0)

        Evergreen.V62.UiId.Reddit w3_x0 ->
            Evergreen.V63.UiId.Reddit w3_x0

        Evergreen.V62.UiId.GameBoy w3_x0 ->
            Evergreen.V63.UiId.GameBoy (migrate_GameBoy_Types_UiId w3_x0)

        Evergreen.V62.UiId.WorldMap w3_x0 ->
            Evergreen.V63.UiId.WorldMap w3_x0

        Evergreen.V62.UiId.Wikipedia w3_x0 ->
            Evergreen.V63.UiId.Wikipedia w3_x0

        Evergreen.V62.UiId.Music w3_x0 ->
            Evergreen.V63.UiId.Music (migrate_Music_Types_UiId w3_x0)

        Evergreen.V62.UiId.Spreadsheet w3_x0 ->
            Evergreen.V63.UiId.Spreadsheet w3_x0

        Evergreen.V62.UiId.Syncthing w3_x0 ->
            Evergreen.V63.UiId.Syncthing (migrate_Syncthing_Types_UiId w3_x0)

        Evergreen.V62.UiId.AtChat w3_x0 ->
            Evergreen.V63.UiId.AtChat (migrate_AtChat_Types_UiId w3_x0)

        Evergreen.V62.UiId.Replay w3_x0 ->
            Evergreen.V63.UiId.Replay w3_x0

        Evergreen.V62.UiId.Calendar w3_x0 ->
            Evergreen.V63.UiId.Calendar (migrate_Calendar_Types_UiId w3_x0)

        Evergreen.V62.UiId.SaveablePicture w3_x0 ->
            Evergreen.V63.UiId.SaveablePicture w3_x0

        Evergreen.V62.UiId.SavePictureButton w3_x0 ->
            Evergreen.V63.UiId.SavePictureButton w3_x0

        Evergreen.V62.UiId.PictureZoomOverlay ->
            Evergreen.V63.UiId.PictureZoomOverlay

        Evergreen.V62.UiId.FilePicker w3_x0 ->
            Evergreen.V63.UiId.FilePicker w3_x0

        Evergreen.V62.UiId.YouTube w3_x0 ->
            Evergreen.V63.UiId.YouTube (migrate_YouTube_Types_UiId w3_x0)

        Evergreen.V62.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V63.UiId.UiSourceMapLine w3_x0

        Evergreen.V62.UiId.Lazy w3_x0 ->
            Evergreen.V63.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V62.UiId.AppListOverlay ->
            Evergreen.V63.UiId.AppListOverlay

        Evergreen.V62.UiId.AppListStart w3_x0 ->
            Evergreen.V63.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V62.UiId.AppListChooseKey ->
            Evergreen.V63.UiId.AppListChooseKey

        Evergreen.V62.UiId.AppListText ->
            Evergreen.V63.UiId.AppListText


migrate_VideoStream_VideoStreams : Evergreen.V59.VideoStream.VideoStreams -> Evergreen.V63.VideoStream.VideoStreams
migrate_VideoStream_VideoStreams old =
    Evergreen.V63.VideoStream.noStreams


migrate_Weather_WeatherState : Evergreen.V61.Weather.WeatherState -> Evergreen.V63.Weather.WeatherState
migrate_Weather_WeatherState old =
    case old of
        Evergreen.V61.Weather.NoWeather ->
            Evergreen.V63.Weather.NoWeather

        Evergreen.V61.Weather.FindingPlace ->
            Evergreen.V63.Weather.FindingPlace

        Evergreen.V61.Weather.LoadingForecast w3_x0 ->
            Evergreen.V63.Weather.LoadingForecast (migrate_Weather_Place w3_x0)

        Evergreen.V61.Weather.GotWeather w3_x0 w3_x1 ->
            Evergreen.V63.Weather.GotWeather (migrate_Weather_Place w3_x0) (migrate_Weather_Forecast w3_x1)

        Evergreen.V61.Weather.WeatherFailed w3_x0 ->
            Evergreen.V63.Weather.WeatherFailed (migrate_Effect_HttpError w3_x0)


migrate_WebViewer_Model : Evergreen.V61.WebViewer.Model -> Evergreen.V63.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V61.Wikipedia.Model -> Evergreen.V63.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_YouTube_Model : Evergreen.V62.YouTube.Model -> Evergreen.V63.YouTube.Model
migrate_YouTube_Model old =
    let
        pictures : SeqDict Evergreen.V63.YouTube.VideoId.VideoId Evergreen.V63.YouTube.PictureEntry
        pictures =
            SeqDict.fromList
                (List.map
                    (\( w3_p1_k, w3_p1_v ) ->
                        ( Evergreen.V63.YouTube.VideoId.YouTubeVideo w3_p1_k, migrate_YouTube_PictureEntry w3_p1_v )
                    )
                    (SeqDict.toList old.pictures)
                )
    in
    { visit = migrate_YouTube_Visit old.visit
    , back = List.map migrate_YouTube_Visit old.back
    , forward = List.map migrate_YouTube_Visit old.forward
    , player = Maybe.map migrate_YouTube_Player_Player old.player
    , subscriptions = List.map migrate_YouTube_Api_Channel old.subscriptions
    , feeds =
        SeqDict.fromList
            (List.map
                (\( w3_p1_k, w3_p1_v ) ->
                    ( Evergreen.V63.YouTube.ChannelId.YouTubeChannel w3_p1_k
                    , List.map migrate_YouTube_Api_Video w3_p1_v
                    )
                )
                (SeqDict.toList old.feeds)
            )
    , feedRequests =
        SeqDict.map
            (\_ a -> Evergreen.V63.YouTube.ChannelId.YouTubeChannel a)
            old.feedRequests
    , history = List.map migrate_YouTube_Watched old.history
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = old.showsSubtitles
    , subtitles = migrate_YouTube_Subtitles old.subtitles
    , pictures = pictures
    , counter = old.counter
    }


migrate_AtChat_Connection : Evergreen.V62.AtChat.Connection -> Evergreen.V63.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V62.AtChat.Disconnected w3_x0 ->
            Evergreen.V63.AtChat.Disconnected w3_x0

        Evergreen.V62.AtChat.WaitingForId ->
            Evergreen.V63.AtChat.WaitingForId

        Evergreen.V62.AtChat.Connecting ->
            Evergreen.V63.AtChat.Connecting

        Evergreen.V62.AtChat.Connected ->
            Evergreen.V63.AtChat.Connected

        Evergreen.V62.AtChat.Outdated w3_x0 ->
            Evergreen.V63.AtChat.Outdated w3_x0


migrate_AtChat_Content : Evergreen.V62.AtChat.Content -> Evergreen.V63.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_PictureState : Evergreen.V62.AtChat.PictureState -> Evergreen.V63.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V62.AtChat.PictureLoading ->
            Evergreen.V63.AtChat.PictureLoading

        Evergreen.V62.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V63.AtChat.PictureLoaded w3_x0

        Evergreen.V62.AtChat.PictureFailed ->
            Evergreen.V63.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V62.AtChat.State -> Evergreen.V63.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V62.AtChat.CheckingLogin ->
            Evergreen.V63.AtChat.CheckingLogin

        Evergreen.V62.AtChat.LoginForm w3_x0 ->
            Evergreen.V63.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V62.AtChat.LoggedIn w3_x0 ->
            Evergreen.V63.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_Audio_Source : Evergreen.V61.Audio.Source -> Evergreen.V63.Audio.Source
migrate_Audio_Source old =
    case old of
        Evergreen.V61.Audio.Source w3_x0 ->
            Evergreen.V63.Audio.Source (migrate_Audio_SourceContents w3_x0)


migrate_Blogs_Blog : Evergreen.V61.Blogs.Blog -> Evergreen.V63.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = migrate_Blogs_Types_Source old.source
    }


migrate_Blogs_BlogState : Evergreen.V61.Blogs.BlogState -> Evergreen.V63.Blogs.BlogState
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


migrate_Blogs_Page : Evergreen.V61.Blogs.Page -> Evergreen.V63.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V61.Blogs.BlogsPage ->
            Evergreen.V63.Blogs.BlogsPage

        Evergreen.V61.Blogs.SearchPage ->
            Evergreen.V63.Blogs.SearchPage

        Evergreen.V61.Blogs.PostsPage ->
            Evergreen.V63.Blogs.PostsPage

        Evergreen.V61.Blogs.PostPage ->
            Evergreen.V63.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V61.Blogs.PostState -> Evergreen.V63.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = migrate_Blogs_Types_Source old.source
    , key = old.key
    , post = Maybe.map migrate_Blogs_Types_Post old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Blogs_SearchState : Evergreen.V61.Blogs.SearchState -> Evergreen.V63.Blogs.SearchState
migrate_Blogs_SearchState old =
    { number = old.number
    , query = old.query
    , substack = migrate_Blogs_SearchPart old.substack
    , medium = migrate_Blogs_SearchPart old.medium
    }


migrate_Bluesky_PictureEntry : Evergreen.V58.Bluesky.PictureEntry -> Evergreen.V63.Bluesky.PictureEntry
migrate_Bluesky_PictureEntry old =
    { number = old.number
    , state = migrate_Bluesky_PictureState old.state
    }


migrate_Bluesky_Visit : Evergreen.V58.Bluesky.Visit -> Evergreen.V63.Bluesky.Visit
migrate_Bluesky_Visit old =
    { number = old.number
    , screen = migrate_Bluesky_Api_Screen old.screen
    , profile = Maybe.map migrate_Bluesky_Api_Profile old.profile
    , entries = List.map migrate_Bluesky_Api_Entry old.entries
    , cursor = old.cursor
    , waiting = migrate_Bluesky_Waiting old.waiting
    , profileWaiting = old.profileWaiting
    , error = old.error
    }


migrate_Calendar_Link : Evergreen.V61.Calendar.Link -> Evergreen.V63.Calendar.Link
migrate_Calendar_Link old =
    { id = Evergreen.V63.Calendar.LinkId.LinkId old.id

    {- was Int, is Calendar.LinkId.LinkId -}
    , url = old.url
    , calendar = old.calendar
    , problem = old.problem
    }


migrate_Chess_Connection : Evergreen.V59.Chess.Connection -> Evergreen.V63.Chess.Connection
migrate_Chess_Connection old =
    { id = Evergreen.V63.Effect.TlsId old.id

    {- was String, is Effect.TlsId -}
    , request = old.request
    , response = old.response
    , heardAt = old.heardAt
    }


migrate_Chess_Game : Evergreen.V59.Chess.Game -> Evergreen.V63.Chess.Game
migrate_Chess_Game old =
    { id = Evergreen.V63.Chess.GameId.GameId old.id

    {- was String, is Chess.GameId.GameId -}
    , connection = Maybe.map migrate_Chess_Connection old.connection
    , full = Maybe.map migrate_Chess_Api_GameFull old.full
    , state = Maybe.map migrate_Chess_Api_GameState old.state
    , stateAt = old.stateAt
    , position = old.position
    , plays = List.map migrate_Chess_History_Play old.plays
    , selected = old.selected
    , promoting = old.promoting
    , sounds = old.sounds
    , pending = old.pending
    , premove = old.premove
    , gone = old.gone
    , confirmResign = old.confirmResign
    }


migrate_Chess_Waiting : Evergreen.V59.Chess.Waiting -> Evergreen.V63.Chess.Waiting
migrate_Chess_Waiting old =
    { description = old.description
    , connection = migrate_Chess_Connection old.connection
    }


migrate_Chess_Api_Account : Evergreen.V59.Chess.Api.Account -> Evergreen.V63.Chess.Api.Account
migrate_Chess_Api_Account old =
    { id = Evergreen.V63.Chess.UserId.UserId old.id

    {- was String, is Chess.UserId.UserId -}
    , username = old.username
    }


migrate_Chess_Api_Challenge : Evergreen.V59.Chess.Api.Challenge -> Evergreen.V63.Chess.Api.Challenge
migrate_Chess_Api_Challenge old =
    { id = Evergreen.V63.Chess.GameId.GameId old.id

    {- was String, is Chess.GameId.GameId -}
    , challengerId = Evergreen.V63.Chess.UserId.UserId old.challengerId

    {- was String, is Chess.UserId.UserId -}
    , challenger = old.challenger
    , rating = old.rating
    , time = old.time
    , rated = old.rated
    , variant = old.variant
    , board = old.board
    }


migrate_Chess_Api_GameSummary : Evergreen.V59.Chess.Api.GameSummary -> Evergreen.V63.Chess.Api.GameSummary
migrate_Chess_Api_GameSummary old =
    { id = Evergreen.V63.Chess.GameId.GameId old.id

    {- was String, is Chess.GameId.GameId -}
    , opponent = old.opponent
    , isMyTurn = old.isMyTurn
    , speed = old.speed
    }


migrate_Chess_Computer_Model : Evergreen.V59.Chess.Computer.Model -> Evergreen.V63.Chess.Computer.Model
migrate_Chess_Computer_Model old =
    { level = old.level
    , side = old.side
    , minutesTyped = old.minutesTyped
    , incrementTyped = old.incrementTyped
    , wraps = old.wraps
    , settingUp = old.settingUp
    , game = Maybe.map migrate_Chess_Computer_Game old.game
    , jobCount = old.jobCount
    }


migrate_Chess_History_Browsing : Evergreen.V59.Chess.History.Browsing -> Evergreen.V63.Chess.History.Browsing
migrate_Chess_History_Browsing old =
    { id = Evergreen.V63.Chess.GameId.GameId old.id

    {- was String, is Chess.GameId.GameId -}
    , moves = old.moves
    }


migrate_Code_Types_Actions : Evergreen.V60.Code.Types.Actions -> Evergreen.V63.Code.Types.Actions
migrate_Code_Types_Actions old =
    { module_ = old.module_
    , declaration = old.declaration
    , unannotated = old.unannotated
    , step = migrate_Code_Types_ActionsStep old.step
    }


migrate_Code_Types_BuildStatus : Evergreen.V60.Code.Types.BuildStatus -> Evergreen.V63.Code.Types.BuildStatus
migrate_Code_Types_BuildStatus old =
    case old of
        Evergreen.V60.Code.Types.BuildRunning w3_x0 ->
            Evergreen.V63.Code.Types.BuildRunning w3_x0

        Evergreen.V60.Code.Types.BuildFailed w3_x0 w3_x1 ->
            Evergreen.V63.Code.Types.BuildFailed w3_x0 w3_x1

        Evergreen.V60.Code.Types.Built w3_x0 ->
            Evergreen.V63.Code.Types.Built w3_x0


migrate_Code_Types_Git : Evergreen.V60.Code.Types.Git -> Evergreen.V63.Code.Types.Git
migrate_Code_Types_Git old =
    { status = migrate_Code_Types_GitStatus old.status
    , requests = old.requests
    }


migrate_Code_Types_Head : Evergreen.V60.Code.Types.Head -> Evergreen.V63.Code.Types.Head
migrate_Code_Types_Head old =
    { commit = Evergreen.V63.Git.CommitHash.CommitHash old.commit

    {- was String, is Git.CommitHash.CommitHash -}
    , branch = old.branch
    , files = old.files
    }


migrate_Code_Types_Place : Evergreen.V60.Code.Types.Place -> Evergreen.V63.Code.Types.Place
migrate_Code_Types_Place old =
    { module_ = old.module_
    , position = old.position
    , line = old.line
    }


migrate_Code_Types_Stash : Evergreen.V60.Code.Types.Stash -> Evergreen.V63.Code.Types.Stash
migrate_Code_Types_Stash old =
    { id = Evergreen.V63.Code.StashId.StashId old.id

    {- was Int, is Code.StashId.StashId -}
    , commit = Evergreen.V63.Git.CommitHash.CommitHash old.commit

    {- was String, is Git.CommitHash.CommitHash -}
    , branch = old.branch
    , saved = old.saved
    , removed = old.removed
    , base = old.base
    , baseKnown = old.baseKnown
    , reason = old.reason
    }


migrate_Code_Types_UsageList : Evergreen.V60.Code.Types.UsageList -> Evergreen.V63.Code.Types.UsageList
migrate_Code_Types_UsageList old =
    { module_ = old.module_
    , name = old.name
    , found = old.found
    }


migrate_CodeEditor_History : Evergreen.V60.CodeEditor.History -> Evergreen.V63.CodeEditor.History
migrate_CodeEditor_History old =
    { text = old.text
    , undoHistory = List.map migrate_CodeEditor_Step old.undoHistory
    , redoHistory = List.map migrate_CodeEditor_Step old.redoHistory
    , revision = old.revision
    , nextRevision = old.nextRevision
    }


migrate_Email_Account : Evergreen.V56.Email.Account -> Evergreen.V63.Email.Account
migrate_Email_Account old =
    { server = old.server
    , address = old.address
    , password = old.password
    }


migrate_Email_Page : Evergreen.V56.Email.Page -> Evergreen.V63.Email.Page
migrate_Email_Page old =
    case old of
        Evergreen.V56.Email.InboxPage ->
            Evergreen.V63.Email.InboxPage

        Evergreen.V56.Email.MessagePage w3_x0 ->
            Evergreen.V63.Email.MessagePage
                ((\w3_r1 ->
                    { uid = Evergreen.V63.Email.Uid.Uid w3_r1.uid

                    {- was Int, is Email.Uid.Uid -}
                    , failed = w3_r1.failed
                    }
                 )
                    w3_x0
                )


migrate_Email_Session : Evergreen.V56.Email.Session -> Evergreen.V63.Email.Session
migrate_Email_Session old =
    { id = Evergreen.V63.Effect.TlsId old.id

    {- was String, is Effect.TlsId -}
    , job = migrate_Email_Job old.job
    , stage = migrate_Email_Stage old.stage
    , buffer = old.buffer
    , exists = old.exists
    , results = List.map migrate_Email_Imap_Fetched old.results
    , startedAt = old.startedAt
    }


migrate_Email_Summary : Evergreen.V56.Email.Summary -> Evergreen.V63.Email.Summary
migrate_Email_Summary old =
    { uid = Evergreen.V63.Email.Uid.Uid old.uid

    {- was Int, is Email.Uid.Uid -}
    , from = old.from
    , subject = old.subject
    , date = old.date
    , seen = old.seen
    }


migrate_GameBoy_Catalogue : Evergreen.V61.GameBoy.Catalogue -> Evergreen.V63.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V61.GameBoy.NotLoaded ->
            Evergreen.V63.GameBoy.NotLoaded

        Evergreen.V61.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V63.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V61.GameBoy.Loaded w3_x0 ->
            Evergreen.V63.GameBoy.Loaded w3_x0

        Evergreen.V61.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V63.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V61.GameBoy.Download -> Evergreen.V63.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V61.GameBoy.Game -> Evergreen.V63.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    }


migrate_GameBoy_Notice : Evergreen.V61.GameBoy.Notice -> Evergreen.V63.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V61.GameBoy.NoNotice ->
            Evergreen.V63.GameBoy.NoNotice

        Evergreen.V61.GameBoy.Problem w3_x0 ->
            Evergreen.V63.GameBoy.Problem w3_x0

        Evergreen.V61.GameBoy.Downloaded w3_x0 ->
            Evergreen.V63.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V61.GameBoy.PictureEntry -> Evergreen.V63.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V61.GameBoy.Playing -> Evergreen.V63.GameBoy.Playing
migrate_GameBoy_Playing old =
    { game = migrate_GameBoy_Game old.game
    , machine = migrate_GameBoy_Machine old.machine
    , isPaused = old.isPaused
    , screen = Maybe.map migrate_GameBoy_Picture old.screen
    , cyclesLeft = old.cyclesLeft
    , samples = old.samples
    , sounds = List.map migrate_GameBoy_SoundChunk old.sounds
    }


migrate_GameBoy_Search : Evergreen.V61.GameBoy.Search -> Evergreen.V63.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_Git_Types_Checkout : Evergreen.V59.Git.Types.Checkout -> Evergreen.V63.Git.Types.Checkout
migrate_Git_Types_Checkout old =
    { sha = Evergreen.V63.Git.CommitHash.CommitHash old.sha

    {- was String, is Git.CommitHash.CommitHash -}
    , generation = old.generation
    , todo = old.todo
    , waiting = old.waiting
    , files = old.files
    , error = old.error
    , forStash = Maybe.map Evergreen.V63.Code.StashId.StashId old.forStash
    }


migrate_Git_Types_Commit : Evergreen.V59.Git.Types.Commit -> Evergreen.V63.Git.Types.Commit
migrate_Git_Types_Commit old =
    { sha = Evergreen.V63.Git.CommitHash.CommitHash old.sha

    {- was String, is Git.CommitHash.CommitHash -}
    , parents = List.map Evergreen.V63.Git.CommitHash.CommitHash old.parents
    , subject = old.subject
    , description = old.description
    , author = old.author
    , time = old.time
    }


migrate_Git_Types_Detail : Evergreen.V59.Git.Types.Detail -> Evergreen.V63.Git.Types.Detail
migrate_Git_Types_Detail old =
    case old of
        Evergreen.V59.Git.Types.DetailLoading ->
            Evergreen.V63.Git.Types.DetailLoading

        Evergreen.V59.Git.Types.DetailFailed w3_x0 ->
            Evergreen.V63.Git.Types.DetailFailed w3_x0

        Evergreen.V59.Git.Types.DetailFiles w3_x0 ->
            Evergreen.V63.Git.Types.DetailFiles (List.map migrate_Git_Types_FileChange w3_x0)


migrate_Git_Types_Head : Evergreen.V59.Git.Types.Head -> Evergreen.V63.Git.Types.Head
migrate_Git_Types_Head old =
    { name = old.name
    , sha = Evergreen.V63.Git.CommitHash.CommitHash old.sha

    {- was String, is Git.CommitHash.CommitHash -}
    }


migrate_HackerNews_CommentsState : Evergreen.V56.HackerNews.CommentsState -> Evergreen.V63.HackerNews.CommentsState
migrate_HackerNews_CommentsState old =
    case old of
        Evergreen.V56.HackerNews.CommentsLoading ->
            Evergreen.V63.HackerNews.CommentsLoading

        Evergreen.V56.HackerNews.CommentsLoaded w3_x0 ->
            Evergreen.V63.HackerNews.CommentsLoaded (migrate_HackerNews_PostPage w3_x0)

        Evergreen.V56.HackerNews.CommentsLoadFailed w3_x0 ->
            Evergreen.V63.HackerNews.CommentsLoadFailed (migrate_Effect_HttpError w3_x0)


migrate_HackerNews_HackerNewsState :
    Evergreen.V56.HackerNews.HackerNewsState
    -> Evergreen.V63.HackerNews.HackerNewsState
migrate_HackerNews_HackerNewsState old =
    case old of
        Evergreen.V56.HackerNews.NotLoading ->
            Evergreen.V63.HackerNews.NotLoading

        Evergreen.V56.HackerNews.Loading w3_x0 ->
            Evergreen.V63.HackerNews.Loading w3_x0

        Evergreen.V56.HackerNews.Loaded w3_x0 ->
            Evergreen.V63.HackerNews.Loaded w3_x0

        Evergreen.V56.HackerNews.LoadFailed w3_x0 w3_x1 ->
            Evergreen.V63.HackerNews.LoadFailed (migrate_Effect_HttpError w3_x0) w3_x1


migrate_HackerNews_MorePosts : Evergreen.V56.HackerNews.MorePosts -> Evergreen.V63.HackerNews.MorePosts
migrate_HackerNews_MorePosts old =
    { pages = old.pages
    , state = migrate_HackerNews_MorePostsState old.state
    }


migrate_HackerNews_Page : Evergreen.V56.HackerNews.Page -> Evergreen.V63.HackerNews.Page
migrate_HackerNews_Page old =
    case old of
        Evergreen.V56.HackerNews.PostsPage ->
            Evergreen.V63.HackerNews.PostsPage

        Evergreen.V56.HackerNews.CommentsPage w3_x0 w3_x1 ->
            Evergreen.V63.HackerNews.CommentsPage w3_x0 w3_x1


migrate_Ui_ScreenRecording : Evergreen.V60.Ui.ScreenRecording -> Evergreen.V63.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V60.Ui.Screenshot -> Evergreen.V63.Ui.Screenshot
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


migrate_MediaViewer_Videos_Video : Evergreen.V61.MediaViewer.Videos.Video -> Evergreen.V63.MediaViewer.Videos.Video
migrate_MediaViewer_Videos_Video old =
    { title = old.title
    , url = old.url
    , file = migrate_VideoFile_VideoFile old.file
    }


migrate_MediaViewer_Videos_Model : Evergreen.V61.MediaViewer.Videos.Model -> Evergreen.V63.MediaViewer.Videos.Model
migrate_MediaViewer_Videos_Model old =
    { isOpen = old.isOpen
    , address = old.address
    , downloads = List.map migrate_MediaViewer_Videos_Download old.downloads
    , requests = old.requests
    , error = old.error
    }


migrate_Music_Download : Evergreen.V61.Music.Download -> Evergreen.V63.Music.Download
migrate_Music_Download old =
    { number = old.number
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    }


migrate_Music_Playback : Evergreen.V61.Music.Playback -> Evergreen.V63.Music.Playback
migrate_Music_Playback old =
    { from = Evergreen.V63.Music.SongId.SongId old.from

    {- was Int, is Music.SongId.SongId -}
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , since = old.since
    }


migrate_Music_Screen : Evergreen.V61.Music.Screen -> Evergreen.V63.Music.Screen
migrate_Music_Screen old =
    case old of
        Evergreen.V61.Music.LibraryScreen ->
            Evergreen.V63.Music.LibraryScreen

        Evergreen.V61.Music.FindScreen ->
            Evergreen.V63.Music.FindScreen


migrate_Music_Song : Evergreen.V61.Music.Song -> Evergreen.V63.Music.Song
migrate_Music_Song old =
    { id = Evergreen.V63.Music.SongId.SongId old.id

    {- was Int, is Music.SongId.SongId -}
    , title = old.title
    , artist = old.artist
    , licence = old.licence
    , url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    }


migrate_Effect_HttpError : Evergreen.V56.Effect.HttpError -> Evergreen.V63.Effect.HttpError
migrate_Effect_HttpError old =
    case old of
        Evergreen.V56.Effect.BadUrl w3_x0 ->
            Evergreen.V63.Effect.BadUrl w3_x0

        Evergreen.V56.Effect.Timeout ->
            Evergreen.V63.Effect.Timeout

        Evergreen.V56.Effect.NetworkError w3_x0 ->
            Evergreen.V63.Effect.NetworkError w3_x0

        Evergreen.V56.Effect.Interrupted ->
            Evergreen.V63.Effect.Interrupted

        Evergreen.V56.Effect.BadBody w3_x0 ->
            Evergreen.V63.Effect.BadBody w3_x0

        Evergreen.V56.Effect.FailedToDecodeBody w3_x0 ->
            Evergreen.V63.Effect.FailedToDecodeBody w3_x0


migrate_News_Types_Day : Evergreen.V56.News.Types.Day -> Evergreen.V63.News.Types.Day
migrate_News_Types_Day old =
    { date = old.date
    , topics = List.map migrate_News_Types_Topic old.topics
    }


migrate_Paint_Canvas : Evergreen.V60.Paint.Canvas -> Evergreen.V63.Paint.Canvas
migrate_Paint_Canvas old =
    { across = old.across
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V60.Paint.Saved -> Evergreen.V63.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V60.Paint.Stroke -> Evergreen.V63.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_PictureZoom_Zoom : Evergreen.V62.PictureZoom.Zoom -> Evergreen.V63.PictureZoom.Zoom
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


migrate_Reddit_PictureEntry : Evergreen.V57.Reddit.PictureEntry -> Evergreen.V63.Reddit.PictureEntry
migrate_Reddit_PictureEntry old =
    { number = old.number
    , state = migrate_Reddit_PictureState old.state
    }


migrate_Reddit_Visit : Evergreen.V57.Reddit.Visit -> Evergreen.V63.Reddit.Visit
migrate_Reddit_Visit old =
    { number = old.number
    , screen = migrate_Reddit_Api_Screen old.screen
    , posts = List.map migrate_Reddit_Api_Post old.posts
    , comments = List.map migrate_Reddit_Api_CommentRow old.comments
    , folded = SeqSet.empty
    , after = old.after
    , waiting = migrate_Reddit_Waiting old.waiting
    , error = old.error
    }


migrate_Replay_Stepper_Stepper : Evergreen.V61.Replay.Stepper.Stepper -> Evergreen.V63.Replay.Stepper.Stepper
migrate_Replay_Stepper_Stepper old =
    Evergreen.V63.Replay.Stepper.empty


migrate_Syncthing_Device : Evergreen.V56.Syncthing.Device -> Evergreen.V63.Syncthing.Device
migrate_Syncthing_Device old =
    { name = old.name
    , address = migrate_Syncthing_Address old.address
    , link = migrate_Syncthing_Link old.link
    , retryAt = old.retryAt
    , problem = old.problem
    , known = old.known
    , offers = SeqDict.empty
    }


migrate_Syncthing_Download : Evergreen.V56.Syncthing.Download -> Evergreen.V63.Syncthing.Download
migrate_Syncthing_Download old =
    { folder = Evergreen.V63.Syncthing.FolderId.FolderId old.folder

    {- was String, is Syncthing.FolderId.FolderId -}
    , path = old.path
    , device = Evergreen.V63.Syncthing.DeviceId.DeviceId old.device

    {- was String, is Syncthing.DeviceId.DeviceId -}
    , version = migrate_Syncthing_Protocol_Version old.version
    , left = List.map migrate_Syncthing_Protocol_Block old.left
    , pending = SeqDict.empty
    , got = old.got
    }


migrate_Syncthing_Identity : Evergreen.V56.Syncthing.Identity -> Evergreen.V63.Syncthing.Identity
migrate_Syncthing_Identity old =
    { certificate = old.certificate
    , key = old.key
    , id = Evergreen.V63.Syncthing.DeviceId.DeviceId old.id

    {- was String, is Syncthing.DeviceId.DeviceId -}
    }


migrate_Syncthing_Opening : Evergreen.V56.Syncthing.Opening -> Evergreen.V63.Syncthing.Opening
migrate_Syncthing_Opening old =
    { connection = Evergreen.V63.Effect.TlsId old.connection

    {- was String, is Effect.TlsId -}
    , address = migrate_Syncthing_Address old.address
    , since = old.since
    }


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V60.Ui.UiState old_id -> Evergreen.V63.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V60.Ui.UiState w3_x0 ->
            Evergreen.V63.Ui.UiState
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )


migrate_AtChat_Types_UiId : Evergreen.V62.AtChat.Types.UiId -> Evergreen.V63.AtChat.Types.UiId
migrate_AtChat_Types_UiId old =
    case old of
        Evergreen.V62.AtChat.Types.EmailInput ->
            Evergreen.V63.AtChat.Types.EmailInput

        Evergreen.V62.AtChat.Types.CodeInput ->
            Evergreen.V63.AtChat.Types.CodeInput

        Evergreen.V62.AtChat.Types.NameInput ->
            Evergreen.V63.AtChat.Types.NameInput

        Evergreen.V62.AtChat.Types.SubmitButton ->
            Evergreen.V63.AtChat.Types.SubmitButton

        Evergreen.V62.AtChat.Types.StartOverButton ->
            Evergreen.V63.AtChat.Types.StartOverButton

        Evergreen.V62.AtChat.Types.ChannelButton w3_x0 w3_x1 ->
            Evergreen.V63.AtChat.Types.ChannelButton w3_x0 w3_x1

        Evergreen.V62.AtChat.Types.DmButton w3_x0 ->
            Evergreen.V63.AtChat.Types.DmButton w3_x0

        Evergreen.V62.AtChat.Types.BackButton ->
            Evergreen.V63.AtChat.Types.BackButton

        Evergreen.V62.AtChat.Types.OlderMessagesButton ->
            Evergreen.V63.AtChat.Types.OlderMessagesButton

        Evergreen.V62.AtChat.Types.MessageInput ->
            Evergreen.V63.AtChat.Types.MessageInput

        Evergreen.V62.AtChat.Types.SendButton ->
            Evergreen.V63.AtChat.Types.SendButton

        Evergreen.V62.AtChat.Types.CancelButton ->
            Evergreen.V63.AtChat.Types.CancelButton

        Evergreen.V62.AtChat.Types.SidebarViewport ->
            Evergreen.V63.AtChat.Types.SidebarViewport

        Evergreen.V62.AtChat.Types.MessagesViewport ->
            Evergreen.V63.AtChat.Types.MessagesViewport

        Evergreen.V62.AtChat.Types.MessageLink ->
            Evergreen.V63.AtChat.Types.MessagesViewport

        {- MessageLink's arguments changed in version 63 -}
        Evergreen.V62.AtChat.Types.MessageButton w3_x0 ->
            Evergreen.V63.AtChat.Types.MessagesViewport

        {- MessageButton is gone in version 63 -}
        Evergreen.V62.AtChat.Types.ReplyButton ->
            Evergreen.V63.AtChat.Types.MessagesViewport

        {- ReplyButton's arguments changed in version 63 -}
        Evergreen.V62.AtChat.Types.ThreadButton w3_x0 ->
            Evergreen.V63.AtChat.Types.ThreadButton w3_x0

        Evergreen.V62.AtChat.Types.EditButton ->
            Evergreen.V63.AtChat.Types.MessagesViewport

        {- EditButton's arguments changed in version 63 -}
        Evergreen.V62.AtChat.Types.DeleteButton ->
            Evergreen.V63.AtChat.Types.MessagesViewport

        {- DeleteButton's arguments changed in version 63 -}
        Evergreen.V62.AtChat.Types.QuickReaction w3_x0 ->
            Evergreen.V63.AtChat.Types.MessagesViewport

        {- QuickReaction's arguments changed in version 63 -}
        Evergreen.V62.AtChat.Types.ReactionButton w3_x0 w3_x1 ->
            Evergreen.V63.AtChat.Types.ReactionButton w3_x0 w3_x1

        Evergreen.V62.AtChat.Types.PictureButton w3_x0 w3_x1 ->
            Evergreen.V63.AtChat.Types.PictureButton w3_x0 w3_x1

        Evergreen.V62.AtChat.Types.SearchInput ->
            Evergreen.V63.AtChat.Types.SearchInput

        Evergreen.V62.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2 ->
            Evergreen.V63.AtChat.Types.ThreadListButton w3_x0 w3_x1 w3_x2

        Evergreen.V62.AtChat.Types.DmThreadListButton w3_x0 w3_x1 ->
            Evergreen.V63.AtChat.Types.DmThreadListButton w3_x0 w3_x1

        Evergreen.V62.AtChat.Types.PrivateKeyInput ->
            Evergreen.V63.AtChat.Types.PrivateKeyInput

        Evergreen.V62.AtChat.Types.PrivateKeyButton ->
            Evergreen.V63.AtChat.Types.PrivateKeyButton

        Evergreen.V62.AtChat.Types.AcceptE2eeButton ->
            Evergreen.V63.AtChat.Types.AcceptE2eeButton

        Evergreen.V62.AtChat.Types.DeclineE2eeButton ->
            Evergreen.V63.AtChat.Types.DeclineE2eeButton

        Evergreen.V62.AtChat.Types.CancelE2eeButton ->
            Evergreen.V63.AtChat.Types.CancelE2eeButton

        Evergreen.V62.AtChat.Types.RequestE2eeButton ->
            Evergreen.V63.AtChat.Types.RequestE2eeButton

        Evergreen.V62.AtChat.Types.AttachButton ->
            Evergreen.V63.AtChat.Types.AttachButton

        Evergreen.V62.AtChat.Types.RemoveAttachmentButton w3_x0 ->
            Evergreen.V63.AtChat.Types.RemoveAttachmentButton w3_x0

        Evergreen.V62.AtChat.Types.CallButton ->
            Evergreen.V63.AtChat.Types.CallButton


migrate_Blogs_Types_UiId : Evergreen.V57.Blogs.Types.UiId -> Evergreen.V63.Blogs.Types.UiId
migrate_Blogs_Types_UiId old =
    case old of
        Evergreen.V57.Blogs.Types.AddressInput ->
            Evergreen.V63.Blogs.Types.AddressInput

        Evergreen.V57.Blogs.Types.GoButton ->
            Evergreen.V63.Blogs.Types.GoButton

        Evergreen.V57.Blogs.Types.BlogsButton ->
            Evergreen.V63.Blogs.Types.BlogsButton

        Evergreen.V57.Blogs.Types.PostsButton ->
            Evergreen.V63.Blogs.Types.PostsButton

        Evergreen.V57.Blogs.Types.RefreshButton ->
            Evergreen.V63.Blogs.Types.RefreshButton

        Evergreen.V57.Blogs.Types.MorePostsButton ->
            Evergreen.V63.Blogs.Types.MorePostsButton

        Evergreen.V57.Blogs.Types.SavedBlogButton w3_x0 ->
            Evergreen.V63.Blogs.Types.SavedBlogButton w3_x0

        Evergreen.V57.Blogs.Types.RemoveBlogButton w3_x0 ->
            Evergreen.V63.Blogs.Types.RemoveBlogButton w3_x0

        Evergreen.V57.Blogs.Types.SavedFavoriteButton w3_x0 ->
            Evergreen.V63.Blogs.Types.SavedFavoriteButton w3_x0

        Evergreen.V57.Blogs.Types.FavoriteButton w3_x0 ->
            Evergreen.V63.Blogs.Types.FavoriteButton w3_x0

        Evergreen.V57.Blogs.Types.UnfavoriteButton w3_x0 ->
            Evergreen.V63.Blogs.Types.UnfavoriteButton w3_x0

        Evergreen.V57.Blogs.Types.ShownFavoriteButton ->
            Evergreen.V63.Blogs.Types.ShownFavoriteButton

        Evergreen.V57.Blogs.Types.FoundButton w3_x0 w3_x1 ->
            Evergreen.V63.Blogs.Types.FoundButton (migrate_Blogs_Types_Site w3_x0) w3_x1

        Evergreen.V57.Blogs.Types.FoundFavoriteButton w3_x0 w3_x1 ->
            Evergreen.V63.Blogs.Types.FoundFavoriteButton (migrate_Blogs_Types_Site w3_x0) w3_x1

        Evergreen.V57.Blogs.Types.SearchButton ->
            Evergreen.V63.Blogs.Types.SearchButton

        Evergreen.V57.Blogs.Types.PostButton w3_x0 ->
            Evergreen.V63.Blogs.Types.PostButton w3_x0

        Evergreen.V57.Blogs.Types.CommentToggle w3_x0 ->
            Evergreen.V63.Blogs.Types.CommentToggle w3_x0

        Evergreen.V57.Blogs.Types.Link ->
            Evergreen.V63.Blogs.Types.Link

        Evergreen.V57.Blogs.Types.BlogsViewport ->
            Evergreen.V63.Blogs.Types.BlogsViewport

        Evergreen.V57.Blogs.Types.SearchViewport w3_x0 ->
            Evergreen.V63.Blogs.Types.SearchViewport w3_x0

        Evergreen.V57.Blogs.Types.PostsViewport w3_x0 ->
            Evergreen.V63.Blogs.Types.PostsViewport w3_x0

        Evergreen.V57.Blogs.Types.PostViewport w3_x0 ->
            Evergreen.V63.Blogs.Types.PostViewport w3_x0


migrate_Bluesky_Types_UiId : Evergreen.V58.Bluesky.Types.UiId -> Evergreen.V63.Bluesky.Types.UiId
migrate_Bluesky_Types_UiId old =
    case old of
        Evergreen.V58.Bluesky.Types.HandleInput ->
            Evergreen.V63.Bluesky.Types.HandleInput

        Evergreen.V58.Bluesky.Types.GoButton ->
            Evergreen.V63.Bluesky.Types.GoButton

        Evergreen.V58.Bluesky.Types.BackButton ->
            Evergreen.V63.Bluesky.Types.BackButton

        Evergreen.V58.Bluesky.Types.ForwardButton ->
            Evergreen.V63.Bluesky.Types.ForwardButton

        Evergreen.V58.Bluesky.Types.HideRepostsButton ->
            Evergreen.V63.Bluesky.Types.HideRepostsButton

        Evergreen.V58.Bluesky.Types.PopularButton ->
            Evergreen.V63.Bluesky.Types.PopularButton

        Evergreen.V58.Bluesky.Types.RefreshButton ->
            Evergreen.V63.Bluesky.Types.RefreshButton

        Evergreen.V58.Bluesky.Types.MoreButton ->
            Evergreen.V63.Bluesky.Types.MoreButton

        Evergreen.V58.Bluesky.Types.PostsViewport w3_x0 ->
            Evergreen.V63.Bluesky.Types.PostsViewport w3_x0

        Evergreen.V58.Bluesky.Types.AuthorButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.AuthorButton w3_x0

        Evergreen.V58.Bluesky.Types.ThreadButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.ThreadButton w3_x0

        Evergreen.V58.Bluesky.Types.QuoteButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.QuoteButton w3_x0

        Evergreen.V58.Bluesky.Types.OptionsButton ->
            Evergreen.V63.Bluesky.Types.OptionsButton

        Evergreen.V58.Bluesky.Types.OptionsViewport ->
            Evergreen.V63.Bluesky.Types.OptionsViewport

        Evergreen.V58.Bluesky.Types.AllowAdultButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.AllowAdultButton w3_x0

        Evergreen.V58.Bluesky.Types.ShowAccountButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.ShowAccountButton w3_x0

        Evergreen.V58.Bluesky.Types.ShowQuotedButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.ShowQuotedButton w3_x0

        Evergreen.V58.Bluesky.Types.ProfileAllowAdultButton ->
            Evergreen.V63.Bluesky.Types.ProfileAllowAdultButton

        Evergreen.V58.Bluesky.Types.ProfileShowButton ->
            Evergreen.V63.Bluesky.Types.ProfileShowButton

        Evergreen.V58.Bluesky.Types.RemoveAdultButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.ProfileShowButton

        Evergreen.V58.Bluesky.Types.RemoveShownButton w3_x0 ->
            Evergreen.V63.Bluesky.Types.ProfileShowButton

        Evergreen.V58.Bluesky.Types.PostLink ->
            Evergreen.V63.Bluesky.Types.PostLink


migrate_Calendar_Types_UiId : Evergreen.V61.Calendar.Types.UiId -> Evergreen.V63.Calendar.Types.UiId
migrate_Calendar_Types_UiId old =
    case old of
        Evergreen.V61.Calendar.Types.PreviousMonthButton ->
            Evergreen.V63.Calendar.Types.PreviousMonthButton

        Evergreen.V61.Calendar.Types.NextMonthButton ->
            Evergreen.V63.Calendar.Types.NextMonthButton

        Evergreen.V61.Calendar.Types.TodayButton ->
            Evergreen.V63.Calendar.Types.TodayButton

        Evergreen.V61.Calendar.Types.DayButton w3_x0 ->
            Evergreen.V63.Calendar.Types.DayButton w3_x0

        Evergreen.V61.Calendar.Types.EventInput ->
            Evergreen.V63.Calendar.Types.EventInput

        Evergreen.V61.Calendar.Types.AddEventButton ->
            Evergreen.V63.Calendar.Types.AddEventButton

        Evergreen.V61.Calendar.Types.DeleteEventButton w3_x0 ->
            Evergreen.V63.Calendar.Types.DeleteEventButton w3_x0

        Evergreen.V61.Calendar.Types.EventsViewport ->
            Evergreen.V63.Calendar.Types.EventsViewport

        Evergreen.V61.Calendar.Types.LinkInput ->
            Evergreen.V63.Calendar.Types.LinkInput

        Evergreen.V61.Calendar.Types.AddLinkButton ->
            Evergreen.V63.Calendar.Types.AddLinkButton

        Evergreen.V61.Calendar.Types.RemoveLinkButton w3_x0 ->
            Evergreen.V63.Calendar.Types.AddLinkButton

        Evergreen.V61.Calendar.Types.LinksViewport ->
            Evergreen.V63.Calendar.Types.LinksViewport


migrate_Chess_Types_UiId : Evergreen.V59.Chess.Types.UiId -> Evergreen.V63.Chess.Types.UiId
migrate_Chess_Types_UiId old =
    case old of
        Evergreen.V59.Chess.Types.Panel ->
            Evergreen.V63.Chess.Types.Panel

        Evergreen.V59.Chess.Types.TokenBox ->
            Evergreen.V63.Chess.Types.TokenBox

        Evergreen.V59.Chess.Types.LogIn ->
            Evergreen.V63.Chess.Types.LogIn

        Evergreen.V59.Chess.Types.LogOut ->
            Evergreen.V63.Chess.Types.LogOut

        Evergreen.V59.Chess.Types.ChooseTime w3_x0 ->
            Evergreen.V63.Chess.Types.ChooseTime w3_x0

        Evergreen.V59.Chess.Types.ToggleRated ->
            Evergreen.V63.Chess.Types.ToggleRated

        Evergreen.V59.Chess.Types.FindOpponent ->
            Evergreen.V63.Chess.Types.FindOpponent

        Evergreen.V59.Chess.Types.ChallengeBox ->
            Evergreen.V63.Chess.Types.ChallengeBox

        Evergreen.V59.Chess.Types.SendChallenge ->
            Evergreen.V63.Chess.Types.SendChallenge

        Evergreen.V59.Chess.Types.CancelWaiting ->
            Evergreen.V63.Chess.Types.CancelWaiting

        Evergreen.V59.Chess.Types.AcceptChallenge w3_x0 ->
            Evergreen.V63.Chess.Types.CancelWaiting

        Evergreen.V59.Chess.Types.DeclineChallenge w3_x0 ->
            Evergreen.V63.Chess.Types.CancelWaiting

        Evergreen.V59.Chess.Types.OpenGame w3_x0 ->
            Evergreen.V63.Chess.Types.CancelWaiting

        Evergreen.V59.Chess.Types.Square w3_x0 ->
            Evergreen.V63.Chess.Types.Square w3_x0

        Evergreen.V59.Chess.Types.SquareCopy w3_x0 w3_x1 ->
            Evergreen.V63.Chess.Types.SquareCopy w3_x0 w3_x1

        Evergreen.V59.Chess.Types.Promote w3_x0 ->
            Evergreen.V63.Chess.Types.Promote w3_x0

        Evergreen.V59.Chess.Types.CancelPromotion ->
            Evergreen.V63.Chess.Types.CancelPromotion

        Evergreen.V59.Chess.Types.ShowMove w3_x0 ->
            Evergreen.V63.Chess.Types.ShowMove w3_x0

        Evergreen.V59.Chess.Types.MovesViewport ->
            Evergreen.V63.Chess.Types.MovesViewport

        Evergreen.V59.Chess.Types.Resign ->
            Evergreen.V63.Chess.Types.Resign

        Evergreen.V59.Chess.Types.CancelResign ->
            Evergreen.V63.Chess.Types.CancelResign

        Evergreen.V59.Chess.Types.Abort ->
            Evergreen.V63.Chess.Types.Abort

        Evergreen.V59.Chess.Types.OfferDraw ->
            Evergreen.V63.Chess.Types.OfferDraw

        Evergreen.V59.Chess.Types.DeclineDraw ->
            Evergreen.V63.Chess.Types.DeclineDraw

        Evergreen.V59.Chess.Types.AcceptTakeback ->
            Evergreen.V63.Chess.Types.AcceptTakeback

        Evergreen.V59.Chess.Types.DeclineTakeback ->
            Evergreen.V63.Chess.Types.DeclineTakeback

        Evergreen.V59.Chess.Types.ClaimWin ->
            Evergreen.V63.Chess.Types.ClaimWin

        Evergreen.V59.Chess.Types.BackToLobby ->
            Evergreen.V63.Chess.Types.BackToLobby

        Evergreen.V59.Chess.Types.Computer w3_x0 ->
            Evergreen.V63.Chess.Types.Computer (migrate_Chess_Types_ComputerId w3_x0)


migrate_Code_Types_UiId : Evergreen.V60.Code.Types.UiId -> Evergreen.V63.Code.Types.UiId
migrate_Code_Types_UiId old =
    case old of
        Evergreen.V60.Code.Types.Window ->
            Evergreen.V63.Code.Types.Window

        Evergreen.V60.Code.Types.Input ->
            Evergreen.V63.Code.Types.Input

        Evergreen.V60.Code.Types.ModulesViewport ->
            Evergreen.V63.Code.Types.ModulesViewport

        Evergreen.V60.Code.Types.ModulesButton ->
            Evergreen.V63.Code.Types.ModulesButton

        Evergreen.V60.Code.Types.ModulesPanel ->
            Evergreen.V63.Code.Types.ModulesPanel

        Evergreen.V60.Code.Types.ModuleSearchInput ->
            Evergreen.V63.Code.Types.ModuleSearchInput

        Evergreen.V60.Code.Types.ModuleButton w3_x0 ->
            Evergreen.V63.Code.Types.ModuleButton w3_x0

        Evergreen.V60.Code.Types.SaveButton ->
            Evergreen.V63.Code.Types.SaveButton

        Evergreen.V60.Code.Types.RevertButton ->
            Evergreen.V63.Code.Types.RevertButton

        Evergreen.V60.Code.Types.BuildButton ->
            Evergreen.V63.Code.Types.BuildButton

        Evergreen.V60.Code.Types.DeployedButton ->
            Evergreen.V63.Code.Types.DeployedButton

        Evergreen.V60.Code.Types.ErrorsCloseButton ->
            Evergreen.V63.Code.Types.ErrorsCloseButton

        Evergreen.V60.Code.Types.ErrorsViewport ->
            Evergreen.V63.Code.Types.ErrorsViewport

        Evergreen.V60.Code.Types.CommitButton ->
            Evergreen.V63.Code.Types.CommitButton

        Evergreen.V60.Code.Types.CommitCloseButton ->
            Evergreen.V63.Code.Types.CommitCloseButton

        Evergreen.V60.Code.Types.CommitViewport ->
            Evergreen.V63.Code.Types.CommitViewport

        Evergreen.V60.Code.Types.TokenInput ->
            Evergreen.V63.Code.Types.TokenInput

        Evergreen.V60.Code.Types.MessageInput ->
            Evergreen.V63.Code.Types.MessageInput

        Evergreen.V60.Code.Types.PushButton ->
            Evergreen.V63.Code.Types.PushButton

        Evergreen.V60.Code.Types.FindInput ->
            Evergreen.V63.Code.Types.FindInput

        Evergreen.V60.Code.Types.MatchCaseCheckbox ->
            Evergreen.V63.Code.Types.MatchCaseCheckbox

        Evergreen.V60.Code.Types.WholeWordCheckbox ->
            Evergreen.V63.Code.Types.WholeWordCheckbox

        Evergreen.V60.Code.Types.ReplaceInput ->
            Evergreen.V63.Code.Types.ReplaceInput

        Evergreen.V60.Code.Types.FindPreviousButton ->
            Evergreen.V63.Code.Types.FindPreviousButton

        Evergreen.V60.Code.Types.FindNextButton ->
            Evergreen.V63.Code.Types.FindNextButton

        Evergreen.V60.Code.Types.ReplaceButton ->
            Evergreen.V63.Code.Types.ReplaceButton

        Evergreen.V60.Code.Types.ReplaceAllButton ->
            Evergreen.V63.Code.Types.ReplaceAllButton

        Evergreen.V60.Code.Types.FindCloseButton ->
            Evergreen.V63.Code.Types.FindCloseButton

        Evergreen.V60.Code.Types.UsagesViewport ->
            Evergreen.V63.Code.Types.UsagesViewport

        Evergreen.V60.Code.Types.UsageButton w3_x0 ->
            Evergreen.V63.Code.Types.UsageButton w3_x0

        Evergreen.V60.Code.Types.UsagesCloseButton ->
            Evergreen.V63.Code.Types.UsagesCloseButton

        Evergreen.V60.Code.Types.ProblemsViewport ->
            Evergreen.V63.Code.Types.ProblemsViewport

        Evergreen.V60.Code.Types.NextProblem ->
            Evergreen.V63.Code.Types.NextProblem

        Evergreen.V60.Code.Types.FixButton ->
            Evergreen.V63.Code.Types.FixButton

        Evergreen.V60.Code.Types.ActionButton w3_x0 ->
            Evergreen.V63.Code.Types.ActionButton w3_x0

        Evergreen.V60.Code.Types.MoveTargetInput ->
            Evergreen.V63.Code.Types.MoveTargetInput

        Evergreen.V60.Code.Types.MoveTargetButton w3_x0 ->
            Evergreen.V63.Code.Types.MoveTargetButton w3_x0

        Evergreen.V60.Code.Types.RenameInput ->
            Evergreen.V63.Code.Types.RenameInput

        Evergreen.V60.Code.Types.MigrationTypeInput ->
            Evergreen.V63.Code.Types.MigrationTypeInput

        Evergreen.V60.Code.Types.NewAppButton ->
            Evergreen.V63.Code.Types.NewAppButton

        Evergreen.V60.Code.Types.NewAppViewport ->
            Evergreen.V63.Code.Types.NewAppViewport

        Evergreen.V60.Code.Types.NewAppInput ->
            Evergreen.V63.Code.Types.NewAppInput

        Evergreen.V60.Code.Types.NewAppCreateButton ->
            Evergreen.V63.Code.Types.NewAppCreateButton

        Evergreen.V60.Code.Types.NewAppCloseButton ->
            Evergreen.V63.Code.Types.NewAppCloseButton


migrate_Email_Types_UiId : Evergreen.V56.Email.Types.UiId -> Evergreen.V63.Email.Types.UiId
migrate_Email_Types_UiId old =
    case old of
        Evergreen.V56.Email.Types.InputField w3_x0 ->
            Evergreen.V63.Email.Types.InputField (migrate_Email_Types_Field w3_x0)

        Evergreen.V56.Email.Types.LinkButton ->
            Evergreen.V63.Email.Types.LinkButton

        Evergreen.V56.Email.Types.RefreshButton ->
            Evergreen.V63.Email.Types.RefreshButton

        Evergreen.V56.Email.Types.SignOutButton ->
            Evergreen.V63.Email.Types.SignOutButton

        Evergreen.V56.Email.Types.BackButton ->
            Evergreen.V63.Email.Types.BackButton

        Evergreen.V56.Email.Types.MessageButton w3_x0 ->
            Evergreen.V63.Email.Types.BackButton

        Evergreen.V56.Email.Types.OlderMessagesButton ->
            Evergreen.V63.Email.Types.OlderMessagesButton

        Evergreen.V56.Email.Types.NewerButton ->
            Evergreen.V63.Email.Types.NewerButton

        Evergreen.V56.Email.Types.OlderButton ->
            Evergreen.V63.Email.Types.OlderButton

        Evergreen.V56.Email.Types.ListViewport ->
            Evergreen.V63.Email.Types.ListViewport

        Evergreen.V56.Email.Types.MessageViewport w3_x0 ->
            Evergreen.V63.Email.Types.BackButton

        Evergreen.V56.Email.Types.MessageLink ->
            Evergreen.V63.Email.Types.MessageLink


migrate_GameBoy_Types_UiId : Evergreen.V57.GameBoy.Types.UiId -> Evergreen.V63.GameBoy.Types.UiId
migrate_GameBoy_Types_UiId old =
    case old of
        Evergreen.V57.GameBoy.Types.AddressInput ->
            Evergreen.V63.GameBoy.Types.AddressInput

        Evergreen.V57.GameBoy.Types.DownloadAddressButton ->
            Evergreen.V63.GameBoy.Types.DownloadAddressButton

        Evergreen.V57.GameBoy.Types.PlayButton w3_x0 ->
            Evergreen.V63.GameBoy.Types.PlayButton w3_x0

        Evergreen.V57.GameBoy.Types.RemoveButton w3_x0 ->
            Evergreen.V63.GameBoy.Types.RemoveButton w3_x0

        Evergreen.V57.GameBoy.Types.DownloadButton w3_x0 ->
            Evergreen.V63.GameBoy.Types.DownloadButton w3_x0

        Evergreen.V57.GameBoy.Types.ReloadListButton ->
            Evergreen.V63.GameBoy.Types.ReloadListButton

        Evergreen.V57.GameBoy.Types.TitleInput ->
            Evergreen.V63.GameBoy.Types.TitleInput

        Evergreen.V57.GameBoy.Types.AuthorInput ->
            Evergreen.V63.GameBoy.Types.AuthorInput

        Evergreen.V57.GameBoy.Types.ClearSearchButton ->
            Evergreen.V63.GameBoy.Types.ClearSearchButton

        Evergreen.V57.GameBoy.Types.MoreButton ->
            Evergreen.V63.GameBoy.Types.MoreButton

        Evergreen.V57.GameBoy.Types.AuthorLink ->
            Evergreen.V63.GameBoy.Types.AuthorLink

        Evergreen.V57.GameBoy.Types.GamesViewport ->
            Evergreen.V63.GameBoy.Types.GamesViewport

        Evergreen.V57.GameBoy.Types.Panel ->
            Evergreen.V63.GameBoy.Types.Panel

        Evergreen.V57.GameBoy.Types.GamesButton ->
            Evergreen.V63.GameBoy.Types.GamesButton

        Evergreen.V57.GameBoy.Types.PauseButton ->
            Evergreen.V63.GameBoy.Types.PauseButton

        Evergreen.V57.GameBoy.Types.StartOverButton ->
            Evergreen.V63.GameBoy.Types.StartOverButton

        Evergreen.V57.GameBoy.Types.SoundButton ->
            Evergreen.V63.GameBoy.Types.StartOverButton

        {- SoundButton is gone in version 63 -}
        Evergreen.V57.GameBoy.Types.Slider w3_x0 ->
            Evergreen.V63.GameBoy.Types.Slider (migrate_GameBoy_Types_Slider w3_x0)

        Evergreen.V57.GameBoy.Types.Link ->
            Evergreen.V63.GameBoy.Types.Link


migrate_Git_Types_UiId : Evergreen.V59.Git.Types.UiId -> Evergreen.V63.Git.Types.UiId
migrate_Git_Types_UiId old =
    case old of
        Evergreen.V59.Git.Types.RefreshButton ->
            Evergreen.V63.Git.Types.RefreshButton

        Evergreen.V59.Git.Types.PullButton ->
            Evergreen.V63.Git.Types.PullButton

        Evergreen.V59.Git.Types.ListViewport ->
            Evergreen.V63.Git.Types.ListViewport

        Evergreen.V59.Git.Types.RowButton w3_x0 ->
            Evergreen.V63.Git.Types.ListViewport

        Evergreen.V59.Git.Types.CheckoutButton w3_x0 ->
            Evergreen.V63.Git.Types.ListViewport

        Evergreen.V59.Git.Types.ApplyStashButton w3_x0 ->
            Evergreen.V63.Git.Types.ListViewport

        Evergreen.V59.Git.Types.DropStashButton w3_x0 ->
            Evergreen.V63.Git.Types.ListViewport

        Evergreen.V59.Git.Types.DetailViewport ->
            Evergreen.V63.Git.Types.DetailViewport

        Evergreen.V59.Git.Types.OlderButton ->
            Evergreen.V63.Git.Types.OlderButton


migrate_Music_Types_UiId : Evergreen.V56.Music.Types.UiId -> Evergreen.V63.Music.Types.UiId
migrate_Music_Types_UiId old =
    case old of
        Evergreen.V56.Music.Types.LibraryButton ->
            Evergreen.V63.Music.Types.LibraryButton

        Evergreen.V56.Music.Types.FindButton ->
            Evergreen.V63.Music.Types.FindButton

        Evergreen.V56.Music.Types.AddressInput ->
            Evergreen.V63.Music.Types.AddressInput

        Evergreen.V56.Music.Types.AddButton ->
            Evergreen.V63.Music.Types.AddButton

        Evergreen.V56.Music.Types.PreviousButton ->
            Evergreen.V63.Music.Types.PreviousButton

        Evergreen.V56.Music.Types.PlayButton ->
            Evergreen.V63.Music.Types.PlayButton

        Evergreen.V56.Music.Types.NextButton ->
            Evergreen.V63.Music.Types.NextButton

        Evergreen.V56.Music.Types.SeekBar ->
            Evergreen.V63.Music.Types.SeekBar

        Evergreen.V56.Music.Types.LibraryViewport ->
            Evergreen.V63.Music.Types.LibraryViewport

        Evergreen.V56.Music.Types.SongButton w3_x0 ->
            Evergreen.V63.Music.Types.LibraryViewport

        Evergreen.V56.Music.Types.RemoveButton w3_x0 ->
            Evergreen.V63.Music.Types.LibraryViewport

        Evergreen.V56.Music.Types.SearchInput ->
            Evergreen.V63.Music.Types.SearchInput

        Evergreen.V56.Music.Types.SearchButton ->
            Evergreen.V63.Music.Types.SearchButton

        Evergreen.V56.Music.Types.BackButton ->
            Evergreen.V63.Music.Types.BackButton

        Evergreen.V56.Music.Types.FindViewport ->
            Evergreen.V63.Music.Types.FindViewport

        Evergreen.V56.Music.Types.AlbumButton w3_x0 ->
            Evergreen.V63.Music.Types.AlbumButton w3_x0

        Evergreen.V56.Music.Types.TrackButton w3_x0 ->
            Evergreen.V63.Music.Types.TrackButton w3_x0

        Evergreen.V56.Music.Types.AddAllButton ->
            Evergreen.V63.Music.Types.AddAllButton


migrate_News_Types_UiId : Evergreen.V56.News.Types.UiId -> Evergreen.V63.News.Types.UiId
migrate_News_Types_UiId old =
    case old of
        Evergreen.V56.News.Types.Viewport ->
            Evergreen.V63.News.Types.Viewport


migrate_Syncthing_Types_UiId : Evergreen.V56.Syncthing.Types.UiId -> Evergreen.V63.Syncthing.Types.UiId
migrate_Syncthing_Types_UiId old =
    case old of
        Evergreen.V56.Syncthing.Types.AddressInput ->
            Evergreen.V63.Syncthing.Types.AddressInput

        Evergreen.V56.Syncthing.Types.ConnectButton ->
            Evergreen.V63.Syncthing.Types.ConnectButton

        Evergreen.V56.Syncthing.Types.NearbyButton w3_x0 ->
            Evergreen.V63.Syncthing.Types.ConnectButton

        Evergreen.V56.Syncthing.Types.RemoveDeviceButton w3_x0 ->
            Evergreen.V63.Syncthing.Types.ConnectButton

        Evergreen.V56.Syncthing.Types.SyncButton w3_x0 ->
            Evergreen.V63.Syncthing.Types.ConnectButton

        Evergreen.V56.Syncthing.Types.StopButton w3_x0 ->
            Evergreen.V63.Syncthing.Types.ConnectButton

        Evergreen.V56.Syncthing.Types.FilesButton w3_x0 ->
            Evergreen.V63.Syncthing.Types.ConnectButton

        Evergreen.V56.Syncthing.Types.OpenButton w3_x0 w3_x1 ->
            Evergreen.V63.Syncthing.Types.ConnectButton

        Evergreen.V56.Syncthing.Types.Viewport ->
            Evergreen.V63.Syncthing.Types.Viewport


migrate_UiId_LazyKey : Evergreen.V62.UiId.LazyKey -> Evergreen.V63.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V62.UiId.Restored ->
            Evergreen.V63.UiId.Restored


migrate_YouTube_Types_UiId : Evergreen.V62.YouTube.Types.UiId -> Evergreen.V63.YouTube.Types.UiId
migrate_YouTube_Types_UiId old =
    case old of
        Evergreen.V62.YouTube.Types.SearchInput ->
            Evergreen.V63.YouTube.Types.SearchInput

        Evergreen.V62.YouTube.Types.SearchButton ->
            Evergreen.V63.YouTube.Types.SearchButton

        Evergreen.V62.YouTube.Types.BackButton ->
            Evergreen.V63.YouTube.Types.BackButton

        Evergreen.V62.YouTube.Types.ForwardButton ->
            Evergreen.V63.YouTube.Types.ForwardButton

        Evergreen.V62.YouTube.Types.SubscriptionsButton ->
            Evergreen.V63.YouTube.Types.SubscriptionsButton

        Evergreen.V62.YouTube.Types.HistoryButton ->
            Evergreen.V63.YouTube.Types.HistoryButton

        Evergreen.V62.YouTube.Types.RefreshButton ->
            Evergreen.V63.YouTube.Types.RefreshButton

        Evergreen.V62.YouTube.Types.MoreButton ->
            Evergreen.V63.YouTube.Types.MoreButton

        Evergreen.V62.YouTube.Types.PageViewport w3_x0 ->
            Evergreen.V63.YouTube.Types.PageViewport w3_x0

        Evergreen.V62.YouTube.Types.RelatedViewport ->
            Evergreen.V63.YouTube.Types.RelatedViewport

        Evergreen.V62.YouTube.Types.ItemButton w3_x0 ->
            Evergreen.V63.YouTube.Types.ItemButton w3_x0

        Evergreen.V62.YouTube.Types.ItemChannelButton w3_x0 ->
            Evergreen.V63.YouTube.Types.ItemChannelButton w3_x0

        Evergreen.V62.YouTube.Types.ChannelButton w3_x0 ->
            Evergreen.V63.YouTube.Types.RelatedViewport

        Evergreen.V62.YouTube.Types.SubscribeButton ->
            Evergreen.V63.YouTube.Types.SubscribeButton

        Evergreen.V62.YouTube.Types.ClearHistoryButton ->
            Evergreen.V63.YouTube.Types.ClearHistoryButton

        Evergreen.V62.YouTube.Types.Picture ->
            Evergreen.V63.YouTube.Types.Picture

        Evergreen.V62.YouTube.Types.PlayButton ->
            Evergreen.V63.YouTube.Types.PlayButton

        Evergreen.V62.YouTube.Types.SeekBar ->
            Evergreen.V63.YouTube.Types.SeekBar

        Evergreen.V62.YouTube.Types.WideButton ->
            Evergreen.V63.YouTube.Types.WideButton

        Evergreen.V62.YouTube.Types.SubtitlesButton ->
            Evergreen.V63.YouTube.Types.SubtitlesButton

        Evergreen.V62.YouTube.Types.QualityButton w3_x0 ->
            Evergreen.V63.YouTube.Types.QualityButton w3_x0

        Evergreen.V62.YouTube.Types.TryAgainButton ->
            Evergreen.V63.YouTube.Types.TryAgainButton

        Evergreen.V62.YouTube.Types.TextLink ->
            Evergreen.V63.YouTube.Types.TextLink


migrate_Weather_Forecast : Evergreen.V61.Weather.Forecast -> Evergreen.V63.Weather.Forecast
migrate_Weather_Forecast old =
    { temperature = old.temperature
    , humidity = old.humidity
    , wind = old.wind
    , code = old.code
    , time = old.time
    , days = List.map migrate_Weather_Day old.days
    , utcOffsetSeconds = old.utcOffsetSeconds
    , timeZone = old.timeZone
    }


migrate_Weather_Place : Evergreen.V61.Weather.Place -> Evergreen.V63.Weather.Place
migrate_Weather_Place old =
    { latitude = old.latitude
    , longitude = old.longitude
    , name = old.name
    }


migrate_WebViewer_Mode : Evergreen.V61.WebViewer.Mode -> Evergreen.V63.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V61.WebViewer.ArticleMode ->
            Evergreen.V63.WebViewer.ArticleMode

        Evergreen.V61.WebViewer.TextMode ->
            Evergreen.V63.WebViewer.TextMode

        Evergreen.V61.WebViewer.HtmlMode ->
            Evergreen.V63.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V61.WebViewer.Page -> Evergreen.V63.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V61.WebViewer.NoPage ->
            Evergreen.V63.WebViewer.NoPage

        Evergreen.V61.WebViewer.Loading w3_x0 ->
            Evergreen.V63.WebViewer.Loading w3_x0

        Evergreen.V61.WebViewer.Loaded w3_x0 ->
            Evergreen.V63.WebViewer.Loaded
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

        Evergreen.V61.WebViewer.SoundPage w3_x0 ->
            Evergreen.V63.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V61.WebViewer.Failed w3_x0 ->
            Evergreen.V63.WebViewer.Failed w3_x0

        Evergreen.V61.WebViewer.Forgotten w3_x0 ->
            Evergreen.V63.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V61.WebViewer.Visit -> Evergreen.V63.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V61.Wikipedia.Page -> Evergreen.V63.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_YouTube_PictureEntry : Evergreen.V62.YouTube.PictureEntry -> Evergreen.V63.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Subtitles : Evergreen.V62.YouTube.Subtitles -> Evergreen.V63.YouTube.Subtitles
migrate_YouTube_Subtitles old =
    case old of
        Evergreen.V62.YouTube.NotAsked ->
            Evergreen.V63.YouTube.NotAsked

        Evergreen.V62.YouTube.WaitingForSubtitles w3_x0 ->
            Evergreen.V63.YouTube.WaitingForSubtitles w3_x0

        Evergreen.V62.YouTube.GotSubtitles w3_x0 ->
            Evergreen.V63.YouTube.GotSubtitles w3_x0

        Evergreen.V62.YouTube.SubtitlesFailed w3_x0 ->
            Evergreen.V63.YouTube.SubtitlesFailed w3_x0


migrate_YouTube_Visit : Evergreen.V62.YouTube.Visit -> Evergreen.V63.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = Maybe.map migrate_YouTube_Api_Channel old.channel
    , items = List.map migrate_YouTube_Api_Item old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V62.YouTube.Watched -> Evergreen.V63.YouTube.Watched
migrate_YouTube_Watched old =
    { video = migrate_YouTube_Api_Video old.video
    , position = old.position
    }


migrate_YouTube_Api_Channel : Evergreen.V61.YouTube.Api.Channel -> Evergreen.V63.YouTube.Api.Channel
migrate_YouTube_Api_Channel old =
    { id = Evergreen.V63.YouTube.ChannelId.YouTubeChannel old.id

    {- was String, is YouTube.ChannelId.ChannelId -}
    , name = old.name
    , about = old.about
    }


migrate_YouTube_Api_Video : Evergreen.V61.YouTube.Api.Video -> Evergreen.V63.YouTube.Api.Video
migrate_YouTube_Api_Video old =
    { id = Evergreen.V63.YouTube.VideoId.YouTubeVideo old.id

    {- was String, is YouTube.VideoId.VideoId -}
    , title = old.title
    , channel = old.channel
    , channelId = Maybe.map Evergreen.V63.YouTube.ChannelId.YouTubeChannel old.channelId
    , thumbnail = ""

    {- thumbnail is new in version 63 -}
    , length = old.length
    , views = old.views
    , age = migrate_YouTube_Api_Age old.age
    }


migrate_YouTube_Player_Player : Evergreen.V61.YouTube.Player.Player -> Evergreen.V63.YouTube.Player.Player
migrate_YouTube_Player_Player old =
    case old of
        Evergreen.V61.YouTube.Player.Player w3_x0 ->
            Evergreen.V63.YouTube.Player.Player
                ((\w3_r1 ->
                    { id = Evergreen.V63.YouTube.VideoId.YouTubeVideo w3_r1.id

                    {- was String, is YouTube.VideoId.VideoId -}
                    , info = Nothing
                    , asking = Evergreen.V63.YouTube.Player.AskedNothing

                    {- asking is new in version 63 -}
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


migrate_AtChat_LoggedInData : Evergreen.V62.AtChat.LoggedInData -> Evergreen.V63.AtChat.LoggedInData
migrate_AtChat_LoggedInData old =
    { local = old.local
    , selected = old.selected
    , thread = old.thread
    , composing = migrate_AtChat_Composing old.composing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    , calls = SeqDict.map (\_ -> migrate_AtChat_CallPeers) old.calls
    }


migrate_AtChat_LoginStep : Evergreen.V62.AtChat.LoginStep -> Evergreen.V63.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V62.AtChat.EnterEmail w3_x0 ->
            Evergreen.V63.AtChat.EnterEmail w3_x0

        Evergreen.V62.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V63.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V62.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V63.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V62.AtChat.EnterName w3_x0 ->
            Evergreen.V63.AtChat.EnterName w3_x0


migrate_Audio_SourceContents : Evergreen.V61.Audio.SourceContents -> Evergreen.V63.Audio.SourceContents
migrate_Audio_SourceContents old =
    case old of
        Evergreen.V61.Audio.Samples w3_x0 ->
            Evergreen.V63.Audio.Samples (migrate_Audio_SourceData w3_x0)

        Evergreen.V61.Audio.File w3_x0 ->
            Evergreen.V63.Audio.File (migrate_AudioFile_AudioFile w3_x0)


migrate_Blogs_Types_Source : Evergreen.V57.Blogs.Types.Source -> Evergreen.V63.Blogs.Types.Source
migrate_Blogs_Types_Source old =
    case old of
        Evergreen.V57.Blogs.Types.Substack w3_x0 ->
            Evergreen.V63.Blogs.Types.Substack w3_x0

        Evergreen.V57.Blogs.Types.Feed w3_x0 ->
            Evergreen.V63.Blogs.Types.Feed w3_x0


migrate_Blogs_ListState : Evergreen.V61.Blogs.ListState -> Evergreen.V63.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V61.Blogs.ListLoading ->
            Evergreen.V63.Blogs.ListLoading

        Evergreen.V61.Blogs.ListLoaded ->
            Evergreen.V63.Blogs.ListLoaded

        Evergreen.V61.Blogs.ListFailed w3_x0 ->
            Evergreen.V63.Blogs.ListFailed w3_x0


migrate_Blogs_Types_Post : Evergreen.V57.Blogs.Types.Post -> Evergreen.V63.Blogs.Types.Post
migrate_Blogs_Types_Post old =
    { id = Evergreen.V63.Blogs.PostId.PostId old.id

    {- was String, is Blogs.PostId.PostId -}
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


migrate_Blogs_BodyState : Evergreen.V61.Blogs.BodyState -> Evergreen.V63.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V61.Blogs.BodyLoading ->
            Evergreen.V63.Blogs.BodyLoading

        Evergreen.V61.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V63.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V61.Blogs.BodyFailed w3_x0 ->
            Evergreen.V63.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V61.Blogs.CommentsState -> Evergreen.V63.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V61.Blogs.CommentsLoading ->
            Evergreen.V63.Blogs.CommentsLoading

        Evergreen.V61.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V63.Blogs.CommentsLoaded (List.map migrate_Blogs_Types_Comment w3_x0)

        Evergreen.V61.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V63.Blogs.CommentsUnavailable w3_x0


migrate_Blogs_SearchPart : Evergreen.V61.Blogs.SearchPart -> Evergreen.V63.Blogs.SearchPart
migrate_Blogs_SearchPart old =
    case old of
        Evergreen.V61.Blogs.SearchLoading ->
            Evergreen.V63.Blogs.SearchLoading

        Evergreen.V61.Blogs.SearchLoaded w3_x0 ->
            Evergreen.V63.Blogs.SearchLoaded (List.map migrate_Blogs_Types_Found w3_x0)

        Evergreen.V61.Blogs.SearchFailed w3_x0 ->
            Evergreen.V63.Blogs.SearchFailed w3_x0


migrate_Bluesky_PictureState : Evergreen.V58.Bluesky.PictureState -> Evergreen.V63.Bluesky.PictureState
migrate_Bluesky_PictureState old =
    case old of
        Evergreen.V58.Bluesky.PictureLoading ->
            Evergreen.V63.Bluesky.PictureLoading

        Evergreen.V58.Bluesky.PictureLoaded w3_x0 ->
            Evergreen.V63.Bluesky.PictureLoaded w3_x0

        Evergreen.V58.Bluesky.PictureFailed ->
            Evergreen.V63.Bluesky.PictureFailed


migrate_Bluesky_Waiting : Evergreen.V58.Bluesky.Waiting -> Evergreen.V63.Bluesky.Waiting
migrate_Bluesky_Waiting old =
    case old of
        Evergreen.V58.Bluesky.NotWaiting ->
            Evergreen.V63.Bluesky.NotWaiting

        Evergreen.V58.Bluesky.WaitingForPosts w3_x0 ->
            Evergreen.V63.Bluesky.WaitingForPosts w3_x0

        Evergreen.V58.Bluesky.WaitingForMore w3_x0 ->
            Evergreen.V63.Bluesky.WaitingForMore w3_x0


migrate_Bluesky_Api_Entry : Evergreen.V56.Bluesky.Api.Entry -> Evergreen.V63.Bluesky.Api.Entry
migrate_Bluesky_Api_Entry old =
    { post = migrate_Bluesky_Api_Post old.post
    , repostedBy = old.repostedBy
    , replyingTo = old.replyingTo
    , depth = old.depth
    , focused = old.focused
    }


migrate_Bluesky_Api_Profile : Evergreen.V56.Bluesky.Api.Profile -> Evergreen.V63.Bluesky.Api.Profile
migrate_Bluesky_Api_Profile old =
    { author = migrate_Bluesky_Api_Author old.author
    , description = old.description
    , followers = old.followers
    , follows = old.follows
    , posts = old.posts
    }


migrate_Bluesky_Api_Screen : Evergreen.V56.Bluesky.Api.Screen -> Evergreen.V63.Bluesky.Api.Screen
migrate_Bluesky_Api_Screen old =
    case old of
        Evergreen.V56.Bluesky.Api.PopularScreen ->
            Evergreen.V63.Bluesky.Api.PopularScreen

        Evergreen.V56.Bluesky.Api.ProfileScreen w3_x0 ->
            Evergreen.V63.Bluesky.Api.ProfileScreen w3_x0

        Evergreen.V56.Bluesky.Api.ThreadScreen w3_x0 ->
            Evergreen.V63.Bluesky.Api.PopularScreen


migrate_Chess_Api_GameFull : Evergreen.V59.Chess.Api.GameFull -> Evergreen.V63.Chess.Api.GameFull
migrate_Chess_Api_GameFull old =
    { id = Evergreen.V63.Chess.GameId.GameId old.id

    {- was String, is Chess.GameId.GameId -}
    , white = migrate_Chess_Api_Player old.white
    , black = migrate_Chess_Api_Player old.black
    , variant = old.variant
    , initialFen = old.initialFen
    , state = migrate_Chess_Api_GameState old.state
    }


migrate_Chess_Api_GameState : Evergreen.V59.Chess.Api.GameState -> Evergreen.V63.Chess.Api.GameState
migrate_Chess_Api_GameState old =
    { moves = old.moves
    , wtime = old.wtime
    , btime = old.btime
    , status = old.status
    , winner = old.winner
    , wdraw = old.wdraw
    , bdraw = old.bdraw
    , wtakeback = old.wtakeback
    , btakeback = old.btakeback
    }


migrate_Chess_History_Play : Evergreen.V59.Chess.History.Play -> Evergreen.V63.Chess.History.Play
migrate_Chess_History_Play old =
    { name = old.name
    , uci = old.uci
    , after = old.after
    }


migrate_Chess_Computer_Game : Evergreen.V59.Chess.Computer.Game -> Evergreen.V63.Chess.Computer.Game
migrate_Chess_Computer_Game old =
    { level = old.level
    , side = old.side
    , seed = old.seed
    , moves = old.moves
    , moveNames = old.moveNames
    , position = old.position
    , earlier = old.earlier
    , clock = Maybe.map migrate_Chess_Computer_Clock old.clock
    , thinking = Maybe.map migrate_Chess_Computer_Thinking old.thinking
    , selected = old.selected
    , promoting = old.promoting
    , premove = old.premove
    , result = Maybe.map migrate_Chess_Computer_Outcome old.result
    , confirmResign = old.confirmResign
    , sounds = old.sounds
    }


migrate_Code_Types_ActionsStep : Evergreen.V60.Code.Types.ActionsStep -> Evergreen.V63.Code.Types.ActionsStep
migrate_Code_Types_ActionsStep old =
    case old of
        Evergreen.V60.Code.Types.ChoosingAction w3_x0 ->
            Evergreen.V63.Code.Types.ChoosingAction w3_x0

        Evergreen.V60.Code.Types.ChoosingModule w3_x0 w3_x1 ->
            Evergreen.V63.Code.Types.ChoosingModule w3_x0 w3_x1

        Evergreen.V60.Code.Types.Renaming ->
            Evergreen.V63.Code.Types.Renaming

        Evergreen.V60.Code.Types.WritingMigration w3_x0 w3_x1 ->
            Evergreen.V63.Code.Types.WritingMigration w3_x0 w3_x1

        Evergreen.V60.Code.Types.ActionMessage w3_x0 w3_x1 ->
            Evergreen.V63.Code.Types.ActionMessage w3_x0 w3_x1


migrate_Code_Types_GitStatus : Evergreen.V60.Code.Types.GitStatus -> Evergreen.V63.Code.Types.GitStatus
migrate_Code_Types_GitStatus old =
    case old of
        Evergreen.V60.Code.Types.GitIdle ->
            Evergreen.V63.Code.Types.GitIdle

        Evergreen.V60.Code.Types.GitWorking w3_x0 ->
            Evergreen.V63.Code.Types.GitWorking (migrate_Code_Types_GitWork w3_x0)

        Evergreen.V60.Code.Types.GitPushed w3_x0 w3_x1 ->
            Evergreen.V63.Code.Types.GitPushed (Evergreen.V63.Git.CommitHash.CommitHash w3_x0) w3_x1

        Evergreen.V60.Code.Types.GitFailed w3_x0 w3_x1 ->
            Evergreen.V63.Code.Types.GitFailed w3_x0 w3_x1


migrate_CodeEditor_Step : Evergreen.V60.CodeEditor.Step -> Evergreen.V63.CodeEditor.Step
migrate_CodeEditor_Step old =
    { changes = List.map migrate_CodeEditor_Change old.changes
    , before = migrate_CodeEditor_Selection old.before
    , after = migrate_CodeEditor_Selection old.after
    , revisionBefore = old.revisionBefore
    , revisionAfter = old.revisionAfter
    , time = old.time
    , shared = old.shared
    }


migrate_Email_Job : Evergreen.V56.Email.Job -> Evergreen.V63.Email.Job
migrate_Email_Job old =
    case old of
        Evergreen.V56.Email.ListInbox ->
            Evergreen.V63.Email.ListInbox

        Evergreen.V56.Email.ListOlder ->
            Evergreen.V63.Email.ListOlder

        Evergreen.V56.Email.ReadMessage w3_x0 ->
            Evergreen.V63.Email.ReadMessage (Evergreen.V63.Email.Uid.Uid w3_x0)


migrate_Email_Stage : Evergreen.V56.Email.Stage -> Evergreen.V63.Email.Stage
migrate_Email_Stage old =
    case old of
        Evergreen.V56.Email.Connecting ->
            Evergreen.V63.Email.Connecting

        Evergreen.V56.Email.WaitingForGreeting ->
            Evergreen.V63.Email.WaitingForGreeting

        Evergreen.V56.Email.LoggingIn ->
            Evergreen.V63.Email.LoggingIn

        Evergreen.V56.Email.Selecting ->
            Evergreen.V63.Email.Selecting

        Evergreen.V56.Email.Fetching ->
            Evergreen.V63.Email.Fetching


migrate_Email_Imap_Fetched : Evergreen.V29.Email.Imap.Fetched -> Evergreen.V63.Email.Imap.Fetched
migrate_Email_Imap_Fetched old =
    { uid = Evergreen.V63.Email.Uid.Uid old.uid

    {- was Int, is Email.Uid.Uid -}
    , seen = old.seen
    , header = old.header
    , text = old.text
    }


migrate_GameBoy_Machine : Evergreen.V61.GameBoy.Machine -> Evergreen.V63.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_PictureState : Evergreen.V61.GameBoy.PictureState -> Evergreen.V63.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V61.GameBoy.PictureLoading ->
            Evergreen.V63.GameBoy.PictureLoading

        Evergreen.V61.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V63.GameBoy.PictureLoaded w3_x0

        Evergreen.V61.GameBoy.PictureFailed ->
            Evergreen.V63.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V61.GameBoy.Picture -> Evergreen.V63.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V61.GameBoy.SoundChunk -> Evergreen.V63.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = migrate_Audio_Source old.source
    }


migrate_Git_Types_FileChange : Evergreen.V59.Git.Types.FileChange -> Evergreen.V63.Git.Types.FileChange
migrate_Git_Types_FileChange old =
    { filename = old.filename
    , status = old.status
    , patch = old.patch
    }


migrate_HackerNews_PostPage : Evergreen.V56.HackerNews.PostPage -> Evergreen.V63.HackerNews.PostPage
migrate_HackerNews_PostPage old =
    { post = old.post
    , text = old.text
    , comments = old.comments
    }


migrate_HackerNews_MorePostsState : Evergreen.V56.HackerNews.MorePostsState -> Evergreen.V63.HackerNews.MorePostsState
migrate_HackerNews_MorePostsState old =
    case old of
        Evergreen.V56.HackerNews.MoreNotLoading ->
            Evergreen.V63.HackerNews.MoreNotLoading

        Evergreen.V56.HackerNews.MoreLoading ->
            Evergreen.V63.HackerNews.MoreLoading

        Evergreen.V56.HackerNews.MoreFailed w3_x0 ->
            Evergreen.V63.HackerNews.MoreFailed (migrate_Effect_HttpError w3_x0)


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V60.Ui.ElementCompact -> Evergreen.V63.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V60.Ui.CompactTextInput w3_x0 ->
            Evergreen.V63.Ui.CompactTextInput
                ((\w3_r1 ->
                    { state = migrate_TextInput_Model w3_r1.state
                    , style = migrate_TextInput_Style w3_r1.style
                    , isValid = w3_r1.isValid
                    }
                 )
                    w3_x0
                )

        Evergreen.V60.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V63.Ui.CompactTextInputMultiline
                ((\w3_r1 ->
                    { state = migrate_TextInputMultiline_Model w3_r1.state
                    , style = migrate_TextInputMultiline_Style w3_r1.style
                    }
                 )
                    w3_x0
                )

        Evergreen.V60.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V63.Ui.CompactCodeEditor
                ((\w3_r1 ->
                    { state = migrate_CodeEditor_Model w3_r1.state
                    , style = migrate_CodeEditor_Style w3_r1.style
                    , underlines = migrate_CodeEditor_Underlines w3_r1.underlines
                    }
                 )
                    w3_x0
                )

        Evergreen.V60.Ui.CompactText w3_x0 ->
            Evergreen.V63.Ui.CompactText
                ((\w3_r1 ->
                    { fontSize = migrate_Sprite_FontSize w3_r1.fontSize
                    , segments = List.map migrate_Sprite_Segment w3_r1.segments
                    , cachedSize = w3_r1.cachedSize
                    }
                 )
                    w3_x0
                )

        Evergreen.V60.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V63.Ui.CompactButton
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

        Evergreen.V60.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V63.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V60.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V63.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V60.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V63.Ui.CompactSingle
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

        Evergreen.V60.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V63.Ui.CompactInFront
                w3_x0
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V60.Ui.CompactQuads w3_x0 ->
            Evergreen.V63.Ui.CompactQuads
                ((\w3_r1 -> { size = w3_r1.size, triangles = List.map migrate_Sprite_Triangle w3_r1.triangles }) w3_x0)

        Evergreen.V60.Ui.CompactPicture w3_x0 ->
            Evergreen.V63.Ui.CompactPicture
                ((\w3_r1 ->
                    { size = w3_r1.size
                    , scale = w3_r1.scale
                    , image = w3_r1.image
                    , sampling = migrate_Sprite_Sampling w3_r1.sampling
                    }
                 )
                    w3_x0
                )

        Evergreen.V60.Ui.CompactEmpty ->
            Evergreen.V63.Ui.CompactEmpty

        Evergreen.V60.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V63.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V60.Ui.Frame -> Evergreen.V63.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_VideoFile_VideoFile : Evergreen.V61.VideoFile.VideoFile -> Evergreen.V63.VideoFile.VideoFile
migrate_VideoFile_VideoFile old =
    case old of
        Evergreen.V61.VideoFile.VideoFile w3_x0 ->
            Evergreen.V63.VideoFile.VideoFile
                ((\w3_r1 ->
                    { id = Evergreen.V63.VideoFile.FileId.FileId w3_r1.id

                    {- was Int, is VideoFile.FileId.FileId -}
                    , bytes = w3_r1.bytes
                    , track = w3_r1.track
                    , audio = Maybe.map migrate_AudioFile_AudioFile w3_r1.audio
                    }
                 )
                    w3_x0
                )

        Evergreen.V61.VideoFile.InPieces w3_x0 ->
            Evergreen.V63.VideoFile.InPieces
                ((\w3_r1 ->
                    { id = Evergreen.V63.VideoFile.FileId.FileId w3_r1.id

                    {- was Int, is VideoFile.FileId.FileId -}
                    , track = w3_r1.track
                    , pieces = w3_r1.pieces
                    , have = Dict.map (\_ -> migrate_VideoFile_Piece) w3_r1.have
                    }
                 )
                    w3_x0
                )


migrate_MediaViewer_Videos_Download :
    Evergreen.V61.MediaViewer.Videos.Download
    -> Evergreen.V63.MediaViewer.Videos.Download
migrate_MediaViewer_Videos_Download old =
    { number = old.number
    , title = old.title
    , url = old.url
    }


migrate_AudioFile_AudioFile : Evergreen.V61.AudioFile.AudioFile -> Evergreen.V63.AudioFile.AudioFile
migrate_AudioFile_AudioFile old =
    case old of
        Evergreen.V61.AudioFile.AudioFile w3_x0 ->
            Evergreen.V63.AudioFile.AudioFile
                ((\w3_r1 ->
                    { id = Evergreen.V63.Audio.SourceId.SourceId w3_r1.id

                    {- was Int, is Audio.SourceId.SourceId -}
                    , bytes = w3_r1.bytes
                    , format = migrate_AudioFile_Format w3_r1.format
                    }
                 )
                    w3_x0
                )


migrate_News_Types_Topic : Evergreen.V56.News.Types.Topic -> Evergreen.V63.News.Types.Topic
migrate_News_Types_Topic old =
    { heading = old.heading
    , items = List.map migrate_News_Types_Item old.items
    }


migrate_PictureZoom_Leaving : Evergreen.V62.PictureZoom.Leaving -> Evergreen.V63.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V62.PictureZoom.Placement -> Evergreen.V63.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V62.PictureZoom.State -> Evergreen.V63.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V62.PictureZoom.Fetching w3_x0 ->
            Evergreen.V63.PictureZoom.Fetching w3_x0

        Evergreen.V62.PictureZoom.Decoding w3_x0 ->
            Evergreen.V63.PictureZoom.Decoding w3_x0

        Evergreen.V62.PictureZoom.Shown w3_x0 ->
            Evergreen.V63.PictureZoom.Shown w3_x0

        Evergreen.V62.PictureZoom.Failed ->
            Evergreen.V63.PictureZoom.Failed


migrate_Reddit_PictureState : Evergreen.V57.Reddit.PictureState -> Evergreen.V63.Reddit.PictureState
migrate_Reddit_PictureState old =
    case old of
        Evergreen.V57.Reddit.PictureLoading ->
            Evergreen.V63.Reddit.PictureLoading

        Evergreen.V57.Reddit.PictureLoaded w3_x0 ->
            Evergreen.V63.Reddit.PictureLoaded w3_x0

        Evergreen.V57.Reddit.PictureFailed ->
            Evergreen.V63.Reddit.PictureFailed


migrate_Reddit_Waiting : Evergreen.V57.Reddit.Waiting -> Evergreen.V63.Reddit.Waiting
migrate_Reddit_Waiting old =
    case old of
        Evergreen.V57.Reddit.NotWaiting ->
            Evergreen.V63.Reddit.NotWaiting

        Evergreen.V57.Reddit.WaitingForPosts w3_x0 ->
            Evergreen.V63.Reddit.WaitingForPosts w3_x0

        Evergreen.V57.Reddit.WaitingForMore w3_x0 ->
            Evergreen.V63.Reddit.WaitingForMore w3_x0


migrate_Reddit_Api_CommentRow : Evergreen.V56.Reddit.Api.CommentRow -> Evergreen.V63.Reddit.Api.CommentRow
migrate_Reddit_Api_CommentRow old =
    case old of
        Evergreen.V56.Reddit.Api.CommentRow w3_x0 ->
            Evergreen.V63.Reddit.Api.CommentRow (migrate_Reddit_Api_Comment w3_x0)

        Evergreen.V56.Reddit.Api.MoreReplies w3_x0 ->
            Evergreen.V63.Reddit.Api.MoreReplies
                ((\w3_r1 ->
                    { count = w3_r1.count
                    , parent = Evergreen.V63.Reddit.CommentId.CommentId w3_r1.parent

                    {- was String, is Reddit.CommentId.CommentId -}
                    , depth = w3_r1.depth
                    }
                 )
                    w3_x0
                )


migrate_Reddit_Api_Post : Evergreen.V56.Reddit.Api.Post -> Evergreen.V63.Reddit.Api.Post
migrate_Reddit_Api_Post old =
    { id = Evergreen.V63.Reddit.PostId.PostId old.id

    {- was String, is Reddit.PostId.PostId -}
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
    , body = old.body
    }


migrate_Reddit_Api_Screen : Evergreen.V56.Reddit.Api.Screen -> Evergreen.V63.Reddit.Api.Screen
migrate_Reddit_Api_Screen old =
    case old of
        Evergreen.V56.Reddit.Api.ListingScreen w3_x0 w3_x1 ->
            Evergreen.V63.Reddit.Api.ListingScreen (migrate_Reddit_Api_Listing w3_x0) (migrate_Reddit_Api_Sort w3_x1)

        Evergreen.V56.Reddit.Api.ThreadScreen w3_x0 ->
            Evergreen.V63.Reddit.Api.ThreadScreen w3_x0


migrate_Syncthing_Address : Evergreen.V56.Syncthing.Address -> Evergreen.V63.Syncthing.Address
migrate_Syncthing_Address old =
    { host = old.host
    , portNumber = old.portNumber
    }


migrate_Syncthing_Link : Evergreen.V56.Syncthing.Link -> Evergreen.V63.Syncthing.Link
migrate_Syncthing_Link old =
    case old of
        Evergreen.V56.Syncthing.NotConnected ->
            Evergreen.V63.Syncthing.NotConnected

        Evergreen.V56.Syncthing.Connecting w3_x0 ->
            Evergreen.V63.Syncthing.Connecting (migrate_Syncthing_Opening w3_x0)

        Evergreen.V56.Syncthing.Connected w3_x0 ->
            Evergreen.V63.Syncthing.Connected (migrate_Syncthing_Connection w3_x0)


migrate_Syncthing_Protocol_Block : Evergreen.V56.Syncthing.Protocol.Block -> Evergreen.V63.Syncthing.Protocol.Block
migrate_Syncthing_Protocol_Block old =
    { offset = old.offset
    , size = old.size
    , hash = old.hash
    }


migrate_Syncthing_Protocol_Version :
    Evergreen.V56.Syncthing.Protocol.Version
    -> Evergreen.V63.Syncthing.Protocol.Version
migrate_Syncthing_Protocol_Version old =
    old


migrate_Ui_ElementState : Evergreen.V60.Ui.ElementState -> Evergreen.V63.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V60.Ui.TextInputState w3_x0 ->
            Evergreen.V63.Ui.TextInputState (migrate_TextInput_Model w3_x0)

        Evergreen.V60.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V63.Ui.TextInputMultilineState (migrate_TextInputMultiline_Model w3_x0)

        Evergreen.V60.Ui.CodeEditorState w3_x0 ->
            Evergreen.V63.Ui.CodeEditorState (migrate_CodeEditor_Model w3_x0)

        Evergreen.V60.Ui.ViewportState w3_x0 ->
            Evergreen.V63.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V60.Ui.ButtonState w3_x0 ->
            Evergreen.V63.Ui.ButtonState w3_x0


migrate_Blogs_Types_Site : Evergreen.V57.Blogs.Types.Site -> Evergreen.V63.Blogs.Types.Site
migrate_Blogs_Types_Site old =
    case old of
        Evergreen.V57.Blogs.Types.SubstackSite ->
            Evergreen.V63.Blogs.Types.SubstackSite

        Evergreen.V57.Blogs.Types.MediumSite ->
            Evergreen.V63.Blogs.Types.MediumSite


migrate_Chess_Types_ComputerId : Evergreen.V59.Chess.Types.ComputerId -> Evergreen.V63.Chess.Types.ComputerId
migrate_Chess_Types_ComputerId old =
    case old of
        Evergreen.V59.Chess.Types.SetUp ->
            Evergreen.V63.Chess.Types.SetUp

        Evergreen.V59.Chess.Types.ChooseLevel w3_x0 ->
            Evergreen.V63.Chess.Types.ChooseLevel w3_x0

        Evergreen.V59.Chess.Types.ChooseSide w3_x0 ->
            Evergreen.V63.Chess.Types.ChooseSide w3_x0

        Evergreen.V59.Chess.Types.MinutesBox ->
            Evergreen.V63.Chess.Types.MinutesBox

        Evergreen.V59.Chess.Types.IncrementBox ->
            Evergreen.V63.Chess.Types.IncrementBox

        Evergreen.V59.Chess.Types.ToggleWraps ->
            Evergreen.V63.Chess.Types.ToggleWraps

        Evergreen.V59.Chess.Types.StartGame ->
            Evergreen.V63.Chess.Types.StartGame

        Evergreen.V59.Chess.Types.ResignGame ->
            Evergreen.V63.Chess.Types.ResignGame

        Evergreen.V59.Chess.Types.CancelResignGame ->
            Evergreen.V63.Chess.Types.CancelResignGame

        Evergreen.V59.Chess.Types.TakeBack ->
            Evergreen.V63.Chess.Types.TakeBack

        Evergreen.V59.Chess.Types.NewGame ->
            Evergreen.V63.Chess.Types.NewGame

        Evergreen.V59.Chess.Types.LeaveGame ->
            Evergreen.V63.Chess.Types.LeaveGame


migrate_Email_Types_Field : Evergreen.V56.Email.Types.Field -> Evergreen.V63.Email.Types.Field
migrate_Email_Types_Field old =
    case old of
        Evergreen.V56.Email.Types.AddressField ->
            Evergreen.V63.Email.Types.AddressField

        Evergreen.V56.Email.Types.PasswordField ->
            Evergreen.V63.Email.Types.PasswordField

        Evergreen.V56.Email.Types.ServerField ->
            Evergreen.V63.Email.Types.ServerField


migrate_GameBoy_Types_Slider : Evergreen.V57.GameBoy.Types.Slider -> Evergreen.V63.GameBoy.Types.Slider
migrate_GameBoy_Types_Slider old =
    case old of
        Evergreen.V57.GameBoy.Types.Volume ->
            Evergreen.V63.GameBoy.Types.Brightness

        {- Volume is gone in version 63 -}
        Evergreen.V57.GameBoy.Types.Brightness ->
            Evergreen.V63.GameBoy.Types.Brightness

        Evergreen.V57.GameBoy.Types.Contrast ->
            Evergreen.V63.GameBoy.Types.Contrast


migrate_Weather_Day : Evergreen.V61.Weather.Day -> Evergreen.V63.Weather.Day
migrate_Weather_Day old =
    { date = old.date
    , code = old.code
    , high = old.high
    , low = old.low
    }


migrate_WebViewer_PageImage : Evergreen.V61.WebViewer.PageImage -> Evergreen.V63.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V61.WebViewer.Sound -> Evergreen.V63.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = migrate_AudioFile_AudioFile old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V61.Wikipedia.Address -> Evergreen.V63.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V61.Wikipedia.Home ->
            Evergreen.V63.Wikipedia.Home

        Evergreen.V61.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V63.Wikipedia.SearchFor w3_x0

        Evergreen.V61.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V63.Wikipedia.ArticleAt w3_x0

        Evergreen.V61.Wikipedia.RandomArticle ->
            Evergreen.V63.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V61.Wikipedia.PageState -> Evergreen.V63.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V61.Wikipedia.Loading ->
            Evergreen.V63.Wikipedia.Loading

        Evergreen.V61.Wikipedia.Results w3_x0 ->
            Evergreen.V63.Wikipedia.Results w3_x0

        Evergreen.V61.Wikipedia.Article w3_x0 ->
            Evergreen.V63.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V61.Wikipedia.Failed w3_x0 ->
            Evergreen.V63.Wikipedia.Failed w3_x0

        Evergreen.V61.Wikipedia.Forgotten ->
            Evergreen.V63.Wikipedia.Forgotten


migrate_YouTube_PictureState : Evergreen.V62.YouTube.PictureState -> Evergreen.V63.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V62.YouTube.PictureLoading ->
            Evergreen.V63.YouTube.PictureLoading

        Evergreen.V62.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V63.YouTube.PictureLoaded w3_x0

        Evergreen.V62.YouTube.PictureFailed ->
            Evergreen.V63.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V62.YouTube.Page -> Evergreen.V63.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V62.YouTube.SubscriptionsPage ->
            Evergreen.V63.YouTube.SubscriptionsPage

        Evergreen.V62.YouTube.HistoryPage ->
            Evergreen.V63.YouTube.HistoryPage

        Evergreen.V62.YouTube.ResultsPage w3_x0 ->
            Evergreen.V63.YouTube.ResultsPage w3_x0

        Evergreen.V62.YouTube.ChannelPage w3_x0 ->
            Evergreen.V63.YouTube.HistoryPage

        Evergreen.V62.YouTube.WatchPage w3_x0 ->
            Evergreen.V63.YouTube.WatchPage (migrate_YouTube_Api_Video w3_x0)


migrate_YouTube_Waiting : Evergreen.V62.YouTube.Waiting -> Evergreen.V63.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V62.YouTube.NotWaiting ->
            Evergreen.V63.YouTube.NotWaiting

        Evergreen.V62.YouTube.WaitingForList w3_x0 ->
            Evergreen.V63.YouTube.WaitingForList w3_x0

        Evergreen.V62.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V63.YouTube.WaitingForMore w3_x0


migrate_YouTube_Api_Item : Evergreen.V61.YouTube.Api.Item -> Evergreen.V63.YouTube.Api.Item
migrate_YouTube_Api_Item old =
    case old of
        Evergreen.V61.YouTube.Api.VideoItem w3_x0 ->
            Evergreen.V63.YouTube.Api.VideoItem (migrate_YouTube_Api_Video w3_x0)

        Evergreen.V61.YouTube.Api.ChannelItem w3_x0 ->
            Evergreen.V63.YouTube.Api.ChannelItem (migrate_YouTube_Api_Channel w3_x0)


migrate_YouTube_Api_Age : Evergreen.V61.YouTube.Api.Age -> Evergreen.V63.YouTube.Api.Age
migrate_YouTube_Api_Age old =
    case old of
        Evergreen.V61.YouTube.Api.Ago w3_x0 ->
            Evergreen.V63.YouTube.Api.Ago w3_x0

        Evergreen.V61.YouTube.Api.At w3_x0 ->
            Evergreen.V63.YouTube.Api.At w3_x0


migrate_YouTube_Player_Stage : Evergreen.V61.YouTube.Player.Stage -> Evergreen.V63.YouTube.Player.Stage
migrate_YouTube_Player_Stage old =
    case old of
        Evergreen.V61.YouTube.Player.Starting w3_x0 ->
            Evergreen.V63.YouTube.Player.Starting w3_x0

        Evergreen.V61.YouTube.Player.Started w3_x0 ->
            Evergreen.V63.YouTube.Player.Started (migrate_Streamed_Streamed w3_x0)


migrate_YouTube_Player_Wanted : Evergreen.V61.YouTube.Player.Wanted -> Evergreen.V63.YouTube.Player.Wanted
migrate_YouTube_Player_Wanted old =
    case old of
        Evergreen.V61.YouTube.Player.InfoWanted ->
            Evergreen.V63.YouTube.Player.InfoWanted

        Evergreen.V61.YouTube.Player.StartWanted w3_x0 ->
            Evergreen.V63.YouTube.Player.StartWanted (migrate_Streamed_Track w3_x0)

        Evergreen.V61.YouTube.Player.PieceWanted w3_x0 w3_x1 ->
            Evergreen.V63.YouTube.Player.PieceWanted (migrate_Streamed_Track w3_x0) w3_x1


migrate_AtChat_Attachment : Evergreen.V62.AtChat.Attachment -> Evergreen.V63.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_CallPeers : Evergreen.V62.AtChat.CallPeers -> Evergreen.V63.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_AtChat_Composing : Evergreen.V62.AtChat.Composing -> Evergreen.V63.AtChat.Composing
migrate_AtChat_Composing old =
    case old of
        Evergreen.V62.AtChat.NewMessage ->
            Evergreen.V63.AtChat.NewMessage

        Evergreen.V62.AtChat.ReplyingTo w3_x0 ->
            Evergreen.V63.AtChat.ReplyingTo w3_x0

        Evergreen.V62.AtChat.Editing w3_x0 ->
            Evergreen.V63.AtChat.Editing w3_x0

        Evergreen.V62.AtChat.ConfirmingDelete w3_x0 ->
            Evergreen.V63.AtChat.ConfirmingDelete w3_x0


migrate_Audio_SourceData : Evergreen.V61.Audio.SourceData -> Evergreen.V63.Audio.SourceData
migrate_Audio_SourceData old =
    { id = Evergreen.V63.Audio.SourceId.SourceId old.id

    {- was Int, is Audio.SourceId.SourceId -}
    , sampleRate = old.sampleRate
    , channels = old.channels
    , samples = old.samples
    }


migrate_Blogs_Content : Evergreen.V61.Blogs.Content -> Evergreen.V63.Blogs.Content
migrate_Blogs_Content old =
    { blocks = old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Blogs_Types_Comment : Evergreen.V57.Blogs.Types.Comment -> Evergreen.V63.Blogs.Types.Comment
migrate_Blogs_Types_Comment old =
    case old of
        Evergreen.V57.Blogs.Types.Comment w3_x0 ->
            Evergreen.V63.Blogs.Types.Comment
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


migrate_Blogs_Types_Found : Evergreen.V57.Blogs.Types.Found -> Evergreen.V63.Blogs.Types.Found
migrate_Blogs_Types_Found old =
    { title = old.title
    , source = migrate_Blogs_Types_Source old.source
    , about = old.about
    }


migrate_Bluesky_Api_Post : Evergreen.V56.Bluesky.Api.Post -> Evergreen.V63.Bluesky.Api.Post
migrate_Bluesky_Api_Post old =
    { uri = Evergreen.V63.Bluesky.PostUri.PostUri old.uri

    {- was String, is Bluesky.PostUri.PostUri -}
    , author = migrate_Bluesky_Api_Author old.author
    , text = List.map migrate_Bluesky_Api_Span old.text
    , date = old.date
    , pictures = List.map migrate_Bluesky_Api_Picture old.pictures
    , card = Maybe.map migrate_Bluesky_Api_Card old.card
    , quote = Maybe.map migrate_Bluesky_Api_Quote old.quote
    , hasVideo = old.hasVideo
    , replies = old.replies
    , reposts = old.reposts
    , likes = old.likes
    , sensitive = old.sensitive
    }


migrate_Bluesky_Api_Author : Evergreen.V56.Bluesky.Api.Author -> Evergreen.V63.Bluesky.Api.Author
migrate_Bluesky_Api_Author old =
    { did = Evergreen.V63.Bluesky.Did.Did old.did

    {- was String, is Bluesky.Did.Did -}
    , handle = old.handle
    , name = old.name
    , avatar = old.avatar
    , signedInOnly = old.signedInOnly
    , sensitive = old.sensitive
    }


migrate_Chess_Api_Player : Evergreen.V59.Chess.Api.Player -> Evergreen.V63.Chess.Api.Player
migrate_Chess_Api_Player old =
    { id = Evergreen.V63.Chess.UserId.UserId old.id

    {- was String, is Chess.UserId.UserId -}
    , name = old.name
    , rating = old.rating
    }


migrate_Chess_Computer_Clock : Evergreen.V59.Chess.Computer.Clock -> Evergreen.V63.Chess.Computer.Clock
migrate_Chess_Computer_Clock old =
    { white = old.white
    , black = old.black
    , increment = old.increment
    , at = old.at
    }


migrate_Chess_Computer_Outcome : Evergreen.V59.Chess.Computer.Outcome -> Evergreen.V63.Chess.Computer.Outcome
migrate_Chess_Computer_Outcome old =
    { winner = old.winner
    , why = old.why
    }


migrate_Chess_Computer_Thinking : Evergreen.V59.Chess.Computer.Thinking -> Evergreen.V63.Chess.Computer.Thinking
migrate_Chess_Computer_Thinking old =
    { id = Evergreen.V63.Chess.Computer.JobId old.id

    {- was String, is Chess.Computer.JobId -}
    , since = old.since
    , found = old.found
    }


migrate_Code_Types_GitWork : Evergreen.V60.Code.Types.GitWork -> Evergreen.V63.Code.Types.GitWork
migrate_Code_Types_GitWork old =
    { request = old.request
    , step = migrate_Code_Types_GitStep old.step
    , token = old.token
    , message = old.message
    , base = Evergreen.V63.Git.CommitHash.CommitHash old.base

    {- was String, is Git.CommitHash.CommitHash -}
    , branch = old.branch
    , modules = old.modules
    , removed = old.removed
    , files = old.files
    , blobs = old.blobs
    }


migrate_CodeEditor_Change : Evergreen.V60.CodeEditor.Change -> Evergreen.V63.CodeEditor.Change
migrate_CodeEditor_Change old =
    { at = old.at
    , removed = old.removed
    , inserted = old.inserted
    }


migrate_CodeEditor_Selection : Evergreen.V60.CodeEditor.Selection -> Evergreen.V63.CodeEditor.Selection
migrate_CodeEditor_Selection old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    }


migrate_CodeEditor_Model : Evergreen.V60.CodeEditor.Model -> Evergreen.V63.CodeEditor.Model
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


migrate_CodeEditor_Style : Evergreen.V60.CodeEditor.Style -> Evergreen.V63.CodeEditor.Style
migrate_CodeEditor_Style old =
    { fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_CodeEditor_Underlines : Evergreen.V60.CodeEditor.Underlines -> Evergreen.V63.CodeEditor.Underlines
migrate_CodeEditor_Underlines old =
    { revision = old.revision
    , regions = old.regions
    }


migrate_Sprite_FontSize : Evergreen.V59.Sprite.FontSize -> Evergreen.V63.Sprite.FontSize
migrate_Sprite_FontSize old =
    case old of
        Evergreen.V59.Sprite.Small ->
            Evergreen.V63.Sprite.Small

        Evergreen.V59.Sprite.Big ->
            Evergreen.V63.Sprite.Big


migrate_Sprite_Sampling : Evergreen.V59.Sprite.Sampling -> Evergreen.V63.Sprite.Sampling
migrate_Sprite_Sampling old =
    case old of
        Evergreen.V59.Sprite.Nearest ->
            Evergreen.V63.Sprite.Nearest

        Evergreen.V59.Sprite.Linear ->
            Evergreen.V63.Sprite.Linear


migrate_Sprite_Segment : Evergreen.V59.Sprite.Segment -> Evergreen.V63.Sprite.Segment
migrate_Sprite_Segment old =
    { text = old.text
    , color = old.color
    , font = migrate_Sprite_Font old.font
    , decorations = List.map migrate_Sprite_Decoration old.decorations
    , link = old.link
    }


migrate_Sprite_Triangle : Evergreen.V59.Sprite.Triangle old_units -> Evergreen.V63.Sprite.Triangle new_units
migrate_Sprite_Triangle old =
    case old of
        Evergreen.V59.Sprite.Triangle w3_x0 ->
            Evergreen.V63.Sprite.Triangle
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


migrate_TextInput_Model : Evergreen.V59.TextInput.Model -> Evergreen.V63.TextInput.Model
migrate_TextInput_Model old =
    { current = migrate_TextInput_State old.current
    , undoHistory = List.map migrate_TextInput_State old.undoHistory
    , redoHistory = List.map migrate_TextInput_State old.redoHistory
    , lastClick = Maybe.map migrate_TextInput_Click old.lastClick
    }


migrate_TextInput_Style : Evergreen.V59.TextInput.Style -> Evergreen.V63.TextInput.Style
migrate_TextInput_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , masked = old.masked
    }


migrate_TextInputMultiline_Model : Evergreen.V59.TextInputMultiline.Model -> Evergreen.V63.TextInputMultiline.Model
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


migrate_TextInputMultiline_Style : Evergreen.V59.TextInputMultiline.Style -> Evergreen.V63.TextInputMultiline.Style
migrate_TextInputMultiline_Style old =
    { font = migrate_Sprite_Font old.font
    , fontSize = migrate_Sprite_FontSize old.fontSize
    , width = Quantity.unsafe (Quantity.unwrap old.width)
    , lines = old.lines
    }


migrate_Ui_NodeId : Evergreen.V60.Ui.NodeId -> Evergreen.V63.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V60.Ui.Padding -> Evergreen.V63.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V60.Ui.RowColumn -> Evergreen.V63.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V60.Ui.Style -> Evergreen.V63.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V60.Ui.NoBorderOrFill ->
            Evergreen.V63.Ui.NoBorderOrFill

        Evergreen.V60.Ui.BorderOnly w3_x0 ->
            Evergreen.V63.Ui.BorderOnly w3_x0

        Evergreen.V60.Ui.FillOnly w3_x0 ->
            Evergreen.V63.Ui.FillOnly w3_x0

        Evergreen.V60.Ui.BorderAndFill w3_x0 ->
            Evergreen.V63.Ui.BorderAndFill w3_x0

        Evergreen.V60.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V63.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V60.Ui.ViewportModel -> Evergreen.V63.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_VideoFile_Piece : Evergreen.V61.VideoFile.Piece -> Evergreen.V63.VideoFile.Piece
migrate_VideoFile_Piece old =
    { bytes = old.bytes
    , pictures = old.pictures
    }


migrate_AudioFile_Format : Evergreen.V61.AudioFile.Format -> Evergreen.V63.AudioFile.Format
migrate_AudioFile_Format old =
    case old of
        Evergreen.V61.AudioFile.Mp3Format w3_x0 ->
            Evergreen.V63.AudioFile.Mp3Format w3_x0

        Evergreen.V61.AudioFile.AacFormat w3_x0 ->
            Evergreen.V63.AudioFile.AacFormat (migrate_AudioFile_AacTrack w3_x0)

        Evergreen.V61.AudioFile.OggFormat w3_x0 ->
            Evergreen.V63.AudioFile.OggFormat w3_x0

        Evergreen.V61.AudioFile.XmFormat w3_x0 ->
            Evergreen.V63.AudioFile.XmFormat w3_x0

        Evergreen.V61.AudioFile.AacPiecesFormat w3_x0 ->
            Evergreen.V63.AudioFile.AacPiecesFormat (migrate_AudioFile_AacPieces w3_x0)


migrate_News_Types_Item : Evergreen.V56.News.Types.Item -> Evergreen.V63.News.Types.Item
migrate_News_Types_Item old =
    case old of
        Evergreen.V56.News.Types.Item w3_x0 ->
            Evergreen.V63.News.Types.Item
                ((\w3_r1 ->
                    { content = List.map migrate_News_Types_Inline w3_r1.content
                    , children = List.map migrate_News_Types_Item w3_r1.children
                    }
                 )
                    w3_x0
                )


migrate_Reddit_Api_Comment : Evergreen.V56.Reddit.Api.Comment -> Evergreen.V63.Reddit.Api.Comment
migrate_Reddit_Api_Comment old =
    { id = Evergreen.V63.Reddit.CommentId.CommentId old.id

    {- was String, is Reddit.CommentId.CommentId -}
    , author = old.author
    , score = old.score
    , created = old.created
    , depth = old.depth
    , pinned = old.pinned
    , body = old.body
    }


migrate_Reddit_Api_Picture : Evergreen.V56.Reddit.Api.Picture -> Evergreen.V63.Reddit.Api.Picture
migrate_Reddit_Api_Picture old =
    { url = old.url
    , width = old.width
    , height = old.height
    }


migrate_Reddit_Api_Listing : Evergreen.V56.Reddit.Api.Listing -> Evergreen.V63.Reddit.Api.Listing
migrate_Reddit_Api_Listing old =
    case old of
        Evergreen.V56.Reddit.Api.Home ->
            Evergreen.V63.Reddit.Api.Home

        Evergreen.V56.Reddit.Api.Popular ->
            Evergreen.V63.Reddit.Api.Popular

        Evergreen.V56.Reddit.Api.Subreddit w3_x0 ->
            Evergreen.V63.Reddit.Api.Subreddit w3_x0


migrate_Reddit_Api_Sort : Evergreen.V56.Reddit.Api.Sort -> Evergreen.V63.Reddit.Api.Sort
migrate_Reddit_Api_Sort old =
    case old of
        Evergreen.V56.Reddit.Api.Hot ->
            Evergreen.V63.Reddit.Api.Hot

        Evergreen.V56.Reddit.Api.New ->
            Evergreen.V63.Reddit.Api.New

        Evergreen.V56.Reddit.Api.Top ->
            Evergreen.V63.Reddit.Api.Top


migrate_Syncthing_Connection : Evergreen.V56.Syncthing.Connection -> Evergreen.V63.Syncthing.Connection
migrate_Syncthing_Connection old =
    { id = Evergreen.V63.Effect.TlsId old.id

    {- was String, is Effect.TlsId -}
    , incoming = migrate_Syncthing_Protocol_Incoming old.incoming
    , accepted = old.accepted
    , heardAt = old.heardAt
    , sentAt = old.sentAt
    }


migrate_Syncthing_FileState : Evergreen.V56.Syncthing.FileState -> Evergreen.V63.Syncthing.FileState
migrate_Syncthing_FileState old =
    case old of
        Evergreen.V56.Syncthing.Deleted ->
            Evergreen.V63.Syncthing.Deleted

        Evergreen.V56.Syncthing.Skipped w3_x0 ->
            Evergreen.V63.Syncthing.Skipped w3_x0

        Evergreen.V56.Syncthing.Waiting ->
            Evergreen.V63.Syncthing.Waiting

        Evergreen.V56.Syncthing.Failed w3_x0 ->
            Evergreen.V63.Syncthing.Failed w3_x0

        Evergreen.V56.Syncthing.Synced w3_x0 ->
            Evergreen.V63.Syncthing.Synced w3_x0


migrate_WebViewer_ImageState : Evergreen.V61.WebViewer.ImageState -> Evergreen.V63.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V61.WebViewer.ImageLoading ->
            Evergreen.V63.WebViewer.ImageLoading

        Evergreen.V61.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V63.WebViewer.ImageLoaded (LargeData.migrate w3_x0)

        Evergreen.V61.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V63.WebViewer.ImageFailed w3_x0


migrate_Streamed_Streamed : Evergreen.V61.Streamed.Streamed -> Evergreen.V63.Streamed.Streamed
migrate_Streamed_Streamed old =
    case old of
        Evergreen.V61.Streamed.Streamed w3_x0 ->
            Evergreen.V63.Streamed.Streamed
                ((\w3_r1 ->
                    { video = migrate_VideoFile_VideoFile w3_r1.video, sound = migrate_AudioFile_AudioFile w3_r1.sound }
                 )
                    w3_x0
                )


migrate_Streamed_Track : Evergreen.V61.Streamed.Track -> Evergreen.V63.Streamed.Track
migrate_Streamed_Track old =
    case old of
        Evergreen.V61.Streamed.Pictures ->
            Evergreen.V63.Streamed.Pictures

        Evergreen.V61.Streamed.Sound ->
            Evergreen.V63.Streamed.Sound


migrate_AtChat_UploadState : Evergreen.V62.AtChat.UploadState -> Evergreen.V63.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V62.AtChat.Encrypting ->
            Evergreen.V63.AtChat.Encrypting

        Evergreen.V62.AtChat.Uploading ->
            Evergreen.V63.AtChat.Uploading

        Evergreen.V62.AtChat.Uploaded w3_x0 ->
            Evergreen.V63.AtChat.Uploaded w3_x0

        Evergreen.V62.AtChat.UploadFailed w3_x0 ->
            Evergreen.V63.AtChat.UploadFailed w3_x0


migrate_Bluesky_Api_Card : Evergreen.V56.Bluesky.Api.Card -> Evergreen.V63.Bluesky.Api.Card
migrate_Bluesky_Api_Card old =
    { url = old.url
    , title = old.title
    , description = old.description
    , thumb = old.thumb
    }


migrate_Bluesky_Api_Picture : Evergreen.V56.Bluesky.Api.Picture -> Evergreen.V63.Bluesky.Api.Picture
migrate_Bluesky_Api_Picture old =
    { url = old.url
    , alt = old.alt
    , size = old.size
    }


migrate_Bluesky_Api_Quote : Evergreen.V56.Bluesky.Api.Quote -> Evergreen.V63.Bluesky.Api.Quote
migrate_Bluesky_Api_Quote old =
    case old of
        Evergreen.V56.Bluesky.Api.Quoted w3_x0 ->
            Evergreen.V63.Bluesky.Api.Quoted
                ((\w3_r1 ->
                    { uri = Evergreen.V63.Bluesky.PostUri.PostUri w3_r1.uri

                    {- was String, is Bluesky.PostUri.PostUri -}
                    , author = migrate_Bluesky_Api_Author w3_r1.author
                    , text = List.map migrate_Bluesky_Api_Span w3_r1.text
                    , date = w3_r1.date
                    , hasMore = w3_r1.hasMore
                    }
                 )
                    w3_x0
                )

        Evergreen.V56.Bluesky.Api.QuoteUnavailable ->
            Evergreen.V63.Bluesky.Api.QuoteUnavailable


migrate_Bluesky_Api_Span : Evergreen.V56.Bluesky.Api.Span -> Evergreen.V63.Bluesky.Api.Span
migrate_Bluesky_Api_Span old =
    { text = old.text
    , link = old.link
    }


migrate_Code_Types_GitStep : Evergreen.V60.Code.Types.GitStep -> Evergreen.V63.Code.Types.GitStep
migrate_Code_Types_GitStep old =
    case old of
        Evergreen.V60.Code.Types.GettingBase ->
            Evergreen.V63.Code.Types.GettingBase

        Evergreen.V60.Code.Types.SendingFile w3_x0 ->
            Evergreen.V63.Code.Types.SendingFile w3_x0

        Evergreen.V60.Code.Types.MakingTree ->
            Evergreen.V63.Code.Types.MakingTree

        Evergreen.V60.Code.Types.MakingCommit ->
            Evergreen.V63.Code.Types.MakingCommit

        Evergreen.V60.Code.Types.Pushing w3_x0 ->
            Evergreen.V63.Code.Types.Pushing (Evergreen.V63.Git.CommitHash.CommitHash w3_x0)

        Evergreen.V60.Code.Types.MakingBranch w3_x0 w3_x1 ->
            Evergreen.V63.Code.Types.MakingBranch (Evergreen.V63.Git.CommitHash.CommitHash w3_x0) w3_x1


migrate_CodeEditor_Changes : Evergreen.V60.CodeEditor.Changes -> Evergreen.V63.CodeEditor.Changes
migrate_CodeEditor_Changes old =
    { revision = old.revision
    , key = old.key
    , ranges = old.ranges
    }


migrate_TextInput_Click : Evergreen.V59.TextInput.Click -> Evergreen.V63.TextInput.Click
migrate_TextInput_Click old =
    { time = old.time
    , clicks = old.clicks
    , index = old.index
    }


migrate_Sprite_Decoration : Evergreen.V59.Sprite.Decoration -> Evergreen.V63.Sprite.Decoration
migrate_Sprite_Decoration old =
    case old of
        Evergreen.V59.Sprite.Underline ->
            Evergreen.V63.Sprite.Underline

        Evergreen.V59.Sprite.Strikethrough ->
            Evergreen.V63.Sprite.Strikethrough


migrate_Sprite_Font : Evergreen.V59.Sprite.Font -> Evergreen.V63.Sprite.Font
migrate_Sprite_Font old =
    case old of
        Evergreen.V59.Sprite.Sans w3_x0 ->
            Evergreen.V63.Sprite.Sans (migrate_Sprite_Style w3_x0)

        Evergreen.V59.Sprite.Mono ->
            Evergreen.V63.Sprite.Mono


migrate_Sprite_Tile : Evergreen.V59.Sprite.Tile -> Evergreen.V63.Sprite.Tile
migrate_Sprite_Tile old =
    { left = old.left
    , top = old.top
    , width = old.width
    , height = old.height
    , edge = Evergreen.V63.Sprite.Repeat

    {- edge is new in version 63 -}
    }


migrate_Sprite_UvSpace : Evergreen.V59.Sprite.UvSpace -> Evergreen.V63.Sprite.UvSpace
migrate_Sprite_UvSpace old =
    case old of
        Evergreen.V59.Sprite.AtlasPixels ->
            Evergreen.V63.Sprite.AtlasPixels

        Evergreen.V59.Sprite.InSprite w3_x0 ->
            Evergreen.V63.Sprite.InSprite w3_x0

        Evergreen.V59.Sprite.InImage ->
            Evergreen.V63.Sprite.AtlasPixels

        {- InImage is gone in version 63 -}
        Evergreen.V59.Sprite.InChunk w3_x0 ->
            Evergreen.V63.Sprite.InChunk w3_x0

        Evergreen.V59.Sprite.InEmoji w3_x0 ->
            Evergreen.V63.Sprite.InEmoji w3_x0

        Evergreen.V59.Sprite.InVideo w3_x0 ->
            Evergreen.V63.Sprite.InVideo
                ((\w3_r1 ->
                    { video = Evergreen.V63.VideoFile.FileId.FileId w3_r1.video

                    {- was Int, is VideoFile.FileId.FileId -}
                    , time = Quantity.unsafe (Quantity.unwrap w3_r1.time)
                    }
                 )
                    w3_x0
                )

        Evergreen.V59.Sprite.InPlacedVideo w3_x0 ->
            Evergreen.V63.Sprite.InPlacedVideo w3_x0


migrate_Sprite_Vertex : Evergreen.V59.Sprite.Vertex -> Evergreen.V63.Sprite.Vertex
migrate_Sprite_Vertex old =
    { x = old.x
    , y = old.y
    , u = old.u
    , v = old.v
    }


migrate_TextInput_State : Evergreen.V59.TextInput.State -> Evergreen.V63.TextInput.State
migrate_TextInput_State old =
    { cursorPosition = old.cursorPosition
    , cursorSize = old.cursorSize
    , text = old.text
    }


migrate_AudioFile_AacPieces : Evergreen.V61.AudioFile.AacPieces -> Evergreen.V63.AudioFile.AacPieces
migrate_AudioFile_AacPieces old =
    { info = old.info
    , skip = old.skip
    , samples = old.samples
    , pieces = old.pieces
    , have = Dict.map (\_ -> migrate_AudioFile_AacPiece) old.have
    }


migrate_AudioFile_AacTrack : Evergreen.V61.AudioFile.AacTrack -> Evergreen.V63.AudioFile.AacTrack
migrate_AudioFile_AacTrack old =
    { info = old.info
    , skip = old.skip
    , samples = old.samples
    , frames = old.frames
    , table = old.table
    }


migrate_News_Types_Inline : Evergreen.V56.News.Types.Inline -> Evergreen.V63.News.Types.Inline
migrate_News_Types_Inline old =
    case old of
        Evergreen.V56.News.Types.Text w3_x0 ->
            Evergreen.V63.News.Types.Text w3_x0

        Evergreen.V56.News.Types.WikiLink w3_x0 ->
            Evergreen.V63.News.Types.WikiLink w3_x0

        Evergreen.V56.News.Types.ExternalLink w3_x0 ->
            Evergreen.V63.News.Types.ExternalLink w3_x0

        Evergreen.V56.News.Types.Toggle w3_x0 ->
            Evergreen.V63.News.Types.Toggle (migrate_News_Types_Emphasis w3_x0)


migrate_Syncthing_Protocol_Incoming :
    Evergreen.V56.Syncthing.Protocol.Incoming
    -> Evergreen.V63.Syncthing.Protocol.Incoming
migrate_Syncthing_Protocol_Incoming old =
    { chunks = old.chunks
    , size = old.size
    , needed = old.needed
    , greeted = old.greeted
    }


migrate_WebViewer_Picture : Evergreen.V61.WebViewer.Picture -> Evergreen.V63.WebViewer.Picture
migrate_WebViewer_Picture old =
    old


migrate_Sprite_Style : Evergreen.V59.Sprite.Style -> Evergreen.V63.Sprite.Style
migrate_Sprite_Style old =
    case old of
        Evergreen.V59.Sprite.Regular ->
            Evergreen.V63.Sprite.Regular

        Evergreen.V59.Sprite.Bold ->
            Evergreen.V63.Sprite.Bold

        Evergreen.V59.Sprite.Italic ->
            Evergreen.V63.Sprite.Italic

        Evergreen.V59.Sprite.BoldItalic ->
            Evergreen.V63.Sprite.BoldItalic


migrate_AudioFile_AacPiece : Evergreen.V61.AudioFile.AacPiece -> Evergreen.V63.AudioFile.AacPiece
migrate_AudioFile_AacPiece old =
    { first = old.first
    , bytes = old.bytes
    , frames = old.frames
    }


migrate_News_Types_Emphasis : Evergreen.V56.News.Types.Emphasis -> Evergreen.V63.News.Types.Emphasis
migrate_News_Types_Emphasis old =
    case old of
        Evergreen.V56.News.Types.ToggleItalic ->
            Evergreen.V63.News.Types.ToggleItalic

        Evergreen.V56.News.Types.ToggleBold ->
            Evergreen.V63.News.Types.ToggleBold

        Evergreen.V56.News.Types.ToggleBoldItalic ->
            Evergreen.V63.News.Types.ToggleBoldItalic
