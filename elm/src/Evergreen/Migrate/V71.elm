module Evergreen.Migrate.V71 exposing (migrate_Ui_ScreenRecording, migrate_WebViewer_Picture_Picture, model)

{-| How a Model saved by version 70 becomes one of version 71 (changed: AtChat.PictureState, Bluesky.PictureState, Doom.Machine.Running, Doom.Model, Doom.Types.UiId, ElmDoom.Automap.State, Main.Model, Paint.Canvas, Paint.Types.UiId, Reddit.PictureState, SystemInfo.Types.UiId, WebViewer.ImageState, YouTube.Api.Channel, YouTube.Model, YouTube.Page, YouTube.PictureState, YouTube.Types.UiId; new: ActiveTime.ActiveTime, ActiveTime.Day, ActiveTime.HourOfDay, ActiveTime.HourUse, ActiveTime.Input, SystemInfo.Model, SystemInfo.Types.Period, SystemInfo.Types.Tab, WebViewer.Picture.Stored, YouTube.PictureAddress; gone: WebViewer.Picture).

tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it
wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess
after it, check that, and delete the word and its comment. The rest is
yours to change too; it's only ever written once. Starting values of the types that
changed or are new, such as an app's `init : Model`, are there to use, as
`Evergreen.V71.<Module>.init`; `make migration` drops the unused ones once this is filled in.

Version 71 shares the modules that didn't change with earlier versions, so
their types are the same types and are passed on as they are: Evergreen.V59.Aac, Evergreen.V64.About.Types, Evergreen.V60.AppList, Evergreen.V69.AsciiCollab, Evergreen.V69.AsciiCollab.LocalGrid, Evergreen.V69.AsciiCollab.Types, Evergreen.V59.AtChat.BackendMsgLog, Evergreen.V65.AtChat.Call, Evergreen.V59.AtChat.ChannelDescription, Evergreen.V59.AtChat.ChannelName, Evergreen.V59.AtChat.CssPixels, Evergreen.V64.AtChat.CustomEmoji, Evergreen.V59.AtChat.Discord, Evergreen.V59.AtChat.DiscordUserData, Evergreen.V65.AtChat.DmChannel, Evergreen.V65.AtChat.DmChannelId, Evergreen.V65.AtChat.Drawing, Evergreen.V59.AtChat.Effect.Http, Evergreen.V59.AtChat.Effect.Lamdera, Evergreen.V59.AtChat.Effect.Time, Evergreen.V59.AtChat.Effect.Websocket, Evergreen.V59.AtChat.EmailAddress, Evergreen.V64.AtChat.Embed, Evergreen.V65.AtChat.Emoji, Evergreen.V59.AtChat.Encryption, Evergreen.V59.AtChat.FileName, Evergreen.V64.AtChat.FileStatus, Evergreen.V65.AtChat.Game, Evergreen.V65.AtChat.Go, Evergreen.V59.AtChat.GuildName, Evergreen.V65.AtChat.Id, Evergreen.V59.AtChat.IdArray, Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers, Evergreen.V59.AtChat.Local, Evergreen.V65.AtChat.LocalState, Evergreen.V65.AtChat.Log, Evergreen.V59.AtChat.MembersAndOwner, Evergreen.V65.AtChat.Message, Evergreen.V65.AtChat.MessageArray, Evergreen.V65.AtChat.MuteSettings, Evergreen.V65.AtChat.Pages.Admin, Evergreen.V65.AtChat.Pagination, Evergreen.V65.AtChat.PeerToPeer, Evergreen.V59.AtChat.PersonName, Evergreen.V59.AtChat.Ports, Evergreen.V59.AtChat.Postmark, Evergreen.V65.AtChat.Protocol, Evergreen.V59.AtChat.Range, Evergreen.V65.AtChat.RichText, Evergreen.V59.AtChat.SafeFloat, Evergreen.V59.AtChat.SecretId, Evergreen.V59.AtChat.SessionIdHash, Evergreen.V65.AtChat.SetViewing, Evergreen.V65.AtChat.SheepGame, Evergreen.V59.AtChat.Slack, Evergreen.V64.AtChat.Sticker, Evergreen.V65.AtChat.TextEditor, Evergreen.V65.AtChat.Thread, Evergreen.V59.AtChat.TimeInMinutes, Evergreen.V65.AtChat.ToBackendLog, Evergreen.V69.AtChat.Types, Evergreen.V59.AtChat.UInt64, Evergreen.V59.AtChat.Url, Evergreen.V65.AtChat.User, Evergreen.V59.AtChat.UserAgent, Evergreen.V59.AtChat.UserColor, Evergreen.V65.AtChat.UserSession, Evergreen.V65.AtChat.VisibleMessages, Evergreen.V65.AtChat.WordSpellingGame, Evergreen.V59.AtChat.X25519, Evergreen.V63.Atlas, Evergreen.V70.Audio, Evergreen.V63.Audio.SourceId, Evergreen.V70.AudioFile, Evergreen.V70.AuditLog, Evergreen.V63.Blogs.PostId, Evergreen.V69.Blogs.Types, Evergreen.V63.Bluesky.Api, Evergreen.V63.Bluesky.Did, Evergreen.V63.Bluesky.PostUri, Evergreen.V69.Bluesky.Types, Evergreen.V57.BootInfo, Evergreen.V57.Brightness, Evergreen.V69.Calculator, Evergreen.V69.Calculator.Types, Evergreen.V63.Calendar, Evergreen.V61.Calendar.ICal, Evergreen.V63.Calendar.LinkId, Evergreen.V69.Calendar.Types, Evergreen.V61.Calendar.Zone, Evergreen.V64.Chess, Evergreen.V63.Chess.Api, Evergreen.V64.Chess.Board, Evergreen.V59.Chess.Bot, Evergreen.V63.Chess.Computer, Evergreen.V63.Chess.GameId, Evergreen.V63.Chess.History, Evergreen.V59.Chess.Rules, Evergreen.V59.Chess.Sounds, Evergreen.V59.Chess.Stream, Evergreen.V69.Chess.Types, Evergreen.V63.Chess.UserId, Evergreen.V69.Code, Evergreen.V34.Code.Annotate, Evergreen.V60.Code.Fields, Evergreen.V29.Code.Index, Evergreen.V56.Code.Locals, Evergreen.V60.Code.Module, Evergreen.V63.Code.StashId, Evergreen.V69.Code.Types, Evergreen.V60.Code.Undo, Evergreen.V66.CodeEditor, Evergreen.V60.CodeEditor.Declarations, Evergreen.V66.CodeEditor.Document, Evergreen.V57.Color, Evergreen.V37.Compiler.Checker, Evergreen.V29.Compiler.Core.Annotation, Evergreen.V29.Compiler.Core.Name, Evergreen.V54.Compiler.Core.Snippet, Evergreen.V60.Compiler.IR.Source, Evergreen.V29.Compiler.IR.Source.Shader, Evergreen.V60.Compiler.Parse.Declaration, Evergreen.V60.Compiler.Parse.Module, Evergreen.V64.Coord, Evergreen.V29.Data.Map, Evergreen.V64.Display, Evergreen.V70.Doom.Controls, Evergreen.V70.Doom.Screen, Evergreen.V70.Doom.Sounds, Evergreen.V70.Doom.Wads, Evergreen.V53.Drawing, Evergreen.V69.Editor, Evergreen.V69.Editor.Types, Evergreen.V63.Effect, Evergreen.V70.ElmDoom.Angle, Evergreen.V70.ElmDoom.Audio.Music, Evergreen.V70.ElmDoom.Audio.Sound, Evergreen.V70.ElmDoom.Config, Evergreen.V70.ElmDoom.Data, Evergreen.V70.ElmDoom.Defs, Evergreen.V70.ElmDoom.Demo, Evergreen.V70.ElmDoom.Event, Evergreen.V70.ElmDoom.Finale, Evergreen.V70.ElmDoom.Fixed, Evergreen.V70.ElmDoom.Game, Evergreen.V70.ElmDoom.Gfx, Evergreen.V70.ElmDoom.Hud.Messages, Evergreen.V70.ElmDoom.Hud.StatusBar, Evergreen.V70.ElmDoom.Info.MobjType, Evergreen.V70.ElmDoom.Info.Sfx, Evergreen.V70.ElmDoom.Info.Sprite, Evergreen.V70.ElmDoom.Info.State, Evergreen.V70.ElmDoom.Input, Evergreen.V70.ElmDoom.Intermission, Evergreen.V70.ElmDoom.Level, Evergreen.V70.ElmDoom.Menu, Evergreen.V70.ElmDoom.Mobj, Evergreen.V70.ElmDoom.Play.Env, Evergreen.V70.ElmDoom.Play.Setup, Evergreen.V70.ElmDoom.Player, Evergreen.V70.ElmDoom.Random, Evergreen.V70.ElmDoom.Render.Mem, Evergreen.V70.ElmDoom.Sound, Evergreen.V70.ElmDoom.Thinker, Evergreen.V70.ElmDoom.Ticcmd, Evergreen.V70.ElmDoom.Video, Evergreen.V70.ElmDoom.Video.Internal, Evergreen.V70.ElmDoom.Wad, Evergreen.V70.ElmDoom.Wipe, Evergreen.V70.ElmDoom.World, Evergreen.V66.ElmSyntax, Evergreen.V69.Elmboy, Evergreen.V69.Email, Evergreen.V63.Email.Imap, Evergreen.V69.Email.Types, Evergreen.V63.Email.Uid, Evergreen.V56.Emoji, Evergreen.V64.FilePicker.Types, Evergreen.V57.GameBoy.Catalogue, Evergreen.V69.GameBoy.Types, Evergreen.V59.Generated.PackageSources, Evergreen.V63.Git.CommitHash, Evergreen.V69.Git.Types, Evergreen.V70.GoGame, Evergreen.V68.GoGame.Bot, Evergreen.V68.GoGame.Rules, Evergreen.V69.GoGame.Types, Evergreen.V69.HackerNews, Evergreen.V69.HackerNews.Types, Evergreen.V46.HostMessage, Evergreen.V64.Image, Evergreen.V65.ImageCache, Evergreen.V68.Inspect, Evergreen.V69.Install, Evergreen.V69.Install.Types, Evergreen.V68.Interpreter.Machine, Evergreen.V68.Interpreter.Program, Evergreen.V70.Interpreter.Shims, Evergreen.V60.Interpreter.Syntax, Evergreen.V68.Interpreter.Types, Evergreen.V57.Layout, Evergreen.V64.LiveVideo, Evergreen.V69.MediaViewer.Types, Evergreen.V70.MediaViewer.Videos, Evergreen.V65.Microphone, Evergreen.V69.MidiViewer, Evergreen.V40.MidiViewer.Midi, Evergreen.V54.MidiViewer.MidiFile, Evergreen.V69.MidiViewer.Types, Evergreen.V57.ModelViewer, Evergreen.V69.ModelViewer.Types, Evergreen.V56.Mp3, Evergreen.V61.Mp4, Evergreen.V68.MsgHistory, Evergreen.V70.Music, Evergreen.V56.Music.Archive, Evergreen.V63.Music.SongId, Evergreen.V69.Music.Types, Evergreen.V69.Network, Evergreen.V29.Network.Ipv4, Evergreen.V69.Network.Types, Evergreen.V29.Network.Wpa2Password, Evergreen.V69.News.Types, Evergreen.V59.Nonempty, Evergreen.V52.NonemptyArray, Evergreen.V59.NonemptyDict, Evergreen.V59.NonemptySet, Evergreen.V59.NonemptyString, Evergreen.V58.Notifications, Evergreen.V59.OneOrGreater, Evergreen.V62.Opus, Evergreen.V64.Opus.Encoder, Evergreen.V69.Paint.ColorSpace, Evergreen.V56.PictureInfo, Evergreen.V69.Reddit.Api, Evergreen.V63.Reddit.CommentId, Evergreen.V69.Reddit.Messages, Evergreen.V63.Reddit.PostId, Evergreen.V70.Reddit.Types, Evergreen.V70.Replay, Evergreen.V70.Replay.Stepper, Evergreen.V70.Replay.Types, Evergreen.V66.Rules.AllConstructors, Evergreen.V60.Rules.Ast, Evergreen.V66.Rules.Config, Evergreen.V62.Rules.Halts, Evergreen.V62.Rules.Halts.SizeChange, Evergreen.V66.Rules.Local, Evergreen.V66.Rules.ModuleHeaders, Evergreen.V60.Rules.OnlyOwnUiIds, Evergreen.V66.Rules.Project, Evergreen.V60.Rules.QualifiedImports, Evergreen.V66.Rules.Run, Evergreen.V66.Rules.UnusedCode, Evergreen.V66.Rules.UnusedExports, Evergreen.V57.SoundVolume, Evergreen.V58.SourceCode, Evergreen.V56.Spreadsheet, Evergreen.V69.Spreadsheet.Types, Evergreen.V66.Sprite, Evergreen.V58.Sprites, Evergreen.V56.StartupSound, Evergreen.V70.Streamed, Evergreen.V68.Syncthing, Evergreen.V63.Syncthing.DeviceId, Evergreen.V63.Syncthing.FolderId, Evergreen.V56.Syncthing.Protobuf, Evergreen.V67.Syncthing.Protocol, Evergreen.V69.Syncthing.Types, Evergreen.V70.TextCursor, Evergreen.V66.TextInput, Evergreen.V67.TextInputMultiline, Evergreen.V57.TicTacToe, Evergreen.V69.TicTacToe.Types, Evergreen.V66.TypeCheck, Evergreen.V60.TypeCheck.Changes, Evergreen.V66.TypeCheck.Run, Evergreen.V66.TypeCheck.Saved, Evergreen.V54.Units, Evergreen.V64.VectorEditor, Evergreen.V49.VectorEditor.Fill, Evergreen.V69.VectorEditor.Types, Evergreen.V70.VideoFile, Evergreen.V64.VideoFile.FileId, Evergreen.V64.VideoStream, Evergreen.V61.Vorbis, Evergreen.V63.Weather, Evergreen.V69.Weather.Types, Evergreen.V69.WebViewer.Types, Evergreen.V56.Wikipedia.Api, Evergreen.V69.Wikipedia.Types, Evergreen.V70.Workers, Evergreen.V59.WorldMap.Api, Evergreen.V69.WorldMap.Types, Evergreen.V61.Xm, Evergreen.V63.YouTube.Bilibili, Evergreen.V62.YouTube.Subtitles.
A function of version 71 can still be called as `Evergreen.V71.<Module>.<name>`:
`make migration` then names the module it's in, or copies it if no earlier copy has it.

-}

import Array
import Evergreen.V52.NonemptyArray
import Evergreen.V59.AtChat.Encryption
import Evergreen.V64.Bluesky
import Evergreen.V64.SavedPictures
import Evergreen.V64.WebViewer.Picture
import Evergreen.V64.WorldMap
import Evergreen.V69.Paint
import Evergreen.V69.Paint.Types
import Evergreen.V69.SystemInfo.Types
import Evergreen.V69.YouTube.Api
import Evergreen.V69.YouTube.Types
import Evergreen.V69.YouTube.Vimeo
import Evergreen.V70.AtChat
import Evergreen.V70.Blogs
import Evergreen.V70.Doom
import Evergreen.V70.Doom.Machine
import Evergreen.V70.Doom.Types
import Evergreen.V70.ElmDoom.Automap
import Evergreen.V70.ElmDoom.Engine
import Evergreen.V70.ElmDoom.Render.Data
import Evergreen.V70.ElmDoom.Render.Internal
import Evergreen.V70.ElmDoom.Shell
import Evergreen.V70.FilePicker
import Evergreen.V70.GameBoy
import Evergreen.V70.Main
import Evergreen.V70.MediaViewer
import Evergreen.V70.PictureZoom
import Evergreen.V70.Reddit
import Evergreen.V70.TextCursor
import Evergreen.V70.Ui
import Evergreen.V70.UiId
import Evergreen.V70.WebViewer
import Evergreen.V70.Wikipedia
import Evergreen.V70.YouTube
import Evergreen.V70.YouTube.Player
import Evergreen.V71.ActiveTime
import Evergreen.V71.AtChat
import Evergreen.V71.Blogs
import Evergreen.V71.Bluesky
import Evergreen.V71.Doom
import Evergreen.V71.Doom.Machine
import Evergreen.V71.Doom.Types
import Evergreen.V71.ElmDoom.Automap
import Evergreen.V71.ElmDoom.Engine
import Evergreen.V71.ElmDoom.Render.Data
import Evergreen.V71.ElmDoom.Render.Internal
import Evergreen.V71.ElmDoom.Shell
import Evergreen.V71.FilePicker
import Evergreen.V71.GameBoy
import Evergreen.V71.Main
import Evergreen.V71.MediaViewer
import Evergreen.V71.Paint
import Evergreen.V71.Paint.Types
import Evergreen.V71.PictureZoom
import Evergreen.V71.Reddit
import Evergreen.V71.SavedPictures
import Evergreen.V71.SystemInfo
import Evergreen.V71.SystemInfo.Types
import Evergreen.V71.Ui
import Evergreen.V71.UiId
import Evergreen.V71.WebViewer
import Evergreen.V71.WebViewer.Picture
import Evergreen.V71.Wikipedia
import Evergreen.V71.WorldMap
import Evergreen.V71.YouTube
import Evergreen.V71.YouTube.Api
import Evergreen.V71.YouTube.Player
import Evergreen.V71.YouTube.Types
import Evergreen.V71.YouTube.Vimeo
import Interned
import LargeData
import Quantity
import SeqDict
import SeqSet


model : Evergreen.V70.Main.Model -> Evergreen.V71.Main.Model
model old =
    migrate_Main_Model old


migrate_Main_Model : Evergreen.V70.Main.Model -> Evergreen.V71.Main.Model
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
    , activeTime = Evergreen.V71.ActiveTime.empty

    {- activeTime is new in version 71 -}
    , systemInfo = Evergreen.V71.SystemInfo.init
    , bootInfo = old.bootInfo
    , brightness = old.brightness
    , volume = old.volume
    , appVolumes =
        SeqDict.fromList
            (List.map (\( w3_p1_k, w3_p1_v ) -> ( migrate_UiId_App w3_p1_k, w3_p1_v )) (SeqDict.toList old.appVolumes))
    , news = old.news
    , hackerNews = old.hackerNews
    , email = old.email
    , webViewer = migrate_WebViewer_Model old.webViewer
    , asciiCollab = old.asciiCollab
    , calculator = old.calculator
    , ticTacToe = old.ticTacToe
    , paint = migrate_Paint_Model old.paint
    , vectorEditor = old.vectorEditor
    , editor = old.editor
    , confirmPower = Maybe.map migrate_Main_PowerAction old.confirmPower
    , code = old.code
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
    , git = old.git
    , modelViewer = old.modelViewer
    , midiViewer = old.midiViewer
    , screenCapture = Maybe.map migrate_Main_ScreenCapture old.screenCapture
    , media = List.map migrate_MediaViewer_Item old.media
    , savedPictures = migrate_SavedPictures_Model old.savedPictures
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
    , replay = old.replay
    , msgHistory = old.msgHistory
    , auditLog = old.auditLog
    , calendar = old.calendar
    , youTube = migrate_YouTube_Model old.youTube
    , goGame = old.goGame
    , doom = migrate_Doom_Model old.doom
    , pointerCaptured = old.pointerCaptured
    }


migrate_AtChat_Model : Evergreen.V70.AtChat.Model -> Evergreen.V71.AtChat.Model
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


migrate_Blogs_Model : Evergreen.V70.Blogs.Model -> Evergreen.V71.Blogs.Model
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


migrate_Bluesky_Model : Evergreen.V64.Bluesky.Model -> Evergreen.V71.Bluesky.Model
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


migrate_Doom_Model : Evergreen.V70.Doom.Model -> Evergreen.V71.Doom.Model
migrate_Doom_Model old =
    { address = old.address
    , games = List.map migrate_Doom_Game old.games
    , playing = old.playing
    , settings = old.settings
    , bindings = old.bindings
    , controls = migrate_Doom_Controls old.controls
    , fullScreen = False
    , fullScreenNotice = Quantity.zero
    , download = Maybe.map migrate_Doom_Download old.download
    , requestCount = old.requestCount
    , notice = migrate_Doom_Notice old.notice
    , removing = old.removing
    }


migrate_FilePicker_Model : Evergreen.V70.FilePicker.Model -> Evergreen.V71.FilePicker.Model
migrate_FilePicker_Model old =
    Maybe.map (\w3_r2 -> { for = migrate_UiId_App w3_r2.for, tab = w3_r2.tab }) old


migrate_GameBoy_Model : Evergreen.V70.GameBoy.Model -> Evergreen.V71.GameBoy.Model
migrate_GameBoy_Model old =
    { address = old.address
    , games = List.map migrate_GameBoy_Game old.games
    , playing = Maybe.map migrate_GameBoy_Playing old.playing
    , brightness = old.brightness
    , contrast = old.contrast
    , catalogue = migrate_GameBoy_Catalogue old.catalogue
    , slot = old.slot
    , search = migrate_GameBoy_Search old.search
    , shownCount = old.shownCount
    , pictures = SeqDict.map (\_ -> migrate_GameBoy_PictureEntry) old.pictures
    , download = Maybe.map migrate_GameBoy_Download old.download
    , requestCount = old.requestCount
    , notice = migrate_GameBoy_Notice old.notice
    , removing = old.removing
    }


migrate_Main_PowerAction : Evergreen.V70.Main.PowerAction -> Evergreen.V71.Main.PowerAction
migrate_Main_PowerAction old =
    case old of
        Evergreen.V70.Main.PowerOff ->
            Evergreen.V71.Main.PowerOff

        Evergreen.V70.Main.Restart ->
            Evergreen.V71.Main.Restart


migrate_Main_ScreenCapture : Evergreen.V70.Main.ScreenCapture -> Evergreen.V71.Main.ScreenCapture
migrate_Main_ScreenCapture old =
    case old of
        Evergreen.V70.Main.PrintScreenHeld w3_x0 ->
            Evergreen.V71.Main.PrintScreenHeld
                ((\w3_r1 ->
                    { display = w3_r1.display
                    , screenshot = migrate_Ui_Screenshot w3_r1.screenshot
                    , since = w3_r1.since
                    }
                 )
                    w3_x0
                )

        Evergreen.V70.Main.Recording w3_x0 ->
            Evergreen.V71.Main.Recording
                ((\w3_r1 -> { display = w3_r1.display, recording = migrate_Ui_ScreenRecording w3_r1.recording }) w3_x0)


migrate_MediaViewer_Item : Evergreen.V70.MediaViewer.Item -> Evergreen.V71.MediaViewer.Item
migrate_MediaViewer_Item old =
    case old of
        Evergreen.V70.MediaViewer.Recording w3_x0 ->
            Evergreen.V71.MediaViewer.Recording (LargeData.migrate w3_x0)

        Evergreen.V70.MediaViewer.SavedPicture w3_x0 ->
            Evergreen.V71.MediaViewer.SavedPicture (migrate_SavedPictures_SavedPicture w3_x0)

        Evergreen.V70.MediaViewer.Video w3_x0 ->
            Evergreen.V71.MediaViewer.Video w3_x0


migrate_MediaViewer_Model : Evergreen.V70.MediaViewer.Model -> Evergreen.V71.MediaViewer.Model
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
    , videos = old.videos
    }


migrate_Paint_Model : Evergreen.V69.Paint.Model -> Evergreen.V71.Paint.Model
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


migrate_PictureZoom_Model : Evergreen.V70.PictureZoom.Model -> Evergreen.V71.PictureZoom.Model
migrate_PictureZoom_Model old =
    { zoom = Maybe.map migrate_PictureZoom_Zoom old.zoom
    , count = old.count
    }


migrate_Reddit_Model : Evergreen.V70.Reddit.Model -> Evergreen.V71.Reddit.Model
migrate_Reddit_Model old =
    { cookie = old.cookie
    , name = old.name
    , visit = migrate_Reddit_Visit old.visit
    , back = List.map migrate_Reddit_Visit old.back
    , pictures = SeqDict.map (\_ -> migrate_Reddit_PictureEntry) old.pictures
    , counter = old.counter
    , revealed = old.revealed
    , loginProblem = old.loginProblem
    , oldMessages = old.oldMessages
    , oldLoading = migrate_Reddit_Loading old.oldLoading
    , chatLogin = old.chatLogin
    , chats = old.chats
    , chatLoading = migrate_Reddit_Loading old.chatLoading
    , older = Maybe.map migrate_Reddit_OlderMessages old.older
    }


migrate_SavedPictures_Model : Evergreen.V64.SavedPictures.Model -> Evergreen.V71.SavedPictures.Model
migrate_SavedPictures_Model old =
    { saves = SeqDict.map (\_ -> migrate_SavedPictures_Save) old.saves
    , count = old.count
    }


migrate_SystemInfo_Types_FrameTiming :
    Evergreen.V69.SystemInfo.Types.FrameTiming
    -> Evergreen.V71.SystemInfo.Types.FrameTiming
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
    Evergreen.V69.SystemInfo.Types.RendererInfo
    -> Evergreen.V71.SystemInfo.Types.RendererInfo
migrate_SystemInfo_Types_RendererInfo old =
    { gpu = old.gpu
    , name = old.name
    , hardwareCursor = old.hardwareCursor
    }


migrate_SystemInfo_Types_Sleeps : Evergreen.V69.SystemInfo.Types.Sleeps -> Evergreen.V71.SystemInfo.Types.Sleeps
migrate_SystemInfo_Types_Sleeps old =
    { reports = List.map migrate_SystemInfo_Types_SleepReport old.reports
    , noDriver = old.noDriver
    }


migrate_SystemInfo_Types_SystemStats :
    Evergreen.V69.SystemInfo.Types.SystemStats
    -> Evergreen.V71.SystemInfo.Types.SystemStats
migrate_SystemInfo_Types_SystemStats old =
    { cores = old.cores
    , cpu = old.cpu
    , cpuElm = old.cpuElm
    , cpuHost = old.cpuHost
    , cpuGpu = old.cpuGpu
    , memUsed = old.memUsed
    , memTotal = old.memTotal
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


migrate_Ui_LazyCache : Evergreen.V70.Ui.LazyCache old_id -> Evergreen.V71.Ui.LazyCache new_id
migrate_Ui_LazyCache old =
    Evergreen.V71.Ui.noLazyCache


migrate_Ui_Model : (old_id -> new_id) -> Evergreen.V70.Ui.Model old_id -> Evergreen.V71.Ui.Model new_id
migrate_Ui_Model migrate_id old =
    { focus = Maybe.map migrate_id old.focus
    , uiState = migrate_Ui_UiState migrate_id old.uiState
    , mouseStill =
        (\w3_r1 -> { at = w3_r1.at, seconds = Quantity.unsafe (Quantity.unwrap w3_r1.seconds) })
            old.mouseStill
    }


migrate_Ui_Source : Evergreen.V70.Ui.Source -> Evergreen.V71.Ui.Source
migrate_Ui_Source old =
    { module_ = old.module_
    , line = old.line
    , function = old.function
    }


migrate_UiId_App : Evergreen.V70.UiId.App -> Evergreen.V71.UiId.App
migrate_UiId_App old =
    case old of
        Evergreen.V70.UiId.AboutApp ->
            Evergreen.V71.UiId.AboutApp

        Evergreen.V70.UiId.NewsApp ->
            Evergreen.V71.UiId.NewsApp

        Evergreen.V70.UiId.HackerNewsApp ->
            Evergreen.V71.UiId.HackerNewsApp

        Evergreen.V70.UiId.EmailApp ->
            Evergreen.V71.UiId.EmailApp

        Evergreen.V70.UiId.WebViewerApp ->
            Evergreen.V71.UiId.WebViewerApp

        Evergreen.V70.UiId.AsciiCollabApp ->
            Evergreen.V71.UiId.AsciiCollabApp

        Evergreen.V70.UiId.CalculatorApp ->
            Evergreen.V71.UiId.CalculatorApp

        Evergreen.V70.UiId.TicTacToeApp ->
            Evergreen.V71.UiId.TicTacToeApp

        Evergreen.V70.UiId.PaintApp ->
            Evergreen.V71.UiId.PaintApp

        Evergreen.V70.UiId.VectorEditorApp ->
            Evergreen.V71.UiId.VectorEditorApp

        Evergreen.V70.UiId.EditorApp ->
            Evergreen.V71.UiId.EditorApp

        Evergreen.V70.UiId.CodeApp ->
            Evergreen.V71.UiId.CodeApp

        Evergreen.V70.UiId.MediaViewerApp ->
            Evergreen.V71.UiId.MediaViewerApp

        Evergreen.V70.UiId.InstallApp ->
            Evergreen.V71.UiId.InstallApp

        Evergreen.V70.UiId.GitApp ->
            Evergreen.V71.UiId.GitApp

        Evergreen.V70.UiId.ModelViewerApp ->
            Evergreen.V71.UiId.ModelViewerApp

        Evergreen.V70.UiId.MidiViewerApp ->
            Evergreen.V71.UiId.MidiViewerApp

        Evergreen.V70.UiId.SystemInfoApp ->
            Evergreen.V71.UiId.SystemInfoApp

        Evergreen.V70.UiId.NetworkApp ->
            Evergreen.V71.UiId.NetworkApp

        Evergreen.V70.UiId.WeatherApp ->
            Evergreen.V71.UiId.WeatherApp

        Evergreen.V70.UiId.ChessApp ->
            Evergreen.V71.UiId.ChessApp

        Evergreen.V70.UiId.BlueskyApp ->
            Evergreen.V71.UiId.BlueskyApp

        Evergreen.V70.UiId.BlogsApp ->
            Evergreen.V71.UiId.BlogsApp

        Evergreen.V70.UiId.RedditApp ->
            Evergreen.V71.UiId.RedditApp

        Evergreen.V70.UiId.GameBoyApp ->
            Evergreen.V71.UiId.GameBoyApp

        Evergreen.V70.UiId.WorldMapApp ->
            Evergreen.V71.UiId.WorldMapApp

        Evergreen.V70.UiId.WikipediaApp ->
            Evergreen.V71.UiId.WikipediaApp

        Evergreen.V70.UiId.MusicApp ->
            Evergreen.V71.UiId.MusicApp

        Evergreen.V70.UiId.SpreadsheetApp ->
            Evergreen.V71.UiId.SpreadsheetApp

        Evergreen.V70.UiId.SyncthingApp ->
            Evergreen.V71.UiId.SyncthingApp

        Evergreen.V70.UiId.AtChatApp ->
            Evergreen.V71.UiId.AtChatApp

        Evergreen.V70.UiId.CalendarApp ->
            Evergreen.V71.UiId.CalendarApp

        Evergreen.V70.UiId.YouTubeApp ->
            Evergreen.V71.UiId.YouTubeApp

        Evergreen.V70.UiId.GoGameApp ->
            Evergreen.V71.UiId.GoGameApp

        Evergreen.V70.UiId.DoomApp ->
            Evergreen.V71.UiId.DoomApp


migrate_UiId_UiId : Evergreen.V70.UiId.UiId -> Evergreen.V71.UiId.UiId
migrate_UiId_UiId old =
    case old of
        Evergreen.V70.UiId.SystemInfo w3_x0 ->
            Evergreen.V71.UiId.SystemInfo (migrate_SystemInfo_Types_UiId w3_x0)

        Evergreen.V70.UiId.Editor w3_x0 ->
            Evergreen.V71.UiId.Editor w3_x0

        Evergreen.V70.UiId.Weather w3_x0 ->
            Evergreen.V71.UiId.Weather w3_x0

        Evergreen.V70.UiId.PowerOffButton ->
            Evergreen.V71.UiId.PowerOffButton

        Evergreen.V70.UiId.RestartButton ->
            Evergreen.V71.UiId.RestartButton

        Evergreen.V70.UiId.ConfirmPowerButton ->
            Evergreen.V71.UiId.ConfirmPowerButton

        Evergreen.V70.UiId.CancelPowerButton ->
            Evergreen.V71.UiId.CancelPowerButton

        Evergreen.V70.UiId.RetryJobButton w3_x0 ->
            Evergreen.V71.UiId.RetryJobButton w3_x0

        Evergreen.V70.UiId.StopJobButton w3_x0 ->
            Evergreen.V71.UiId.StopJobButton w3_x0

        Evergreen.V70.UiId.NotificationButton w3_x0 ->
            Evergreen.V71.UiId.NotificationButton w3_x0

        Evergreen.V70.UiId.BrightnessDownButton ->
            Evergreen.V71.UiId.BrightnessDownButton

        Evergreen.V70.UiId.BrightnessUpButton ->
            Evergreen.V71.UiId.BrightnessUpButton

        Evergreen.V70.UiId.VolumeDownButton ->
            Evergreen.V71.UiId.VolumeDownButton

        Evergreen.V70.UiId.VolumeUpButton ->
            Evergreen.V71.UiId.VolumeUpButton

        Evergreen.V70.UiId.MuteButton ->
            Evergreen.V71.UiId.MuteButton

        Evergreen.V70.UiId.TestSoundButton ->
            Evergreen.V71.UiId.TestSoundButton

        Evergreen.V70.UiId.OlderSoundDriverButton ->
            Evergreen.V71.UiId.OlderSoundDriverButton

        Evergreen.V70.UiId.Network w3_x0 ->
            Evergreen.V71.UiId.Network w3_x0

        Evergreen.V70.UiId.Calculator w3_x0 ->
            Evergreen.V71.UiId.Calculator w3_x0

        Evergreen.V70.UiId.TicTacToe w3_x0 ->
            Evergreen.V71.UiId.TicTacToe w3_x0

        Evergreen.V70.UiId.Paint w3_x0 ->
            Evergreen.V71.UiId.Paint (migrate_Paint_Types_UiId w3_x0)

        Evergreen.V70.UiId.Code w3_x0 ->
            Evergreen.V71.UiId.Code w3_x0

        Evergreen.V70.UiId.News w3_x0 ->
            Evergreen.V71.UiId.News w3_x0

        Evergreen.V70.UiId.HackerNews w3_x0 ->
            Evergreen.V71.UiId.HackerNews w3_x0

        Evergreen.V70.UiId.AsciiCollab w3_x0 ->
            Evergreen.V71.UiId.AsciiCollab w3_x0

        Evergreen.V70.UiId.Email w3_x0 ->
            Evergreen.V71.UiId.Email w3_x0

        Evergreen.V70.UiId.WebViewer w3_x0 ->
            Evergreen.V71.UiId.WebViewer w3_x0

        Evergreen.V70.UiId.MediaViewer w3_x0 ->
            Evergreen.V71.UiId.MediaViewer w3_x0

        Evergreen.V70.UiId.Install w3_x0 ->
            Evergreen.V71.UiId.Install w3_x0

        Evergreen.V70.UiId.Git w3_x0 ->
            Evergreen.V71.UiId.Git w3_x0

        Evergreen.V70.UiId.ModelViewer w3_x0 ->
            Evergreen.V71.UiId.ModelViewer w3_x0

        Evergreen.V70.UiId.MidiViewer w3_x0 ->
            Evergreen.V71.UiId.MidiViewer w3_x0

        Evergreen.V70.UiId.VectorEditor w3_x0 ->
            Evergreen.V71.UiId.VectorEditor w3_x0

        Evergreen.V70.UiId.Chess w3_x0 ->
            Evergreen.V71.UiId.Chess w3_x0

        Evergreen.V70.UiId.Bluesky w3_x0 ->
            Evergreen.V71.UiId.Bluesky w3_x0

        Evergreen.V70.UiId.Blogs w3_x0 ->
            Evergreen.V71.UiId.Blogs w3_x0

        Evergreen.V70.UiId.Reddit w3_x0 ->
            Evergreen.V71.UiId.Reddit w3_x0

        Evergreen.V70.UiId.GameBoy w3_x0 ->
            Evergreen.V71.UiId.GameBoy w3_x0

        Evergreen.V70.UiId.WorldMap w3_x0 ->
            Evergreen.V71.UiId.WorldMap w3_x0

        Evergreen.V70.UiId.Wikipedia w3_x0 ->
            Evergreen.V71.UiId.Wikipedia w3_x0

        Evergreen.V70.UiId.Music w3_x0 ->
            Evergreen.V71.UiId.Music w3_x0

        Evergreen.V70.UiId.Spreadsheet w3_x0 ->
            Evergreen.V71.UiId.Spreadsheet w3_x0

        Evergreen.V70.UiId.Syncthing w3_x0 ->
            Evergreen.V71.UiId.Syncthing w3_x0

        Evergreen.V70.UiId.AtChat w3_x0 ->
            Evergreen.V71.UiId.AtChat w3_x0

        Evergreen.V70.UiId.Replay w3_x0 ->
            Evergreen.V71.UiId.Replay w3_x0

        Evergreen.V70.UiId.Calendar w3_x0 ->
            Evergreen.V71.UiId.Calendar w3_x0

        Evergreen.V70.UiId.SaveablePicture w3_x0 ->
            Evergreen.V71.UiId.SaveablePicture w3_x0

        Evergreen.V70.UiId.SavePictureButton w3_x0 ->
            Evergreen.V71.UiId.SavePictureButton w3_x0

        Evergreen.V70.UiId.PictureZoomOverlay ->
            Evergreen.V71.UiId.PictureZoomOverlay

        Evergreen.V70.UiId.FilePicker w3_x0 ->
            Evergreen.V71.UiId.FilePicker w3_x0

        Evergreen.V70.UiId.YouTube w3_x0 ->
            Evergreen.V71.UiId.YouTube (migrate_YouTube_Types_UiId w3_x0)

        Evergreen.V70.UiId.GoGame w3_x0 ->
            Evergreen.V71.UiId.GoGame w3_x0

        Evergreen.V70.UiId.Doom w3_x0 ->
            Evergreen.V71.UiId.Doom (migrate_Doom_Types_UiId w3_x0)

        Evergreen.V70.UiId.UiSourceMapLine w3_x0 ->
            Evergreen.V71.UiId.UiSourceMapLine w3_x0

        Evergreen.V70.UiId.Lazy w3_x0 ->
            Evergreen.V71.UiId.Lazy (migrate_UiId_LazyKey w3_x0)

        Evergreen.V70.UiId.AppFrame w3_x0 ->
            Evergreen.V71.UiId.AppFrame (migrate_UiId_App w3_x0)

        Evergreen.V70.UiId.AppListOverlay ->
            Evergreen.V71.UiId.AppListOverlay

        Evergreen.V70.UiId.AppListStart w3_x0 ->
            Evergreen.V71.UiId.AppListStart (migrate_UiId_App w3_x0)

        Evergreen.V70.UiId.AppListPanel ->
            Evergreen.V71.UiId.AppListPanel

        Evergreen.V70.UiId.WindowCloseButton w3_x0 ->
            Evergreen.V71.UiId.WindowCloseButton (migrate_UiId_App w3_x0)

        Evergreen.V70.UiId.WindowMuteButton w3_x0 ->
            Evergreen.V71.UiId.WindowMuteButton (migrate_UiId_App w3_x0)

        Evergreen.V70.UiId.WindowVolumeSlider w3_x0 ->
            Evergreen.V71.UiId.WindowVolumeSlider (migrate_UiId_App w3_x0)

        Evergreen.V70.UiId.AppListChooseKey ->
            Evergreen.V71.UiId.AppListChooseKey

        Evergreen.V70.UiId.AppListText ->
            Evergreen.V71.UiId.AppListText


migrate_WebViewer_Model : Evergreen.V70.WebViewer.Model -> Evergreen.V71.WebViewer.Model
migrate_WebViewer_Model old =
    { mode = migrate_WebViewer_Mode old.mode
    , page = migrate_WebViewer_Page old.page
    , number = old.number
    , back = List.map migrate_WebViewer_Visit old.back
    , forward = List.map migrate_WebViewer_Visit old.forward
    , requestCount = old.requestCount
    }


migrate_Wikipedia_Model : Evergreen.V70.Wikipedia.Model -> Evergreen.V71.Wikipedia.Model
migrate_Wikipedia_Model old =
    { page = migrate_Wikipedia_Page old.page
    , back = List.map migrate_Wikipedia_Page old.back
    , forward = List.map migrate_Wikipedia_Page old.forward
    , requestCount = old.requestCount
    }


migrate_WorldMap_Model : Evergreen.V64.WorldMap.Model -> Evergreen.V71.WorldMap.Model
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


migrate_YouTube_Model : Evergreen.V70.YouTube.Model -> Evergreen.V71.YouTube.Model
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
    , hiddenThumbnails = SeqSet.empty
    , quality = old.quality
    , fillsWindow = old.fillsWindow
    , showsSubtitles = old.showsSubtitles
    , subtitles = migrate_YouTube_Subtitles old.subtitles
    , pictures = SeqDict.empty
    , avatarRequests = SeqDict.empty
    , counter = old.counter
    }


migrate_AtChat_CallVideoId : Evergreen.V70.AtChat.CallVideoId -> Evergreen.V71.AtChat.CallVideoId
migrate_AtChat_CallVideoId old =
    { sender = old.sender
    , source = migrate_AtChat_CallVideoSource old.source
    }


migrate_AtChat_Connection : Evergreen.V70.AtChat.Connection -> Evergreen.V71.AtChat.Connection
migrate_AtChat_Connection old =
    case old of
        Evergreen.V70.AtChat.Disconnected w3_x0 ->
            Evergreen.V71.AtChat.Disconnected w3_x0

        Evergreen.V70.AtChat.WaitingForId ->
            Evergreen.V71.AtChat.WaitingForId

        Evergreen.V70.AtChat.Connecting ->
            Evergreen.V71.AtChat.Connecting

        Evergreen.V70.AtChat.Connected ->
            Evergreen.V71.AtChat.Connected

        Evergreen.V70.AtChat.Outdated w3_x0 ->
            Evergreen.V71.AtChat.Outdated w3_x0


migrate_AtChat_Decrypted : Evergreen.V70.AtChat.Decrypted -> Evergreen.V71.AtChat.Decrypted
migrate_AtChat_Decrypted old =
    SeqDict.fromList
        (List.map
            (\( w3_p1_k, w3_p1_v ) ->
                ( migrate_AtChat_Encryption_EncryptedData w3_p1_k, Maybe.map migrate_AtChat_Content w3_p1_v )
            )
            (SeqDict.toList old)
        )


migrate_AtChat_MicrophoneState : Evergreen.V70.AtChat.MicrophoneState -> Evergreen.V71.AtChat.MicrophoneState
migrate_AtChat_MicrophoneState old =
    case old of
        Evergreen.V70.AtChat.MicrophoneOff w3_x0 ->
            Evergreen.V71.AtChat.MicrophoneOff w3_x0

        Evergreen.V70.AtChat.MicrophoneOn w3_x0 ->
            Evergreen.V71.AtChat.MicrophoneOn w3_x0


migrate_AtChat_PictureState : Evergreen.V70.AtChat.PictureState -> Evergreen.V71.AtChat.PictureState
migrate_AtChat_PictureState old =
    case old of
        Evergreen.V70.AtChat.PictureLoading ->
            Evergreen.V71.AtChat.PictureLoading

        Evergreen.V70.AtChat.PictureLoaded w3_x0 ->
            Evergreen.V71.AtChat.PictureFailed

        Evergreen.V70.AtChat.PictureFailed ->
            Evergreen.V71.AtChat.PictureFailed


migrate_AtChat_State : Evergreen.V70.AtChat.State -> Evergreen.V71.AtChat.State
migrate_AtChat_State old =
    case old of
        Evergreen.V70.AtChat.CheckingLogin ->
            Evergreen.V71.AtChat.CheckingLogin

        Evergreen.V70.AtChat.LoginForm w3_x0 ->
            Evergreen.V71.AtChat.LoginForm (migrate_AtChat_LoginStep w3_x0)

        Evergreen.V70.AtChat.LoggedIn w3_x0 ->
            Evergreen.V71.AtChat.LoggedIn (migrate_AtChat_LoggedInData w3_x0)


migrate_Blogs_Blog : Evergreen.V70.Blogs.Blog -> Evergreen.V71.Blogs.Blog
migrate_Blogs_Blog old =
    { title = old.title
    , source = old.source
    }


migrate_Blogs_BlogState : Evergreen.V70.Blogs.BlogState -> Evergreen.V71.Blogs.BlogState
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


migrate_Blogs_Page : Evergreen.V70.Blogs.Page -> Evergreen.V71.Blogs.Page
migrate_Blogs_Page old =
    case old of
        Evergreen.V70.Blogs.BlogsPage ->
            Evergreen.V71.Blogs.BlogsPage

        Evergreen.V70.Blogs.SearchPage ->
            Evergreen.V71.Blogs.SearchPage

        Evergreen.V70.Blogs.PostsPage ->
            Evergreen.V71.Blogs.PostsPage

        Evergreen.V70.Blogs.PostPage ->
            Evergreen.V71.Blogs.PostPage


migrate_Blogs_PostState : Evergreen.V70.Blogs.PostState -> Evergreen.V71.Blogs.PostState
migrate_Blogs_PostState old =
    { number = old.number
    , source = old.source
    , key = old.key
    , post = old.post
    , body = migrate_Blogs_BodyState old.body
    , comments = migrate_Blogs_CommentsState old.comments
    }


migrate_Blogs_SearchState : Evergreen.V70.Blogs.SearchState -> Evergreen.V71.Blogs.SearchState
migrate_Blogs_SearchState old =
    { number = old.number
    , query = old.query
    , substack = migrate_Blogs_SearchPart old.substack
    , medium = migrate_Blogs_SearchPart old.medium
    }


migrate_Bluesky_PictureEntry : Evergreen.V64.Bluesky.PictureEntry -> Evergreen.V71.Bluesky.PictureEntry
migrate_Bluesky_PictureEntry old =
    { number = old.number
    , state = migrate_Bluesky_PictureState old.state
    }


migrate_Bluesky_Visit : Evergreen.V64.Bluesky.Visit -> Evergreen.V71.Bluesky.Visit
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


migrate_Doom_Controls : Evergreen.V70.Doom.Controls -> Evergreen.V71.Doom.Controls
migrate_Doom_Controls old =
    case old of
        Evergreen.V70.Doom.ControlsClosed ->
            Evergreen.V71.Doom.ControlsClosed

        Evergreen.V70.Doom.ControlsOpen w3_x0 ->
            Evergreen.V71.Doom.ControlsOpen (Maybe.map migrate_Doom_Types_Action w3_x0)


migrate_Doom_Download : Evergreen.V70.Doom.Download -> Evergreen.V71.Doom.Download
migrate_Doom_Download old =
    { number = old.number
    , name = old.name
    , address = old.address
    , file = old.file
    , patches = old.patches
    }


migrate_Doom_Game : Evergreen.V70.Doom.Game -> Evergreen.V71.Doom.Game
migrate_Doom_Game old =
    { name = old.name
    , address = old.address
    , wad = old.wad
    , saves = old.saves
    , machine = migrate_Doom_Machine_Machine old.machine
    , sounds = old.sounds
    }


migrate_Doom_Notice : Evergreen.V70.Doom.Notice -> Evergreen.V71.Doom.Notice
migrate_Doom_Notice old =
    case old of
        Evergreen.V70.Doom.NoNotice ->
            Evergreen.V71.Doom.NoNotice

        Evergreen.V70.Doom.Problem w3_x0 ->
            Evergreen.V71.Doom.Problem w3_x0

        Evergreen.V70.Doom.Downloaded w3_x0 ->
            Evergreen.V71.Doom.Downloaded w3_x0


migrate_GameBoy_Catalogue : Evergreen.V70.GameBoy.Catalogue -> Evergreen.V71.GameBoy.Catalogue
migrate_GameBoy_Catalogue old =
    case old of
        Evergreen.V70.GameBoy.NotLoaded ->
            Evergreen.V71.GameBoy.NotLoaded

        Evergreen.V70.GameBoy.LoadingPage w3_x0 w3_x1 ->
            Evergreen.V71.GameBoy.LoadingPage w3_x0 w3_x1

        Evergreen.V70.GameBoy.Loaded w3_x0 ->
            Evergreen.V71.GameBoy.Loaded w3_x0

        Evergreen.V70.GameBoy.LoadFailed w3_x0 ->
            Evergreen.V71.GameBoy.LoadFailed w3_x0


migrate_GameBoy_Download : Evergreen.V70.GameBoy.Download -> Evergreen.V71.GameBoy.Download
migrate_GameBoy_Download old =
    { number = old.number
    , title = old.title
    , address = old.address
    }


migrate_GameBoy_Game : Evergreen.V70.GameBoy.Game -> Evergreen.V71.GameBoy.Game
migrate_GameBoy_Game old =
    { title = old.title
    , address = old.address
    , rom = old.rom
    , machine = Maybe.map migrate_GameBoy_Machine old.machine
    , saveStates = SeqDict.map (\_ -> migrate_GameBoy_SaveState) old.saveStates
    }


migrate_GameBoy_Notice : Evergreen.V70.GameBoy.Notice -> Evergreen.V71.GameBoy.Notice
migrate_GameBoy_Notice old =
    case old of
        Evergreen.V70.GameBoy.NoNotice ->
            Evergreen.V71.GameBoy.NoNotice

        Evergreen.V70.GameBoy.Problem w3_x0 ->
            Evergreen.V71.GameBoy.Problem w3_x0

        Evergreen.V70.GameBoy.Downloaded w3_x0 ->
            Evergreen.V71.GameBoy.Downloaded w3_x0


migrate_GameBoy_PictureEntry : Evergreen.V70.GameBoy.PictureEntry -> Evergreen.V71.GameBoy.PictureEntry
migrate_GameBoy_PictureEntry old =
    { number = old.number
    , state = migrate_GameBoy_PictureState old.state
    }


migrate_GameBoy_Playing : Evergreen.V70.GameBoy.Playing -> Evergreen.V71.GameBoy.Playing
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


migrate_GameBoy_Search : Evergreen.V70.GameBoy.Search -> Evergreen.V71.GameBoy.Search
migrate_GameBoy_Search old =
    { title = old.title
    , author = old.author
    }


migrate_Ui_ScreenRecording : Evergreen.V70.Ui.ScreenRecording -> Evergreen.V71.Ui.ScreenRecording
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


migrate_Ui_Screenshot : Evergreen.V70.Ui.Screenshot -> Evergreen.V71.Ui.Screenshot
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


migrate_SavedPictures_SavedPicture :
    Evergreen.V64.SavedPictures.SavedPicture
    -> Evergreen.V71.SavedPictures.SavedPicture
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


migrate_Paint_Canvas : Evergreen.V69.Paint.Canvas -> Evergreen.V71.Paint.Canvas
migrate_Paint_Canvas old =
    { width = 32 * old.across
    , height = 32 * (Array.length old.chunks // old.across)
    , chunks = old.chunks
    }


migrate_Paint_Saved : Evergreen.V69.Paint.Saved -> Evergreen.V71.Paint.Saved
migrate_Paint_Saved old =
    old


migrate_Paint_Stroke : Evergreen.V69.Paint.Stroke -> Evergreen.V71.Paint.Stroke
migrate_Paint_Stroke old =
    { at = old.at
    , exact = old.exact
    , target = old.target
    , filled = old.filled
    }


migrate_Paint_Types_Space : Evergreen.V69.Paint.Types.Space -> Evergreen.V71.Paint.Types.Space
migrate_Paint_Types_Space old =
    case old of
        Evergreen.V69.Paint.Types.Rgb ->
            Evergreen.V71.Paint.Types.Rgb

        Evergreen.V69.Paint.Types.Hsl ->
            Evergreen.V71.Paint.Types.Hsl

        Evergreen.V69.Paint.Types.Hsv ->
            Evergreen.V71.Paint.Types.Hsv

        Evergreen.V69.Paint.Types.Lab ->
            Evergreen.V71.Paint.Types.Lab


migrate_Paint_Types_Tool : Evergreen.V69.Paint.Types.Tool -> Evergreen.V71.Paint.Types.Tool
migrate_Paint_Types_Tool old =
    case old of
        Evergreen.V69.Paint.Types.Pen ->
            Evergreen.V71.Paint.Types.Pen

        Evergreen.V69.Paint.Types.Fill ->
            Evergreen.V71.Paint.Types.Fill


migrate_PictureZoom_Zoom : Evergreen.V70.PictureZoom.Zoom -> Evergreen.V71.PictureZoom.Zoom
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


migrate_Reddit_Loading : Evergreen.V70.Reddit.Loading -> Evergreen.V71.Reddit.Loading
migrate_Reddit_Loading old =
    case old of
        Evergreen.V70.Reddit.NotLoading ->
            Evergreen.V71.Reddit.NotLoading

        Evergreen.V70.Reddit.Loading w3_x0 ->
            Evergreen.V71.Reddit.Loading w3_x0

        Evergreen.V70.Reddit.LoadFailed w3_x0 ->
            Evergreen.V71.Reddit.LoadFailed w3_x0


migrate_Reddit_OlderMessages : Evergreen.V70.Reddit.OlderMessages -> Evergreen.V71.Reddit.OlderMessages
migrate_Reddit_OlderMessages old =
    { room = old.room
    , loading = migrate_Reddit_Loading old.loading
    }


migrate_Reddit_PictureEntry : Evergreen.V70.Reddit.PictureEntry -> Evergreen.V71.Reddit.PictureEntry
migrate_Reddit_PictureEntry old =
    { number = old.number
    , state = migrate_Reddit_PictureState old.state
    }


migrate_Reddit_Visit : Evergreen.V70.Reddit.Visit -> Evergreen.V71.Reddit.Visit
migrate_Reddit_Visit old =
    { number = old.number
    , screen = old.screen
    , posts = old.posts
    , comments = old.comments
    , folded = old.folded
    , after = old.after
    , waiting = migrate_Reddit_Waiting old.waiting
    , problem = Maybe.map migrate_Reddit_Problem old.problem
    }


migrate_SavedPictures_Save : Evergreen.V64.SavedPictures.Save -> Evergreen.V71.SavedPictures.Save
migrate_SavedPictures_Save old =
    { number = old.number
    , description = old.description
    , state = migrate_SavedPictures_State old.state
    }


migrate_SystemInfo_Types_SleepReport :
    Evergreen.V69.SystemInfo.Types.SleepReport
    -> Evergreen.V71.SystemInfo.Types.SleepReport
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


migrate_Ui_UiState : (old_id -> new_id) -> Evergreen.V70.Ui.UiState old_id -> Evergreen.V71.Ui.UiState new_id
migrate_Ui_UiState migrate_id old =
    case old of
        Evergreen.V70.Ui.UiState w3_x0 ->
            Evergreen.V71.Ui.UiState
                (SeqDict.fromList
                    (List.map
                        (\( w3_p1_k, w3_p1_v ) -> ( migrate_id w3_p1_k, migrate_Ui_ElementState w3_p1_v ))
                        (SeqDict.toList w3_x0)
                    )
                )


migrate_Doom_Types_UiId : Evergreen.V70.Doom.Types.UiId -> Evergreen.V71.Doom.Types.UiId
migrate_Doom_Types_UiId old =
    case old of
        Evergreen.V70.Doom.Types.GamesViewport ->
            Evergreen.V71.Doom.Types.GamesViewport

        Evergreen.V70.Doom.Types.PlayButton w3_x0 ->
            Evergreen.V71.Doom.Types.PlayButton w3_x0

        Evergreen.V70.Doom.Types.RemoveButton w3_x0 ->
            Evergreen.V71.Doom.Types.RemoveButton w3_x0

        Evergreen.V70.Doom.Types.DownloadButton w3_x0 ->
            Evergreen.V71.Doom.Types.DownloadButton w3_x0

        Evergreen.V70.Doom.Types.AddressInput ->
            Evergreen.V71.Doom.Types.AddressInput

        Evergreen.V70.Doom.Types.DownloadAddressButton ->
            Evergreen.V71.Doom.Types.DownloadAddressButton

        Evergreen.V70.Doom.Types.Screen ->
            Evergreen.V71.Doom.Types.Screen

        Evergreen.V70.Doom.Types.GamesButton ->
            Evergreen.V71.Doom.Types.GamesButton

        Evergreen.V70.Doom.Types.ControlsButton ->
            Evergreen.V71.Doom.Types.ControlsButton

        Evergreen.V70.Doom.Types.ActionButton w3_x0 ->
            Evergreen.V71.Doom.Types.ActionButton (migrate_Doom_Types_Action w3_x0)

        Evergreen.V70.Doom.Types.ClassicButton ->
            Evergreen.V71.Doom.Types.ClassicButton

        Evergreen.V70.Doom.Types.ModernButton ->
            Evergreen.V71.Doom.Types.ModernButton

        Evergreen.V70.Doom.Types.Link ->
            Evergreen.V71.Doom.Types.Link


migrate_Paint_Types_UiId : Evergreen.V69.Paint.Types.UiId -> Evergreen.V71.Paint.Types.UiId
migrate_Paint_Types_UiId old =
    case old of
        Evergreen.V69.Paint.Types.ClearButton ->
            Evergreen.V71.Paint.Types.ClearButton

        Evergreen.V69.Paint.Types.UndoButton ->
            Evergreen.V71.Paint.Types.UndoButton

        Evergreen.V69.Paint.Types.RedoButton ->
            Evergreen.V71.Paint.Types.RedoButton

        Evergreen.V69.Paint.Types.Canvas ->
            Evergreen.V71.Paint.Types.Canvas

        Evergreen.V69.Paint.Types.ColorButton w3_x0 ->
            Evergreen.V71.Paint.Types.ColorButton w3_x0

        Evergreen.V69.Paint.Types.TransparentButton ->
            Evergreen.V71.Paint.Types.TransparentButton

        Evergreen.V69.Paint.Types.BrushButton w3_x0 ->
            Evergreen.V71.Paint.Types.BrushButton w3_x0

        Evergreen.V69.Paint.Types.ToolButton w3_x0 ->
            Evergreen.V71.Paint.Types.ToolButton (migrate_Paint_Types_Tool w3_x0)

        Evergreen.V69.Paint.Types.SizeButton w3_x0 w3_x1 ->
            Evergreen.V71.Paint.Types.ClearButton

        Evergreen.V69.Paint.Types.SaveButton ->
            Evergreen.V71.Paint.Types.SaveButton

        Evergreen.V69.Paint.Types.NameInput ->
            Evergreen.V71.Paint.Types.NameInput

        Evergreen.V69.Paint.Types.LoadButton ->
            Evergreen.V71.Paint.Types.LoadButton

        Evergreen.V69.Paint.Types.PicturesViewport ->
            Evergreen.V71.Paint.Types.PicturesViewport

        Evergreen.V69.Paint.Types.SavedButton w3_x0 ->
            Evergreen.V71.Paint.Types.SavedButton w3_x0

        Evergreen.V69.Paint.Types.RevertButton w3_x0 ->
            Evergreen.V71.Paint.Types.RevertButton w3_x0

        Evergreen.V69.Paint.Types.DeleteButton w3_x0 ->
            Evergreen.V71.Paint.Types.DeleteButton w3_x0

        Evergreen.V69.Paint.Types.UsagesViewport ->
            Evergreen.V71.Paint.Types.UsagesViewport

        Evergreen.V69.Paint.Types.UsageButton w3_x0 ->
            Evergreen.V71.Paint.Types.UsageButton w3_x0

        Evergreen.V69.Paint.Types.SpriteButton w3_x0 w3_x1 ->
            Evergreen.V71.Paint.Types.SpriteButton w3_x0 w3_x1

        Evergreen.V69.Paint.Types.ColorSlider w3_x0 ->
            Evergreen.V71.Paint.Types.ColorSlider w3_x0

        Evergreen.V69.Paint.Types.SpaceButton w3_x0 ->
            Evergreen.V71.Paint.Types.SpaceButton (migrate_Paint_Types_Space w3_x0)

        Evergreen.V69.Paint.Types.PickButton ->
            Evergreen.V71.Paint.Types.PickButton

        Evergreen.V69.Paint.Types.ZoomOutButton ->
            Evergreen.V71.Paint.Types.ZoomOutButton

        Evergreen.V69.Paint.Types.ZoomInButton ->
            Evergreen.V71.Paint.Types.ZoomInButton

        Evergreen.V69.Paint.Types.ActualSizeButton ->
            Evergreen.V71.Paint.Types.ActualSizeButton

        Evergreen.V69.Paint.Types.FitButton ->
            Evergreen.V71.Paint.Types.FitButton


migrate_SystemInfo_Types_UiId : Evergreen.V69.SystemInfo.Types.UiId -> Evergreen.V71.SystemInfo.Types.UiId
migrate_SystemInfo_Types_UiId old =
    case old of
        Evergreen.V69.SystemInfo.Types.RowsViewport ->
            Evergreen.V71.SystemInfo.Types.RowsViewport


migrate_UiId_LazyKey : Evergreen.V70.UiId.LazyKey -> Evergreen.V71.UiId.LazyKey
migrate_UiId_LazyKey old =
    case old of
        Evergreen.V70.UiId.Restored ->
            Evergreen.V71.UiId.Restored


migrate_YouTube_Types_UiId : Evergreen.V69.YouTube.Types.UiId -> Evergreen.V71.YouTube.Types.UiId
migrate_YouTube_Types_UiId old =
    case old of
        Evergreen.V69.YouTube.Types.SearchInput ->
            Evergreen.V71.YouTube.Types.SearchInput

        Evergreen.V69.YouTube.Types.SearchButton ->
            Evergreen.V71.YouTube.Types.SearchButton

        Evergreen.V69.YouTube.Types.SearchBilibiliButton ->
            Evergreen.V71.YouTube.Types.SearchBilibiliButton

        Evergreen.V69.YouTube.Types.BackButton ->
            Evergreen.V71.YouTube.Types.BackButton

        Evergreen.V69.YouTube.Types.ForwardButton ->
            Evergreen.V71.YouTube.Types.ForwardButton

        Evergreen.V69.YouTube.Types.SubscriptionsButton ->
            Evergreen.V71.YouTube.Types.SubscriptionsButton

        Evergreen.V69.YouTube.Types.HistoryButton ->
            Evergreen.V71.YouTube.Types.HistoryButton

        Evergreen.V69.YouTube.Types.BilibiliButton ->
            Evergreen.V71.YouTube.Types.BilibiliButton

        Evergreen.V69.YouTube.Types.VimeoButton ->
            Evergreen.V71.YouTube.Types.VimeoButton

        Evergreen.V69.YouTube.Types.RefreshButton ->
            Evergreen.V71.YouTube.Types.RefreshButton

        Evergreen.V69.YouTube.Types.MoreButton ->
            Evergreen.V71.YouTube.Types.MoreButton

        Evergreen.V69.YouTube.Types.PageViewport w3_x0 ->
            Evergreen.V71.YouTube.Types.PageViewport w3_x0

        Evergreen.V69.YouTube.Types.RelatedViewport ->
            Evergreen.V71.YouTube.Types.RelatedViewport

        Evergreen.V69.YouTube.Types.ItemButton w3_x0 ->
            Evergreen.V71.YouTube.Types.ItemButton w3_x0

        Evergreen.V69.YouTube.Types.ItemChannelButton w3_x0 ->
            Evergreen.V71.YouTube.Types.ItemChannelButton w3_x0

        Evergreen.V69.YouTube.Types.ChannelButton w3_x0 ->
            Evergreen.V71.YouTube.Types.ChannelButton (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V69.YouTube.Types.SubscribeButton ->
            Evergreen.V71.YouTube.Types.SubscribeButton

        Evergreen.V69.YouTube.Types.ClearHistoryButton ->
            Evergreen.V71.YouTube.Types.ClearHistoryButton

        Evergreen.V69.YouTube.Types.FilterButton w3_x0 ->
            Evergreen.V71.YouTube.Types.FilterButton (migrate_YouTube_Types_Filter w3_x0)

        Evergreen.V69.YouTube.Types.HideChannelButton w3_x0 ->
            Evergreen.V71.YouTube.Types.HideChannelButton w3_x0

        Evergreen.V69.YouTube.Types.UnhideChannelButton w3_x0 ->
            Evergreen.V71.YouTube.Types.UnhideChannelButton (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V69.YouTube.Types.OptionsButton ->
            Evergreen.V71.YouTube.Types.OptionsButton

        Evergreen.V69.YouTube.Types.OptionsViewport ->
            Evergreen.V71.YouTube.Types.OptionsViewport

        Evergreen.V69.YouTube.Types.Picture ->
            Evergreen.V71.YouTube.Types.Picture

        Evergreen.V69.YouTube.Types.PlayButton ->
            Evergreen.V71.YouTube.Types.PlayButton

        Evergreen.V69.YouTube.Types.SeekBar ->
            Evergreen.V71.YouTube.Types.SeekBar

        Evergreen.V69.YouTube.Types.MuteButton ->
            Evergreen.V71.YouTube.Types.MuteButton

        Evergreen.V69.YouTube.Types.VolumeSlider ->
            Evergreen.V71.YouTube.Types.VolumeSlider

        Evergreen.V69.YouTube.Types.WideButton ->
            Evergreen.V71.YouTube.Types.WideButton

        Evergreen.V69.YouTube.Types.SubtitlesButton ->
            Evergreen.V71.YouTube.Types.SubtitlesButton

        Evergreen.V69.YouTube.Types.QualityButton w3_x0 ->
            Evergreen.V71.YouTube.Types.QualityButton w3_x0

        Evergreen.V69.YouTube.Types.TryAgainButton ->
            Evergreen.V71.YouTube.Types.TryAgainButton

        Evergreen.V69.YouTube.Types.TextLink ->
            Evergreen.V71.YouTube.Types.TextLink


migrate_WebViewer_Mode : Evergreen.V70.WebViewer.Mode -> Evergreen.V71.WebViewer.Mode
migrate_WebViewer_Mode old =
    case old of
        Evergreen.V70.WebViewer.ArticleMode ->
            Evergreen.V71.WebViewer.ArticleMode

        Evergreen.V70.WebViewer.TextMode ->
            Evergreen.V71.WebViewer.TextMode

        Evergreen.V70.WebViewer.HtmlMode ->
            Evergreen.V71.WebViewer.HtmlMode


migrate_WebViewer_Page : Evergreen.V70.WebViewer.Page -> Evergreen.V71.WebViewer.Page
migrate_WebViewer_Page old =
    case old of
        Evergreen.V70.WebViewer.NoPage ->
            Evergreen.V71.WebViewer.NoPage

        Evergreen.V70.WebViewer.Loading w3_x0 ->
            Evergreen.V71.WebViewer.Loading w3_x0

        Evergreen.V70.WebViewer.Loaded w3_x0 ->
            Evergreen.V71.WebViewer.Loaded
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

        Evergreen.V70.WebViewer.SoundPage w3_x0 ->
            Evergreen.V71.WebViewer.SoundPage (migrate_WebViewer_Sound w3_x0)

        Evergreen.V70.WebViewer.Failed w3_x0 ->
            Evergreen.V71.WebViewer.Failed w3_x0

        Evergreen.V70.WebViewer.Forgotten w3_x0 ->
            Evergreen.V71.WebViewer.Forgotten w3_x0


migrate_WebViewer_Visit : Evergreen.V70.WebViewer.Visit -> Evergreen.V71.WebViewer.Visit
migrate_WebViewer_Visit old =
    { number = old.number
    , page = migrate_WebViewer_Page old.page
    }


migrate_Wikipedia_Page : Evergreen.V70.Wikipedia.Page -> Evergreen.V71.Wikipedia.Page
migrate_Wikipedia_Page old =
    { number = old.number
    , address = migrate_Wikipedia_Address old.address
    , state = migrate_Wikipedia_PageState old.state
    }


migrate_WorldMap_Marker : Evergreen.V64.WorldMap.Marker -> Evergreen.V71.WorldMap.Marker
migrate_WorldMap_Marker old =
    { place = old.place
    , picture = Maybe.map LargeData.migrate old.picture
    }


migrate_WorldMap_Search : Evergreen.V64.WorldMap.Search -> Evergreen.V71.WorldMap.Search
migrate_WorldMap_Search old =
    case old of
        Evergreen.V64.WorldMap.NoSearch ->
            Evergreen.V71.WorldMap.NoSearch

        Evergreen.V64.WorldMap.Searching w3_x0 w3_x1 ->
            Evergreen.V71.WorldMap.Searching w3_x0 w3_x1

        Evergreen.V64.WorldMap.Found w3_x0 w3_x1 ->
            Evergreen.V71.WorldMap.Found w3_x0 w3_x1

        Evergreen.V64.WorldMap.SearchFailed w3_x0 ->
            Evergreen.V71.WorldMap.SearchFailed w3_x0


migrate_WorldMap_Tile : Evergreen.V64.WorldMap.Tile -> Evergreen.V71.WorldMap.Tile
migrate_WorldMap_Tile old =
    { picture = Maybe.map LargeData.migrate old.picture
    , asked = old.asked
    , state = migrate_WorldMap_TileState old.state
    }


migrate_WorldMap_TileId : Evergreen.V64.WorldMap.TileId -> Evergreen.V71.WorldMap.TileId
migrate_WorldMap_TileId old =
    { zoom = old.zoom
    , x = old.x
    , y = old.y
    }


migrate_YouTube_PictureEntry : Evergreen.V70.YouTube.PictureEntry -> Evergreen.V71.YouTube.PictureEntry
migrate_YouTube_PictureEntry old =
    { number = old.number
    , state = migrate_YouTube_PictureState old.state
    }


migrate_YouTube_Subtitles : Evergreen.V70.YouTube.Subtitles -> Evergreen.V71.YouTube.Subtitles
migrate_YouTube_Subtitles old =
    case old of
        Evergreen.V70.YouTube.NotAsked ->
            Evergreen.V71.YouTube.NotAsked

        Evergreen.V70.YouTube.WaitingForSubtitles w3_x0 ->
            Evergreen.V71.YouTube.WaitingForSubtitles w3_x0

        Evergreen.V70.YouTube.GotSubtitles w3_x0 ->
            Evergreen.V71.YouTube.GotSubtitles w3_x0

        Evergreen.V70.YouTube.SubtitlesFailed w3_x0 ->
            Evergreen.V71.YouTube.SubtitlesFailed w3_x0


migrate_YouTube_Visit : Evergreen.V70.YouTube.Visit -> Evergreen.V71.YouTube.Visit
migrate_YouTube_Visit old =
    { number = old.number
    , page = migrate_YouTube_Page old.page
    , channel = Maybe.map migrate_YouTube_Api_Channel old.channel
    , items = List.map migrate_YouTube_Api_Item old.items
    , more = old.more
    , waiting = migrate_YouTube_Waiting old.waiting
    , error = old.error
    }


migrate_YouTube_Watched : Evergreen.V70.YouTube.Watched -> Evergreen.V71.YouTube.Watched
migrate_YouTube_Watched old =
    { video = migrate_YouTube_Api_Video old.video
    , position = old.position
    }


migrate_YouTube_Api_Channel : Evergreen.V69.YouTube.Api.Channel -> Evergreen.V71.YouTube.Api.Channel
migrate_YouTube_Api_Channel old =
    { id = migrate_YouTube_Types_ChannelId old.id
    , name = old.name
    , about = old.about
    , avatar = ""
    }


migrate_YouTube_Api_Video : Evergreen.V69.YouTube.Api.Video -> Evergreen.V71.YouTube.Api.Video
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


migrate_YouTube_Player_Player : Evergreen.V70.YouTube.Player.Player -> Evergreen.V71.YouTube.Player.Player
migrate_YouTube_Player_Player old =
    case old of
        Evergreen.V70.YouTube.Player.Player w3_x0 ->
            Evergreen.V71.YouTube.Player.Player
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


migrate_YouTube_Types_ChannelId : Evergreen.V69.YouTube.Types.ChannelId -> Evergreen.V71.YouTube.Types.ChannelId
migrate_YouTube_Types_ChannelId old =
    case old of
        Evergreen.V69.YouTube.Types.YouTubeChannel w3_x0 ->
            Evergreen.V71.YouTube.Types.YouTubeChannel w3_x0

        Evergreen.V69.YouTube.Types.VimeoChannel w3_x0 ->
            Evergreen.V71.YouTube.Types.VimeoChannel w3_x0


migrate_YouTube_Types_Filter : Evergreen.V69.YouTube.Types.Filter -> Evergreen.V71.YouTube.Types.Filter
migrate_YouTube_Types_Filter old =
    case old of
        Evergreen.V69.YouTube.Types.AllVideos ->
            Evergreen.V71.YouTube.Types.AllVideos

        Evergreen.V69.YouTube.Types.NormalVideos ->
            Evergreen.V71.YouTube.Types.NormalVideos

        Evergreen.V69.YouTube.Types.ShortVideos ->
            Evergreen.V71.YouTube.Types.ShortVideos


migrate_AtChat_CallVideoSource : Evergreen.V70.AtChat.CallVideoSource -> Evergreen.V71.AtChat.CallVideoSource
migrate_AtChat_CallVideoSource old =
    case old of
        Evergreen.V70.AtChat.Camera ->
            Evergreen.V71.AtChat.Camera

        Evergreen.V70.AtChat.Screen ->
            Evergreen.V71.AtChat.Screen


migrate_AtChat_Content : Evergreen.V70.AtChat.Content -> Evergreen.V71.AtChat.Content
migrate_AtChat_Content old =
    old


migrate_AtChat_Encryption_EncryptedData :
    Evergreen.V59.AtChat.Encryption.EncryptedData old_a
    -> Evergreen.V59.AtChat.Encryption.EncryptedData new_a
migrate_AtChat_Encryption_EncryptedData old =
    case old of
        Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0 ->
            Evergreen.V59.AtChat.Encryption.EncryptedData w3_x0


migrate_AtChat_LoggedInData : Evergreen.V70.AtChat.LoggedInData -> Evergreen.V71.AtChat.LoggedInData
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


migrate_AtChat_LoginStep : Evergreen.V70.AtChat.LoginStep -> Evergreen.V71.AtChat.LoginStep
migrate_AtChat_LoginStep old =
    case old of
        Evergreen.V70.AtChat.EnterEmail w3_x0 ->
            Evergreen.V71.AtChat.EnterEmail w3_x0

        Evergreen.V70.AtChat.EnterCode w3_x0 w3_x1 ->
            Evergreen.V71.AtChat.EnterCode w3_x0 w3_x1

        Evergreen.V70.AtChat.EnterTwoFactorCode w3_x0 ->
            Evergreen.V71.AtChat.EnterTwoFactorCode w3_x0

        Evergreen.V70.AtChat.EnterName w3_x0 ->
            Evergreen.V71.AtChat.EnterName w3_x0


migrate_Blogs_ListState : Evergreen.V70.Blogs.ListState -> Evergreen.V71.Blogs.ListState
migrate_Blogs_ListState old =
    case old of
        Evergreen.V70.Blogs.ListLoading ->
            Evergreen.V71.Blogs.ListLoading

        Evergreen.V70.Blogs.ListLoaded ->
            Evergreen.V71.Blogs.ListLoaded

        Evergreen.V70.Blogs.ListFailed w3_x0 ->
            Evergreen.V71.Blogs.ListFailed w3_x0


migrate_Blogs_BodyState : Evergreen.V70.Blogs.BodyState -> Evergreen.V71.Blogs.BodyState
migrate_Blogs_BodyState old =
    case old of
        Evergreen.V70.Blogs.BodyLoading ->
            Evergreen.V71.Blogs.BodyLoading

        Evergreen.V70.Blogs.BodyLoaded w3_x0 ->
            Evergreen.V71.Blogs.BodyLoaded (migrate_Blogs_Content w3_x0)

        Evergreen.V70.Blogs.BodyFailed w3_x0 ->
            Evergreen.V71.Blogs.BodyFailed w3_x0


migrate_Blogs_CommentsState : Evergreen.V70.Blogs.CommentsState -> Evergreen.V71.Blogs.CommentsState
migrate_Blogs_CommentsState old =
    case old of
        Evergreen.V70.Blogs.CommentsLoading ->
            Evergreen.V71.Blogs.CommentsLoading

        Evergreen.V70.Blogs.CommentsLoaded w3_x0 ->
            Evergreen.V71.Blogs.CommentsLoaded w3_x0

        Evergreen.V70.Blogs.CommentsUnavailable w3_x0 ->
            Evergreen.V71.Blogs.CommentsUnavailable w3_x0


migrate_Blogs_SearchPart : Evergreen.V70.Blogs.SearchPart -> Evergreen.V71.Blogs.SearchPart
migrate_Blogs_SearchPart old =
    case old of
        Evergreen.V70.Blogs.SearchLoading ->
            Evergreen.V71.Blogs.SearchLoading

        Evergreen.V70.Blogs.SearchLoaded w3_x0 ->
            Evergreen.V71.Blogs.SearchLoaded w3_x0

        Evergreen.V70.Blogs.SearchFailed w3_x0 ->
            Evergreen.V71.Blogs.SearchFailed w3_x0


migrate_Bluesky_PictureState : Evergreen.V64.Bluesky.PictureState -> Evergreen.V71.Bluesky.PictureState
migrate_Bluesky_PictureState old =
    case old of
        Evergreen.V64.Bluesky.PictureLoading ->
            Evergreen.V71.Bluesky.PictureLoading

        Evergreen.V64.Bluesky.PictureLoaded w3_x0 ->
            Evergreen.V71.Bluesky.PictureFailed

        Evergreen.V64.Bluesky.PictureFailed ->
            Evergreen.V71.Bluesky.PictureFailed


migrate_Bluesky_Waiting : Evergreen.V64.Bluesky.Waiting -> Evergreen.V71.Bluesky.Waiting
migrate_Bluesky_Waiting old =
    case old of
        Evergreen.V64.Bluesky.NotWaiting ->
            Evergreen.V71.Bluesky.NotWaiting

        Evergreen.V64.Bluesky.WaitingForPosts w3_x0 ->
            Evergreen.V71.Bluesky.WaitingForPosts w3_x0

        Evergreen.V64.Bluesky.WaitingForMore w3_x0 ->
            Evergreen.V71.Bluesky.WaitingForMore w3_x0


migrate_Doom_Types_Action : Evergreen.V70.Doom.Types.Action -> Evergreen.V71.Doom.Types.Action
migrate_Doom_Types_Action old =
    case old of
        Evergreen.V70.Doom.Types.Forward ->
            Evergreen.V71.Doom.Types.Forward

        Evergreen.V70.Doom.Types.Back ->
            Evergreen.V71.Doom.Types.Back

        Evergreen.V70.Doom.Types.TurnLeft ->
            Evergreen.V71.Doom.Types.TurnLeft

        Evergreen.V70.Doom.Types.TurnRight ->
            Evergreen.V71.Doom.Types.TurnRight

        Evergreen.V70.Doom.Types.StrafeLeft ->
            Evergreen.V71.Doom.Types.StrafeLeft

        Evergreen.V70.Doom.Types.StrafeRight ->
            Evergreen.V71.Doom.Types.StrafeRight

        Evergreen.V70.Doom.Types.Fire ->
            Evergreen.V71.Doom.Types.Fire

        Evergreen.V70.Doom.Types.Use ->
            Evergreen.V71.Doom.Types.Use

        Evergreen.V70.Doom.Types.Run ->
            Evergreen.V71.Doom.Types.Run

        Evergreen.V70.Doom.Types.StrafeOn ->
            Evergreen.V71.Doom.Types.StrafeOn

        Evergreen.V70.Doom.Types.MouseFire ->
            Evergreen.V71.Doom.Types.MouseFire

        Evergreen.V70.Doom.Types.MouseStrafe ->
            Evergreen.V71.Doom.Types.MouseStrafe

        Evergreen.V70.Doom.Types.MouseForward ->
            Evergreen.V71.Doom.Types.MouseForward


migrate_Doom_Machine_Machine : Evergreen.V70.Doom.Machine.Machine -> Evergreen.V71.Doom.Machine.Machine
migrate_Doom_Machine_Machine old =
    case old of
        Evergreen.V70.Doom.Machine.Machine w3_x0 ->
            Evergreen.V71.Doom.Machine.Machine (Maybe.map migrate_Doom_Machine_Running w3_x0)


migrate_GameBoy_Machine : Evergreen.V70.GameBoy.Machine -> Evergreen.V71.GameBoy.Machine
migrate_GameBoy_Machine old =
    old


migrate_GameBoy_SaveState : Evergreen.V70.GameBoy.SaveState -> Evergreen.V71.GameBoy.SaveState
migrate_GameBoy_SaveState old =
    { machine = migrate_GameBoy_Machine old.machine
    , screen = old.screen
    }


migrate_GameBoy_PictureState : Evergreen.V70.GameBoy.PictureState -> Evergreen.V71.GameBoy.PictureState
migrate_GameBoy_PictureState old =
    case old of
        Evergreen.V70.GameBoy.PictureLoading ->
            Evergreen.V71.GameBoy.PictureLoading

        Evergreen.V70.GameBoy.PictureLoaded w3_x0 ->
            Evergreen.V71.GameBoy.PictureLoaded (LargeData.migrate w3_x0)

        Evergreen.V70.GameBoy.PictureFailed ->
            Evergreen.V71.GameBoy.PictureFailed


migrate_GameBoy_Picture : Evergreen.V70.GameBoy.Picture -> Evergreen.V71.GameBoy.Picture
migrate_GameBoy_Picture old =
    { drawn = old.drawn
    , image = old.image
    }


migrate_GameBoy_SoundChunk : Evergreen.V70.GameBoy.SoundChunk -> Evergreen.V71.GameBoy.SoundChunk
migrate_GameBoy_SoundChunk old =
    { startAt = old.startAt
    , source = old.source
    }


migrate_GameBoy_StateNotice : Evergreen.V70.GameBoy.StateNotice -> Evergreen.V71.GameBoy.StateNotice
migrate_GameBoy_StateNotice old =
    case old of
        Evergreen.V70.GameBoy.NoStateNotice ->
            Evergreen.V71.GameBoy.NoStateNotice

        Evergreen.V70.GameBoy.StateSaved w3_x0 ->
            Evergreen.V71.GameBoy.StateSaved w3_x0

        Evergreen.V70.GameBoy.StateLoaded w3_x0 ->
            Evergreen.V71.GameBoy.StateLoaded w3_x0

        Evergreen.V70.GameBoy.SlotEmpty w3_x0 ->
            Evergreen.V71.GameBoy.SlotEmpty w3_x0


migrate_NonemptyArray_NonemptyArray :
    (old_a -> new_a)
    -> Evergreen.V52.NonemptyArray.NonemptyArray old_a
    -> Evergreen.V52.NonemptyArray.NonemptyArray new_a
migrate_NonemptyArray_NonemptyArray migrate_a old =
    case old of
        Evergreen.V52.NonemptyArray.NonemptyArray w3_x0 w3_x1 ->
            Evergreen.V52.NonemptyArray.NonemptyArray (migrate_a w3_x0) (Array.map migrate_a w3_x1)


migrate_Ui_ElementCompact : Evergreen.V70.Ui.ElementCompact -> Evergreen.V71.Ui.ElementCompact
migrate_Ui_ElementCompact old =
    case old of
        Evergreen.V70.Ui.CompactTextInput w3_x0 ->
            Evergreen.V71.Ui.CompactTextInput w3_x0

        Evergreen.V70.Ui.CompactTextInputMultiline w3_x0 ->
            Evergreen.V71.Ui.CompactTextInputMultiline w3_x0

        Evergreen.V70.Ui.CompactCodeEditor w3_x0 ->
            Evergreen.V71.Ui.CompactCodeEditor w3_x0

        Evergreen.V70.Ui.CompactText w3_x0 ->
            Evergreen.V71.Ui.CompactText w3_x0

        Evergreen.V70.Ui.CompactButton w3_x0 w3_x1 ->
            Evergreen.V71.Ui.CompactButton
                ((\w3_r1 ->
                    { state = migrate_Ui_ButtonPress w3_r1.state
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

        Evergreen.V70.Ui.CompactRow w3_x0 w3_x1 ->
            Evergreen.V71.Ui.CompactRow (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V70.Ui.CompactColumn w3_x0 w3_x1 ->
            Evergreen.V71.Ui.CompactColumn (migrate_Ui_RowColumn w3_x0) (List.map migrate_Ui_NodeId w3_x1)

        Evergreen.V70.Ui.CompactSingle w3_x0 w3_x1 ->
            Evergreen.V71.Ui.CompactSingle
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

        Evergreen.V70.Ui.CompactInFront w3_x0 w3_x1 ->
            Evergreen.V71.Ui.CompactInFront
                w3_x0
                (List.map (\( w3_t2_0, w3_t2_1 ) -> ( w3_t2_0, migrate_Ui_NodeId w3_t2_1 )) w3_x1)

        Evergreen.V70.Ui.CompactQuads w3_x0 ->
            Evergreen.V71.Ui.CompactQuads w3_x0

        Evergreen.V70.Ui.CompactPicture w3_x0 ->
            Evergreen.V71.Ui.CompactPicture w3_x0

        Evergreen.V70.Ui.CompactEmpty ->
            Evergreen.V71.Ui.CompactEmpty

        Evergreen.V70.Ui.CompactViewport w3_x0 w3_x1 ->
            Evergreen.V71.Ui.CompactViewport
                ((\w3_r1 ->
                    { state = migrate_Ui_ViewportModel w3_r1.state
                    , viewportHeight = Quantity.unsafe (Quantity.unwrap w3_r1.viewportHeight)
                    }
                 )
                    w3_x0
                )
                (migrate_Ui_NodeId w3_x1)


migrate_Ui_Frame : Evergreen.V70.Ui.Frame -> Evergreen.V71.Ui.Frame
migrate_Ui_Frame old =
    { time = old.time
    , uiScale = old.uiScale
    , root = migrate_Ui_NodeId old.root
    }


migrate_WebViewer_Picture_Picture : Evergreen.V64.WebViewer.Picture.Picture -> Evergreen.V71.WebViewer.Picture.Picture
migrate_WebViewer_Picture_Picture old =
    { width = old.width
    , height = old.height
    , image = old.image
    }


migrate_PictureZoom_Leaving : Evergreen.V70.PictureZoom.Leaving -> Evergreen.V71.PictureZoom.Leaving
migrate_PictureZoom_Leaving old =
    { elapsed = old.elapsed
    , by = old.by
    }


migrate_PictureZoom_Placement : Evergreen.V70.PictureZoom.Placement -> Evergreen.V71.PictureZoom.Placement
migrate_PictureZoom_Placement old =
    { zoom = old.zoom
    , offset = old.offset
    }


migrate_PictureZoom_State : Evergreen.V70.PictureZoom.State -> Evergreen.V71.PictureZoom.State
migrate_PictureZoom_State old =
    case old of
        Evergreen.V70.PictureZoom.Fetching w3_x0 ->
            Evergreen.V71.PictureZoom.Fetching w3_x0

        Evergreen.V70.PictureZoom.Decoding w3_x0 ->
            Evergreen.V71.PictureZoom.Decoding w3_x0

        Evergreen.V70.PictureZoom.Shown w3_x0 ->
            Evergreen.V71.PictureZoom.Shown (LargeData.migrate w3_x0)

        Evergreen.V70.PictureZoom.Failed ->
            Evergreen.V71.PictureZoom.Failed


migrate_Reddit_PictureState : Evergreen.V70.Reddit.PictureState -> Evergreen.V71.Reddit.PictureState
migrate_Reddit_PictureState old =
    case old of
        Evergreen.V70.Reddit.PictureLoading ->
            Evergreen.V71.Reddit.PictureLoading

        Evergreen.V70.Reddit.PictureLoaded w3_x0 ->
            Evergreen.V71.Reddit.PictureFailed

        Evergreen.V70.Reddit.PictureFailed ->
            Evergreen.V71.Reddit.PictureFailed


migrate_Reddit_Problem : Evergreen.V70.Reddit.Problem -> Evergreen.V71.Reddit.Problem
migrate_Reddit_Problem old =
    case old of
        Evergreen.V70.Reddit.Problem w3_x0 ->
            Evergreen.V71.Reddit.Problem w3_x0

        Evergreen.V70.Reddit.AdultsOnly w3_x0 ->
            Evergreen.V71.Reddit.AdultsOnly w3_x0


migrate_Reddit_Waiting : Evergreen.V70.Reddit.Waiting -> Evergreen.V71.Reddit.Waiting
migrate_Reddit_Waiting old =
    case old of
        Evergreen.V70.Reddit.NotWaiting ->
            Evergreen.V71.Reddit.NotWaiting

        Evergreen.V70.Reddit.WaitingForPosts w3_x0 ->
            Evergreen.V71.Reddit.WaitingForPosts w3_x0

        Evergreen.V70.Reddit.WaitingForMore w3_x0 ->
            Evergreen.V71.Reddit.WaitingForMore w3_x0


migrate_SavedPictures_State : Evergreen.V64.SavedPictures.State -> Evergreen.V71.SavedPictures.State
migrate_SavedPictures_State old =
    case old of
        Evergreen.V64.SavedPictures.Fetching w3_x0 ->
            Evergreen.V71.SavedPictures.Fetching w3_x0

        Evergreen.V64.SavedPictures.Studying w3_x0 w3_x1 ->
            Evergreen.V71.SavedPictures.Studying w3_x0 w3_x1

        Evergreen.V64.SavedPictures.Saved ->
            Evergreen.V71.SavedPictures.Saved

        Evergreen.V64.SavedPictures.Failed ->
            Evergreen.V71.SavedPictures.Failed


migrate_Ui_ElementState : Evergreen.V70.Ui.ElementState -> Evergreen.V71.Ui.ElementState
migrate_Ui_ElementState old =
    case old of
        Evergreen.V70.Ui.TextInputState w3_x0 ->
            Evergreen.V71.Ui.TextInputState w3_x0

        Evergreen.V70.Ui.TextInputMultilineState w3_x0 ->
            Evergreen.V71.Ui.TextInputMultilineState w3_x0

        Evergreen.V70.Ui.CodeEditorState w3_x0 ->
            Evergreen.V71.Ui.CodeEditorState w3_x0

        Evergreen.V70.Ui.ViewportState w3_x0 ->
            Evergreen.V71.Ui.ViewportState (migrate_Ui_ViewportModel w3_x0)

        Evergreen.V70.Ui.ButtonState w3_x0 ->
            Evergreen.V71.Ui.ButtonState (migrate_Ui_ButtonPress w3_x0)


migrate_WebViewer_PageImage : Evergreen.V70.WebViewer.PageImage -> Evergreen.V71.WebViewer.PageImage
migrate_WebViewer_PageImage old =
    { url = old.url
    , alt = old.alt
    , state = migrate_WebViewer_ImageState old.state
    }


migrate_WebViewer_Sound : Evergreen.V70.WebViewer.Sound -> Evergreen.V71.WebViewer.Sound
migrate_WebViewer_Sound old =
    { url = old.url
    , file = old.file
    , position = Quantity.unsafe (Quantity.unwrap old.position)
    , playingSince = old.playingSince
    }


migrate_Wikipedia_Address : Evergreen.V70.Wikipedia.Address -> Evergreen.V71.Wikipedia.Address
migrate_Wikipedia_Address old =
    case old of
        Evergreen.V70.Wikipedia.Home ->
            Evergreen.V71.Wikipedia.Home

        Evergreen.V70.Wikipedia.SearchFor w3_x0 ->
            Evergreen.V71.Wikipedia.SearchFor w3_x0

        Evergreen.V70.Wikipedia.ArticleAt w3_x0 ->
            Evergreen.V71.Wikipedia.ArticleAt w3_x0

        Evergreen.V70.Wikipedia.RandomArticle ->
            Evergreen.V71.Wikipedia.RandomArticle


migrate_Wikipedia_PageState : Evergreen.V70.Wikipedia.PageState -> Evergreen.V71.Wikipedia.PageState
migrate_Wikipedia_PageState old =
    case old of
        Evergreen.V70.Wikipedia.Loading ->
            Evergreen.V71.Wikipedia.Loading

        Evergreen.V70.Wikipedia.Results w3_x0 ->
            Evergreen.V71.Wikipedia.Results w3_x0

        Evergreen.V70.Wikipedia.Article w3_x0 ->
            Evergreen.V71.Wikipedia.Article
                ((\w3_r1 ->
                    { title = w3_r1.title
                    , blocks = w3_r1.blocks
                    , images = Array.map migrate_WebViewer_PageImage w3_r1.images
                    }
                 )
                    w3_x0
                )

        Evergreen.V70.Wikipedia.Failed w3_x0 ->
            Evergreen.V71.Wikipedia.Failed w3_x0

        Evergreen.V70.Wikipedia.Forgotten ->
            Evergreen.V71.Wikipedia.Forgotten


migrate_WorldMap_TileState : Evergreen.V64.WorldMap.TileState -> Evergreen.V71.WorldMap.TileState
migrate_WorldMap_TileState old =
    case old of
        Evergreen.V64.WorldMap.Pending ->
            Evergreen.V71.WorldMap.Pending

        Evergreen.V64.WorldMap.Done ->
            Evergreen.V71.WorldMap.Done

        Evergreen.V64.WorldMap.Failed ->
            Evergreen.V71.WorldMap.Failed


migrate_YouTube_PictureState : Evergreen.V70.YouTube.PictureState -> Evergreen.V71.YouTube.PictureState
migrate_YouTube_PictureState old =
    case old of
        Evergreen.V70.YouTube.PictureLoading ->
            Evergreen.V71.YouTube.PictureLoading

        Evergreen.V70.YouTube.PictureLoaded w3_x0 ->
            Evergreen.V71.YouTube.PictureFailed

        Evergreen.V70.YouTube.PictureFailed ->
            Evergreen.V71.YouTube.PictureFailed


migrate_YouTube_Page : Evergreen.V70.YouTube.Page -> Evergreen.V71.YouTube.Page
migrate_YouTube_Page old =
    case old of
        Evergreen.V70.YouTube.SubscriptionsPage ->
            Evergreen.V71.YouTube.SubscriptionsPage

        Evergreen.V70.YouTube.HistoryPage ->
            Evergreen.V71.YouTube.HistoryPage

        Evergreen.V70.YouTube.ResultsPage w3_x0 ->
            Evergreen.V71.YouTube.ResultsPage w3_x0

        Evergreen.V70.YouTube.BilibiliResultsPage w3_x0 ->
            Evergreen.V71.YouTube.BilibiliResultsPage w3_x0

        Evergreen.V70.YouTube.BilibiliPage ->
            Evergreen.V71.YouTube.BilibiliPage

        Evergreen.V70.YouTube.ChannelPage w3_x0 ->
            Evergreen.V71.YouTube.ChannelPage (migrate_YouTube_Types_ChannelId w3_x0)

        Evergreen.V70.YouTube.WatchPage w3_x0 ->
            Evergreen.V71.YouTube.WatchPage (migrate_YouTube_Api_Video w3_x0)


migrate_YouTube_Waiting : Evergreen.V70.YouTube.Waiting -> Evergreen.V71.YouTube.Waiting
migrate_YouTube_Waiting old =
    case old of
        Evergreen.V70.YouTube.NotWaiting ->
            Evergreen.V71.YouTube.NotWaiting

        Evergreen.V70.YouTube.WaitingForList w3_x0 ->
            Evergreen.V71.YouTube.WaitingForList w3_x0

        Evergreen.V70.YouTube.WaitingForMore w3_x0 ->
            Evergreen.V71.YouTube.WaitingForMore w3_x0


migrate_YouTube_Api_Item : Evergreen.V69.YouTube.Api.Item -> Evergreen.V71.YouTube.Api.Item
migrate_YouTube_Api_Item old =
    case old of
        Evergreen.V69.YouTube.Api.VideoItem w3_x0 ->
            Evergreen.V71.YouTube.Api.VideoItem (migrate_YouTube_Api_Video w3_x0)

        Evergreen.V69.YouTube.Api.ChannelItem w3_x0 ->
            Evergreen.V71.YouTube.Api.ChannelItem (migrate_YouTube_Api_Channel w3_x0)


migrate_YouTube_Api_Age : Evergreen.V69.YouTube.Api.Age -> Evergreen.V71.YouTube.Api.Age
migrate_YouTube_Api_Age old =
    case old of
        Evergreen.V69.YouTube.Api.Ago w3_x0 ->
            Evergreen.V71.YouTube.Api.Ago w3_x0

        Evergreen.V69.YouTube.Api.At w3_x0 ->
            Evergreen.V71.YouTube.Api.At w3_x0


migrate_YouTube_Types_VideoId : Evergreen.V69.YouTube.Types.VideoId -> Evergreen.V71.YouTube.Types.VideoId
migrate_YouTube_Types_VideoId old =
    case old of
        Evergreen.V69.YouTube.Types.YouTubeVideo w3_x0 ->
            Evergreen.V71.YouTube.Types.YouTubeVideo w3_x0

        Evergreen.V69.YouTube.Types.VimeoVideo w3_x0 ->
            Evergreen.V71.YouTube.Types.VimeoVideo w3_x0

        Evergreen.V69.YouTube.Types.BilibiliVideo w3_x0 ->
            Evergreen.V71.YouTube.Types.BilibiliVideo w3_x0


migrate_YouTube_Api_Info : Evergreen.V69.YouTube.Api.Info -> Evergreen.V71.YouTube.Api.Info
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


migrate_YouTube_Player_Asking : Evergreen.V70.YouTube.Player.Asking -> Evergreen.V71.YouTube.Player.Asking
migrate_YouTube_Player_Asking old =
    case old of
        Evergreen.V70.YouTube.Player.AskedNothing ->
            Evergreen.V71.YouTube.Player.AskedNothing

        Evergreen.V70.YouTube.Player.HasVimeoConfig w3_x0 ->
            Evergreen.V71.YouTube.Player.HasVimeoConfig (migrate_YouTube_Vimeo_Config w3_x0)

        Evergreen.V70.YouTube.Player.HasBilibiliVisitor w3_x0 ->
            Evergreen.V71.YouTube.Player.HasBilibiliVisitor w3_x0

        Evergreen.V70.YouTube.Player.HasBilibiliDetails w3_x0 ->
            Evergreen.V71.YouTube.Player.HasBilibiliDetails w3_x0


migrate_YouTube_Player_Stage : Evergreen.V70.YouTube.Player.Stage -> Evergreen.V71.YouTube.Player.Stage
migrate_YouTube_Player_Stage old =
    case old of
        Evergreen.V70.YouTube.Player.Starting w3_x0 ->
            Evergreen.V71.YouTube.Player.Starting w3_x0

        Evergreen.V70.YouTube.Player.Started w3_x0 ->
            Evergreen.V71.YouTube.Player.Started w3_x0


migrate_YouTube_Player_Wanted : Evergreen.V70.YouTube.Player.Wanted -> Evergreen.V71.YouTube.Player.Wanted
migrate_YouTube_Player_Wanted old =
    case old of
        Evergreen.V70.YouTube.Player.InfoWanted ->
            Evergreen.V71.YouTube.Player.InfoWanted

        Evergreen.V70.YouTube.Player.StartWanted w3_x0 ->
            Evergreen.V71.YouTube.Player.StartWanted w3_x0

        Evergreen.V70.YouTube.Player.PieceWanted w3_x0 w3_x1 ->
            Evergreen.V71.YouTube.Player.PieceWanted w3_x0 w3_x1


migrate_AtChat_CallPeers : Evergreen.V70.AtChat.CallPeers -> Evergreen.V71.AtChat.CallPeers
migrate_AtChat_CallPeers old =
    old


migrate_AtChat_Composer : Evergreen.V70.AtChat.Composer -> Evergreen.V71.AtChat.Composer
migrate_AtChat_Composer old =
    { draft = old.draft
    , replyTo = old.replyTo
    , editing = Maybe.map migrate_AtChat_Edit old.editing
    , attachments = SeqDict.map (\_ -> migrate_AtChat_Attachment) old.attachments
    }


migrate_AtChat_ConversationId : Evergreen.V70.AtChat.ConversationId -> Evergreen.V71.AtChat.ConversationId
migrate_AtChat_ConversationId old =
    old


migrate_AtChat_Mention : Evergreen.V70.AtChat.Mention -> Evergreen.V71.AtChat.Mention
migrate_AtChat_Mention old =
    { box = old.box
    , at = old.at
    , trigger = old.trigger
    , query = old.query
    , chosen = old.chosen
    }


migrate_Blogs_Content : Evergreen.V70.Blogs.Content -> Evergreen.V71.Blogs.Content
migrate_Blogs_Content old =
    { blocks = old.blocks
    , images = Array.map migrate_WebViewer_PageImage old.images
    }


migrate_Doom_Machine_Running : Evergreen.V70.Doom.Machine.Running -> Evergreen.V71.Doom.Machine.Running
migrate_Doom_Machine_Running old =
    { doom = migrate_ElmDoom_Engine_Model old.doom
    , shown = old.shown
    , colors = old.colors
    , picture = old.picture
    , columns = 100
    , hasMouse = old.hasMouse
    , buttons = old.buttons
    , isWaiting = old.isWaiting
    , saveCount = old.saveCount
    }


migrate_Ui_ButtonPress : Evergreen.V70.Ui.ButtonPress -> Evergreen.V71.Ui.ButtonPress
migrate_Ui_ButtonPress old =
    { buttonDown = old.buttonDown
    }


migrate_Ui_NodeId : Evergreen.V70.Ui.NodeId -> Evergreen.V71.Ui.NodeId
migrate_Ui_NodeId old =
    old


migrate_Ui_Padding : Evergreen.V70.Ui.Padding -> Evergreen.V71.Ui.Padding
migrate_Ui_Padding old =
    { top = old.top
    , bottom = old.bottom
    , left = old.left
    , right = old.right
    }


migrate_Ui_RowColumn : Evergreen.V70.Ui.RowColumn -> Evergreen.V71.Ui.RowColumn
migrate_Ui_RowColumn old =
    { gap = old.gap
    , cachedSize = old.cachedSize
    }


migrate_Ui_Style : Evergreen.V70.Ui.Style -> Evergreen.V71.Ui.Style
migrate_Ui_Style old =
    case old of
        Evergreen.V70.Ui.NoBorderOrFill ->
            Evergreen.V71.Ui.NoBorderOrFill

        Evergreen.V70.Ui.BorderOnly w3_x0 ->
            Evergreen.V71.Ui.BorderOnly w3_x0

        Evergreen.V70.Ui.FillOnly w3_x0 ->
            Evergreen.V71.Ui.FillOnly w3_x0

        Evergreen.V70.Ui.BorderAndFill w3_x0 ->
            Evergreen.V71.Ui.BorderAndFill w3_x0

        Evergreen.V70.Ui.BorderFillAndDots w3_x0 ->
            Evergreen.V71.Ui.BorderFillAndDots w3_x0


migrate_Ui_ViewportModel : Evergreen.V70.Ui.ViewportModel -> Evergreen.V71.Ui.ViewportModel
migrate_Ui_ViewportModel old =
    { offset = Quantity.unsafe (Quantity.unwrap old.offset)
    , target = Quantity.unsafe (Quantity.unwrap old.target)
    , momentum = old.momentum
    , bottom = Quantity.unsafe (Quantity.unwrap old.bottom)
    , grab = old.grab
    , scrollbarShown = old.scrollbarShown
    , scrollbarWidened = old.scrollbarWidened
    }


migrate_WebViewer_ImageState : Evergreen.V70.WebViewer.ImageState -> Evergreen.V71.WebViewer.ImageState
migrate_WebViewer_ImageState old =
    case old of
        Evergreen.V70.WebViewer.ImageLoading ->
            Evergreen.V71.WebViewer.ImageLoading

        Evergreen.V70.WebViewer.ImageLoaded w3_x0 ->
            Evergreen.V71.WebViewer.ImageLoading

        Evergreen.V70.WebViewer.ImageFailed w3_x0 ->
            Evergreen.V71.WebViewer.ImageFailed w3_x0


migrate_YouTube_Api_Format : Evergreen.V69.YouTube.Api.Format -> Evergreen.V71.YouTube.Api.Format
migrate_YouTube_Api_Format old =
    { lines = old.lines
    , framesPerSecond = old.framesPerSecond
    , source = migrate_YouTube_Api_Source old.source
    }


migrate_YouTube_Vimeo_Config : Evergreen.V69.YouTube.Vimeo.Config -> Evergreen.V71.YouTube.Vimeo.Config
migrate_YouTube_Vimeo_Config old =
    { title = old.title
    , channel = old.channel
    , channelId = Maybe.map migrate_YouTube_Types_ChannelId old.channelId
    , thumbnail = old.thumbnail
    , seconds = old.seconds
    , playlist = old.playlist
    }


migrate_AtChat_Attachment : Evergreen.V70.AtChat.Attachment -> Evergreen.V71.AtChat.Attachment
migrate_AtChat_Attachment old =
    { name = old.name
    , mimeType = old.mimeType
    , size = old.size
    , imageSize = old.imageSize
    , key = old.key
    , upload = old.upload
    , state = migrate_AtChat_UploadState old.state
    }


migrate_AtChat_Edit : Evergreen.V70.AtChat.Edit -> Evergreen.V71.AtChat.Edit
migrate_AtChat_Edit old =
    { number = old.number
    , text = old.text
    }


migrate_ElmDoom_Engine_Model : Evergreen.V70.ElmDoom.Engine.Model -> Evergreen.V71.ElmDoom.Engine.Model
migrate_ElmDoom_Engine_Model old =
    case old of
        Evergreen.V70.ElmDoom.Engine.Model w3_x0 ->
            Evergreen.V71.ElmDoom.Engine.Model
                ((\w3_r1 ->
                    { shell = migrate_ElmDoom_Shell_Shell w3_r1.shell
                    , events = w3_r1.events
                    , pendingMs = w3_r1.pendingMs
                    , frames = w3_r1.frames
                    , meltStarted = w3_r1.meltStarted
                    }
                 )
                    w3_x0
                )


migrate_YouTube_Api_Source : Evergreen.V69.YouTube.Api.Source -> Evergreen.V71.YouTube.Api.Source
migrate_YouTube_Api_Source old =
    case old of
        Evergreen.V69.YouTube.Api.OneFile w3_x0 ->
            Evergreen.V71.YouTube.Api.OneFile w3_x0

        Evergreen.V69.YouTube.Api.Segmented w3_x0 ->
            Evergreen.V71.YouTube.Api.Segmented w3_x0


migrate_AtChat_UploadState : Evergreen.V70.AtChat.UploadState -> Evergreen.V71.AtChat.UploadState
migrate_AtChat_UploadState old =
    case old of
        Evergreen.V70.AtChat.Encrypting ->
            Evergreen.V71.AtChat.Encrypting

        Evergreen.V70.AtChat.Uploading ->
            Evergreen.V71.AtChat.Uploading

        Evergreen.V70.AtChat.Uploaded w3_x0 ->
            Evergreen.V71.AtChat.Uploaded w3_x0

        Evergreen.V70.AtChat.UploadFailed w3_x0 ->
            Evergreen.V71.AtChat.UploadFailed w3_x0


migrate_ElmDoom_Shell_Shell : Evergreen.V70.ElmDoom.Shell.Shell -> Evergreen.V71.ElmDoom.Shell.Shell
migrate_ElmDoom_Shell_Shell old =
    case old of
        Evergreen.V70.ElmDoom.Shell.Shell w3_x0 ->
            Evergreen.V71.ElmDoom.Shell.Shell (migrate_ElmDoom_Shell_Model w3_x0)


migrate_ElmDoom_Shell_Model : Evergreen.V70.ElmDoom.Shell.Model -> Evergreen.V71.ElmDoom.Shell.Model
migrate_ElmDoom_Shell_Model old =
    { wad = old.wad
    , data = old.data
    , gfx = old.gfx
    , renderData = Maybe.map migrate_ElmDoom_Render_Data_RenderData old.renderData
    , game = old.game
    , menu = old.menu
    , sound = old.sound
    , statusBar = old.statusBar
    , messages = old.messages
    , automap = migrate_ElmDoom_Automap_Model old.automap
    , controls = old.controls
    , bindings = old.bindings
    , sendpause = old.sendpause
    , sendsave = old.sendsave
    , savedescription = old.savedescription
    , savegame = old.savegame
    , loadgame = old.loadgame
    , slots = old.slots
    , saveCount = old.saveCount
    , usergame = old.usergame
    , singledemo = old.singledemo
    , quitToTitle = old.quitToTitle
    , advancedemo = old.advancedemo
    , demosequence = old.demosequence
    , pagetic = old.pagetic
    , pagename = old.pagename
    , displayplayer = old.displayplayer
    , hudPlayer = old.hudPlayer
    , time = old.time
    , setsizeneeded = old.setsizeneeded
    , viewBlocks = old.viewBlocks
    , viewDetail = old.viewDetail
    , viewactivestate = old.viewactivestate
    , menuactivestate = old.menuactivestate
    , inhelpscreensstate = old.inhelpscreensstate
    , fullscreen = old.fullscreen
    , oldgamestate = Maybe.map migrate_ElmDoom_Shell_Gs old.oldgamestate
    , wipegamestate = Maybe.map migrate_ElmDoom_Shell_Gs old.wipegamestate
    , borderdrawcount = old.borderdrawcount
    , backScreen = old.backScreen
    , screen = old.screen
    , palette = old.palette
    , stPalette = old.stPalette
    , stStopped = old.stStopped
    , melt = old.melt
    , finished = old.finished
    , precache = List.map migrate_ElmDoom_Render_Data_Precache old.precache
    , precacheBudget = old.precacheBudget
    }


migrate_ElmDoom_Automap_Model : Evergreen.V70.ElmDoom.Automap.Model -> Evergreen.V71.ElmDoom.Automap.Model
migrate_ElmDoom_Automap_Model old =
    case old of
        Evergreen.V70.ElmDoom.Automap.Model w3_x0 ->
            Evergreen.V71.ElmDoom.Automap.Model (migrate_ElmDoom_Automap_State w3_x0)


migrate_ElmDoom_Render_Data_Precache :
    Evergreen.V70.ElmDoom.Render.Data.Precache
    -> Evergreen.V71.ElmDoom.Render.Data.Precache
migrate_ElmDoom_Render_Data_Precache old =
    case old of
        Evergreen.V70.ElmDoom.Render.Data.Precache w3_x0 w3_x1 ->
            Evergreen.V71.ElmDoom.Render.Data.Precache (migrate_ElmDoom_Render_Data_Item w3_x0) w3_x1


migrate_ElmDoom_Render_Data_RenderData :
    Evergreen.V70.ElmDoom.Render.Data.RenderData
    -> Evergreen.V71.ElmDoom.Render.Data.RenderData
migrate_ElmDoom_Render_Data_RenderData old =
    migrate_ElmDoom_Render_Internal_RenderData old


migrate_ElmDoom_Shell_Gs : Evergreen.V70.ElmDoom.Shell.Gs -> Evergreen.V71.ElmDoom.Shell.Gs
migrate_ElmDoom_Shell_Gs old =
    case old of
        Evergreen.V70.ElmDoom.Shell.GsLevel ->
            Evergreen.V71.ElmDoom.Shell.GsLevel

        Evergreen.V70.ElmDoom.Shell.GsIntermission ->
            Evergreen.V71.ElmDoom.Shell.GsIntermission

        Evergreen.V70.ElmDoom.Shell.GsFinale ->
            Evergreen.V71.ElmDoom.Shell.GsFinale

        Evergreen.V70.ElmDoom.Shell.GsDemoScreen ->
            Evergreen.V71.ElmDoom.Shell.GsDemoScreen


migrate_ElmDoom_Automap_State : Evergreen.V70.ElmDoom.Automap.State -> Evergreen.V71.ElmDoom.Automap.State
migrate_ElmDoom_Automap_State old =
    { automapactive = old.automapactive
    , stopped = old.stopped
    , cheating = old.cheating
    , grid = old.grid
    , followplayer = old.followplayer
    , bigstate = old.bigstate
    , cheatPos = old.cheatPos
    , lastLevel = old.lastLevel
    , singledemo = old.singledemo
    , paninc = migrate_ElmDoom_Automap_Point old.paninc
    , mtofZoommul = old.mtofZoommul
    , ftomZoommul = old.ftomZoommul
    , mx = old.mx
    , my = old.my
    , mx2 = old.mx2
    , my2 = old.my2
    , mw = old.mw
    , mh = old.mh
    , minX = old.minX
    , minY = old.minY
    , maxX = old.maxX
    , maxY = old.maxY
    , minScaleMtof = old.minScaleMtof
    , maxScaleMtof = old.maxScaleMtof
    , oldMx = old.oldMx
    , oldMy = old.oldMy
    , oldMw = old.oldMw
    , oldMh = old.oldMh
    , oldloc = migrate_ElmDoom_Automap_Point old.oldloc
    , scaleMtof = old.scaleMtof
    , scaleFtom = old.scaleFtom
    , plr = old.plr
    , marknums = old.marknums
    , markpoints = Array.map migrate_ElmDoom_Automap_Point old.markpoints
    , markpointnum = old.markpointnum
    , frameWidth = 100
    }


migrate_ElmDoom_Render_Data_Item : Evergreen.V70.ElmDoom.Render.Data.Item -> Evergreen.V71.ElmDoom.Render.Data.Item
migrate_ElmDoom_Render_Data_Item old =
    case old of
        Evergreen.V70.ElmDoom.Render.Data.Flat w3_x0 ->
            Evergreen.V71.ElmDoom.Render.Data.Flat w3_x0

        Evergreen.V70.ElmDoom.Render.Data.Texture w3_x0 ->
            Evergreen.V71.ElmDoom.Render.Data.Texture w3_x0

        Evergreen.V70.ElmDoom.Render.Data.Lump w3_x0 ->
            Evergreen.V71.ElmDoom.Render.Data.Lump w3_x0


migrate_ElmDoom_Render_Internal_RenderData :
    Evergreen.V70.ElmDoom.Render.Internal.RenderData
    -> Evergreen.V71.ElmDoom.Render.Internal.RenderData
migrate_ElmDoom_Render_Internal_RenderData old =
    case old of
        Evergreen.V70.ElmDoom.Render.Internal.RenderData w3_x0 w3_x1 ->
            Evergreen.V71.ElmDoom.Render.Internal.RenderData
                (migrate_ElmDoom_Render_Internal_Static w3_x0)
                (migrate_ElmDoom_Render_Internal_Cache w3_x1)


migrate_ElmDoom_Automap_Point : Evergreen.V70.ElmDoom.Automap.Point -> Evergreen.V71.ElmDoom.Automap.Point
migrate_ElmDoom_Automap_Point old =
    { x = old.x
    , y = old.y
    }


migrate_ElmDoom_Render_Internal_Cache :
    Evergreen.V70.ElmDoom.Render.Internal.Cache
    -> Evergreen.V71.ElmDoom.Render.Internal.Cache
migrate_ElmDoom_Render_Internal_Cache old =
    { lumps = migrate_ElmDoom_Render_Internal_Lumps old.lumps
    , textures = migrate_ElmDoom_Render_Internal_Textures old.textures
    , flats = migrate_ElmDoom_Render_Internal_Flats old.flats
    , fuzzpos = old.fuzzpos
    , cachedDistance = old.cachedDistance
    , cachedXstep = old.cachedXstep
    , cachedYstep = old.cachedYstep
    , view = migrate_ElmDoom_Render_Internal_View old.view
    }


migrate_ElmDoom_Render_Internal_Static :
    Evergreen.V70.ElmDoom.Render.Internal.Static
    -> Evergreen.V71.ElmDoom.Render.Internal.Static
migrate_ElmDoom_Render_Internal_Static old =
    Evergreen.V71.ElmDoom.Render.Internal.noStatic


migrate_ElmDoom_Render_Internal_Flats :
    Evergreen.V70.ElmDoom.Render.Internal.Flats
    -> Evergreen.V71.ElmDoom.Render.Internal.Flats
migrate_ElmDoom_Render_Internal_Flats old =
    Evergreen.V71.ElmDoom.Render.Internal.noFlats


migrate_ElmDoom_Render_Internal_Lumps :
    Evergreen.V70.ElmDoom.Render.Internal.Lumps
    -> Evergreen.V71.ElmDoom.Render.Internal.Lumps
migrate_ElmDoom_Render_Internal_Lumps old =
    Evergreen.V71.ElmDoom.Render.Internal.noLumps


migrate_ElmDoom_Render_Internal_Textures :
    Evergreen.V70.ElmDoom.Render.Internal.Textures
    -> Evergreen.V71.ElmDoom.Render.Internal.Textures
migrate_ElmDoom_Render_Internal_Textures old =
    Evergreen.V71.ElmDoom.Render.Internal.noTextures


migrate_ElmDoom_Render_Internal_View :
    Evergreen.V70.ElmDoom.Render.Internal.View
    -> Evergreen.V71.ElmDoom.Render.Internal.View
migrate_ElmDoom_Render_Internal_View old =
    Evergreen.V71.ElmDoom.Render.Internal.noView
